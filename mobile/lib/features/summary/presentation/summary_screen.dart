import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ledger_skeleton.dart';
import '../../dashboard/data/finance_repository.dart';
import '../../dashboard/domain/models.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../dashboard/presentation/widgets/spending_insights_card.dart';
import 'widgets/category_donut_chart.dart';
import 'widgets/daily_trend_chart.dart';
import 'widgets/expense_advice_card.dart';

class SummaryScreen extends ConsumerStatefulWidget {
  const SummaryScreen({
    super.key,
    this.onNavigateHome,
  });

  final VoidCallback? onNavigateHome;

  @override
  ConsumerState<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends ConsumerState<SummaryScreen> {
  String? _selectedMonthKey;
  final Map<String, ExpenseAdvice> _adviceByMonth = {};
  bool _isLoadingAdvice = false;
  String? _adviceError;
  bool _isApplyingBudget = false;
  String? _budgetFeedbackMessage;
  bool _budgetFeedbackIsError = false;
  bool _isExportingCsv = false;

  Future<void> _requestAdvice(String monthKey) async {
    setState(() {
      _isLoadingAdvice = true;
      _adviceError = null;
      _budgetFeedbackMessage = null;
    });

    try {
      final advice = await ref
          .read(financeRepositoryProvider)
          .fetchSummaryAdvice(monthKey);
      if (!mounted) return;
      setState(() {
        _adviceByMonth[monthKey] = advice;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _adviceError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _adviceError = 'Analisis AI belum dapat dimuat: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingAdvice = false);
      }
    }
  }

  Future<void> _applySuggestedBudget(
    String monthKey,
    SuggestedBudgetAction action,
  ) async {
    setState(() {
      _isApplyingBudget = true;
      _budgetFeedbackMessage = null;
      _budgetFeedbackIsError = false;
    });

    try {
      await ref.read(financeRepositoryProvider).saveCategoryBudget(
            month: action.month,
            year: action.year,
            category: action.category,
            amount: action.suggestedAmount,
          );
      invalidateFinanceQueries(ref);
      if (!mounted) return;
      setState(() {
        _budgetFeedbackMessage =
            'Budget ${action.category} (${formatRupiah(action.suggestedAmount)}/bulan) berhasil diterapkan.';
        _budgetFeedbackIsError = false;
      });
      await _requestAdvice(monthKey);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _budgetFeedbackMessage = e.message;
        _budgetFeedbackIsError = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _budgetFeedbackMessage = 'Gagal menyimpan budget: $e';
        _budgetFeedbackIsError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _isApplyingBudget = false);
      }
    }
  }

  Future<void> _exportCsv(String monthKey) async {
    setState(() => _isExportingCsv = true);
    try {
      final range = getMonthDateRangeStrings(monthKey);
      final expenses = await ref.read(financeRepositoryProvider).fetchExpenses(
            startDate: range.startDate,
            endDate: range.endDate,
          );
      final csv = FinanceRepository.buildExpenseCsv(expenses);
      final dir = await getTemporaryDirectory();
      await for (final entity in dir.list()) {
        if (entity is File) {
          final existingName = entity.uri.pathSegments.isNotEmpty
              ? entity.uri.pathSegments.last
              : '';
          if (existingName.startsWith('transaksi-') &&
              existingName.endsWith('.csv')) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }
      final filename = getExpenseCsvFilename(monthKey);
      final file = File('${dir.path}/$filename');
      final bomBytes = <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(csv)];
      await file.writeAsBytes(bomBytes, flush: true);

      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv', name: filename)],
          subject: 'Laporan Pengeluaran kiteCatat ($monthKey)',
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      AppTheme.showErrorSnackBar(context, e.message);
    } catch (_) {
      if (!mounted) return;
      AppTheme.showErrorSnackBar(
        context,
        'Gagal mengekspor CSV. Silakan coba lagi.',
      );
    } finally {
      if (mounted) {
        setState(() => _isExportingCsv = false);
      }
    }
  }

  void _selectMonth(String key) {
    setState(() {
      _selectedMonthKey = key;
      _adviceError = null;
      _budgetFeedbackMessage = null;
    });
  }

