import 'dart:typed_data';

import 'package:http_parser/http_parser.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/formatters.dart';
import '../domain/models.dart';

class FinanceRepository {
  FinanceRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<AllowanceModel?> fetchCurrentAllowance() async {
    final json = await _apiClient.get('/api/allowances');
    if (json == null) return null;
    if (json is Map<String, dynamic>) {
      return AllowanceModel.fromJson(json);
    }
    return null;
  }

  Future<AllowanceModel> saveAllowance({
    required int baseAmount,
    required String frequency,
    int? startMonth,
    int? startYear,
    int? endMonth,
    int? endYear,
  }) async {
    final json = await _apiClient.put(
      '/api/allowances',
      body: {
        'amount': baseAmount,
        'frequency': frequency,
        if (frequency == 'semester' && startMonth != null && startYear != null) ...{
          'startMonth': startMonth,
          'startYear': startYear,
          'endMonth': ?endMonth,
          'endYear': ?endYear,
        },
      },
    );
    return AllowanceModel.fromJson(json as Map<String, dynamic>);
  }

  Future<List<ExpenseModel>> fetchExpenses({
    String? startDate,
    String? endDate,
  }) async {
    final query = <String, String>{};
    if (startDate != null && startDate.isNotEmpty) query['startDate'] = startDate;
    if (endDate != null && endDate.isNotEmpty) query['endDate'] = endDate;

    final json = await _apiClient.get(
      '/api/expenses',
      queryParameters: query.isEmpty ? null : query,
    );
    if (json is! List) return const [];
    return json
        .whereType<Map<String, dynamic>>()
        .map(ExpenseModel.fromJson)
        .toList();
  }

  Future<ExpenseModel> createExpense({
    required int amount,
    required String category,
    required DateTime date,
    required String description,
    String? receiptPublicId,
  }) async {
    final json = await _apiClient.post(
      '/api/expenses',
      body: {
        'amount': amount,
        'category': category,
        'date': formatApiDate(date),
        'description': description.trim(),
        if (receiptPublicId != null && receiptPublicId.isNotEmpty)
          'receipt_public_id': receiptPublicId,
      },
    );
    return ExpenseModel.fromJson(json as Map<String, dynamic>);
  }

  Future<ExpenseModel> updateExpense({
    required String id,
    required int amount,
    required String category,
    required DateTime date,
    required String description,
    String? receiptPublicId,
  }) async {
    final json = await _apiClient.put(
      '/api/expenses',
      body: {
        'id': id,
        'amount': amount,
        'category': category,
        'date': formatApiDate(date),
        'description': description.trim(),
        if (receiptPublicId != null && receiptPublicId.isNotEmpty)
          'receipt_public_id': receiptPublicId,
      },
    );
    return ExpenseModel.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteExpense(String id) async {
    await _apiClient.delete('/api/expenses', body: {'id': id});
  }

  Future<UploadedReceipt> uploadReceipt({
    required Uint8List bytes,
    required String filename,
  }) async {
    final contentType = detectImageMediaType(bytes);
    if (contentType == null) {
      throw const ApiException(
        'Format gambar tidak didukung. Gunakan file JPEG, PNG, atau WebP.',
      );
    }
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      throw const ApiException('Ukuran foto struk maksimal 5MB.');
    }

    final json = await _apiClient.postMultipartFile(
      '/api/upload',
      fieldName: 'file',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );

    if (json is Map<String, dynamic> &&
        json['url'] is String &&
        json['public_id'] is String) {
      return UploadedReceipt(
        url: json['url'] as String,
        publicId: json['public_id'] as String,
      );
    }
    throw const ApiException('Gagal membaca data hasil upload struk.');
  }

  Future<void> deleteReceipt(String expenseId) async {
    await _apiClient.delete('/api/upload', body: {'expense_id': expenseId});
  }

  Future<List<IncomeModel>> fetchIncomes({
    int? month,
    int? year,
    int? startMonth,
    int? startYear,
    int? endMonth,
    int? endYear,
  }) async {
    final query = <String, String>{};
    if (month != null) query['month'] = '$month';
    if (year != null) query['year'] = '$year';
    if (startMonth != null) query['startMonth'] = '$startMonth';
    if (startYear != null) query['startYear'] = '$startYear';
    if (endMonth != null) query['endMonth'] = '$endMonth';
    if (endYear != null) query['endYear'] = '$endYear';

    final json = await _apiClient.get(
      '/api/incomes',
      queryParameters: query.isEmpty ? null : query,
    );

    if (json is Map<String, dynamic> && json['data'] is List) {
      return (json['data'] as List)
          .whereType<Map<String, dynamic>>()
          .map(IncomeModel.fromJson)
          .toList();
    }
    return const [];
  }

