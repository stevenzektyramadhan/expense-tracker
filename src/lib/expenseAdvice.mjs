const MONTH_KEY_PATTERN = /^(\d{4})-(0[1-9]|1[0-2])$/;
const WIB_OFFSET_MS = 7 * 60 * 60 * 1000;

const idrFormatter = new Intl.NumberFormat("id-ID", {
  style: "currency",
  currency: "IDR",
  maximumFractionDigits: 0,
});

const formatIdr = (value) => idrFormatter.format(Math.round(Number(value) || 0));

const sanitizeLabelForPrompt = (value) =>
  String(value ?? "")
    .replace(/[\r\n\t]+/g, " ")
    .replace(/[<>{}[\]`"]/g, "")
    .trim()
    .slice(0, 60);

export const buildSafeAdvicePromptPayload = (snapshot) => ({
  period: snapshot.period,
  status: snapshot.status,
  totalSpent: snapshot.totalSpent,
  totalTransactions: snapshot.totalTransactions,
  dailyBurnRate: snapshot.dailyBurnRate,
  allowanceAmount: snapshot.allowanceAmount,
  allowanceRemaining: snapshot.allowanceRemaining,
  safeDailyAllowance: snapshot.safeDailyAllowance,
  projectedRunwayDays: snapshot.projectedRunwayDays,
  prevMonthTotal: snapshot.prevMonthTotal,
  monthOverMonthPercent: snapshot.monthOverMonthPercent,
  smallExpenseCount: snapshot.smallExpenseCount,
  smallExpenseTotal: snapshot.smallExpenseTotal,
  categories: (snapshot.categories || []).slice(0, 8).map((item) => ({
    category: sanitizeLabelForPrompt(item.category),
    amount: item.amount,
    count: item.count,
    sharePercent: item.sharePercent,
    budgetAmount: item.budgetAmount,
    budgetPercent: item.budgetPercent,
  })),
  ...(snapshot.forecast
    ? {
        forecast: {
          projectedEndTotal: snapshot.forecast.projectedEndTotal,
          projectedRemaining: snapshot.forecast.projectedRemaining,
          source: snapshot.forecast.source,
        },
      }
    : {}),
  ...(Array.isArray(snapshot.anomalies) && snapshot.anomalies.length > 0
    ? {
        anomalies: snapshot.anomalies.slice(0, 3).map((item) => ({
          category: sanitizeLabelForPrompt(item.category),
          amount: item.amount,
          median: item.median,
          ratio: item.ratio,
          reason: sanitizeLabelForPrompt(item.reason),
        })),
      }
    : {}),
});

export const parseAdviceMonthKey = (monthKey) => {
  const match = MONTH_KEY_PATTERN.exec(String(monthKey ?? "").trim());
  if (!match) return { ok: false, error: "Format periode harus YYYY-MM." };

  const year = Number(match[1]);
  const month = Number(match[2]);
  if (year < 1970 || year > 3000) {
    return { ok: false, error: "Tahun periode tidak valid." };
  }

  return { ok: true, value: { year, month, key: `${year}-${match[2]}` } };
};

export const computeFinancialSnapshot = ({
  year,
  month,
  now = new Date(),
  allowance = null,
  categories = [],
  budgets = [],
  prevMonthTotal = 0,
  smallExpenseSummary = { count: 0, total: 0 },
  forecast = null,
  anomalies = [],
}) => {
  const wibNow = new Date(now.getTime() + WIB_OFFSET_MS);
  const daysInMonth = new Date(Date.UTC(year, month, 0)).getUTCDate();
  const isCurrentMonth =
    wibNow.getUTCFullYear() === year && wibNow.getUTCMonth() + 1 === month;
  const elapsedDays = isCurrentMonth
    ? Math.max(1, Math.min(daysInMonth, wibNow.getUTCDate()))
    : daysInMonth;
  const remainingDays = isCurrentMonth ? Math.max(0, daysInMonth - elapsedDays) : 0;

  const totalSpent = categories.reduce(
    (sum, item) => sum + (Number(item.amount) || 0),
    0,
  );
  const totalTransactions = categories.reduce(
    (sum, item) => sum + (Number(item.count) || 0),
    0,
  );
  const dailyBurnRate = elapsedDays > 0 ? Math.round(totalSpent / elapsedDays) : 0;

  const allowanceAmount = allowance ? Number(allowance.amount) || 0 : null;
  const allowanceRemaining = allowance ? Number(allowance.remaining) || 0 : null;
  let safeDays = remainingDays;
  if (
    allowance?.frequency === "semester" &&
    isCurrentMonth &&
    Number.isInteger(Number(allowance.end_year)) &&
    Number.isInteger(Number(allowance.end_month))
  ) {
    const endYear = Number(allowance.end_year);
    const endMonth = Number(allowance.end_month);
    const periodEndUtc = Date.UTC(endYear, endMonth, 0);
    const currentDayUtc = Date.UTC(wibNow.getUTCFullYear(), wibNow.getUTCMonth(), wibNow.getUTCDate());
    const daysLeftInSemester = Math.max(0, Math.round((periodEndUtc - currentDayUtc) / (24 * 60 * 60 * 1000)));
    safeDays = daysLeftInSemester;
  }
  const safeDailyAllowance =
    allowanceRemaining !== null && safeDays > 0
      ? Math.max(0, Math.floor(allowanceRemaining / safeDays))
      : null;
  const projectedRunwayDays =
    allowanceRemaining !== null && dailyBurnRate > 0
      ? Math.max(0, Math.floor(allowanceRemaining / dailyBurnRate))
      : null;

  const budgetMap = new Map(
    budgets.map((budget) => [budget.category, Number(budget.amount) || 0]),
  );

  const enrichedCategories = categories.map((item) => {
    const amount = Number(item.amount) || 0;
    const budgetAmount = budgetMap.get(item.category) ?? null;
    const sharePercent =
      totalSpent > 0 ? Math.round((amount / totalSpent) * 100) : 0;
    const budgetPercent =
      budgetAmount && budgetAmount > 0
        ? Math.round((amount / budgetAmount) * 100)
        : null;

    return {
      category: item.category,
      amount,
      count: Number(item.count) || 0,
      sharePercent,
      budgetAmount,
      budgetPercent,
    };
  });

  const overBudgetCategories = enrichedCategories.filter(
    (item) => item.budgetPercent !== null && item.budgetPercent >= 80,
  );

  const monthOverMonthPercent =
    prevMonthTotal > 0
      ? Math.round(((totalSpent - prevMonthTotal) / prevMonthTotal) * 100)
      : null;

  let status = "aman";
  if (
    (allowanceRemaining !== null && allowanceRemaining <= 0) ||
    overBudgetCategories.some((item) => item.budgetPercent > 100) ||
    (projectedRunwayDays !== null && projectedRunwayDays < remainingDays)
  ) {
    status = "kritis";
  } else if (
    overBudgetCategories.length > 0 ||
    (allowanceAmount && allowanceRemaining / allowanceAmount < 0.2) ||
    (monthOverMonthPercent !== null && monthOverMonthPercent >= 25)
  ) {
    status = "waspada";
  }

  const unbudgetedTop =
    enrichedCategories.find((item) => !item.budgetAmount && item.amount > 0) ||
    enrichedCategories[0] ||
    null;
  const suggestedBudgetAction =
    unbudgetedTop && unbudgetedTop.amount > 0
      ? {
          year,
          month,
          category: unbudgetedTop.category,
          currentAmount: unbudgetedTop.budgetAmount,
          suggestedAmount: Math.max(
            10000,
            Math.round((unbudgetedTop.amount * 0.9) / 5000) * 5000,
          ),
        }
      : null;

  return {
    period: `${year}-${String(month).padStart(2, "0")}`,
    isCurrentMonth,
    daysInMonth,
    elapsedDays,
    remainingDays,
    totalSpent,
    totalTransactions,
    dailyBurnRate,
    allowanceAmount,
    allowanceRemaining,
    safeDailyAllowance,
    projectedRunwayDays,
    prevMonthTotal: Number(prevMonthTotal) || 0,
    monthOverMonthPercent,
    smallExpenseCount: Number(smallExpenseSummary.count) || 0,
    smallExpenseTotal: Number(smallExpenseSummary.total) || 0,
    categories: enrichedCategories,
    overBudgetCategories,
    suggestedBudgetAction,
    forecast: forecast ?? null,
    anomalies: Array.isArray(anomalies) ? anomalies : [],
    status,
  };
};

export const buildDeterministicAdvice = (snapshot) => {
  const topCategory = snapshot.categories[0];
  const tips = [];

  if (snapshot.allowanceRemaining !== null && snapshot.isCurrentMonth) {
    if (
      snapshot.projectedRunwayDays !== null &&
      snapshot.projectedRunwayDays < snapshot.remainingDays
    ) {
      tips.push(
        `Dengan laju ${formatIdr(snapshot.dailyBurnRate)}/hari, sisa uang saku ${formatIdr(snapshot.allowanceRemaining)} diprediksi habis dalam ${snapshot.projectedRunwayDays} hari. Batasi pengeluaran maksimal ${formatIdr(snapshot.safeDailyAllowance)}/hari untuk ${snapshot.remainingDays} hari tersisa.`,
      );
    } else if (snapshot.safeDailyAllowance !== null) {
      tips.push(
        `Sisa uang saku ${formatIdr(snapshot.allowanceRemaining)} masih aman untuk ${snapshot.remainingDays} hari ke depan (batas aman ${formatIdr(snapshot.safeDailyAllowance)}/hari).`,
      );
    }
  }

  if (snapshot.overBudgetCategories.length > 0) {
    const worst = snapshot.overBudgetCategories[0];
    tips.push(
      `Kategori ${worst.category} telah mencapai ${worst.budgetPercent}% dari budget (${formatIdr(worst.amount)} dari ${formatIdr(worst.budgetAmount)}). Tahan pengeluaran non-esensial di kategori ini.`,
    );
  } else if (topCategory) {
    tips.push(
      `Kategori terbesar adalah ${topCategory.category} sebesar ${formatIdr(topCategory.amount)} (${topCategory.sharePercent}% dari total pengeluaran). Evaluasi apakah bisa dipangkas 10–15% bulan depan.`,
    );
  }

  if (Array.isArray(snapshot.anomalies) && snapshot.anomalies.length > 0) {
    const topAnomaly = snapshot.anomalies[0];
    tips.push(
      `Terdeteksi transaksi tidak biasa di ${topAnomaly.category} sebesar ${formatIdr(topAnomaly.amount)} (${topAnomaly.reason}). Pastikan pengeluaran besar ini sesuai rencana.`,
    );
  } else if (snapshot.smallExpenseCount >= 5) {
    tips.push(
      `Tercatat ${snapshot.smallExpenseCount} transaksi kecil (≤ Rp25.000) dengan total ${formatIdr(snapshot.smallExpenseTotal)}. Kurangi frekuensi jajan harian untuk penghematan cepat.`,
    );
  } else if (snapshot.monthOverMonthPercent !== null) {
    const direction = snapshot.monthOverMonthPercent >= 0 ? "naik" : "turun";
    tips.push(
      `Total pengeluaran periode ini ${direction} ${Math.abs(snapshot.monthOverMonthPercent)}% dibanding bulan sebelumnya (${formatIdr(snapshot.prevMonthTotal)}).`,
    );
  }

  while (tips.length < 3) {
    tips.push(
      "Tetapkan batas anggaran per kategori (budget bulanan) agar pengeluaran lebih mudah dikendalikan setiap minggu.",
    );
  }

  const headline = topCategory
    ? `Total pengeluaran ${formatIdr(snapshot.totalSpent)} (${snapshot.totalTransactions} transaksi), didominasi oleh ${topCategory.category} (${topCategory.sharePercent}%).`
    : `Belum ada pengeluaran tercatat pada periode ${snapshot.period}.`;

  return {
    status: snapshot.status,
    summary: headline,
    recommendations: tips.slice(0, 3),
    suggestedBudgetAction: snapshot.suggestedBudgetAction,
  };
};

export const normalizeGeminiAdvice = (rawText, fallbackAdvice) => {
  try {
    const cleaned = String(rawText ?? "")
      .replace(/^```json\s*/i, "")
      .replace(/^```\s*/i, "")
      .replace(/\s*```$/, "")
      .trim();
    const parsed = JSON.parse(cleaned);
    // Keep server-computed deterministic status authoritative so LLM output cannot downgrade risk state
    const status = fallbackAdvice.status;
    const summary =
      typeof parsed?.summary === "string" && parsed.summary.trim().length > 10
        ? parsed.summary.trim().slice(0, 360)
        : fallbackAdvice.summary;
    const recommendations = Array.isArray(parsed?.recommendations)
      ? parsed.recommendations
          .filter((item) => typeof item === "string" && item.trim().length > 5)
          .map((item) => item.trim().slice(0, 280))
          .slice(0, 4)
      : [];

    if (!recommendations.length) return fallbackAdvice;

    return {
      status,
      summary,
      recommendations,
      suggestedBudgetAction: fallbackAdvice.suggestedBudgetAction ?? null,
    };
  } catch {
    return fallbackAdvice;
  }
};
