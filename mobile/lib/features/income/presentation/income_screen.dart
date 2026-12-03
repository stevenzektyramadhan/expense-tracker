import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../dashboard/domain/models.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import 'income_form_sheet.dart';

class IncomeScreen extends ConsumerWidget {
  const IncomeScreen({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    IncomeModel income,
  ) async {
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
                minimumSize: const Size(96, 40),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(financeRepositoryProvider).deleteIncome(income.id);
      invalidateFinanceQueries(ref);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pendapatan berhasil dihapus.'),
          backgroundColor: p.incomeStrong,
        ),
      );
    } on ApiException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: p.expense),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.ledger;
    final period = ref.watch(selectedIncomePeriodProvider);
    final incomesAsync = ref.watch(periodIncomesProvider);

    final now = DateTime.now();
    final recentPeriods = List.generate(12, (index) {
      final date = DateTime(now.year, now.month - index, 1);
      return IncomePeriod(month: date.month, year: date.year);
    });

    return RefreshIndicator(
      color: p.incomeStrong,
      backgroundColor: p.surface,
      onRefresh: () async {
        ref.invalidate(periodIncomesProvider);
        await ref.read(periodIncomesProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pendapatan Tambahan',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Top-up otomatis menambah total & sisa budget',
                      style: TextStyle(
                        color: p.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => showIncomeFormSheet(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.incomeStrong,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<IncomePeriod>(
            initialValue: recentPeriods.contains(period)
                ? period
                : recentPeriods.first,
            dropdownColor: p.surface,
            decoration: const InputDecoration(labelText: 'Periode Bulan'),
            items: recentPeriods
                .map(
                  (per) => DropdownMenuItem(
                    value: per,
                    child: Text(
                      formatMonthYearId(DateTime(per.year, per.month, 1)),
                    ),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                ref
                    .read(selectedIncomePeriodProvider.notifier)
                    .setPeriod(value.month, value.year);
              }
            },
          ),
          const SizedBox(height: 14),
          incomesAsync.when(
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
                    onPressed: () => ref.invalidate(periodIncomesProvider),
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
            data: (incomes) {
              final total = incomes.fold<int>(
                0,
                (sum, item) => sum + item.amount,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: p.incomeSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.south_west_rounded,
                            color: p.incomeStrong,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total ${formatMonthYearId(DateTime(period.year, period.month, 1))}',
                                style: TextStyle(
                                  color: p.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatRupiah(total),
                                style: AppTheme.tabularNumber.copyWith(
                                  color: total > 0 ? p.incomeStrong : p.text,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (incomes.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 28,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.border),
                      ),
                      child: Text(
                        'Belum ada pendapatan tambahan di bulan ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textMuted, fontSize: 13),
                      ),
                    )
                  else
                    ...incomes.map(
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
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: p.incomeSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.south_west_rounded,
                                  color: p.incomeStrong,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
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
                                    if (income.note != null &&
                                        income.note!.trim().isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        income.note!,
                                        style: TextStyle(
                                          color: p.textMuted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '+${formatRupiah(income.amount)}',
                                    style: AppTheme.tabularNumber.copyWith(
                                      color: p.incomeStrong,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 17,
                                          color: p.textMuted,
                                        ),
                                        onPressed: () => showIncomeFormSheet(
                                          context,
                                          existingIncome: income,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 17,
                                          color: p.expenseStrong,
                                        ),
                                        onPressed: () =>
                                            _confirmDelete(context, ref, income),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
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
