import 'dart:math' as math;

double _parseDouble(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

int _parseInt(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.round() ?? 0;
  }
  return 0;
}

int? _parseNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.round();
  }
  return null;
}

DateTime _parseDate(dynamic value) {
  if (value is String) {
    return DateTime.tryParse(value) ?? DateTime.now();
  }
  return DateTime.now();
}

String? _parseOptionalString(dynamic value) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  return null;
}

class UploadedReceipt {
  const UploadedReceipt({
    required this.url,
    required this.publicId,
  });

  final String url;
  final String publicId;
}

class AllowanceModel {
  const AllowanceModel({
    required this.id,
    required this.month,
    required this.year,
    required this.amount,
    required this.remaining,
    required this.frequency,
    this.endMonth,
    this.endYear,
  });

  final String id;
  final int month;
  final int year;
  final double amount;
  final double remaining;
  final String frequency;
  final int? endMonth;
  final int? endYear;

  int get resolvedEndMonth => endMonth ?? month;
  int get resolvedEndYear => endYear ?? year;

  int get monthSpan =>
      (resolvedEndYear - year) * 12 + (resolvedEndMonth - month) + 1;

  bool get isSemester => frequency == 'semester';

  String get semesterRangeLabel {
    const shortMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final startLabel = '${shortMonths[(month - 1).clamp(0, 11)]} $year';
    final endLabel =
        '${shortMonths[(resolvedEndMonth - 1).clamp(0, 11)]} $resolvedEndYear';
    return '$startLabel – $endLabel';
  }

  int? safeMonthlyAllowance([DateTime? referenceNow]) {
    if (!isSemester || remaining <= 0) return null;
    final now = (referenceNow ?? DateTime.now()).toLocal();
    final remainingMonths = math.max(
      1,
      (resolvedEndYear - now.year) * 12 + (resolvedEndMonth - now.month) + 1,
    );
    return (remaining / remainingMonths).round();
  }

  factory AllowanceModel.fromJson(Map<String, dynamic> json) {
    final rawEndMonth = json['end_month'];
    final rawEndYear = json['end_year'];
    return AllowanceModel(
      id: json['id']?.toString() ?? '',
      month: _parseInt(json['month']),
      year: _parseInt(json['year']),
      amount: _parseDouble(json['amount']),
      remaining: _parseDouble(json['remaining']),
      frequency: (json['frequency'] as String?) ?? 'monthly',
      endMonth: rawEndMonth != null ? _parseInt(rawEndMonth) : null,
      endYear: rawEndYear != null ? _parseInt(rawEndYear) : null,
    );
  }
}

class ExpenseModel {
  const ExpenseModel({
    required this.id,
    required this.amount,
    required this.description,
    required this.category,
    required this.date,
    this.receiptUrl,
    this.receiptPublicId,
  });

  final String id;
  final int amount;
  final String description;
  final String category;
  final DateTime date;
  final String? receiptUrl;
  final String? receiptPublicId;