  Future<IncomeModel> createIncome({
    required int amount,
    required DateTime date,
    String? source,
    String? note,
  }) async {
    final json = await _apiClient.post(
      '/api/incomes',
      body: {
        'amount': amount,
        'source': _emptyToNull(source),
        'note': _emptyToNull(note),
        'date': formatApiDate(date),
      },
    );

    if (json is Map<String, dynamic> &&
        json['income'] is Map<String, dynamic>) {
      return IncomeModel.fromJson(json['income'] as Map<String, dynamic>);
    }
    return IncomeModel.fromJson(json as Map<String, dynamic>);
  }

  Future<IncomeModel> updateIncome({
    required String id,
    required int amount,
    required DateTime date,
    String? source,
    String? note,
  }) async {
    final json = await _apiClient.put(
      '/api/incomes/$id',
      body: {
        'amount': amount,
        'source': _emptyToNull(source),
        'note': _emptyToNull(note),
        'date': formatApiDate(date),
      },
    );

    if (json is Map<String, dynamic> &&
        json['income'] is Map<String, dynamic>) {
      return IncomeModel.fromJson(json['income'] as Map<String, dynamic>);
    }
    return IncomeModel.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteIncome(String id) async {
    await _apiClient.delete('/api/incomes/$id');
  }

  Future<List<CategoryBudgetModel>> fetchCategoryBudgets({
    required int month,
    required int year,
  }) async {
    final json = await _apiClient.get(
      '/api/budgets',
      queryParameters: {'month': '$month', 'year': '$year'},
    );

    if (json is Map<String, dynamic> && json['data'] is List) {
      return (json['data'] as List)
          .whereType<Map<String, dynamic>>()
          .map(CategoryBudgetModel.fromJson)
          .toList();
    }
    return const [];
  }

  Future<CategoryBudgetModel> saveCategoryBudget({
    required int month,
    required int year,
    required String category,
    required int amount,
  }) async {
    final json = await _apiClient.put(
      '/api/budgets',
      body: {
        'month': month,
        'year': year,
        'category': category.trim(),
        'amount': amount,
      },
    );
    return CategoryBudgetModel.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteCategoryBudget(String id) async {
    await _apiClient.delete('/api/budgets', body: {'id': id});
  }

  Future<SummaryData> fetchSummary() async {
    final json = await _apiClient.get('/api/summary');
    return SummaryData.fromJson(json as Map<String, dynamic>);
  }

  Future<ExpenseAdvice> fetchSummaryAdvice(String monthKey) async {
    final json = await _apiClient.get(
      '/api/summary/advice',
      queryParameters: {'month': monthKey},
    );
    return ExpenseAdvice.fromJson(json as Map<String, dynamic>);
  }

  Future<DashboardData> fetchDashboardData() async {
    final results = await Future.wait([
      fetchCurrentAllowance(),
      fetchExpenses(),
      fetchIncomes(),
    ]);

    final allowance = results[0] as AllowanceModel?;
    final expenses = results[1] as List<ExpenseModel>;
    var incomes = results[2] as List<IncomeModel>;

    if (allowance != null &&
        allowance.isSemester &&
        allowance.monthSpan > 1) {
      incomes = await fetchIncomes(
        startMonth: allowance.month,
        startYear: allowance.year,
        endMonth: allowance.resolvedEndMonth,
        endYear: allowance.resolvedEndYear,
      );
    }

    return DashboardData(
      allowance: allowance,
      expenses: expenses,
      incomes: incomes,
    );
  }

  /// Builds a spreadsheet-safe CSV matching `src/lib/csvExport.mjs`.
  static String buildExpenseCsv(List<ExpenseModel> expenses) {
    final rows = <List<String>>[
      ['Tanggal', 'Kategori', 'Deskripsi', 'Arah', 'Jumlah'],
      ...expenses.map((expense) {
        final desc = expense.description.trim().isEmpty
            ? 'Tanpa deskripsi'
            : expense.description.trim();
        return [
          formatDateId(expense.date),
          expense.category,
          desc,
          'Pengeluaran',
          formatRupiah(expense.amount.abs()),
        ];
      }),
    ];
    return rows
        .map((row) => row.map(escapeCsvCell).join(','))
        .join('\r\n');
  }

  static String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  /// Detects image MIME type from file header magic bytes to match `/api/upload`.
  static MediaType? detectImageMediaType(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return MediaType('image', 'jpeg');
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return MediaType('image', 'png');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return MediaType('image', 'webp');
    }
    return null;
  }
}
