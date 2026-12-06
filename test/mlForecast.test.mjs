import assert from "node:assert/strict";
import test from "node:test";
import {
  buildForecastFeatures,
  forecastMonth,
  getDefaultForecastModel,
} from "../src/lib/ml/forecast.mjs";

test("forecastMonth loads forecast-model.v3-real.json and predicts within clamp bounds", () => {
  const model = getDefaultForecastModel();
  assert.ok(model && Array.isArray(model.features) && model.features.length === 6);

  const now = new Date("2026-12-15T05:00:00.000Z"); // hari ke-15 WIB
  const expenses = Array.from({ length: 15 }, (_, idx) => ({
    amount: 40_000,
    date: `2026-12-${String(idx + 1).padStart(2, "0")}T05:00:00.000Z`,
  }));

  const features = buildForecastFeatures({
    expenses,
    year: 2026,
    month: 12,
    prevMonthTotal: 1_100_000,
    now,
  });
  assert.equal(features.day_of_month, 15);
  assert.equal(features.spent_so_far, 600_000);

  const result = forecastMonth({
    expenses,
    totalSpent: 600_000,
    elapsedDays: 15,
    remainingDays: 16,
    isCurrentMonth: true,
    daysInMonth: 31,
    year: 2026,
    month: 12,
    prevMonthTotal: 1_100_000,
    now,
    model,
    enabled: true,
  });

  assert.equal(result.source, "ridge");
  assert.ok(result.projectedRemaining >= 0);
  assert.ok(result.projectedEndTotal >= 600_000);
  assert.ok(result.projectedRemaining <= 3 * Math.round((600_000 / 15) * 16));
});

test("forecastMonth falls back to linear for early days or disabled flag, and actual for past months", () => {
  const early = forecastMonth({
    totalSpent: 150_000,
    elapsedDays: 3,
    remainingDays: 28,
    isCurrentMonth: true,
    enabled: true,
  });
  assert.equal(early.source, "linear");
  assert.equal(early.projectedEndTotal, 1_550_000);

  const disabled = forecastMonth({
    totalSpent: 500_000,
    elapsedDays: 10,
    remainingDays: 20,
    isCurrentMonth: true,
    enabled: false,
  });
  assert.equal(disabled.source, "linear");
  assert.equal(disabled.projectedEndTotal, 1_500_000);

  const past = forecastMonth({
    totalSpent: 920_000,
    elapsedDays: 30,
    remainingDays: 0,
    isCurrentMonth: false,
  });
  assert.equal(past.source, "actual");
  assert.equal(past.projectedEndTotal, 920_000);
});
