import { DEFAULT_EXPENSE_CATEGORIES } from "../finance.js";
import { extractCharWbNgrams, normalizeExpenseText } from "./textNormalize.mjs";

const vocabCache = new WeakMap();
const VALID_CATEGORIES = new Set(DEFAULT_EXPENSE_CATEGORIES);

function getVocabMap(model) {
  let map = vocabCache.get(model);
  if (!map) {
    map = new Map();
    const vocab = Array.isArray(model.vocab) ? model.vocab : [];
    for (let i = 0; i < vocab.length; i += 1) {
      map.set(vocab[i], i);
    }
    vocabCache.set(model, map);
  }
  return map;
}

/**
 * Lookup deskripsi persis dari riwayat pengeluaran user.
 * Jika deskripsi yang sama muncul beberapa kali, ambil kategori yang paling sering dipakai.
 */
export function lookupUserHistoryCategory(normalizedText, userHistory) {
  if (!normalizedText || !Array.isArray(userHistory) || userHistory.length === 0) {
    return null;
  }

  const counts = new Map();
  let bestCategory = null;
  let bestCount = 0;

  for (let i = 0; i < userHistory.length; i += 1) {
    const item = userHistory[i];
    if (!item || typeof item.description !== "string") continue;
    if (normalizeExpenseText(item.description) !== normalizedText) continue;

    const category = VALID_CATEGORIES.has(item.category) ? item.category : "Lainnya";
    const nextCount = (counts.get(category) || 0) + 1;
    counts.set(category, nextCount);
    if (nextCount > bestCount) {
      bestCount = nextCount;
      bestCategory = category;
    }
  }

  return bestCategory;
}

/**
 * Inferensi kategori pengeluaran secara lokal (pure JS).
 * Urutan prioritas:
 * 1. Riwayat transaksi user dengan deskripsi yang sama persis.
 * 2. Model TF-IDF + Logistic Regression jika confidence >= threshold dan n-gram cocok >= minMatchedNgrams.
 * 3. Tidak ada saran (category: null).
 */
export function predictCategory(rawText, model, options = {}) {
  const {
    userHistory = [],
    minConfidence,
    minMatchedNgrams = 3,
  } = options;

  const normalized = normalizeExpenseText(rawText);
  if (!normalized) {
    return {
      category: null,
      topCategory: null,
      confidence: 0,
      source: "none",
      matchedNgrams: 0,
      probs: {},
    };
  }

  const historyCategory = lookupUserHistoryCategory(normalized, userHistory);
  if (historyCategory) {
    return {
      category: historyCategory,
      topCategory: historyCategory,
      confidence: 1,
      source: "history",
      matchedNgrams: 0,
      probs: {},
    };
  }

  if (
    !model ||
    !Array.isArray(model.classes) ||
    !Array.isArray(model.vocab) ||
    !Array.isArray(model.idf) ||
    !Array.isArray(model.intercept) ||
    !Array.isArray(model.coef)
  ) {
    return {
      category: null,
      topCategory: null,
      confidence: 0,
      source: "none",
      matchedNgrams: 0,
      probs: {},
    };
  }

  const [minN, maxN] = Array.isArray(model.ngramRange) ? model.ngramRange : [3, 4];
  const ngrams = extractCharWbNgrams(normalized, minN, maxN);
  const counts = new Map();
  for (let i = 0; i < ngrams.length; i += 1) {
    const ng = ngrams[i];
    counts.set(ng, (counts.get(ng) || 0) + 1);
  }

  const vocabMap = getVocabMap(model);
  const useSublinearTf = model.sublinearTf !== false;
  const tfidfIndices = [];
  const tfidfValues = [];
  let sqSum = 0;

  for (const [ng, cnt] of counts.entries()) {
    const idx = vocabMap.get(ng);
    if (idx === undefined) continue;
    const tf = useSublinearTf ? 1 + Math.log(cnt) : cnt;
    const val = tf * model.idf[idx];
    tfidfIndices.push(idx);
    tfidfValues.push(val);
    sqSum += val * val;
  }

  const matchedNgrams = tfidfIndices.length;
  if (sqSum === 0 || matchedNgrams === 0) {
    return {
      category: null,
      topCategory: null,
      confidence: 0,
      source: "none",
      matchedNgrams: 0,
      probs: {},
    };
  }

  const invNorm = 1 / Math.sqrt(sqSum);
  for (let i = 0; i < tfidfValues.length; i += 1) {
    tfidfValues[i] *= invNorm;
  }

  const numClasses = model.classes.length;
  const logits = new Array(numClasses);
  let maxLogit = -Infinity;

  for (let c = 0; c < numClasses; c += 1) {
    let score = model.intercept[c];
    const row = model.coef[c];
    for (let i = 0; i < tfidfIndices.length; i += 1) {
      score += row[tfidfIndices[i]] * tfidfValues[i];
    }
    logits[c] = score;
    if (score > maxLogit) maxLogit = score;
  }

  let sumExp = 0;
  const exps = new Array(numClasses);
  for (let c = 0; c < numClasses; c += 1) {
    const e = Math.exp(logits[c] - maxLogit);
    exps[c] = e;
    sumExp += e;
  }

  const probs = {};
  let topCategory = null;
  let topConfidence = -1;
  for (let c = 0; c < numClasses; c += 1) {
    const cls = model.classes[c];
    const p = exps[c] / sumExp;
    probs[cls] = p;
    if (p > topConfidence) {
      topConfidence = p;
      topCategory = cls;
    }
  }

  const threshold =
    typeof minConfidence === "number"
      ? minConfidence
      : typeof model.confidenceThreshold === "number"
        ? model.confidenceThreshold
        : 0.6;

  const passesGate =
    matchedNgrams >= minMatchedNgrams && topConfidence >= threshold;

  return {
    category: passesGate ? topCategory : null,
    topCategory,
    confidence: topConfidence,
    source: passesGate ? "model" : "none",
    matchedNgrams,
    probs,
  };
}
