import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../income/presentation/income_form_sheet.dart';
import '../domain/models.dart';
import 'dashboard_providers.dart';
import 'widgets/allowance_modal.dart';
import 'widgets/category_budget_section.dart';
import 'widgets/expense_detail_sheet.dart';
import 'widgets/spending_insights_card.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({
    super.key,
    required this.onNavigateTab,
  });

  final ValueChanged<int> onNavigateTab;

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final _searchController = TextEditingController();
  bool _showFilters = false;
  bool _showAllExpenses = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final user = ref.watch(currentUserProvider);
    final dashboardAsync = ref.watch(dashboardDataProvider);
    final filterState = ref.watch(dashboardFilterProvider);
    final filteredExpenses = ref.watch(filteredExpensesProvider);

    final fullName = user?.userMetadata?['full_name'] as String?;
    final displayName = (fullName != null && fullName.trim().isNotEmpty)
        ? fullName.trim()
        : (user?.email ?? 'Pengguna');

    return RefreshIndicator(
      color: p.primary,
      backgroundColor: p.surface,
      onRefresh: () async {
        ref.invalidate(categoryBudgetsProvider);
        await ref.read(dashboardDataProvider.notifier).refresh();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _GreetingHeader(displayName: displayName),
          const SizedBox(height: 16),
          dashboardAsync.when(
            loading: () => const _DashboardLoadingBody(),
            error: (error, _) => _DashboardErrorCard(
              message: error.toString(),
              onRetry: () =>
                  ref.read(dashboardDataProvider.notifier).refresh(),
            ),
            data: (data) => _DashboardContent(
              data: data,
              filterState: filterState,
              filteredExpenses: filteredExpenses,
              searchController: _searchController,
              showFilters: _showFilters,
              showAllExpenses: _showAllExpenses,
              onToggleFilters: () {
                setState(() => _showFilters = !_showFilters);
              },
              onToggleShowAllExpenses: () {
                setState(() => _showAllExpenses = !_showAllExpenses);
              },
              onEditBudget: () => showAllowanceModal(
                context,
                existingAllowance: data.allowance,
                initialBaseBudget: data.baseBudget,
              ),
              onNavigateTab: widget.onNavigateTab,
            ),
          ),
        ],
      ),
    );
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({required this.displayName});

  final String displayName;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selamat datang kembali,',
                style: TextStyle(color: p.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.primarySoft,
            border: Border.all(color: p.primary.withValues(alpha: 0.25)),
          ),
          alignment: Alignment.center,
          child: Text(
            displayName.isNotEmpty ? displayName[0].toUpperCase() : 'K',
            style: TextStyle(
              color: p.primaryStrong,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ),
      ],
    );
  }
}

class _DashboardContent extends ConsumerWidget {
  const _DashboardContent({
    required this.data,
    required this.filterState,
    required this.filteredExpenses,
    required this.searchController,
    required this.showFilters,
    required this.showAllExpenses,
    required this.onToggleFilters,
    required this.onToggleShowAllExpenses,
    required this.onEditBudget,
    required this.onNavigateTab,
  });

  static const _initialVisibleExpensesCount = 5;

  final DashboardData data;
  final DashboardFilterState filterState;
  final List<ExpenseModel> filteredExpenses;
  final TextEditingController searchController;
  final bool showFilters;
  final bool showAllExpenses;
  final VoidCallback onToggleFilters;
  final VoidCallback onToggleShowAllExpenses;
  final VoidCallback onEditBudget;
  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.ledger;
    final periodExpenses = data.periodExpenses();
    final totalExpense = data.totalPeriodExpense();
    final totalAdditionalIncome = data.totalAdditionalIncome;
    final baseBudget = data.baseBudget;
    final remainingBudget = data.remainingBudget;
    final totalBudget = data.allowance?.amount ?? (baseBudget + totalAdditionalIncome);
    final avgPerTransaction = data.avgPerTransaction();
    final latestIncomes = data.incomes.take(3).toList();

