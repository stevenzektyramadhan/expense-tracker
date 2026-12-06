import { readFileSync } from "node:fs";

const WIB_OFFSET_MS = 7 * 60 * 60 * 1000;

let cachedForecastModel = null;

export function getDefaultForecastModel() {
  if (cachedForecastModel) return cachedForecastModel;
  try {
    const raw = readFileSync(
      new URL("./forecast-model.v3-real.json", import.meta.url),
      "utf8",
    );
    cachedForecastModel = JSON.parse(raw);
    return cachedForecastModel;
  } catch {
    return null;
  }
}

/**
 * Hitung fitur agregat harian (WIB) untuk model Ridge prediksi akhir bulan.
 */
export function buildForecastFeatures({
  expenses = [],
  year,
  month,
  prevMonthTotal = 0,
  now = new Date(),
  daysInMonth,
  elapsedDays,
}) {
  const wibNow = new Date(now.getTime() + WIB_OFFSET_MS);
  const resolvedYear = year ?? wibNow.getUTCFullYear();
  const resolvedMonth = month ?? wibNow.getUTCMonth() + 1;
  const totalDays =
    daysInMonth ?? new Date(Date.UTC(resolvedYear, resolvedMonth, 0)).getUTCDate();
  const resolvedElapsed =
    elapsedDays ?? Math.max(1, Math.min(totalDays, wibNow.getUTCDate()));

  const dailyTotals = new Map();
  let spentSoFar = 0;
  let weekendSpend = 0;

  for (let i = 0; i < expenses.length; i += 1) {
    const item = expenses[i];
    if (!item) continue;
    const amount = Number(item.amount);
    const parsedDate = item.date instanceof Date ? item.date : new Date(item.date);
    if (!Number.isFinite(amount) || amount <= 0 || Number.isNaN(parsedDate.getTime())) {
      continue;
    }

    const wibDate = new Date(parsedDate.getTime() + WIB_OFFSET_MS);
    if (
      wibDate.getUTCFullYear() !== resolvedYear ||
      wibDate.getUTCMonth() + 1 !== resolvedMonth
    ) {
      continue;
    }

    const day = wibDate.getUTCDate();
    if (day > resolvedElapsed) continue;

    spentSoFar += amount;
    dailyTotals.set(day, (dailyTotals.get(day) || 0) + amount);

    const dow = wibDate.getUTCDay();
    if (dow === 0 || dow === 6) {
      weekendSpend += amount;
    }
  }

  let last7Sum = 0;
  const startDay = Math.max(1, resolvedElapsed - 6);
  for (let d = startDay; d <= resolvedElapsed; d += 1) {
    last7Sum += dailyTotals.get(d) || 0;
  }
  const windowLen = resolvedElapsed - startDay + 1;

  return {
    day_of_month: resolvedElapsed,
    month_progress: totalDays > 0 ? resolvedElapsed / totalDays : 0,
    spent_so_far: spentSoFar,
    avg_last_7d: windowLen > 0 ? last7Sum / windowLen : 0,
    weekend_ratio: spentSoFar > 0 ? weekendSpend / spentSoFar : 0,
    prev_month_total: Math.max(0, Number(prevMonthTotal) || 0),
  };
}

/**
 * Prediksi total pengeluaran akhir bulan (Ridge Regression dengan fallback linear).
 */
export function forecastMonth({
  expenses = [],
  totalSpent = 0,
  elapsedDays = 1,
  remainingDays = 0,
  isCurrentMonth = true,
  daysInMonth = 30,
  year,
  month,
  prevMonthTotal = 0,
  now = new Date(),
  model = getDefaultForecastModel(),
  enabled = process.env.ML_FORECAST_ENABLED !== "false",
} = {}) {
  const spent = Math.max(0, Math.round(Number(totalSpent) || 0));
  const safeElapsed = Math.max(1, Number(elapsedDays) || 1);
  const safeRemaining = Math.max(0, Number(remainingDays) || 0);

  if (!isCurrentMonth || safeRemaining <= 0) {
    return {
      projectedEndTotal: spent,
      projectedRemaining: 0,
      baselineEndTotal: spent,
      source: "actual",
    };
  }

  const dailyBurnRate = spent / safeElapsed;
  const baselineRemaining = Math.max(0, Math.round(dailyBurnRate * safeRemaining));
  const baselineEndTotal = spent + baselineRemaining;

  const hasValidModel =
    enabled &&
    model &&
    Array.isArray(model.features) &&
    Array.isArray(model.scalerMean) &&
    Array.isArray(model.scalerScale) &&
    Array.isArray(model.coef) &&
    typeof model.intercept === "number" &&
    model.features.length === model.coef.length &&
    model.features.length === model.scalerMean.length &&
    model.features.length === model.scalerScale.length;

  if (!hasValidModel || spent <= 0 || safeElapsed < 7) {
    return {
      projectedEndTotal: baselineEndTotal,
      projectedRemaining: baselineRemaining,
      baselineEndTotal,
      source: "linear",
    };
  }

  const features = buildForecastFeatures({
    expenses,
    year,
    month,
    prevMonthTotal,
    now,
    daysInMonth,
    elapsedDays: safeElapsed,
  });

  if (features.spent_so_far <= 0) {
    features.spent_so_far = spent;
    features.avg_last_7d = spent / safeElapsed;
  }

  let score = model.intercept;
  for (let i = 0; i < model.features.length; i += 1) {
    const featName = model.features[i];
    const scale = model.scalerScale[i];
    if (!Number.isFinite(scale) || scale === 0) {
      return {
        projectedEndTotal: baselineEndTotal,
        projectedRemaining: baselineRemaining,
        baselineEndTotal,
        source: "linear",
      };
    }
    const rawVal = Number(features[featName]) || 0;
    const z = (rawVal - model.scalerMean[i]) / scale;
    score += model.coef[i] * z;
  }

  if (!Number.isFinite(score)) {
    return {
      projectedEndTotal: baselineEndTotal,
      projectedRemaining: baselineRemaining,
      baselineEndTotal,
      source: "linear",
    };
  }

  const maxAllowed = 3 * baselineRemaining;
  const clampedRemaining = Math.max(0, Math.min(maxAllowed, Math.round(score)));

  return {
    projectedEndTotal: spent + clampedRemaining,
    projectedRemaining: clampedRemaining,
    baselineEndTotal,
    source: "ridge",
  };
}
