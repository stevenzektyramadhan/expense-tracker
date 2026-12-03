import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kitecatat_mobile/core/theme/app_theme.dart';
import 'package:kitecatat_mobile/core/utils/formatters.dart';
import 'package:kitecatat_mobile/features/dashboard/data/finance_repository.dart';
import 'package:kitecatat_mobile/features/dashboard/domain/models.dart';
import 'package:kitecatat_mobile/features/dashboard/presentation/dashboard_providers.dart';
import 'package:kitecatat_mobile/features/expenses/presentation/add_expense_screen.dart';
import 'package:kitecatat_mobile/features/summary/presentation/widgets/category_donut_chart.dart';

class _FakeDashboardNotifier extends DashboardDataNotifier {
  @override
  Future<DashboardData> build() async => const DashboardData(
    allowance: null,
    expenses: [],
    incomes: [],
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Stage 2 helpers & models', () {
    test('parseRupiahInput extracts integer from formatted strings', () {
      expect(parseRupiahInput('Rp 150.000'), 150000);
      expect(parseRupiahInput('25.500'), 25500);
      expect(parseRupiahInput(''), 0);
    });

    test('detectImageMediaType identifies JPEG, PNG, WebP, and rejects others', () {
      final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
      final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      final webp = Uint8List.fromList([
        0x52, 0x49, 0x46, 0x46,
        0x00, 0x00, 0x00, 0x00,
        0x57, 0x45, 0x42, 0x50,
      ]);
      final invalid = Uint8List.fromList([0x00, 0x01, 0x02, 0x03]);

      expect(FinanceRepository.detectImageMediaType(jpeg)?.mimeType, 'image/jpeg');
      expect(FinanceRepository.detectImageMediaType(png)?.mimeType, 'image/png');
      expect(FinanceRepository.detectImageMediaType(webp)?.mimeType, 'image/webp');
      expect(FinanceRepository.detectImageMediaType(invalid), isNull);
    });

    test('SummaryData.fromJson parses overall, monthly, and category maps', () {
      final summary = SummaryData.fromJson({
        'totalExpense': 250000,
        'totalTransactions': 3,
        'expensesByCategory': [
          {'name': 'Makanan', 'amount': 150000, 'count': 2},
          {'name': 'Transportasi', 'amount': 100000, 'count': 1},
        ],
        'expensesByMonth': [
          {
            'key': '2026-12',
            'label': 'Desember 2026',
            'year': 2026,
            'month': 12,
            'total': 250000,
            'transactionCount': 3,
          },
        ],
        'categoryByMonth': {
          '2026-12': [
            {'name': 'Makanan', 'amount': 150000},
            {'name': 'Transportasi', 'amount': 100000},
          ],
        },
      });

      expect(summary.totalExpense, 250000);
      expect(summary.totalTransactions, 3);
      expect(summary.expensesByMonth.single.key, '2026-12');
      expect(summary.categoryByMonth['2026-12']?.length, 2);
    });
  });

  group('Stage 2 widgets', () {
    testWidgets('CategoryDonutChart renders center total', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: CategoryDonutChart(
              categories: [
                CategorySummaryItem(name: 'Makanan', amount: 150000),
                CategorySummaryItem(name: 'Transportasi', amount: 50000),
              ],
              totalAmount: 200000,
            ),
          ),
        ),
      );

      expect(find.text('Total'), findsOneWidget);
      expect(find.text('Rp 200.000'), findsOneWidget);
    });

    testWidgets('AddExpenseScreen validates empty amount', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardDataProvider.overrideWith(_FakeDashboardNotifier.new),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: AddExpenseScreen(onSuccessNavigateHome: () {}),
            ),
          ),
        ),
      );
      await tester.pump();

      final saveButton = find.text('Simpan Pengeluaran');
      await tester.scrollUntilVisible(
        saveButton,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(saveButton);
      await tester.pump();

      expect(
        find.text('Masukkan nominal pengeluaran lebih dari 0.'),
        findsOneWidget,
      );
    });
  });
}
