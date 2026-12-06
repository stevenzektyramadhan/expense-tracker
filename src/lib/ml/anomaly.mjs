const WIB_OFFSET_MS = 7 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

const computeMedian = (values) => {
  if (!values.length) return 0;
  const sorted = [...values].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  if (sorted.length % 2 === 1) return sorted[mid];
  return (sorted[mid - 1] + sorted[mid]) / 2;
};

const toWibDateKey = (date) => {
  const wib = new Date(date.getTime() + WIB_OFFSET_MS);
  const y = wib.getUTCFullYear();
  const m = String(wib.getUTCMonth() + 1).padStart(2, "0");
  const d = String(wib.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
};

/**
 * Deteksi transaksi tidak wajar secara robust (median + 3 * MAD per kategori).
 * Output hanya berisi metadata agregat yang aman tanpa deskripsi mentah.
 */
export function detectAnomalies(expenses = [], options = {}) {
  const {
    now = new Date(),
    minHistory = 8,
    minAmount = 50_000,
    windowDays = 90,
    maxItems = 3,
    periodStart = null,
    periodEnd = null,
  } = options;

  if (!Array.isArray(expenses) || expenses.length === 0) return [];

  const anchorEnd = periodEnd instanceof Date ? periodEnd : new Date(now.getTime() + DAY_MS);
  const windowStart = new Date(anchorEnd.getTime() - windowDays * DAY_MS);

  const byCategory = new Map();
  for (let i = 0; i < expenses.length; i += 1) {
    const item = expenses[i];
    if (!item) continue;
    const amount = Number(item.amount);
    const parsedDate = item.date instanceof Date ? item.date : new Date(item.date);
    if (!Number.isFinite(amount) || amount <= 0 || Number.isNaN(parsedDate.getTime())) {
      continue;
    }
    if (parsedDate < windowStart || parsedDate >= anchorEnd) continue;

    const category = String(item.category ?? "").trim() || "Lainnya";
    let list = byCategory.get(category);
    if (!list) {
      list = [];
      byCategory.set(category, list);
    }
    list.push({ amount, date: parsedDate });
  }

  const alerts = [];
  for (const [category, items] of byCategory.entries()) {
    if (items.length < minHistory) continue;

    const amounts = items.map((entry) => entry.amount);
    const median = computeMedian(amounts);
    const deviations = amounts.map((val) => Math.abs(val - median));
    const mad = computeMedian(deviations);
    const threshold = mad > 0 ? median + 3 * mad : median * 2;

    for (let i = 0; i < items.length; i += 1) {
      const entry = items[i];
      if (periodStart instanceof Date && entry.date < periodStart) continue;
      if (periodEnd instanceof Date && entry.date >= periodEnd) continue;
      if (entry.amount <= threshold || entry.amount < minAmount) continue;

      const ratio = median > 0 ? Math.round((entry.amount / median) * 10) / 10 : 1;
      const ratioLabel = Number.isInteger(ratio) ? `${ratio}×` : `${ratio.toFixed(1)}×`;
      alerts.push({
        category,
        amount: Math.round(entry.amount),
        median: Math.round(median),
        ratio,
        date: toWibDateKey(entry.date),
        reason: `${ratioLabel} median ${category} kamu`,
      });
    }
  }

  alerts.sort((a, b) => b.ratio - a.ratio || b.amount - a.amount);
  return alerts.slice(0, maxItems);
}
