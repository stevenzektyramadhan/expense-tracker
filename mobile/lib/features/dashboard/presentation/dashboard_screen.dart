import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/category_icon_badge.dart';
import '../../../core/widgets/ledger_skeleton.dart';
import '../../income/presentation/income_form_sheet.dart';
import '../../summary/presentation/widgets/category_donut_chart.dart';
import '../domain/models.dart';
import 'dashboard_providers.dart';
import 'widgets/allowance_modal.dart';
import 'widgets/category_budget_section.dart';
import 'widgets/expense_detail_sheet.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({
    super.key,
    required this.onNavigateTab,
  });

  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.ledger;
    final dashboardAsync = ref.watch(dashboardDataProvider);

    return RefreshIndicator(
      color: p.primary,
      backgroundColor: p.surface,
      onRefresh: () async {
        ref.invalidate(categoryBudgetsProvider);
        await ref.read(dashboardDataProvider.notifier).refresh();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          LedgerSpacing.lg,
          LedgerSpacing.md,
          LedgerSpacing.lg,
          LedgerSpacing.xxl + LedgerSpacing.xs,
        ),
        children: [
          dashboardAsync.when(
            loading: () => const _DashboardLoadingBody(),
            error: (error, _) => _DashboardErrorCard(
              message: error.toString(),
              onRetry: () =>
                  ref.read(dashboardDataProvider.notifier).refresh(),
            ),
            data: (data) => _DashboardContent(
              data: data,
              onEditBudget: () => showAllowanceModal(
                context,
                existingAllowance: data.allowance,
                initialBaseBudget: data.baseBudget,
              ),
              onNavigateTab: onNavigateTab,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentEntry {
  const _RecentEntry.expense(ExpenseModel this.expense)
      : income = null,
        isExpense = true;

  const _RecentEntry.income(IncomeModel this.income)
      : expense = null,
        isExpense = false;

  final ExpenseModel? expense;
  final IncomeModel? income;
  final bool isExpense;

  DateTime get date => isExpense ? expense!.date : income!.date;
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    required this.onEditBudget,
    required this.onNavigateTab,
  });

  final DashboardData data;
  final VoidCallback onEditBudget;
  final ValueChanged<int> onNavigateTab;

  List<CategorySummaryItem> _buildCategoryOverview(List<ExpenseModel> expenses) {
    final totals = <String, int>{};
    final counts = <String, int>{};
    for (final e in expenses) {
      if (e.amount <= 0) continue;
      final cat = e.category.trim().isEmpty ? 'Lainnya' : e.category.trim();
      totals[cat] = (totals[cat] ?? 0) + e.amount;
      counts[cat] = (counts[cat] ?? 0) + 1;
    }
    final list = totals.entries
        .map(
          (entry) => CategorySummaryItem(
            name: entry.key,
            amount: entry.value,
            count: counts[entry.key] ?? 0,
          ),
        )
        .toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final periodExpenses = data.periodExpenses();
    final totalExpense = data.totalPeriodExpense();
    final totalAdditionalIncome = data.totalAdditionalIncome;
    final baseBudget = data.baseBudget;
    final remainingBudget = data.remainingBudget;
    final totalBudget =
        data.allowance?.amount ?? (baseBudget + totalAdditionalIncome);

    final categoryOverview = _buildCategoryOverview(periodExpenses);

    final recentItems = <_RecentEntry>[
      ...data.expenses.map(_RecentEntry.expense),
      ...data.incomes.map(_RecentEntry.income),
    ]..sort((a, b) => b.date.compareTo(a.date));
    final visibleRecent = recentItems.take(5).toList();

    final categories = <String>{
      ...defaultExpenseCategories,
      ...data.expenses.map((e) => e.category),
    }.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.allowance == null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: LedgerSpacing.md),
            padding: const EdgeInsets.symmetric(
              horizontal: LedgerSpacing.md + 2,
              vertical: LedgerSpacing.md,
            ),
            decoration: BoxDecoration(
              color: p.warningSoft,
              borderRadius: BorderRadius.circular(LedgerRadius.control),
              border: Border.all(color: p.warning.withValues(alpha: 0.45)),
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
                    'Atur uang saku bulan ini untuk mulai memantau sisa budget.',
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
          semesterRangeLabel: data.allowance?.isSemester == true
              ? data.allowance!.semesterRangeLabel
              : null,
          safeMonthlyAllowance: data.allowance?.safeMonthlyAllowance(),
          remainingBudget: remainingBudget,
          totalBudget: totalBudget,
          totalExpense: totalExpense,
          baseBudget: baseBudget,
          totalAdditionalIncome: totalAdditionalIncome,
          onEditBudget: onEditBudget,
        ),
        const SizedBox(height: LedgerSpacing.md),
        Row(
          children: [
            Expanded(
              child: _TintedKpiCard(
                label: 'Pengeluaran',
                value: totalExpense > 0
                    ? '-${formatRupiah(totalExpense)}'
                    : formatRupiah(0),
                subtitle: '${periodExpenses.length} transaksi',
                icon: Icons.north_east_rounded,
                background: p.expenseSoft,
                accentColor: p.expenseStrong,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _TintedKpiCard(
                label: 'Pemasukan',
                value: totalAdditionalIncome > 0
                    ? '+${formatRupiah(totalAdditionalIncome)}'
                    : formatRupiah(0),
                subtitle: '${data.incomes.length} top-up',
                icon: Icons.south_west_rounded,
                background: p.incomeSoft,
                accentColor: p.incomeStrong,
              ),
            ),
          ],
        ),
        const SizedBox(height: LedgerSpacing.md + 2),
        _MiniOverviewCard(
          categories: categoryOverview,
          totalExpense: totalExpense,
          onOpenSummary: () => onNavigateTab(3),
        ),
        const SizedBox(height: LedgerSpacing.lg + 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Transaksi Terbaru',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
            TextButton(
              onPressed: () => onNavigateTab(1),
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (visibleRecent.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(
              vertical: LedgerSpacing.xxl,
              horizontal: LedgerSpacing.lg,
            ),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(LedgerRadius.card),
              border: Border.all(color: p.border),
            ),
            child: Text(
              'Belum ada transaksi tercatat. Ketuk tombol + di bawah untuk mulai mencatat.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textMuted, fontSize: 13),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(LedgerRadius.card),
              border: Border.all(color: p.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: List.generate(visibleRecent.length, (idx) {
                final entry = visibleRecent[idx];
                final isLast = idx == visibleRecent.length - 1;
                return Column(
                  children: [
                    _RecentTransactionRow(
                      entry: entry,
                      onTap: () {
                        if (entry.isExpense) {
                          showExpenseDetailSheet(context, entry.expense!);
                        } else {
                          showIncomeFormSheet(
                            context,
                            existingIncome: entry.income,
                          );
                        }
                      },
                    ),
                    if (!isLast)
                      Divider(height: 1, indent: 66, color: p.border),
                  ],
                );
              }),
            ),
          ),
        const SizedBox(height: LedgerSpacing.lg + 2),
        CategoryBudgetSection(expenseCategories: categories),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final periodLabel = frequency == 'semester'
        ? 'Semester ini'
        : frequency == 'weekly'
            ? 'Minggu ini'
            : 'Bulan ini';
    final usageRatio =
        totalBudget > 0 ? (totalExpense / totalBudget).clamp(0.0, 1.0) : 0.0;
    final usagePercent =
        totalBudget > 0 ? ((totalExpense / totalBudget) * 100).round() : 0;

    return Container(
      padding: const EdgeInsets.all(LedgerSpacing.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.heroStart, p.heroEnd],
        ),
        borderRadius: BorderRadius.circular(LedgerRadius.card),
        border: isDark ? Border.all(color: p.border) : null,
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: p.shadow,
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: p.onHero.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(LedgerRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 13,
                      color: p.onHero,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Sisa Budget ($periodLabel)',
                      style: TextStyle(
                        color: p.onHero,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Semantics(
                button: true,
                label: 'Atur uang saku',
                child: InkWell(
                  onTap: onEditBudget,
                  borderRadius: BorderRadius.circular(LedgerRadius.pill),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Center(
                      heightFactor: 1,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: p.onHero.withValues(alpha: 0.16),
                          borderRadius:
                              BorderRadius.circular(LedgerRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              size: 14,
                              color: p.onHero,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Atur',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: p.onHero,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            formatRupiah(remainingBudget),
            style: AppTheme.tabularNumber.copyWith(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: remainingBudget < 0 ? p.onHeroDanger : p.onHero,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            totalBudget > 0
                ? semesterRangeLabel != null
                    ? '$semesterRangeLabel ($usagePercent% terpakai)'
                    : '$usagePercent% terpakai dari ${formatRupiah(totalBudget)}'
                : 'Budget periode belum diatur',
            style: TextStyle(
              color: p.onHeroMuted,
              fontSize: 12,
            ),
          ),
          if (safeMonthlyAllowance != null) ...[
            const SizedBox(height: 4),
            Text(
              'Batas aman ~${formatRupiah(safeMonthlyAllowance!)}/bulan',
              style: AppTheme.tabularNumber.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.onHeroWarning,
              ),
            ),
          ],
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(LedgerRadius.pill),
            child: LinearProgressIndicator(
              value: usageRatio,
              minHeight: 7,
              backgroundColor: p.onHero.withValues(alpha: 0.18),
              valueColor: AlwaysStoppedAnimation<Color>(
                usageRatio >= 0.9 ? p.onHeroDanger : p.onHeroWarning,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: p.onHero.withValues(alpha: 0.16)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Budget Awal',
                        style: TextStyle(
                          color: p.onHeroMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRupiah(baseBudget),
                        style: AppTheme.tabularNumber.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: p.onHero,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: p.onHero.withValues(alpha: 0.16),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tambahan',
                          style: TextStyle(
                            color: p.onHeroMuted,
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatRupiah(totalAdditionalIncome),
                          style: AppTheme.tabularNumber.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: totalAdditionalIncome > 0
                                ? p.onHeroPositive
                                : p.onHero,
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

class _TintedKpiCard extends StatelessWidget {
  const _TintedKpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.background,
    required this.accentColor,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color background;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      padding: const EdgeInsets.all(LedgerSpacing.md + 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(LedgerRadius.card),
        border: Border.all(color: accentColor.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accentColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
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
              color: accentColor,
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              color: p.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniOverviewCard extends StatelessWidget {
  const _MiniOverviewCard({
    required this.categories,
    required this.totalExpense,
    required this.onOpenSummary,
  });

  final List<CategorySummaryItem> categories;
  final int totalExpense;
  final VoidCallback onOpenSummary;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final topCategories = categories.take(4).toList();

    return Container(
      padding: const EdgeInsets.all(LedgerSpacing.lg),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(LedgerRadius.card),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Ringkasan Kategori',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
              Semantics(
                button: true,
                label: 'Lihat detail ringkasan kategori',
                child: InkWell(
                  onTap: onOpenSummary,
                  borderRadius: BorderRadius.circular(LedgerRadius.pill),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: LedgerSpacing.sm,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Detail',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.primaryStrong,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: p.primaryStrong,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (topCategories.isEmpty || totalExpense <= 0)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: LedgerSpacing.md,
                horizontal: LedgerSpacing.sm,
              ),
              child: Text(
                'Belum ada pengeluaran di periode aktif.',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textMuted, fontSize: 12.5),
              ),
            )
          else
            Row(
              children: [
                CategoryDonutChart(
                  categories: categories,
                  totalAmount: totalExpense,
                  size: 122,
                  strokeWidth: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: List.generate(topCategories.length, (idx) {
                      final item = topCategories[idx];
                      final pct = ((item.amount / totalExpense) * 100).round();
                      final color =
                          getSummaryChartColor(context, item.name, idx);
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: idx == topCategories.length - 1 ? 0 : 8,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$pct%',
                              style: AppTheme.tabularNumber.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.textMuted,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _RecentTransactionRow extends StatelessWidget {
  const _RecentTransactionRow({
    required this.entry,
    required this.onTap,
  });

  final _RecentEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final String title;
    final String subtitle;
    if (entry.isExpense) {
      final exp = entry.expense!;
      title = exp.description.trim().isNotEmpty
          ? exp.description.trim()
          : exp.category;
      subtitle = '${exp.category}, ${formatRelativeDateHeader(exp.date)}';
    } else {
      final inc = entry.income!;
      title = (inc.source?.trim().isNotEmpty ?? false)
          ? inc.source!.trim()
          : 'Pendapatan Tambahan';
      subtitle = 'Pemasukan, ${formatRelativeDateHeader(inc.date)}';
    }

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: LedgerSpacing.md + 2,
          vertical: LedgerSpacing.md,
        ),
        child: Row(
          children: [
            entry.isExpense
                ? CategoryIconBadge(category: entry.expense!.category)
                : const CategoryIconBadge.income(),
            const SizedBox(width: LedgerSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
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
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              entry.isExpense
                  ? '-${formatRupiah(entry.expense!.amount)}'
                  : '+${formatRupiah(entry.income!.amount)}',
              style: AppTheme.tabularNumber.copyWith(
                color: entry.isExpense ? p.expenseStrong : p.incomeStrong,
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

class _DashboardLoadingBody extends StatelessWidget {
  const _DashboardLoadingBody();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const LedgerSkeletonBox(height: 174, radius: LedgerRadius.card),
        const SizedBox(height: LedgerSpacing.md),
        const Row(
          children: [
            Expanded(
              child: LedgerSkeletonBox(height: 92, radius: LedgerRadius.card),
            ),
            SizedBox(width: 10),
            Expanded(
              child: LedgerSkeletonBox(height: 92, radius: LedgerRadius.card),
            ),
          ],
        ),
        const SizedBox(height: LedgerSpacing.md + 2),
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
                          LedgerSkeletonBox(height: 14, width: 140),
                          SizedBox(height: 6),
                          LedgerSkeletonBox(height: 11, width: 90),
                        ],
                      ),
                    ),
                    SizedBox(width: LedgerSpacing.md),
                    LedgerSkeletonBox(height: 14, width: 72),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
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
      padding: const EdgeInsets.all(LedgerSpacing.xl),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(LedgerRadius.card),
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