    final currentMonth = formatMonthYearId(DateTime.now());
    final uniqueMonths = <String>{
      currentMonth,
      ...data.expenses.map((e) => formatMonthYearId(e.date)),
    }.toList();

    final categories = <String>{
      ...defaultExpenseCategories,
      ...data.expenses.map((e) => e.category),
    }.toList();

    final selectedMonth =
        filterState.month == 'all' || uniqueMonths.contains(filterState.month)
        ? filterState.month
        : 'all';

    final selectedCategory =
        filterState.category == 'all' ||
            categories.contains(filterState.category)
        ? filterState.category
        : 'all';

    final hasActiveFilterOrSearch =
        filterState.searchQuery.trim().isNotEmpty ||
        selectedCategory != 'all' ||
        selectedMonth != currentMonth ||
        filterState.sortOrder != ExpenseSortOrder.newest;
    final canToggleExpenses =
        !hasActiveFilterOrSearch &&
        filteredExpenses.length > _initialVisibleExpensesCount;
    final visibleExpenses =
        (showAllExpenses || !canToggleExpenses)
        ? filteredExpenses
        : filteredExpenses.take(_initialVisibleExpensesCount).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.allowance == null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: p.warningSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.warning.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  color: p.warningStrong,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Atur uang saku bulan ini untuk mulai mencatat pengeluaran.',
                    style: TextStyle(fontSize: 12, color: p.text),
                  ),
                ),
                TextButton(
                  onPressed: onEditBudget,
                  child: const Text('Atur'),
                ),
              ],
            ),
          ),
        ],
        _HeroBalanceCard(
          frequency: data.currentFrequency,
          semesterRangeLabel:
              data.allowance?.isSemester == true ? data.allowance!.semesterRangeLabel : null,
          safeMonthlyAllowance: data.allowance?.safeMonthlyAllowance(),
          remainingBudget: remainingBudget,
          totalBudget: totalBudget,
          totalExpense: totalExpense,
          baseBudget: baseBudget,
          totalAdditionalIncome: totalAdditionalIncome,
          onEditBudget: onEditBudget,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _LedgerMetricCard(
                label: 'Pengeluaran',
                value: totalExpense > 0
                    ? '-${formatRupiah(totalExpense)}'
                    : formatRupiah(0),
                icon: Icons.north_east_rounded,
                valueColor: totalExpense > 0 ? p.expenseStrong : p.text,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _LedgerMetricCard(
                label: 'Pemasukan',
                value: formatRupiah(totalAdditionalIncome),
                icon: Icons.south_west_rounded,
                valueColor: totalAdditionalIncome > 0 ? p.incomeStrong : p.text,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _CompactStatsStrip(
          transactionCount: periodExpenses.length,
          avgPerTransaction: avgPerTransaction,
        ),
        const SizedBox(height: 12),
        _QuickActionRow(
          onAddExpense: () => onNavigateTab(1),
          onAddIncome: () => showIncomeFormSheet(context),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Transaksi Pengeluaran',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
            Text(
              filterState.sortOrder == ExpenseSortOrder.newest
                  ? 'Terbaru'
                  : 'Terlama',
              style: TextStyle(
                color: p.primaryStrong,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: searchController,
                onChanged: (value) => ref
                    .read(dashboardFilterProvider.notifier)
                    .setSearchQuery(value),
                decoration: const InputDecoration(
                  hintText: 'Cari deskripsi atau kategori...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: onToggleFilters,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  color: showFilters ? p.primary : p.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: showFilters ? p.primary : p.border,
                  ),
                ),
                child: Icon(
                  showFilters
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.tune_rounded,
                  color: showFilters ? Colors.white : p.textMuted,
                ),
              ),
            ),
          ],
        ),
        if (showFilters) ...[
          const SizedBox(height: 12),
          _FilterDropdown<String>(
            value: selectedMonth,
            items: [
              const DropdownMenuItem(value: 'all', child: Text('Semua Bulan')),
              ...uniqueMonths.map(
                (m) => DropdownMenuItem(value: m, child: Text(m)),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                ref.read(dashboardFilterProvider.notifier).setMonth(value);
              }
            },
          ),
          const SizedBox(height: 10),
          _FilterDropdown<String>(
            value: selectedCategory,
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('Semua Kategori'),
              ),
              ...categories.map(
                (c) => DropdownMenuItem(value: c, child: Text(c)),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                ref.read(dashboardFilterProvider.notifier).setCategory(value);
              }
            },
          ),
          const SizedBox(height: 10),
          _FilterDropdown<ExpenseSortOrder>(
            value: filterState.sortOrder,
            items: const [
              DropdownMenuItem(
                value: ExpenseSortOrder.newest,
                child: Text('Tanggal terbaru'),
              ),
              DropdownMenuItem(
                value: ExpenseSortOrder.oldest,
                child: Text('Tanggal terlama'),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                ref.read(dashboardFilterProvider.notifier).setSortOrder(value);
              }
            },
          ),
        ],
        const SizedBox(height: 10),
        if (visibleExpenses.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Text(
              'Belum ada pengeluaran untuk filter ini.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textMuted, fontSize: 13),
            ),
          )
        else ...[
          ...visibleExpenses.map(
            (expense) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ExpenseListTile(
                expense: expense,
                onTap: () => showExpenseDetailSheet(context, expense),
              ),
            ),
          ),
          if (canToggleExpenses)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: OutlinedButton.icon(
                onPressed: onToggleShowAllExpenses,
                style: OutlinedButton.styleFrom(
                  backgroundColor: p.surface,
                  minimumSize: const Size.fromHeight(42),
                ),
                icon: Icon(
                  showAllExpenses
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                ),
                label: Text(
                  showAllExpenses
                      ? 'Tampilkan ringkas'
                      : 'Lihat semua (${filteredExpenses.length})',
                ),
              ),
            ),
        ],
        const SizedBox(height: 18),
        CategoryBudgetSection(expenseCategories: categories),
        const SizedBox(height: 14),
        SpendingInsightsCard(
          largestCategory: data.largestCategoryInsight(),
          sevenDayComparison: data.sevenDayComparison(),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Pendapatan Terbaru',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
            TextButton(
              onPressed: () => onNavigateTab(2),
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (latestIncomes.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Text(
              'Belum ada pendapatan tambahan.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textMuted, fontSize: 13),
            ),
          )
        else
          ...latestIncomes.map(
            (income) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (income.source != null &&
                                    income.source!.trim().isNotEmpty)
                                ? income.source!
                                : 'Pendapatan tambahan',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatDateId(income.date),
                            style: TextStyle(
                              color: p.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '+${formatRupiah(income.amount)}',
                      style: AppTheme.tabularNumber.copyWith(
                        color: p.incomeStrong,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HeroBalanceCard extends StatelessWidget {
  const _HeroBalanceCard({
    required this.frequency,
    this.semesterRangeLabel,
    this.safeMonthlyAllowance,
    required this.remainingBudget,
    required this.totalBudget,
    required this.totalExpense,
    required this.baseBudget,
    required this.totalAdditionalIncome,
    required this.onEditBudget,
  });

  final String frequency;
  final String? semesterRangeLabel;
  final int? safeMonthlyAllowance;
  final double remainingBudget;
  final double totalBudget;
  final int totalExpense;
  final double baseBudget;
  final int totalAdditionalIncome;
  final VoidCallback onEditBudget;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final periodLabel = frequency == 'semester'
        ? 'Semester ini'
        : frequency == 'weekly'
            ? 'Minggu ini'
            : 'Bulan ini';
    final usageRatio = totalBudget > 0
        ? (totalExpense / totalBudget).clamp(0.0, 1.0)
        : 0.0;
    final usagePercent = totalBudget > 0
        ? ((totalExpense / totalBudget) * 100).round()
        : 0;
    final progressColor = usageRatio >= 0.9
        ? p.expense
        : usageRatio >= 0.75
            ? p.warning
            : p.primary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: p.primaryStrong,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sisa Anggaran · $periodLabel',
                      style: TextStyle(
                        color: p.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      totalBudget > 0
                          ? semesterRangeLabel != null
                              ? '$semesterRangeLabel · $usagePercent% terpakai'
                              : '$usagePercent% terpakai dari ${formatRupiah(totalBudget)}'
                          : 'Budget periode belum diatur',
                      style: TextStyle(color: p.textMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: onEditBudget,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  side: BorderSide(color: p.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: Icon(Icons.edit_outlined, size: 14, color: p.text),
                label: Text(
                  'Edit',
                  style: TextStyle(fontSize: 12, color: p.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            formatRupiah(remainingBudget),
            style: AppTheme.tabularNumber.copyWith(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: remainingBudget < 0 ? p.expenseStrong : p.text,
            ),
          ),
          if (safeMonthlyAllowance != null) ...[
            const SizedBox(height: 4),
            Text(
              'Batas aman ~${formatRupiah(safeMonthlyAllowance!)}/bulan',
              style: AppTheme.tabularNumber.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.primaryStrong,
              ),
            ),
          ],
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: usageRatio,
              minHeight: 7,
              backgroundColor: p.surfaceSubtle,
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: p.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Budget Awal',
                        style: TextStyle(color: p.textMuted, fontSize: 11),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRupiah(baseBudget),
                        style: AppTheme.tabularNumber.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 28, color: p.border),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tambahan',
                          style: TextStyle(color: p.textMuted, fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatRupiah(totalAdditionalIncome),
                          style: AppTheme.tabularNumber.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: totalAdditionalIncome > 0
                                ? p.incomeStrong
                                : p.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerMetricCard extends StatelessWidget {
  const _LedgerMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.valueColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 14, color: p.textMuted),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.tabularNumber.copyWith(
              color: valueColor,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactStatsStrip extends StatelessWidget {
  const _CompactStatsStrip({
    required this.transactionCount,
    required this.avgPerTransaction,
  });

  final int transactionCount;
  final double avgPerTransaction;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 15,
            color: p.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$transactionCount transaksi · Rata-rata ${formatRupiah(avgPerTransaction)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.tabularNumber.copyWith(
                color: p.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionRow extends StatelessWidget {
  const _QuickActionRow({
    required this.onAddExpense,
    required this.onAddIncome,
  });

  final VoidCallback onAddExpense;
  final VoidCallback onAddIncome;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: onAddExpense,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text(
              'Pengeluaran',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onAddIncome,
            style: OutlinedButton.styleFrom(
              backgroundColor: p.surface,
              minimumSize: const Size.fromHeight(44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            icon: Icon(Icons.add_rounded, size: 18, color: p.incomeStrong),
            label: const Text(
              'Pemasukan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return DropdownButtonFormField<T>(
      initialValue: value,
      items: items,
      onChanged: onChanged,
      dropdownColor: p.surface,
      decoration: const InputDecoration(),
    );
  }
}

class _ExpenseListTile extends StatelessWidget {
  const _ExpenseListTile({
    required this.expense,
    required this.onTap,
  });

  final ExpenseModel expense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final categoryColor = getCategoryColor(expense.category);
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  getCategoryIcon(expense.category),
                  color: categoryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.description.isNotEmpty
                          ? expense.description
                          : expense.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${expense.category} · ${formatDateId(expense.date)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '-${formatRupiah(expense.amount)}',
                    style: AppTheme.tabularNumber.copyWith(
                      color: p.expenseStrong,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (expense.receiptUrl != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.receipt_outlined,
                          size: 12,
                          color: p.textMuted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          'Struk',
                          style: TextStyle(fontSize: 11, color: p.textMuted),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardLoadingBody extends StatelessWidget {
  const _DashboardLoadingBody();

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Column(
      children: List.generate(
        4,
        (index) => Container(
          height: index == 0 ? 150 : 82,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
          ),
        ),
      ),
    );
  }
}

class _DashboardErrorCard extends StatelessWidget {
  const _DashboardErrorCard({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.expense.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline_rounded, color: p.expense),
              const SizedBox(width: 8),
              Text(
                'Gagal memuat data',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: p.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(color: p.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}
