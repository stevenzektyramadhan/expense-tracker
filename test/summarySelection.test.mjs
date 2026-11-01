import assert from "node:assert/strict";
import test from "node:test";

import { resolveSelectedSummaryMonth } from "../src/lib/summarySelection.mjs";

test("Given no prior selection at 01:00 WIB on November 1, When choosing a summary month, Then the current WIB month is selected", () => {
  const monthlyData = [{ key: "2026-10" }, { key: "2026-11" }];

  assert.equal(
    resolveSelectedSummaryMonth(monthlyData, "", new Date("2026-10-31T18:00:00.000Z")),
    "2026-11",
  );
});
