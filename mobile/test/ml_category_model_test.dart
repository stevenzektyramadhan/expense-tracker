import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kitecatat_mobile/core/ml/category_model.dart';
import 'package:kitecatat_mobile/core/ml/text_normalize.dart';
import 'package:kitecatat_mobile/core/theme/app_theme.dart';
import 'package:kitecatat_mobile/features/dashboard/domain/models.dart';
import 'package:kitecatat_mobile/features/dashboard/presentation/dashboard_providers.dart';
import 'package:kitecatat_mobile/features/expenses/presentation/add_expense_screen.dart';

class _StubDashboardDataNotifier extends DashboardDataNotifier {
  _StubDashboardDataNotifier(this._data);

  final DashboardData _data;

  @override
  Future<DashboardData> build() async => _data;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  test('normalizeExpenseText & extractCharWbNgrams match JS/Python rules', () {
    const cases = [
      ['Nasi Padang 25.000!!', 'nasi padang'],
      ['Kopiiii Susu Gula Aren @Kenangan', 'kopi susu gula aren kenangan'],
      ['Shopee PayLater - Beli Baju', 'shopee paylater beli baju'],
      ['  GoJek   ke   Kampus  12rb ', 'gojek ke kampus rb'],
      ['Enak bangeeet!!!', 'enak banget'],
      ['123456 !!!', ''],
      ['', ''],
      [null, ''],
    ];

    for (final item in cases) {
      expect(normalizeExpenseText(item[0]), item[1]);
    }

    expect(extractCharWbNgrams('kopi', 3, 4), [
      ' ko',
      'kop',
      'opi',
      'pi ',
      ' kop',
      'kopi',
      'opi ',
    ]);
  });

  test('predictCategory matches Python/JS test vectors within 1e-6', () async {
    final model = await loadBundledCategoryModel();
    expect(model, isNotNull);

    final fixtureFile = File('../test/fixtures/ml-test-vectors.json');
    expect(fixtureFile.existsSync(), isTrue);
    final fixture =
        jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
    final vectors = fixture['vectors'] as List<dynamic>;
    expect(vectors, isNotEmpty);

    for (final rawVector in vectors) {
      final vector = rawVector as Map<String, dynamic>;
      final input = vector['input'] as String;
      expect(normalizeExpenseText(input), vector['normalized']);

      final result = predictCategory(input, model);
      expect(
        result.category,
        vector['expectedCategory'],
        reason: 'Category mismatch for "$input"',
      );
      expect(
        result.topCategory,
        vector['expectedTopCategory'],
        reason: 'Top category mismatch for "$input"',
      );
      expect(
        (result.confidence - (vector['expectedConfidence'] as num).toDouble())
            .abs(),
        lessThanOrEqualTo(1e-6),
        reason: 'Confidence drift for "$input"',
      );

      final expectedProbs =
          vector['expectedProbs'] as Map<String, dynamic>? ?? const {};
      for (final entry in expectedProbs.entries) {
        final actualProb = result.probs[entry.key] ?? -1.0;
        expect(
          (actualProb - (entry.value as num).toDouble()).abs(),
          lessThanOrEqualTo(1e-6),
          reason: 'Prob drift for "$input" (${entry.key})',
        );
      }
    }
  });

  test('predictCategory prioritizes user history and handles null/empty safely',
      () async {
    final model = await loadBundledCategoryModel();
    final history = [
      ExpenseModel(
        id: '1',
        amount: 15000,
        description: 'Warung Bu Siti',
        category: 'Makanan',
        date: DateTime(2026, 12, 1),
      ),
      ExpenseModel(
        id: '2',
        amount: 18000,
        description: 'Warung Bu Siti',
        category: 'Makanan',
        date: DateTime(2026, 12, 2),
      ),
    ];

    final historyResult = predictCategory(
      'warung bu siti 15.000',
      model,
      userHistory: history,
    );
    expect(historyResult.category, 'Makanan');
    expect(historyResult.source, 'history');
    expect(historyResult.confidence, 1);

    final missingModel = predictCategory('nasi padang', null);
    expect(missingModel.category, isNull);
    expect(missingModel.source, 'none');

    final emptyInput = predictCategory('   ', model);
    expect(emptyInput.category, isNull);
    expect(emptyInput.source, 'none');
  });

  testWidgets(
      'AddExpenseScreen shows category suggestion chip and applies on tap',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardDataProvider.overrideWith(
            () => _StubDashboardDataNotifier(
              const DashboardData(
                allowance: null,
                incomes: [],
                expenses: [],
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: AddExpenseScreen(onSuccessNavigateHome: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final descField = find.widgetWithText(
      TextFormField,
      'Contoh: kopi susu atau gojek ke kampus',
    );
    expect(descField, findsOneWidget);
    expect(find.text('Jajan'), findsOneWidget);
    expect(find.text('Minuman'), findsOneWidget);

    await tester.enterText(descField, 'gojek ke kampus 12rb');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Saran: Transportasi'), findsOneWidget);
    await tester.ensureVisible(find.text('Saran: Transportasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saran: Transportasi'));
    await tester.pumpAndSettle();

    expect(find.text('Sesuai saran: Transportasi'), findsOneWidget);

    await tester.enterText(descField, 'kopi susu gula aren');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Saran: Minuman'), findsOneWidget);
  });
}