  factory ExpenseModel.fromJson(Map<String, dynamic> json) {
    return ExpenseModel(
      id: json['id']?.toString() ?? '',
      amount: _parseInt(json['amount']),
      description: (json['description'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'Lainnya',
      date: _parseDate(json['date']),
      receiptUrl: _parseOptionalString(json['receipt_url'] ?? json['imageUrl']),
      receiptPublicId: _parseOptionalString(json['receipt_public_id']),
    );
  }
}

class IncomeModel {
  const IncomeModel({
    required this.id,
    required this.amount,
    required this.date,
    this.source,
    this.note,
  });

  final String id;
  final int amount;
  final DateTime date;
  final String? source;
  final String? note;

  factory IncomeModel.fromJson(Map<String, dynamic> json) {
    return IncomeModel(
      id: json['id']?.toString() ?? '',
      amount: _parseInt(json['amount']),
      date: _parseDate(json['date']),
      source: json['source'] as String?,
      note: json['note'] as String?,
    );
  }
}

class CategoryBudgetModel {
  const CategoryBudgetModel({
    required this.id,
    required this.month,
    required this.year,
    required this.category,
    required this.amount,
    required this.spent,
    required this.remaining,
    required this.status,
  });

  final String id;
  final int month;
  final int year;
  final String category;
  final int amount;
  final int spent;
  final int remaining;
  final String status;

  factory CategoryBudgetModel.fromJson(Map<String, dynamic> json) {
    return CategoryBudgetModel(
      id: json['id']?.toString() ?? '',
      month: _parseInt(json['month']),
      year: _parseInt(json['year']),
      category: (json['category'] as String?) ?? 'Lainnya',
      amount: _parseInt(json['amount']),
      spent: _parseInt(json['spent']),
      remaining: _parseInt(json['remaining']),
      status: (json['status'] as String?) ?? 'on_track',
    );
  }

  double get progressRatio {
    if (amount <= 0) return 0;
    return (spent / amount).clamp(0.0, 1.0);
  }

  int get spentPercent {
    if (amount <= 0) return 0;
    return ((spent / amount) * 100).round();
  }
}

class LargestCategoryInsight {
  const LargestCategoryInsight({
    required this.category,
    required this.amount,
    required this.share,
    required this.total,
  });

  final String category;
  final int amount;
  final double share;
  final int total;
}

enum SevenDayTrend { higher, lower, equal }

class SevenDayComparisonInsight {
  const SevenDayComparisonInsight({
    required this.currentTotal,
    required this.previousTotal,
    required this.comparison,
  });

  final int currentTotal;
  final int previousTotal;
  final SevenDayTrend comparison;
}

class DashboardData {
  const DashboardData({
    required this.allowance,
    required this.expenses,
    required this.incomes,
  });

  final AllowanceModel? allowance;
  final List<ExpenseModel> expenses;
  final List<IncomeModel> incomes;

  String get currentFrequency => allowance?.frequency ?? 'monthly';

  List<ExpenseModel> periodExpenses([DateTime? referenceNow]) {
    final now = (referenceNow ?? DateTime.now()).toLocal();
    late final DateTime start;
    late final DateTime end;

    if (currentFrequency == 'semester' && allowance != null) {
      start = DateTime(allowance!.year, allowance!.month, 1);
      end = DateTime(
        allowance!.resolvedEndYear,
        allowance!.resolvedEndMonth + 1,
        1,
      );
    } else if (currentFrequency == 'weekly') {
      final daysFromMonday = now.weekday - DateTime.monday;
      start = DateTime(now.year, now.month, now.day - daysFromMonday);
      end = start.add(const Duration(days: 7));
    } else {
      start = DateTime(now.year, now.month, 1);
      end = DateTime(now.year, now.month + 1, 1);
    }

    return expenses.where((expense) {
      final localDate = expense.date.toLocal();
      return !localDate.isBefore(start) && localDate.isBefore(end);
    }).toList();
  }

  int totalPeriodExpense([DateTime? referenceNow]) {
    return periodExpenses(referenceNow)
        .fold<int>(0, (sum, expense) => sum + expense.amount);
  }

  int get totalAdditionalIncome {
    return incomes.fold<int>(0, (sum, income) => sum + income.amount);
  }

  double get baseBudget {
    if (allowance == null) return 0;
    return math.max(allowance!.amount - totalAdditionalIncome, 0);
  }

  double get remainingBudget {
    if (allowance != null) return allowance!.remaining;
    return baseBudget - totalPeriodExpense();
  }

  double avgPerTransaction([DateTime? referenceNow]) {
    final list = periodExpenses(referenceNow);
    if (list.isEmpty) return 0;
    return totalPeriodExpense(referenceNow) / list.length;
  }

  LargestCategoryInsight? largestCategoryInsight([DateTime? referenceNow]) {
    final now = (referenceNow ?? DateTime.now()).toLocal();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 1);
    final totals = <String, int>{};

    for (final expense in expenses) {
      final local = expense.date.toLocal();
      if (local.isBefore(start) || !local.isBefore(end) || expense.amount <= 0) {
        continue;
      }
      final cat = expense.category.trim().isEmpty ? 'Lainnya' : expense.category;
      totals[cat] = (totals[cat] ?? 0) + expense.amount;
    }

    final total = totals.values.fold<int>(0, (sum, v) => sum + v);
    if (total <= 0 || totals.isEmpty) return null;

    final sorted = totals.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });
    final top = sorted.first;
    return LargestCategoryInsight(
      category: top.key,
      amount: top.value,
      share: top.value / total,
      total: total,
    );
  }

  SevenDayComparisonInsight? sevenDayComparison([DateTime? referenceNow]) {
    final now = (referenceNow ?? DateTime.now()).toLocal();
    final todayStart = DateTime(now.year, now.month, now.day);
    final currentStart = todayStart.subtract(const Duration(days: 6));
    final currentEnd = todayStart.add(const Duration(days: 1));
    final previousStart = todayStart.subtract(const Duration(days: 13));

    var currentTotal = 0;
    var previousTotal = 0;
    var hasCurrent = false;
    var hasPrevious = false;

    for (final expense in expenses) {
      if (expense.amount <= 0) continue;
      final local = expense.date.toLocal();
      if (!local.isBefore(currentStart) && local.isBefore(currentEnd)) {
        currentTotal += expense.amount;
        hasCurrent = true;
      } else if (!local.isBefore(previousStart) && local.isBefore(currentStart)) {
        previousTotal += expense.amount;
        hasPrevious = true;
      }
    }

    if (!hasCurrent || !hasPrevious) return null;

    final trend = currentTotal == previousTotal
        ? SevenDayTrend.equal
        : currentTotal > previousTotal
            ? SevenDayTrend.higher
            : SevenDayTrend.lower;

    return SevenDayComparisonInsight(
      currentTotal: currentTotal,
      previousTotal: previousTotal,
      comparison: trend,
    );
  }
}

