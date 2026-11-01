import assert from "node:assert/strict";
import test from "node:test";

import {
  WIB_EXPENSE_DATE_SQL,
  WIB_EXPENSE_MONTH_SQL,
  WIB_EXPENSE_YEAR_SQL,
} from "../src/lib/summaryAggregation.mjs";
import { getWibPeriod } from "../src/lib/financeValidation.mjs";

test("Given an expense stored at midnight WIB on November 1, When classifying its summary period, Then it remains in November instead of UTC October", () => {
  const expenseDate = new Date("2026-10-31T17:00:00.000Z");
  const period = getWibPeriod(expenseDate);
  const periodKey = `${period.year}-${String(period.month).padStart(2, "0")}`;
  const utcPeriodKey = `${expenseDate.getUTCFullYear()}-${String(expenseDate.getUTCMonth() + 1).padStart(2, "0")}`;

  assert.equal(WIB_EXPENSE_DATE_SQL, "(date AT TIME ZONE 'UTC' AT TIME ZONE 'Asia/Jakarta')");
  assert.equal(WIB_EXPENSE_YEAR_SQL, `EXTRACT(YEAR FROM ${WIB_EXPENSE_DATE_SQL})::int`);
  assert.equal(WIB_EXPENSE_MONTH_SQL, `EXTRACT(MONTH FROM ${WIB_EXPENSE_DATE_SQL})::int`);
  assert.deepEqual(period, { month: 11, year: 2026 });
  assert.equal(periodKey, "2026-11");
  assert.equal(utcPeriodKey, "2026-10");
});
