import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

import '../../features/dashboard/domain/models.dart';
import '../utils/formatters.dart';
import 'text_normalize.dart';

class CategoryModelData {
  CategoryModelData({
    required this.classes,
    required this.vocab,
    required this.idf,
    required this.intercept,
    required this.coef,
    this.ngramRange = const [3, 4],
    this.sublinearTf = true,
    this.confidenceThreshold = 0.6,
  }) : vocabMap = {
          for (var i = 0; i < vocab.length; i += 1) vocab[i]: i,
        };

  factory CategoryModelData.fromJson(Map<String, dynamic> json) {
    final rawClasses = (json['classes'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    final rawVocab = (json['vocab'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    final rawIdf = (json['idf'] as List<dynamic>? ?? const [])
        .map((e) => (e as num).toDouble())
        .toList();
    final rawIntercept = (json['intercept'] as List<dynamic>? ?? const [])
        .map((e) => (e as num).toDouble())
        .toList();
    final rawCoef = (json['coef'] as List<dynamic>? ?? const [])
        .map(
          (row) => (row as List<dynamic>)
              .map((v) => (v as num).toDouble())
              .toList(),
        )
        .toList();
    final rawRange = (json['ngramRange'] as List<dynamic>? ?? const [3, 4])
        .map((e) => (e as num).toInt())
        .toList();

    return CategoryModelData(
      classes: rawClasses,
      vocab: rawVocab,
      idf: rawIdf,
      intercept: rawIntercept,
      coef: rawCoef,
      ngramRange: rawRange.length >= 2 ? rawRange : const [3, 4],
      sublinearTf: json['sublinearTf'] != false,
      confidenceThreshold:
          (json['confidenceThreshold'] as num?)?.toDouble() ?? 0.6,
    );
  }

  final List<String> classes;
  final List<String> vocab;
  final List<double> idf;
  final List<double> intercept;
  final List<List<double>> coef;
  final List<int> ngramRange;
  final bool sublinearTf;
  final double confidenceThreshold;
  final Map<String, int> vocabMap;
}

class CategoryPrediction {
  const CategoryPrediction({
    required this.category,
    required this.topCategory,
    required this.confidence,
    required this.source,
    required this.matchedNgrams,
    required this.probs,
  });

  final String? category;
  final String? topCategory;
  final double confidence;
  final String source;
  final int matchedNgrams;
  final Map<String, double> probs;
}

CategoryModelData? _cachedBundledModel;
Future<CategoryModelData?>? _inFlightModelLoad;

/// Muat model kategori dari bundled Flutter asset sekali dan cache di memori.
Future<CategoryModelData?> loadBundledCategoryModel() {
  if (_cachedBundledModel != null) {
    return Future<CategoryModelData?>.value(_cachedBundledModel);
  }
  if (_inFlightModelLoad != null) {
    return _inFlightModelLoad!;
  }

  _inFlightModelLoad = () async {
    try {
      final raw = await rootBundle.loadString('assets/ml/category-model.v2.json');
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final parsed = CategoryModelData.fromJson(decoded);
      if (parsed.classes.isEmpty ||
          parsed.vocab.isEmpty ||
          parsed.coef.length != parsed.classes.length) {
        return null;
      }
      _cachedBundledModel = parsed;
      return parsed;
    } catch (_) {
      return null;
    } finally {
      _inFlightModelLoad = null;
    }
  }();

  return _inFlightModelLoad!;
}

/// Lookup deskripsi persis dari riwayat pengeluaran user.
String? lookupUserHistoryCategory(
  String normalizedText,
  List<ExpenseModel> userHistory,
) {
  if (normalizedText.isEmpty || userHistory.isEmpty) return null;

  final validCategories = defaultExpenseCategories.toSet();
  final counts = <String, int>{};
  String? bestCategory;
  var bestCount = 0;

  for (final item in userHistory) {
    if (normalizeExpenseText(item.description) != normalizedText) continue;
    final category = validCategories.contains(item.category)
        ? item.category
        : 'Lainnya';
    final nextCount = (counts[category] ?? 0) + 1;
    counts[category] = nextCount;
    if (nextCount > bestCount) {
      bestCount = nextCount;
      bestCategory = category;
    }
  }

  return bestCategory;
}

/// Inferensi kategori pengeluaran lokal (pure Dart), identik dengan `categoryModel.mjs`.
CategoryPrediction predictCategory(
  String? rawText,
  CategoryModelData? model, {
  List<ExpenseModel> userHistory = const [],
  double? minConfidence,
  int minMatchedNgrams = 3,
}) {
  final normalized = normalizeExpenseText(rawText);
  if (normalized.isEmpty) {
    return const CategoryPrediction(
      category: null,
      topCategory: null,
      confidence: 0,
      source: 'none',
      matchedNgrams: 0,
      probs: {},
    );
  }

  final historyCategory = lookupUserHistoryCategory(normalized, userHistory);
  if (historyCategory != null) {
    return CategoryPrediction(
      category: historyCategory,
      topCategory: historyCategory,
      confidence: 1,
      source: 'history',
      matchedNgrams: 0,
      probs: const {},
    );
  }

  if (model == null ||
      model.classes.isEmpty ||
      model.vocab.isEmpty ||
      model.idf.length != model.vocab.length ||
      model.intercept.length != model.classes.length ||
      model.coef.length != model.classes.length) {
    return const CategoryPrediction(
      category: null,
      topCategory: null,
      confidence: 0,
      source: 'none',
      matchedNgrams: 0,
      probs: {},
    );
  }

  final minN = model.ngramRange.isNotEmpty ? model.ngramRange[0] : 3;
  final maxN = model.ngramRange.length > 1 ? model.ngramRange[1] : 4;
  final ngrams = extractCharWbNgrams(normalized, minN, maxN);
  final counts = <String, int>{};
  for (final ng in ngrams) {
    counts[ng] = (counts[ng] ?? 0) + 1;
  }

  final tfidfIndices = <int>[];
  final tfidfValues = <double>[];
  var sqSum = 0.0;

  for (final entry in counts.entries) {
    final idx = model.vocabMap[entry.key];
    if (idx == null) continue;
    final tf = model.sublinearTf
        ? 1.0 + math.log(entry.value)
        : entry.value.toDouble();
    final val = tf * model.idf[idx];
    tfidfIndices.add(idx);
    tfidfValues.add(val);
    sqSum += val * val;
  }

  final matchedNgrams = tfidfIndices.length;
  if (sqSum == 0.0 || matchedNgrams == 0) {
    return const CategoryPrediction(
      category: null,
      topCategory: null,
      confidence: 0,
      source: 'none',
      matchedNgrams: 0,
      probs: {},
    );
  }

  final invNorm = 1.0 / math.sqrt(sqSum);
  for (var i = 0; i < tfidfValues.length; i += 1) {
    tfidfValues[i] *= invNorm;
  }

  final numClasses = model.classes.length;
  final logits = List<double>.filled(numClasses, 0);
  var maxLogit = double.negativeInfinity;

  for (var c = 0; c < numClasses; c += 1) {
    var score = model.intercept[c];
    final row = model.coef[c];
    for (var i = 0; i < tfidfIndices.length; i += 1) {
      score += row[tfidfIndices[i]] * tfidfValues[i];
    }
    logits[c] = score;
    if (score > maxLogit) maxLogit = score;
  }

  var sumExp = 0.0;
  final exps = List<double>.filled(numClasses, 0);
  for (var c = 0; c < numClasses; c += 1) {
    final e = math.exp(logits[c] - maxLogit);
    exps[c] = e;
    sumExp += e;
  }

  final probs = <String, double>{};
  String? topCategory;
  var topConfidence = -1.0;

  for (var c = 0; c < numClasses; c += 1) {
    final cls = model.classes[c];
    final p = exps[c] / sumExp;
    probs[cls] = p;
    if (p > topConfidence) {
      topConfidence = p;
      topCategory = cls;
    }
  }

  final threshold = minConfidence ?? model.confidenceThreshold;
  final passesGate =
      matchedNgrams >= minMatchedNgrams && topConfidence >= threshold;

  return CategoryPrediction(
    category: passesGate ? topCategory : null,
    topCategory: topCategory,
    confidence: topConfidence,
    source: passesGate ? 'model' : 'none',
    matchedNgrams: matchedNgrams,
    probs: probs,
  );
}
