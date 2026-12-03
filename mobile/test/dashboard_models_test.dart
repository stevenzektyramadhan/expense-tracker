import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kitecatat_mobile/core/utils/formatters.dart';
import 'package:kitecatat_mobile/features/dashboard/domain/models.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('DashboardData & models', () {
    test('parses Prisma Decimal strings and computes base/remaining budget', () {
      final allowance = AllowanceModel.fromJson({
        'id': 'allow-1',
        'month': 12,
        'year': 2026,
        'amount': '600000.00',
        'remaining': '450000.00',
        'frequency': 'monthly',
      });

      final incomes = [
        IncomeModel(
          id: 'inc-1',
          amount: 100000,
          date: DateTime(2026, 12, 1),
          source: 'Bonus',
        ),
      ];

      final expenses = [
        ExpenseModel(
          id: 'exp-1',
          amount: 150000,
          description: 'Makan siang',
          category: 'Makanan',
          date: DateTime(2026, 12, 1),
        ),
        ExpenseModel(
          id: 'exp-2',
          amount: 50000,
          description: 'Bulan lalu',
          category: 'Transportasi',
          date: DateTime(2026, 11, 20),
        ),
      ];

      final data = DashboardData(
        allowance: allowance,
        expenses: expenses,
        incomes: incomes,
      );

      final refDate = DateTime(2026, 12, 5);
      expect(data.baseBudget, 500000);
      expect(data.totalAdditionalIncome, 100000);
      expect(data.remainingBudget, 450000);
      expect(data.periodExpenses(refDate).length, 1);
      expect(data.totalPeriodExpense(refDate), 150000);
      expect(data.avgPerTransaction(refDate), 150000);
    });

    test('filters weekly expenses starting Monday', () {
      final allowance = const AllowanceModel(
        id: 'allow-w',
        month: 12,
        year: 2026,
        amount: 300000,
        remaining: 250000,
        frequency: 'weekly',
      );

      // 2026-12-02 is Wednesday; week starts Monday 2026-11-30.
      final expenses = [
        ExpenseModel(
          id: 'in-week',
          amount: 50000,
          description: 'Kopi',
          category: 'Makanan',
          date: DateTime(2026, 11, 30, 9),
        ),
        ExpenseModel(
          id: 'prev-week',
          amount: 25000,
          description: 'Minggu lalu',
          category: 'Lainnya',
          date: DateTime(2026, 11, 29, 20),
        ),
      ];

      final data = DashboardData(
        allowance: allowance,
        expenses: expenses,
        incomes: const [],
      );

      final periodList = data.periodExpenses(DateTime(2026, 12, 2));
      expect(periodList.map((e) => e.id).toList(), ['in-week']);
      expect(formatRupiah(50000), 'Rp 50.000');
    });

    test('parses semester allowance range and aggregates cross-year period expenses', () {
      final allowance = AllowanceModel.fromJson({
        'id': 'allow-sem',
        'month': 12,
        'year': 2026,
        'end_month': 5,
        'end_year': 2027,
        'amount': '6000000.00',
        'remaining': '5400000.00',
        'frequency': 'semester',
      });

      expect(allowance.isSemester, isTrue);
      expect(allowance.monthSpan, 6);
      expect(allowance.semesterRangeLabel, 'Des 2026 – Mei 2027');
      expect(allowance.safeMonthlyAllowance(DateTime(2026, 12, 3)), 900000);

      final data = DashboardData(
        allowance: allowance,
        expenses: [
          ExpenseModel(
            id: 'before',
            amount: 50000,
            description: 'Nov',
            category: 'Makanan',
            date: DateTime(2026, 11, 30),
          ),
          ExpenseModel(
            id: 'dec',
            amount: 200000,
            description: 'Dec',
            category: 'Makanan',
            date: DateTime(2026, 12, 5),
          ),
          ExpenseModel(
            id: 'feb',
            amount: 400000,
            description: 'Feb',
            category: 'Belanja',
            date: DateTime(2027, 2, 10),
          ),
          ExpenseModel(
            id: 'after',
            amount: 100000,
            description: 'Jun',
            category: 'Lainnya',
            date: DateTime(2027, 6, 1),
          ),
        ],
        incomes: const [],
      );

      final semExpenses = data.periodExpenses(DateTime(2027, 2, 15));
      expect(semExpenses.map((e) => e.id).toList(), ['dec', 'feb']);
      expect(data.totalPeriodExpense(DateTime(2027, 2, 15)), 600000);
    });
  });
}
