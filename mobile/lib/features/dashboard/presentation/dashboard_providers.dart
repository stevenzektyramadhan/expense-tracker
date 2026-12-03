import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/formatters.dart';
import '../data/finance_repository.dart';
import '../domain/models.dart';

enum ExpenseSortOrder { newest, oldest }

class DashboardFilterState {
  const DashboardFilterState({
    required this.month,
    required this.category,
    required this.searchQuery,
    required this.sortOrder,
  });

  factory DashboardFilterState.initial() {
    return DashboardFilterState(
      month: formatMonthYearId(DateTime.now()),
      category: 'all',
      searchQuery: '',
      sortOrder: ExpenseSortOrder.newest,
    );
  }

  final String month;
  final String category;
  final String searchQuery;
  final ExpenseSortOrder sortOrder;

  DashboardFilterState copyWith({
    String? month,
    String? category,
    String? searchQuery,
    ExpenseSortOrder? sortOrder,
  }) {
    return DashboardFilterState(
      month: month ?? this.month,
      category: category ?? this.category,
      searchQuery: searchQuery ?? this.searchQuery,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }
}

class DashboardFilterNotifier extends Notifier<DashboardFilterState> {
  @override
  DashboardFilterState build() => DashboardFilterState.initial();

  void setMonth(String month) {
    state = state.copyWith(month: month);
  }

  void setCategory(String category) {
    state = state.copyWith(category: category);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setSortOrder(ExpenseSortOrder sortOrder) {
    state = state.copyWith(sortOrder: sortOrder);
  }
}

class DashboardDataNotifier extends AsyncNotifier<DashboardData> {
  @override
  Future<DashboardData> build() {
    return ref.watch(financeRepositoryProvider).fetchDashboardData();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(financeRepositoryProvider).fetchDashboardData(),
    );
  }
}

class SummaryDataNotifier extends AsyncNotifier<SummaryData> {
  @override
  Future<SummaryData> build() {
    return ref.watch(financeRepositoryProvider).fetchSummary();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(financeRepositoryProvider).fetchSummary(),
    );
  }
}

class IncomePeriod {
  const IncomePeriod({required this.month, required this.year});

  final int month;
  final int year;

  @override
  bool operator ==(Object other) {
    return other is IncomePeriod && other.month == month && other.year == year;
  }

  @override
  int get hashCode => Object.hash(month, year);
}

class SelectedIncomePeriodNotifier extends Notifier<IncomePeriod> {
  @override
  IncomePeriod build() {
    final now = DateTime.now();
    return IncomePeriod(month: now.month, year: now.year);
  }

  void setPeriod(int month, int year) {
    state = IncomePeriod(month: month, year: year);
  }
}

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return FinanceRepository(ref.watch(apiClientProvider));
});

final dashboardDataProvider =
    AsyncNotifierProvider<DashboardDataNotifier, DashboardData>(
      DashboardDataNotifier.new,
    );

final summaryDataProvider =
    AsyncNotifierProvider<SummaryDataNotifier, SummaryData>(
      SummaryDataNotifier.new,
    );

final selectedIncomePeriodProvider =
    NotifierProvider<SelectedIncomePeriodNotifier, IncomePeriod>(
      SelectedIncomePeriodNotifier.new,
    );

final periodIncomesProvider = FutureProvider<List<IncomeModel>>((ref) {
  final period = ref.watch(selectedIncomePeriodProvider);
  return ref
      .watch(financeRepositoryProvider)
      .fetchIncomes(month: period.month, year: period.year);
});

final categoryBudgetsProvider =
    FutureProvider<List<CategoryBudgetModel>>((ref) {
  final now = DateTime.now();
  return ref
      .watch(financeRepositoryProvider)
      .fetchCategoryBudgets(month: now.month, year: now.year);
});

final dashboardFilterProvider =
    NotifierProvider<DashboardFilterNotifier, DashboardFilterState>(
      DashboardFilterNotifier.new,
    );

final filteredExpensesProvider = Provider<List<ExpenseModel>>((ref) {
  final data = ref.watch(dashboardDataProvider).asData?.value;
  if (data == null) return const [];

  final filter = ref.watch(dashboardFilterProvider);
  final query = filter.searchQuery.trim().toLowerCase();

  final filtered = data.expenses.where((expense) {
    if (filter.month != 'all' &&
        formatMonthYearId(expense.date) != filter.month) {
      return false;
    }
    if (filter.category != 'all' && expense.category != filter.category) {
      return false;
    }
    if (query.isNotEmpty &&
        !expense.description.toLowerCase().contains(query) &&
        !expense.category.toLowerCase().contains(query)) {
      return false;
    }
    return true;
  }).toList();

  filtered.sort((a, b) {
    return filter.sortOrder == ExpenseSortOrder.newest
        ? b.date.compareTo(a.date)
        : a.date.compareTo(b.date);
  });

  return filtered;
});

/// Invalidates dashboard, summary, budget, and income queries after any write mutation.
void invalidateFinanceQueries(WidgetRef ref) {
  ref.invalidate(dashboardDataProvider);
  ref.invalidate(summaryDataProvider);
  ref.invalidate(periodIncomesProvider);
  ref.invalidate(categoryBudgetsProvider);
}