  Future<void> _showMonthPickerSheet(
    List<MonthlySummaryItem> months,
    String activeKey,
  ) async {
    final p = context.ledger;
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pilih Periode Ringkasan',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: months.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final m = months[index];
                      final isSelected = m.key == activeKey;
                      return InkWell(
                        onTap: () => Navigator.of(sheetContext).pop(m.key),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? p.primarySoft : p.surfaceSubtle,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? p.primary : p.border,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.label,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? p.primaryStrong
                                          : p.text,
                                    ),
                                  ),
                                  Text(
                                    '${m.transactionCount} transaksi',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: p.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                formatRupiah(m.total),
                                style: AppTheme.tabularNumber.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: p.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (picked != null && picked != activeKey) {
      _selectMonth(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final summaryAsync = ref.watch(summaryDataProvider);
    final dashboardData = ref.watch(dashboardDataProvider).asData?.value;

    return RefreshIndicator(
      color: p.primary,
      backgroundColor: p.surface,
      onRefresh: () => ref.read(summaryDataProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Ringkasan',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: p.text,
                ),
              ),
              summaryAsync.maybeWhen(
                data: (summary) {
                  if (summary.expensesByMonth.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  final activeKey = summary.expensesByMonth
                          .any((m) => m.key == _selectedMonthKey)
                      ? _selectedMonthKey!
                      : summary.expensesByMonth.first.key;
                  return OutlinedButton.icon(
                    onPressed:
                        _isExportingCsv ? null : () => _exportCsv(activeKey),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: p.surface,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: const StadiumBorder(),
                    ),
                    icon: _isExportingCsv
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.download_rounded,
                            size: 16,
                            color: p.primaryStrong,
                          ),
                    label: Text(
                      _isExportingCsv ? 'Ekspor…' : 'CSV',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          summaryAsync.when(
            loading: () => const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LedgerSkeletonBox(height: 48, radius: LedgerRadius.pill),
                SizedBox(height: 14),
                LedgerSkeletonBox(height: 120, radius: LedgerRadius.card),
                SizedBox(height: 14),
                LedgerSkeletonBox(height: 220, radius: LedgerRadius.card),
              ],
            ),
            error: (error, _) => Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(LedgerRadius.card),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  Text(
                    error.toString(),
                    style: TextStyle(color: p.expenseStrong),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () =>
                        ref.read(summaryDataProvider.notifier).refresh(),
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
            data: (summary) {
              if (summary.expensesByMonth.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(LedgerRadius.card),
                    border: Border.all(color: p.border),
                  ),
                  child: Text(
                    'Belum ada pengeluaran untuk diringkas.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textMuted),
                  ),
                );
              }

              // Sort newest month first so stepper prev/next is predictable.
              final months = [...summary.expensesByMonth]
                ..sort((a, b) => b.key.compareTo(a.key));
              final activeIndex = months.indexWhere(
                (m) => m.key == _selectedMonthKey,
              );
              final resolvedIndex = activeIndex >= 0 ? activeIndex : 0;
              final activeMonth = months[resolvedIndex];
              final activeKey = activeMonth.key;

              // Previous month (older) is at resolvedIndex + 1 when sorted newest-first
              final prevMonth = resolvedIndex + 1 < months.length
                  ? months[resolvedIndex + 1]
                  : null;
              final momDeltaPct = (prevMonth != null && prevMonth.total > 0)
                  ? (((activeMonth.total - prevMonth.total) / prevMonth.total) *
                          100)
                      .round()
                  : null;

              final categories =
                  summary.categoryByMonth[activeKey] ??
                  const <CategorySummaryItem>[];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Month Stepper Pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: resolvedIndex + 1 < months.length
                              ? () => _selectMonth(months[resolvedIndex + 1].key)
                              : null,
                          icon: Icon(
                            Icons.chevron_left_rounded,
                            color: resolvedIndex + 1 < months.length
                                ? p.text
                                : p.borderStrong,
                          ),
                          tooltip: 'Bulan sebelumnya',
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () =>
                                _showMonthPickerSheet(months, activeKey),
                            borderRadius: BorderRadius.circular(999),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    activeMonth.label,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                      color: p.text,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: p.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: resolvedIndex > 0
                              ? () => _selectMonth(months[resolvedIndex - 1].key)
                              : null,
                          icon: Icon(
                            Icons.chevron_right_rounded,
                            color:
                                resolvedIndex > 0 ? p.text : p.borderStrong,
                          ),
                          tooltip: 'Bulan berikutnya',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Hero Total Pengeluaran Card + MoM %
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(LedgerRadius.card),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total Pengeluaran (${activeMonth.label})',
                                style: TextStyle(
                                  color: p.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                formatRupiah(activeMonth.total),
                                style: AppTheme.tabularNumber.copyWith(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.5,
                                  color: p.text,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${activeMonth.transactionCount} transaksi',
                                      style: TextStyle(
                                        color: p.textMuted,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (momDeltaPct != null)
                                    _MomDeltaBadge(deltaPct: momDeltaPct),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Daily Trend Chart
                  DailyTrendChart(
                    expenses: dashboardData?.expenses ?? const [],
                    monthKey: activeKey,
                  ),
                  const SizedBox(height: 14),
                  // Category Donut + Breakdown
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(LedgerRadius.card),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pengeluaran per Kategori',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Distribusi belanja bulan ${activeMonth.label}',
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: CategoryDonutChart(
                            categories: categories,
                            totalAmount: activeMonth.total,
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (categories.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: Text(
                                'Tidak ada data untuk periode ini',
                                style: TextStyle(color: p.textMuted),
                              ),
                            ),
                          )
                        else
                          ...List.generate(categories.length, (index) {
                            final cat = categories[index];
                            final pct = activeMonth.total > 0
                                ? (cat.amount / activeMonth.total) * 100
                                : 0.0;
                            final color = getSummaryChartColor(
                              context,
                              cat.name,
                              index,
                            );

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        getCategoryIcon(cat.name),
                                        color: color,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          cat.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: p.text,
                                          ),
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            formatRupiah(cat.amount),
                                            style: AppTheme.tabularNumber
                                                .copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: p.text,
                                            ),
                                          ),
                                          Text(
                                            '${pct.toStringAsFixed(1)}%',
                                            style: AppTheme.tabularNumber
                                                .copyWith(
                                              color: p.textMuted,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: activeMonth.total > 0
                                          ? (cat.amount / activeMonth.total)
                                              .clamp(0.0, 1.0)
                                          : 0,
                                      minHeight: 5,
                                      backgroundColor: p.surfaceSubtle,
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(color),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                  if (dashboardData != null) ...[
                    const SizedBox(height: 14),
                    SpendingInsightsCard(
                      largestCategory: dashboardData.largestCategoryInsight(),
                      sevenDayComparison: dashboardData.sevenDayComparison(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ExpenseAdviceCard(
                    selectedLabel: activeMonth.label,
                    advice: _adviceByMonth[activeKey],
                    isLoading: _isLoadingAdvice,
                    errorMessage: _adviceError,
                    onRequestAdvice: () => _requestAdvice(activeKey),
                    onApplySuggestedBudget: (action) =>
                        _applySuggestedBudget(activeKey, action),
                    isApplyingBudget: _isApplyingBudget,
                    onManageBudgets: widget.onNavigateHome ?? () {},
                    budgetFeedbackMessage: _budgetFeedbackMessage,
                    budgetFeedbackIsError: _budgetFeedbackIsError,
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(LedgerRadius.card),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Seluruh Waktu',
                              style: TextStyle(color: p.textMuted, fontSize: 11.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatRupiah(summary.totalExpense),
                              style: AppTheme.tabularNumber.copyWith(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: p.text,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Total Transaksi',
                              style: TextStyle(color: p.textMuted, fontSize: 11.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${summary.totalTransactions}',
                              style: AppTheme.tabularNumber.copyWith(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: p.primaryStrong,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MomDeltaBadge extends StatelessWidget {
  const _MomDeltaBadge({required this.deltaPct});

  final int deltaPct;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final isUp = deltaPct > 0;
    final isEqual = deltaPct == 0;
    final fg = isEqual
        ? p.textMuted
        : isUp
            ? p.expenseStrong
            : p.incomeStrong;
    final bg = isEqual
        ? p.surfaceSubtle
        : isUp
            ? p.expenseSoft
            : p.incomeSoft;
    final icon = isEqual
        ? Icons.remove_rounded
        : isUp
            ? Icons.trending_up_rounded
            : Icons.trending_down_rounded;
    final text = isEqual
        ? 'Sama dgn bulan lalu'
        : '${isUp ? '+' : ''}$deltaPct% vs bulan lalu';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTheme.tabularNumber.copyWith(
              color: fg,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
