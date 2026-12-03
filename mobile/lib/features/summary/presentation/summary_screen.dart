import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../dashboard/data/finance_repository.dart';
import '../../dashboard/domain/models.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import 'widgets/category_donut_chart.dart';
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
    final p = context.ledger;
    setState(() => _isExportingCsv = true);
    try {
      final range = getMonthDateRangeStrings(monthKey);
      final expenses = await ref.read(financeRepositoryProvider).fetchExpenses(
            startDate: range.startDate,
            endDate: range.endDate,
          );
      final csv = FinanceRepository.buildExpenseCsv(expenses);
      final dir = await getTemporaryDirectory();
      // Remove stale exported CSVs before writing a new one.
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: p.expense),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Gagal mengekspor CSV. Silakan coba lagi.'),
          backgroundColor: p.expense,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExportingCsv = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final summaryAsync = ref.watch(summaryDataProvider);

    return RefreshIndicator(
      color: p.primary,
      backgroundColor: p.surface,
      onRefresh: () => ref.read(summaryDataProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Text(
            'Ringkasan Bulanan',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: p.text,
            ),
          ),
          const SizedBox(height: 14),
          summaryAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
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
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border),
                  ),
                  child: Text(
                    'Belum ada pengeluaran untuk diringkas.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textMuted),
                  ),
                );
              }

              final activeKey =
                  summary.expensesByMonth.any((m) => m.key == _selectedMonthKey)
                  ? _selectedMonthKey!
                  : summary.expensesByMonth.first.key;

              final activeMonth = summary.expensesByMonth.firstWhere(
                (m) => m.key == activeKey,
              );
              final categories =
                  summary.categoryByMonth[activeKey] ??
                  const <CategorySummaryItem>[];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: activeKey,
                    dropdownColor: p.surface,
                    decoration: const InputDecoration(labelText: 'Pilih Bulan'),
                    items: summary.expensesByMonth
                        .map(
                          (m) => DropdownMenuItem(
                            value: m.key,
                            child: Text(m.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedMonthKey = value;
                          _adviceError = null;
                          _budgetFeedbackMessage = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed:
                        _isExportingCsv ? null : () => _exportCsv(activeKey),
                    icon: _isExportingCsv
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      _isExportingCsv
                          ? 'Menyiapkan CSV...'
                          : 'Unduh CSV Bulan Terpilih',
                    ),
                  ),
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
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeMonth.label,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pengeluaran per Kategori (${activeMonth.transactionCount} transaksi)',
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
                            final color = getSummaryChartColor(cat.name, index);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: color,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            cat.name,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: p.text,
                                            ),
                                          ),
                                        ],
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
                        Divider(color: p.border, height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total Bulan Ini',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: p.text,
                              ),
                            ),
                            Text(
                              formatRupiah(activeMonth.total),
                              style: AppTheme.tabularNumber.copyWith(
                                color: p.expenseStrong,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(16),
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
                              style: TextStyle(color: p.textMuted, fontSize: 11),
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
                              style: TextStyle(color: p.textMuted, fontSize: 11),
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
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Riwayat Semua Bulan',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...summary.expensesByMonth.map((month) {
                          final isSelected = month.key == activeKey;
                          return InkWell(
                            onTap: () {
                              setState(() {
                                _selectedMonthKey = month.key;
                                _adviceError = null;
                                _budgetFeedbackMessage = null;
                              });
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? p.primarySoft
                                    : p.surfaceSubtle,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected ? p.primary : p.border,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        month.label,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: isSelected
                                              ? p.primaryStrong
                                              : p.text,
                                        ),
                                      ),
                                      Text(
                                        '${month.transactionCount} transaksi',
                                        style: TextStyle(
                                          color: p.textMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    formatRupiah(month.total),
                                    style: AppTheme.tabularNumber.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: p.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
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
