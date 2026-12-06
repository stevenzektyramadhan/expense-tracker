final RegExp _nonAlphaRegex = RegExp(r'[^a-z\s]');
final RegExp _repeatedCharRegex = RegExp(r'(.)\1{2,}');
final RegExp _whitespaceRegex = RegExp(r'\s+');

/// Normalisasi teks pengeluaran Bahasa Indonesia.
/// Harus tetap identik dengan `src/lib/ml/textNormalize.mjs` dan Python Colab.
String normalizeExpenseText(String? text) {
  if (text == null || text.isEmpty) return '';
  return text
      .toLowerCase()
      .replaceAll(_nonAlphaRegex, ' ')
      .replaceAllMapped(_repeatedCharRegex, (m) => m.group(1)!)
      .replaceAll(_whitespaceRegex, ' ')
      .trim();
}

/// Ekstraksi `char_wb` n-gram identik dengan `extractCharWbNgrams` di JS.
List<String> extractCharWbNgrams(
  String normalizedText,
  int minN,
  int maxN,
) {
  final ngrams = <String>[];
  if (normalizedText.isEmpty) return ngrams;

  final words = normalizedText.split(' ');
  for (var w = 0; w < words.length; w += 1) {
    final word = words[w];
    if (word.isEmpty) continue;
    final padded = ' $word ';
    final length = padded.length;
    for (var n = minN; n <= maxN; n += 1) {
      if (length < n) continue;
      for (var i = 0; i <= length - n; i += 1) {
        ngrams.add(padded.substring(i, i + n));
      }
    }
  }
  return ngrams;
}