class CategorySummaryItem {
  const CategorySummaryItem({
    required this.name,
    required this.amount,
    this.count = 0,
  });

  final String name;
  final int amount;
  final int count;

  factory CategorySummaryItem.fromJson(Map<String, dynamic> json) {
    return CategorySummaryItem(
      name: (json['name'] as String?) ?? 'Lainnya',
      amount: _parseInt(json['amount']),
      count: _parseInt(json['count']),
    );
  }
}

class MonthlySummaryItem {
  const MonthlySummaryItem({
    required this.key,
    required this.label,
    required this.year,
    required this.month,
    required this.total,
    required this.transactionCount,
  });

  final String key;
  final String label;
  final int year;
  final int month;
  final int total;
  final int transactionCount;

  factory MonthlySummaryItem.fromJson(Map<String, dynamic> json) {
    return MonthlySummaryItem(
      key: json['key']?.toString() ?? '',
      label: (json['label'] as String?) ?? '',
      year: _parseInt(json['year']),
      month: _parseInt(json['month']),
      total: _parseInt(json['total']),
      transactionCount: _parseInt(json['transactionCount']),
    );
  }
}

class SummaryData {
  const SummaryData({
    required this.totalExpense,
    required this.totalTransactions,
    required this.expensesByCategory,
    required this.expensesByMonth,
    required this.categoryByMonth,
  });

  final int totalExpense;
  final int totalTransactions;
  final List<CategorySummaryItem> expensesByCategory;
  final List<MonthlySummaryItem> expensesByMonth;
  final Map<String, List<CategorySummaryItem>> categoryByMonth;

  factory SummaryData.fromJson(Map<String, dynamic> json) {
    final rawByCategory = json['expensesByCategory'];
    final byCategory = rawByCategory is List
        ? rawByCategory
            .whereType<Map<String, dynamic>>()
            .map(CategorySummaryItem.fromJson)
            .toList()
        : const <CategorySummaryItem>[];

    final rawByMonth = json['expensesByMonth'];
    final byMonth = rawByMonth is List
        ? rawByMonth
            .whereType<Map<String, dynamic>>()
            .map(MonthlySummaryItem.fromJson)
            .toList()
        : const <MonthlySummaryItem>[];

    final rawCatByMonth = json['categoryByMonth'];
    final catByMonth = <String, List<CategorySummaryItem>>{};
    if (rawCatByMonth is Map<String, dynamic>) {
      for (final entry in rawCatByMonth.entries) {
        if (entry.value is List) {
          catByMonth[entry.key] = (entry.value as List)
              .whereType<Map<String, dynamic>>()
              .map(CategorySummaryItem.fromJson)
              .toList();
        }
      }
    }

    return SummaryData(
      totalExpense: _parseInt(json['totalExpense']),
      totalTransactions: _parseInt(json['totalTransactions']),
      expensesByCategory: byCategory,
      expensesByMonth: byMonth,
      categoryByMonth: catByMonth,
    );
  }
}

class SuggestedBudgetAction {
  const SuggestedBudgetAction({
    required this.year,
    required this.month,
    required this.category,
    required this.suggestedAmount,
    this.currentAmount,
  });

  final int year;
  final int month;
  final String category;
  final int suggestedAmount;
  final int? currentAmount;

