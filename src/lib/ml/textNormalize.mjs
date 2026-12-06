/**
 * Normalisasi teks pengeluaran Bahasa Indonesia.
 * Harus tetap identik dengan implementasi Python (Colab/ml) dan Dart (Flutter).
 */
export function normalizeExpenseText(text) {
  if (!text) return "";
  return String(text)
    .toLowerCase()
    .replace(/[^a-z\s]/g, " ")
    .replace(/(.)\1{2,}/g, "$1")
    .replace(/\s+/g, " ")
    .trim();
}

/**
 * Ekstraksi char_wb n-gram identik dengan scikit-learn TfidfVectorizer(analyzer="char_wb")
 * pada teks yang sudah dinormalisasi oleh normalizeExpenseText.
 */
export function extractCharWbNgrams(normalizedText, minN, maxN) {
  const ngrams = [];
  if (!normalizedText) return ngrams;

  const words = normalizedText.split(" ");
  for (let w = 0; w < words.length; w += 1) {
    const word = words[w];
    if (!word) continue;
    const padded = ` ${word} `;
    const length = padded.length;
    for (let n = minN; n <= maxN; n += 1) {
      if (length < n) continue;
      for (let i = 0; i <= length - n; i += 1) {
        ngrams.push(padded.slice(i, i + n));
      }
    }
  }
  return ngrams;
}
