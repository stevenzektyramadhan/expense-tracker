import assert from "node:assert/strict";
import test from "node:test";
import { detectAnomalies } from "../src/lib/ml/anomaly.mjs";

test("detectAnomalies flags high outliers using median + 3*MAD and caps at 3 items without raw descriptions", () => {
  const now = new Date("2026-12-06T05:00:00.000Z");
  const expenses = [
    // 9 transaksi normal Jajan sekitar 10k-15k + 1 anomali 55k
    { amount: 10000, category: "Jajan", date: "2026-11-01T05:00:00Z", description: "rahasia nama toko" },
    { amount: 12000, category: "Jajan", date: "2026-11-05T05:00:00Z" },
    { amount: 11000, category: "Jajan", date: "2026-11-08T05:00:00Z" },
    { amount: 13000, category: "Jajan", date: "2026-11-12T05:00:00Z" },
    { amount: 12000, category: "Jajan", date: "2026-11-15T05:00:00Z" },
    { amount: 14000, category: "Jajan", date: "2026-11-18T05:00:00Z" },
    { amount: 12000, category: "Jajan", date: "2026-11-21T05:00:00Z" },
    { amount: 15000, category: "Jajan", date: "2026-11-25T05:00:00Z" },
    { amount: 55000, category: "Jajan", date: "2026-12-02T05:00:00Z", description: "harus tidak bocor" },
    // Kategori < 8 transaksi tidak memicu alarm
    { amount: 500000, category: "Hiburan", date: "2026-12-03T05:00:00Z" },
    // Nominal kecil < 50.000 tidak memicu alarm meski di atas median+3MAD
    ...Array.from({ length: 8 }, (_, idx) => ({
      amount: 5000,
      category: "Minuman",
      date: `2026-11-${String(idx + 1).padStart(2, "0")}T05:00:00Z`,
    })),
    { amount: 25000, category: "Minuman", date: "2026-12-04T05:00:00Z" },
  ];

  const anomalies = detectAnomalies(expenses, {
    now,
    periodStart: new Date("2026-11-30T17:00:00.000Z"),
    periodEnd: new Date("2026-12-31T17:00:00.000Z"),
  });

  assert.equal(anomalies.length, 1);
  assert.equal(anomalies[0].category, "Jajan");
  assert.equal(anomalies[0].amount, 55000);
  assert.equal("description" in anomalies[0], false);
  assert.match(anomalies[0].reason, /median Jajan kamu/);
});