  factory SuggestedBudgetAction.fromJson(Map<String, dynamic> json) {
    return SuggestedBudgetAction(
      year: _parseInt(json['year']),
      month: _parseInt(json['month']),
      category: (json['category'] as String?) ?? 'Lainnya',
      suggestedAmount: _parseInt(json['suggestedAmount']),
      currentAmount: _parseNullableInt(json['currentAmount']),
    );
  }
}

class AdviceMetrics {
  const AdviceMetrics({
    required this.dailyBurnRate,
    this.safeDailyAllowance,
    this.projectedRunwayDays,
    this.monthOverMonthPercent,
  });

  final int dailyBurnRate;
  final int? safeDailyAllowance;
  final int? projectedRunwayDays;
  final int? monthOverMonthPercent;

  factory AdviceMetrics.fromJson(Map<String, dynamic> json) {
    return AdviceMetrics(
      dailyBurnRate: _parseInt(json['dailyBurnRate']),
      safeDailyAllowance: _parseNullableInt(json['safeDailyAllowance']),
      projectedRunwayDays: _parseNullableInt(json['projectedRunwayDays']),
      monthOverMonthPercent: _parseNullableInt(json['monthOverMonthPercent']),
    );
  }
}

class AdviceForecast {
  const AdviceForecast({
    required this.projectedEndTotal,
    required this.projectedRemaining,
    required this.baselineEndTotal,
    required this.source,
  });

  final int projectedEndTotal;
  final int projectedRemaining;
  final int baselineEndTotal;
  final String source;

  factory AdviceForecast.fromJson(Map<String, dynamic> json) {
    return AdviceForecast(
      projectedEndTotal: _parseInt(json['projectedEndTotal']),
      projectedRemaining: _parseInt(json['projectedRemaining']),
      baselineEndTotal: _parseInt(json['baselineEndTotal']),
      source: (json['source'] as String?) ?? 'linear',
    );
  }
}

class AdviceAnomaly {
  const AdviceAnomaly({
    required this.category,
    required this.amount,
    required this.median,
    required this.ratio,
    required this.date,
    required this.reason,
  });

  final String category;
  final int amount;
  final int median;
  final double ratio;
  final String date;
  final String reason;

  factory AdviceAnomaly.fromJson(Map<String, dynamic> json) {
    return AdviceAnomaly(
      category: (json['category'] as String?) ?? 'Lainnya',
      amount: _parseInt(json['amount']),
      median: _parseInt(json['median']),
      ratio: _parseDouble(json['ratio']),
      date: (json['date'] as String?) ?? '',
      reason: (json['reason'] as String?) ?? '',
    );
  }
}

class ExpenseAdvice {
  const ExpenseAdvice({
    required this.status,
    required this.source,
    required this.summary,
    required this.recommendations,
    this.suggestedBudgetAction,
    this.metrics,
    this.forecast,
    this.anomalies = const [],
  });

  final String status;
  final String source;
  final String summary;
  final List<String> recommendations;
  final SuggestedBudgetAction? suggestedBudgetAction;
  final AdviceMetrics? metrics;
  final AdviceForecast? forecast;
  final List<AdviceAnomaly> anomalies;

  factory ExpenseAdvice.fromJson(Map<String, dynamic> json) {
    final rawRecs = json['recommendations'];
    final recs = rawRecs is List
        ? rawRecs.whereType<String>().toList()
        : const <String>[];

    final rawAction = json['suggestedBudgetAction'];
    final action = rawAction is Map<String, dynamic>
        ? SuggestedBudgetAction.fromJson(rawAction)
        : null;

    final rawMetrics = json['metrics'];
    final metrics = rawMetrics is Map<String, dynamic>
        ? AdviceMetrics.fromJson(rawMetrics)
        : null;

    final rawForecast = json['forecast'];
    final forecast = rawForecast is Map<String, dynamic>
        ? AdviceForecast.fromJson(rawForecast)
        : null;

    final rawAnomalies = json['anomalies'];
    final anomalies = rawAnomalies is List
        ? rawAnomalies
            .whereType<Map<String, dynamic>>()
            .map(AdviceAnomaly.fromJson)
            .toList()
        : const <AdviceAnomaly>[];

    return ExpenseAdvice(
      status: (json['status'] as String?) ?? 'aman',
      source: (json['source'] as String?) ?? 'rule-based',
      summary: (json['summary'] as String?) ?? '',
      recommendations: recs,
      suggestedBudgetAction: action,
      metrics: metrics,
      forecast: forecast,
      anomalies: anomalies,
    );
  }
}
