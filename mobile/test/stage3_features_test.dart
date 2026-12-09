import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kitecatat_mobile/core/providers/app_providers.dart';
import 'package:kitecatat_mobile/core/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kitecatat_mobile/core/utils/formatters.dart';
import 'package:kitecatat_mobile/features/auth/presentation/auth_providers.dart';
import 'package:kitecatat_mobile/features/dashboard/data/finance_repository.dart';
import 'package:kitecatat_mobile/features/dashboard/domain/models.dart';
import 'package:kitecatat_mobile/features/dashboard/presentation/dashboard_providers.dart';
import 'package:kitecatat_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:kitecatat_mobile/features/dashboard/presentation/main_shell.dart';
import 'package:kitecatat_mobile/features/dashboard/presentation/widgets/allowance_modal.dart';
import 'package:kitecatat_mobile/features/dashboard/presentation/widgets/category_budget_section.dart';
import 'package:kitecatat_mobile/features/dashboard/presentation/widgets/spending_insights_card.dart';
import 'package:kitecatat_mobile/features/profile/presentation/profile_screen.dart';
import 'package:kitecatat_mobile/features/summary/presentation/widgets/daily_trend_chart.dart';
import 'package:kitecatat_mobile/features/summary/presentation/widgets/expense_advice_card.dart';
import 'package:kitecatat_mobile/features/transactions/presentation/transactions_screen.dart';

class _StubDashboardDataNotifier extends DashboardDataNotifier {
  _StubDashboardDataNotifier(this._data);

  final DashboardData _data;

  @override
  Future<DashboardData> build() async => _data;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Stage 3 domain models & helpers', () {
    test('ExpenseModel parses receipt_public_id and CategoryBudgetModel parses status', () {
      final expense = ExpenseModel.fromJson({
        'id': 'exp-1',
        'amount': 45000,
        'description': 'Makan siang',
        'category': 'Makanan',
        'date': '2026-12-02T05:00:00.000Z',
        'receipt_url': 'https://res.cloudinary.com/demo/image/upload/v1/r.jpg',
        'receipt_public_id': 'expense-receipts/abc-123',
      });

      expect(expense.receiptPublicId, 'expense-receipts/abc-123');
      expect(expense.receiptUrl, isNotNull);

      final budget = CategoryBudgetModel.fromJson({
        'id': 'bud-1',
        'month': 12,
        'year': 2026,
        'category': 'Makanan',
        'amount': 500000,
        'spent': 425000,
        'remaining': 75000,
        'status': 'warning',
      });

      expect(budget.spentPercent, 85);
      expect(budget.progressRatio, closeTo(0.85, 0.001));
      expect(budget.status, 'warning');
    });

    test('ExpenseAdvice.fromJson parses Gemini response, metrics, and suggested action', () {
      final advice = ExpenseAdvice.fromJson({
        'status': 'waspada',
        'source': 'gemini',
        'summary': 'Pengeluaran didominasi Makanan.',
        'recommendations': ['Kurangi jajan', 'Bawa bekal'],
        'suggestedBudgetAction': {
          'year': 2026,
          'month': 12,
          'category': 'Makanan',
          'suggestedAmount': 450000,
        },
        'metrics': {
          'dailyBurnRate': 35000,
          'safeDailyAllowance': 25000,
          'projectedRunwayDays': 10,
          'monthOverMonthPercent': 18,
        },
        'forecast': {
          'projectedEndTotal': 1150000,
          'projectedRemaining': 450000,
          'baselineEndTotal': 1250000,
          'source': 'ridge',
        },
        'anomalies': [
          {
            'category': 'Jajan',
            'amount': 85000,
            'median': 15000,
            'ratio': 5.7,
            'date': '2026-12-04',
            'reason': '5.7× median Jajan kamu',
          },
        ],
      });

      expect(advice.status, 'waspada');
      expect(advice.source, 'gemini');
      expect(advice.recommendations.length, 2);
      expect(advice.suggestedBudgetAction?.category, 'Makanan');
      expect(advice.suggestedBudgetAction?.suggestedAmount, 450000);
      expect(advice.metrics?.dailyBurnRate, 35000);
      expect(advice.forecast?.projectedEndTotal, 1150000);
      expect(advice.forecast?.source, 'ridge');
      expect(advice.anomalies.length, 1);
      expect(advice.anomalies.first.category, 'Jajan');
      expect(advice.metrics?.monthOverMonthPercent, 18);
    });

