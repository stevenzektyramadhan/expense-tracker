import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/category_icon_badge.dart';
import '../../../core/widgets/ledger_skeleton.dart';
import '../../dashboard/domain/models.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../dashboard/presentation/widgets/expense_detail_sheet.dart';
import '../../income/presentation/income_form_sheet.dart';

enum TransactionTypeFilter { all, expense, income }

class _UnifiedTxItem {
  const _UnifiedTxItem.expense(ExpenseModel this.expense)
      : income = null,
        isExpense = true;

  const _UnifiedTxItem.income(IncomeModel this.income)
      : expense = null,
        isExpense = false;

  final ExpenseModel? expense;
  final IncomeModel? income;
  final bool isExpense;

  DateTime get date => isExpense ? expense!.date : income!.date;
  int get amount => isExpense ? expense!.amount : income!.amount;
  String get title {
    if (isExpense) {
      return expense!.description.trim().isNotEmpty
          ? expense!.description.trim()
          : expense!.category;
    }
    final src = income!.source?.trim() ?? '';
    return src.isNotEmpty ? src : 'Pendapatan Tambahan';
  }
}

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({
    super.key,
    required this.onNavigateTab,
  });

  final ValueChanged<int> onNavigateTab;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchController = TextEditingController();
  TransactionTypeFilter _typeFilter = TransactionTypeFilter.all;
  bool _showAdvancedFilters = false;
  late DateTime _selectedPeriodDate;
  bool _allMonths = false;

  @override
  void initState() {
    super.initState();
    final period = ref.read(selectedIncomePeriodProvider);
    _selectedPeriodDate = DateTime(period.year, period.month, 1);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _stepMonth(int delta) {
    final next = DateTime(
      _selectedPeriodDate.year,
      _selectedPeriodDate.month + delta,
      1,
    );
    setState(() {
      _allMonths = false;
      _selectedPeriodDate = next;
    });
    ref
        .read(selectedIncomePeriodProvider.notifier)
        .setPeriod(next.month, next.year);
  }

  void _toggleAllMonths() {
    setState(() => _allMonths = !_allMonths);
  }

  Future<void> _showIncomeActions(IncomeModel income) async {
    final p = context.ledger;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const CategoryIconBadge.income(size: 44, iconSize: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (income.source?.trim().isNotEmpty ?? false)
                                ? income.source!.trim()
                                : 'Pendapatan Tambahan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: p.text,
                            ),
                          ),
                          Text(
                            formatDateId(income.date),
                            style: TextStyle(fontSize: 12, color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '+${formatRupiah(income.amount)}',
                      style: AppTheme.tabularNumber.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.incomeStrong,
                      ),
                    ),
                  ],
                ),
                if (income.note != null && income.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(LedgerRadius.control),
                    ),
                    child: Text(
                      income.note!.trim(),
                      style: TextStyle(fontSize: 13, color: p.text),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(sheetContext).pop('edit'),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.expense,
                          foregroundColor: p.onExpense,
                        ),
                        onPressed: () =>
                            Navigator.of(sheetContext).pop('delete'),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;
    if (action == 'edit') {
      await showIncomeFormSheet(context, existingIncome: income);
    } else if (action == 'delete') {
      await _confirmDeleteIncome(income);
    }
  }

  Future<void> _confirmDeleteIncome(IncomeModel income) async {
    final p = context.ledger;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Pendapatan'),
          content: const Text(
            'Hapus pendapatan ini? Total budget dan sisa budget periode terkait akan ikut berkurang.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: p.expense,
                foregroundColor: p.onExpense,
                minimumSize: const Size(96, 44),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(financeRepositoryProvider).deleteIncome(income.id);
      invalidateFinanceQueries(ref);
    } on ApiException catch (e) {
      if (!mounted) return;
      AppTheme.showErrorSnackBar(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final dashboardAsync = ref.watch(dashboardDataProvider);
    final periodIncomesAsync = ref.watch(periodIncomesProvider);
    final filterState = ref.watch(dashboardFilterProvider);

    final selectedMonthLabel = formatMonthYearId(_selectedPeriodDate);
    final query = filterState.searchQuery.trim().toLowerCase();

    final dashboardData = dashboardAsync.asData?.value;
    final allExpenses = dashboardData?.expenses ?? const <ExpenseModel>[];

    // Merge dashboard incomes and period-specific incomes deduplicated by ID.
    final incomeById = <String, IncomeModel>{};
    for (final inc in dashboardData?.incomes ?? const <IncomeModel>[]) {
      incomeById[inc.id] = inc;
    }
    for (final inc in periodIncomesAsync.asData?.value ?? const <IncomeModel>[]) {
      incomeById[inc.id] = inc;
    }
    final allIncomes = incomeById.values.toList();

    final categories = <String>{
      ...defaultExpenseCategories,
      ...allExpenses.map((e) => e.category),
    }.toList();
    final selectedCategory =
        filterState.category == 'all' || categories.contains(filterState.category)
            ? filterState.category
            : 'all';

    // Build unified filtered list
    final items = <_UnifiedTxItem>[];
    if (_typeFilter != TransactionTypeFilter.income) {
      for (final e in allExpenses) {
        if (!_allMonths && formatMonthYearId(e.date) != selectedMonthLabel) {
          continue;
        }
        if (selectedCategory != 'all' && e.category != selectedCategory) {
          continue;
        }
        if (query.isNotEmpty &&
            !e.description.toLowerCase().contains(query) &&
            !e.category.toLowerCase().contains(query)) {
          continue;
        }
        items.add(_UnifiedTxItem.expense(e));
      }
    }
    if (_typeFilter != TransactionTypeFilter.expense &&
        selectedCategory == 'all') {
      for (final inc in allIncomes) {
        if (!_allMonths && formatMonthYearId(inc.date) != selectedMonthLabel) {
          continue;
        }
        if (query.isNotEmpty) {
          final src = (inc.source ?? '').toLowerCase();
          final note = (inc.note ?? '').toLowerCase();
          if (!src.contains(query) &&
              !note.contains(query) &&
              !'pendapatan'.contains(query)) {
            continue;
          }
        }
        items.add(_UnifiedTxItem.income(inc));
      }
    }

    items.sort((a, b) {
      return filterState.sortOrder == ExpenseSortOrder.newest
          ? b.date.compareTo(a.date)
          : a.date.compareTo(b.date);
    });

    // Group items by day while preserving sort order
    final grouped = <String, List<_UnifiedTxItem>>{};
    for (final item in items) {
      final header = formatRelativeDateHeader(item.date);
      grouped.putIfAbsent(header, () => []).add(item);
    }

    final totalOut = items
        .where((i) => i.isExpense)
        .fold<int>(0, (sum, i) => sum + i.amount);
    final totalIn = items
        .where((i) => !i.isExpense)
        .fold<int>(0, (sum, i) => sum + i.amount);

    return RefreshIndicator(
      color: p.primary,
      backgroundColor: p.surface,
      onRefresh: () async {
        ref.invalidate(periodIncomesProvider);
        ref.invalidate(categoryBudgetsProvider);
        await ref.read(dashboardDataProvider.notifier).refresh();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Transaksi',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${items.length} item, ${_allMonths ? 'Semua bulan' : selectedMonthLabel}',
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => showIncomeFormSheet(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: p.onPrimary,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'Pemasukan',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Month stepper pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => _stepMonth(-1),
                  icon: Icon(Icons.chevron_left_rounded, color: p.text),
                  tooltip: 'Bulan sebelumnya',
                ),
                Expanded(
                  child: InkWell(
                    onTap: _toggleAllMonths,
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _allMonths ? 'Semua Bulan' : selectedMonthLabel,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _allMonths ? p.primarySoft : p.surfaceSubtle,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _allMonths ? 'Reset' : 'Semua?',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _allMonths ? p.primaryStrong : p.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _stepMonth(1),
                  icon: Icon(Icons.chevron_right_rounded, color: p.text),
                  tooltip: 'Bulan berikutnya',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Search & Filter toggle
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => ref
                      .read(dashboardFilterProvider.notifier)
                      .setSearchQuery(value),
                  decoration: InputDecoration(
                    hintText: 'Cari transaksi, kategori, atau sumber…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(dashboardFilterProvider.notifier)
                                  .setSearchQuery('');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: () => setState(
                  () => _showAdvancedFilters = !_showAdvancedFilters,
                ),
                borderRadius: BorderRadius.circular(LedgerRadius.control),
                child: Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: _showAdvancedFilters ? p.primary : p.surface,
                    borderRadius: BorderRadius.circular(LedgerRadius.control),
                    border: Border.all(
                      color: _showAdvancedFilters ? p.primary : p.borderInput,
                    ),
                  ),
                  child: Icon(
                    _showAdvancedFilters
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.tune_rounded,
                    color: _showAdvancedFilters ? p.onPrimary : p.textMuted,
                  ),
                ),
              ),
            ],
          ),
          if (_showAdvancedFilters) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: selectedCategory,
                    dropdownColor: p.surface,
                    decoration: const InputDecoration(labelText: 'Kategori'),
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
                        ref
                            .read(dashboardFilterProvider.notifier)
                            .setCategory(value);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<ExpenseSortOrder>(
                    initialValue: filterState.sortOrder,
                    dropdownColor: p.surface,
                    decoration: const InputDecoration(labelText: 'Urutan'),
                    items: const [
                      DropdownMenuItem(
                        value: ExpenseSortOrder.newest,
                        child: Text('Terbaru'),
                      ),
                      DropdownMenuItem(
                        value: ExpenseSortOrder.oldest,
                        child: Text('Terlama'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        ref
                            .read(dashboardFilterProvider.notifier)
                            .setSortOrder(value);
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          // Segmented filter pills
          Row(
            children: [
              _TypeFilterPill(
                label: 'Semua',
                selected: _typeFilter == TransactionTypeFilter.all,
                onTap: () =>
                    setState(() => _typeFilter = TransactionTypeFilter.all),
              ),
              const SizedBox(width: 8),
              _TypeFilterPill(
                label: 'Pengeluaran',
                selected: _typeFilter == TransactionTypeFilter.expense,
                onTap: () =>
                    setState(() => _typeFilter = TransactionTypeFilter.expense),
              ),
              const SizedBox(width: 8),
              _TypeFilterPill(
                label: 'Pemasukan',
                selected: _typeFilter == TransactionTypeFilter.income,
                onTap: () =>
                    setState(() => _typeFilter = TransactionTypeFilter.income),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Compact period summary strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(LedgerRadius.control),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.north_east_rounded,
                        size: 15,
                        color: p.expenseStrong,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '-${formatRupiah(totalOut)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.tabularNumber.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.expenseStrong,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 18, color: p.border),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.south_west_rounded,
                          size: 15,
                          color: p.incomeStrong,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '+${formatRupiah(totalIn)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.tabularNumber.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.incomeStrong,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (dashboardAsync.isLoading && dashboardData == null)
            LedgerSkeletonCard(
              child: Column(
                children: List.generate(
                  4,
                  (index) => Padding(
                    padding: EdgeInsets.only(
                      bottom: index == 3 ? 0 : LedgerSpacing.md,
                    ),
                    child: const Row(
                      children: [
                        LedgerSkeletonBox(
                          width: 40,
                          height: 40,
                          radius: LedgerRadius.control,
                        ),
                        SizedBox(width: LedgerSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LedgerSkeletonBox(height: 14, width: 150),
                              SizedBox(height: 6),
                              LedgerSkeletonBox(height: 11, width: 85),
                            ],
                          ),
                        ),
                        SizedBox(width: LedgerSpacing.md),
                        LedgerSkeletonBox(height: 14, width: 70),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else if (items.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(LedgerRadius.card),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 38,
                    color: p.textMuted,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Belum ada transaksi untuk filter ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.text,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ketuk tombol + di bawah untuk mencatat transaksi baru.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textMuted, fontSize: 12.5),
                  ),
                ],
              ),
            )
          else
            ...grouped.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        entry.key,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.textMuted,
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(LedgerRadius.card),
                        border: Border.all(color: p.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: List.generate(entry.value.length, (idx) {
                          final item = entry.value[idx];
                          final isLast = idx == entry.value.length - 1;
                          return Column(
                            children: [
                              _UnifiedTransactionRow(
                                item: item,
                                onTap: () {
                                  if (item.isExpense) {
                                    showExpenseDetailSheet(
                                      context,
                                      item.expense!,
                                    );
                                  } else {
                                    _showIncomeActions(item.income!);
                                  }
                                },
                              ),
                              if (!isLast)
                                Divider(
                                  height: 1,
                                  indent: 66,
                                  color: p.border,
                                ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _TypeFilterPill extends StatelessWidget {
  const _TypeFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(LedgerRadius.pill),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: AnimatedContainer(
          duration: LedgerMotion.duration(context, 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? p.primary : p.surface,
            borderRadius: BorderRadius.circular(LedgerRadius.pill),
            border: Border.all(color: selected ? p.primary : p.border),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? p.onPrimary : p.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _UnifiedTransactionRow extends StatelessWidget {
  const _UnifiedTransactionRow({
    required this.item,
    required this.onTap,
  });

  final _UnifiedTxItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final subtitle = item.isExpense
        ? item.expense!.category
        : (item.income!.note?.trim().isNotEmpty == true
            ? 'Pemasukan, ${item.income!.note!.trim()}'
            : 'Pemasukan');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            item.isExpense
                ? CategoryIconBadge(category: item.expense!.category)
                : const CategoryIconBadge.income(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (item.isExpense &&
                          item.expense!.receiptUrl != null) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.receipt_outlined,
                          size: 13,
                          color: p.primaryStrong,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${item.isExpense ? '-' : '+'}${formatRupiah(item.amount)}',
              style: AppTheme.tabularNumber.copyWith(
                color: item.isExpense ? p.expenseStrong : p.incomeStrong,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