    test('DashboardData computes largestCategoryInsight and sevenDayComparison', () {
      final ref = DateTime(2026, 12, 15, 12);
      final data = DashboardData(
        allowance: null,
        incomes: const [],
        expenses: [
          ExpenseModel(
            id: '1',
            amount: 100000,
            description: 'Bakso',
            category: 'Makanan',
            date: DateTime(2026, 12, 14),
          ),
          ExpenseModel(
            id: '2',
            amount: 50000,
            description: 'Ojek',
            category: 'Transportasi',
            date: DateTime(2026, 12, 12),
          ),
          ExpenseModel(
            id: '3',
            amount: 200000,
            description: 'Belanja minggu lalu',
            category: 'Belanja',
            date: DateTime(2026, 12, 5),
          ),
        ],
      );

      final largest = data.largestCategoryInsight(ref);
      expect(largest?.category, 'Belanja');
      expect(largest?.amount, 200000);

      final comparison = data.sevenDayComparison(ref);
      expect(comparison?.currentTotal, 150000);
      expect(comparison?.previousTotal, 200000);
      expect(comparison?.comparison, SevenDayTrend.lower);
    });

    test('buildExpenseCsv neutralizes spreadsheet formulas and getMonthDateRangeStrings computes bounds', () {
      final csv = FinanceRepository.buildExpenseCsv([
        ExpenseModel(
          id: '1',
          amount: 25000,
          description: '=HYPERLINK("http://evil")',
          category: 'Makanan',
          date: DateTime(2026, 2, 15),
        ),
      ]);

      expect(csv, contains('Tanggal,Kategori,Deskripsi,Arah,Jumlah'));
      expect(csv, contains("'=HYPERLINK("));
      expect(getMonthDateRangeStrings('2024-02'), (startDate: '2024-02-01', endDate: '2024-02-29'));
    });
  });

  group('Stage 3 widgets', () {
    testWidgets('ExpenseAdviceCard renders advice and triggers Terapkan Budget', (tester) async {
      SuggestedBudgetAction? applied;
      const advice = ExpenseAdvice(
        status: 'waspada',
        source: 'gemini',
        summary: 'Pengeluaran makanan cukup tinggi bulan ini.',
        recommendations: ['Batasi jajan kopi'],
        suggestedBudgetAction: SuggestedBudgetAction(
          year: 2026,
          month: 12,
          category: 'Makanan',
          suggestedAmount: 300000,
        ),
        metrics: AdviceMetrics(dailyBurnRate: 40000),
        forecast: AdviceForecast(
          projectedEndTotal: 1150000,
          projectedRemaining: 450000,
          baselineEndTotal: 1250000,
          source: 'ridge',
        ),
        anomalies: [
          AdviceAnomaly(
            category: 'Jajan',
            amount: 85000,
            median: 15000,
            ratio: 5.7,
            date: '2026-12-04',
            reason: '5.7× median Jajan kamu',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExpenseAdviceCard(
                selectedLabel: 'Desember 2026',
                advice: advice,
                isLoading: false,
                errorMessage: null,
                onRequestAdvice: () {},
                onApplySuggestedBudget: (action) => applied = action,
                isApplyingBudget: false,
                onManageBudgets: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Perlu Waspada'), findsOneWidget);
      expect(find.text('Ringkasan AI (Gemini)'), findsOneWidget);
      expect(find.text('Batasi jajan kopi'), findsOneWidget);
      expect(find.text('Perkiraan Akhir Bulan (Ridge)'), findsOneWidget);
      expect(find.text('Transaksi Tidak Biasa'), findsOneWidget);

      await tester.tap(find.text('Terapkan Budget'));
      await tester.pump();
      expect(applied?.category, 'Makanan');
      expect(applied?.suggestedAmount, 300000);
    });

    testWidgets('CategoryBudgetSection renders warning banner and budget rows', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            categoryBudgetsProvider.overrideWith(
              (_) async => const [
                CategoryBudgetModel(
                  id: 'b1',
                  month: 12,
                  year: 2026,
                  category: 'Makanan',
                  amount: 500000,
                  spent: 450000,
                  remaining: 50000,
                  status: 'warning',
                ),
              ],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: CategoryBudgetSection(
                  expenseCategories: ['Makanan', 'Transportasi'],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Hampir Penuh'), findsOneWidget);
      expect(find.textContaining('Pengingat budget mendekati batas'), findsOneWidget);
      expect(find.text('Sisa: Rp 50.000'), findsOneWidget);
    });

    testWidgets('SpendingInsightsCard renders top category and 7-day trend', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SpendingInsightsCard(
              largestCategory: LargestCategoryInsight(
                category: 'Makanan',
                amount: 300000,
                share: 0.75,
                total: 400000,
              ),
              sevenDayComparison: SevenDayComparisonInsight(
                currentTotal: 120000,
                previousTotal: 100000,
                comparison: SevenDayTrend.higher,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Insight Pengeluaran'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('Meningkat'), findsOneWidget);
    });

    test('Calm Ledger light & dark themes provide LedgerPalette and ThemeModeNotifier toggles', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(themeModeProvider), ThemeMode.system);
      await container
          .read(themeModeProvider.notifier)
          .toggleForBrightness(Brightness.light);
      expect(container.read(themeModeProvider), ThemeMode.dark);
      await container
          .read(themeModeProvider.notifier)
          .toggleForBrightness(Brightness.dark);
      expect(container.read(themeModeProvider), ThemeMode.light);

      await container
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.system);
      expect(container.read(themeModeProvider), ThemeMode.system);

      expect(
        AppTheme.lightTheme.extension<LedgerPalette>()?.canvas,
        LedgerPalette.light.canvas,
      );
      expect(
        AppTheme.darkTheme.extension<LedgerPalette>()?.canvas,
        LedgerPalette.dark.canvas,
      );
    });

    testWidgets(
      'DashboardScreen renders hero budget, KPI cards, mini overview, 5 recent transactions, and category budgets',
      (tester) async {
        final now = DateTime.now();
        final expenses = List.generate(
          7,
          (i) => ExpenseModel(
            id: 'exp-${i + 1}',
            amount: 10000 * (i + 1),
            description: 'Belanja ${i + 1}',
            category: 'Makanan',
            date: DateTime(now.year, now.month, 1, 8 + i),
          ),
        );
        final data = DashboardData(
          allowance: AllowanceModel(
            id: 'all-1',
            month: now.month,
            year: now.year,
            amount: 1000000,
            remaining: 720000,
            frequency: 'monthly',
          ),
          incomes: [
            IncomeModel(
              id: 'inc-1',
              amount: 150000,
              source: 'Bonus',
              date: DateTime(now.year, now.month, 1, 10),
            ),
          ],
          expenses: expenses,
        );

        int? navigatedTab;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserProvider.overrideWithValue(null),
              dashboardDataProvider.overrideWith(
                () => _StubDashboardDataNotifier(data),
              ),
              categoryBudgetsProvider.overrideWith((_) async => const []),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: DashboardScreen(
                  onNavigateTab: (index) => navigatedTab = index,
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Sisa Budget (Bulan ini)'), findsOneWidget);
        expect(find.textContaining('Halo,'), findsNothing);
        expect(find.text('7 transaksi'), findsOneWidget);
        expect(find.text('Ringkasan Kategori'), findsOneWidget);

        // Detail navigates to Ringkasan (index 3)
        await tester.tap(find.text('Detail'));
        await tester.pump();
        expect(navigatedTab, 3);

        // Recent transactions are capped at 5 newest items (Belanja 7 down to Belanja 4 + Bonus).
        expect(find.text('Belanja 7'), findsOneWidget);
        expect(find.text('Belanja 1'), findsNothing);

        // Lihat Semua navigates to Transaksi (index 1)
        await tester.scrollUntilVisible(
          find.text('Lihat Semua'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lihat Semua'));
        await tester.pump();
        expect(navigatedTab, 1);

        // Budget Kategori is rendered below Transaksi Terbaru
        await tester.scrollUntilVisible(
          find.text('Budget Kategori'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Budget Kategori'), findsOneWidget);
      },
    );

    testWidgets(
      'MainShell lazy-loads Transaksi, Ringkasan, and Profil tabs only when selected',
      (tester) async {
        final now = DateTime.now();
        var incomeFetches = 0;
        var summaryFetches = 0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserProvider.overrideWithValue(null),
              dashboardDataProvider.overrideWith(
                () => _StubDashboardDataNotifier(
                  DashboardData(
                    allowance: AllowanceModel(
                      id: 'all-1',
                      month: now.month,
                      year: now.year,
                      amount: 500000,
                      remaining: 500000,
                      frequency: 'monthly',
                    ),
                    incomes: const [],
                    expenses: const [],
                  ),
                ),
              ),
              categoryBudgetsProvider.overrideWith((_) async => const []),
              periodIncomesProvider.overrideWith((_) async {
                incomeFetches += 1;
                return const [];
              }),
              summaryDataProvider.overrideWith(
                () => _CountingSummaryDataNotifier(() => summaryFetches += 1),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const MainShell(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Neither Transaksi nor Ringkasan should fetch on initial Home load.
        expect(incomeFetches, 0);
        expect(summaryFetches, 0);

        await tester.tap(find.text('Transaksi'));
        await tester.pumpAndSettle();
        expect(incomeFetches, 1);
        expect(summaryFetches, 0);

        await tester.tap(find.text('Ringkasan'));
        await tester.pumpAndSettle();
        expect(summaryFetches, 1);

        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        expect(find.byType(ProfileScreen), findsOneWidget);
        expect(tester.getSize(find.byType(ProfileScreen)).height, greaterThan(200));
        await tester.scrollUntilVisible(
          find.text('Keluar dari Akun'),
          250,
          scrollable: find.descendant(
            of: find.byType(ProfileScreen),
            matching: find.byType(Scrollable),
          ),
        );
        expect(find.text('Tema Aplikasi'), findsOneWidget);
        expect(find.text('Keluar dari Akun'), findsOneWidget);
      },
    );

    testWidgets(
      'TransactionsScreen filters between Semua, Pengeluaran, and Pemasukan',
      (tester) async {
        final now = DateTime.now();
        final data = DashboardData(
          allowance: null,
          incomes: [
            IncomeModel(
              id: 'inc-1',
              amount: 250000,
              source: 'Freelance UI',
              date: now,
            ),
          ],
          expenses: [
            ExpenseModel(
              id: 'exp-1',
              amount: 22000,
              description: 'Kopi Susu',
              category: 'Minuman',
              date: now,
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dashboardDataProvider.overrideWith(
                () => _StubDashboardDataNotifier(data),
              ),
              periodIncomesProvider.overrideWith((_) async => data.incomes),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: TransactionsScreen(onNavigateTab: (_) {}),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Hari Ini'), findsOneWidget);
        expect(find.text('Kopi Susu'), findsOneWidget);
        expect(find.text('Freelance UI'), findsOneWidget);

        await tester.tap(find.text('Pengeluaran'));
        await tester.pumpAndSettle();
        expect(find.text('Kopi Susu'), findsOneWidget);
        expect(find.text('Freelance UI'), findsNothing);

        await tester.tap(find.text('Pemasukan').last);
        await tester.pumpAndSettle();
        expect(find.text('Kopi Susu'), findsNothing);
        expect(find.text('Freelance UI'), findsOneWidget);
      },
    );

    testWidgets(
      'DailyTrendChart renders peak label and empty state cleanly',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Column(
                children: [
                  DailyTrendChart(
                    monthKey: '2026-12',
                    referenceNow: DateTime(2026, 12, 10),
                    expenses: [
                      ExpenseModel(
                        id: '1',
                        amount: 75000,
                        description: 'Makan Malam',
                        category: 'Makanan',
                        date: DateTime(2026, 12, 5),
                      ),
                    ],
                  ),
                  const DailyTrendChart(
                    monthKey: '2026-11',
                    expenses: [],
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Tren Harian'), findsNWidgets(2));
        expect(find.text('Puncak tgl 5: Rp 75.000'), findsOneWidget);
        expect(
          find.text('Belum ada tren pengeluaran di periode ini.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ProfileScreen renders theme switcher and triggers update & logout callbacks',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        var checkUpdatesCalled = false;
        var logoutCalled = false;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserProvider.overrideWithValue(null),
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
                body: ProfileScreen(
                  onCheckUpdates: () => checkUpdatesCalled = true,
                  onLogout: () => logoutCalled = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Terang'), findsOneWidget);
        expect(find.text('Gelap'), findsOneWidget);
        expect(find.text('Sistem'), findsOneWidget);
        expect(find.text('Pengaturan keuangan'), findsOneWidget);
        expect(find.text('Tampilan & aplikasi'), findsOneWidget);
        expect(find.text('PENGATURAN KEUANGAN'), findsNothing);

        await tester.scrollUntilVisible(
          find.text('Cek Pembaruan Aplikasi'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Cek Pembaruan Aplikasi'));
        expect(checkUpdatesCalled, isTrue);

        await tester.scrollUntilVisible(
          find.text('Keluar dari Akun'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Ganti Kata Sandi'), findsOneWidget);
        await tester.tap(find.text('Keluar dari Akun'));
        expect(logoutCalled, isTrue);
      },
    );

    testWidgets(
      'ProfileScreen edit name dialog cancels cleanly without disposed controller error',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserProvider.overrideWithValue(null),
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
                body: ProfileScreen(
                  onCheckUpdates: () {},
                  onLogout: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Ubah Nama Profil'));
        await tester.pumpAndSettle();
        expect(find.text('Ubah Nama Profil'), findsOneWidget);

        await tester.tap(find.text('Batal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Ubah Nama Profil'), findsNothing);
      },
    );

    testWidgets(
      'AllowanceModal reveals Semesteran start/end selectors and duration preview',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: ElevatedButton(
                      onPressed: () => showAllowanceModal(
                        context,
                        existingAllowance: null,
                        initialBaseBudget: 6000000,
                      ),
                      child: const Text('Buka Modal'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Modal'));
        await tester.pumpAndSettle();

        expect(find.text('Semesteran'), findsOneWidget);
        expect(find.text('Mulai Semester'), findsNothing);

        await tester.tap(find.text('Semesteran'));
        await tester.pumpAndSettle();

        expect(find.text('Mulai Semester'), findsOneWidget);
        expect(find.text('Selesai Semester'), findsOneWidget);
        expect(find.textContaining('Durasi 6 bulan'), findsOneWidget);
      },
    );

    test('Hallmark WCAG 2.1 contrast invariants hold on light & dark palettes', () {
      double channelLum(double c) =>
          c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

      double luminance(Color color) {
        return 0.2126 * channelLum(color.r) +
            0.7152 * channelLum(color.g) +
            0.0722 * channelLum(color.b);
      }

      double contrastRatio(Color fg, Color bg) {
        final l1 = luminance(fg);
        final l2 = luminance(bg);
        return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
      }

      void verifyPalette(LedgerPalette p, {required Color inputFill}) {
        expect(contrastRatio(p.onPrimary, p.primary), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(p.onBrandWarm, p.brandWarm), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(p.onIncome, p.incomeStrong), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(p.onExpense, p.expense), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(p.textMuted, p.surfaceSubtle), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(p.warningStrong, p.warningSoft), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(p.borderInput, inputFill), greaterThanOrEqualTo(3.0));
      }

      verifyPalette(LedgerPalette.light, inputFill: LedgerPalette.light.surfaceRaised);
      verifyPalette(LedgerPalette.dark, inputFill: LedgerPalette.dark.surfaceSubtle);
    });
  });
}

class _CountingSummaryDataNotifier extends SummaryDataNotifier {
  _CountingSummaryDataNotifier(this._onBuild);

  final VoidCallback _onBuild;

  @override
  Future<SummaryData> build() async {
    _onBuild();
    return const SummaryData(
      totalExpense: 0,
      totalTransactions: 0,
      expensesByCategory: [],
      expensesByMonth: [],
      categoryByMonth: {},
    );
  }
}
