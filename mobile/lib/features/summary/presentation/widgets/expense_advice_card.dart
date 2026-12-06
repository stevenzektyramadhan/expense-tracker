import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../dashboard/domain/models.dart';

class ExpenseAdviceCard extends StatelessWidget {
  const ExpenseAdviceCard({
    super.key,
    required this.selectedLabel,
    required this.advice,
    required this.isLoading,
    required this.errorMessage,
    required this.onRequestAdvice,
    required this.onApplySuggestedBudget,
    required this.isApplyingBudget,
    required this.onManageBudgets,
    this.budgetFeedbackMessage,
    this.budgetFeedbackIsError = false,
  });

  final String selectedLabel;
  final ExpenseAdvice? advice;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRequestAdvice;
  final ValueChanged<SuggestedBudgetAction> onApplySuggestedBudget;
  final bool isApplyingBudget;
  final VoidCallback onManageBudgets;
  final String? budgetFeedbackMessage;
  final bool budgetFeedbackIsError;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final currentAdvice = advice;
    final (statusLabel, statusFg, statusBg, statusBorder) = switch (currentAdvice?.status) {
      'kritis' => ('Perlu Penyesuaian', p.expenseStrong, p.expenseSoft, p.expense),
      'waspada' => ('Perlu Waspada', p.warningStrong, p.warningSoft, p.warning),
      _ => ('Kondisi Aman', p.incomeStrong, p.incomeSoft, p.income),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: p.primaryStrong,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Analisis & Rekomendasi AI',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Evaluasi laju pengeluaran dan saran penghematan untuk $selectedLabel (data agregat).',
                      style: TextStyle(
                        color: p.textMuted,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (currentAdvice != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _StatusChip(
                  label: statusLabel,
                  fg: statusFg,
                  bg: statusBg,
                  border: statusBorder.withValues(alpha: 0.45),
                ),
                _StatusChip(
                  label: currentAdvice.source == 'gemini'
                      ? 'Ringkasan AI (Gemini)'
                      : 'Kalkulasi aturan lokal',
                  fg: p.textMuted,
                  bg: p.surfaceSubtle,
                  border: p.border,
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: isLoading ? null : onRequestAdvice,
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  currentAdvice != null ? p.surfaceSubtle : p.primary,
              foregroundColor: currentAdvice != null ? p.text : Colors.white,
              minimumSize: const Size.fromHeight(42),
              side: currentAdvice != null
                  ? BorderSide(color: p.border)
                  : BorderSide.none,
            ),
            icon: isLoading
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: currentAdvice != null ? p.text : Colors.white,
                    ),
                  )
                : const Icon(Icons.auto_awesome_rounded, size: 17),
            label: Text(
              isLoading
                  ? 'Menganalisis...'
                  : (currentAdvice != null
                        ? 'Perbarui Analisis'
                        : 'Minta Analisis AI'),
            ),
          ),
          if (errorMessage != null && errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              errorMessage!,
              style: TextStyle(color: p.expenseStrong, fontSize: 12),
            ),
          ],
          if (currentAdvice != null) ...[
            Divider(color: p.border, height: 22),
            if (currentAdvice.metrics != null || currentAdvice.forecast != null) ...[
              _MetricsWrap(
                metrics: currentAdvice.metrics,
                forecast: currentAdvice.forecast,
              ),
              const SizedBox(height: 10),
            ],
            if (currentAdvice.anomalies.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: p.warningSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: p.warning.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: p.warningStrong,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Transaksi Tidak Biasa',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.warningStrong,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...currentAdvice.anomalies.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '• ${item.category}: ${formatRupiah(item.amount)} (${item.reason})',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: p.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              currentAdvice.summary,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.45,
                color: p.text,
              ),
            ),
            const SizedBox(height: 10),
            ...List.generate(currentAdvice.recommendations.length, (index) {
              final tip = currentAdvice.recommendations[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${index + 1}.',
                      style: TextStyle(
                        color: p.primaryStrong,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tip,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: p.text,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (currentAdvice.suggestedBudgetAction != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: p.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Aksi cepat: Pasang batas anggaran ${currentAdvice.suggestedBudgetAction!.category} sebesar ${formatRupiah(currentAdvice.suggestedBudgetAction!.suggestedAmount)}/bulan (target hemat 10%).',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isApplyingBudget
                                ? null
                                : () => onApplySuggestedBudget(
                                    currentAdvice.suggestedBudgetAction!,
                                  ),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size.fromHeight(38),
                            ),
                            icon: isApplyingBudget
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.account_balance_wallet_outlined,
                                    size: 16,
                                  ),
                            label: Text(
                              isApplyingBudget
                                  ? 'Menyimpan...'
                                  : 'Terapkan Budget',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: onManageBudgets,
                          child: const Text('Kelola'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (budgetFeedbackMessage != null &&
                budgetFeedbackMessage!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                budgetFeedbackMessage!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: budgetFeedbackIsError
                      ? p.expenseStrong
                      : p.incomeStrong,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.fg,
    required this.bg,
    required this.border,
  });

  final String label;
  final Color fg;
  final Color bg;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MetricsWrap extends StatelessWidget {
  const _MetricsWrap({this.metrics, this.forecast});

  final AdviceMetrics? metrics;
  final AdviceForecast? forecast;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final items = <(String, String)>[
      if (metrics != null) ('Laju/Hari', formatRupiah(metrics!.dailyBurnRate)),
      if (metrics?.safeDailyAllowance != null)
        ('Aman/Hari', formatRupiah(metrics!.safeDailyAllowance!)),
      if (metrics?.projectedRunwayDays != null)
        ('Estimasi Habis', '${metrics!.projectedRunwayDays} hari'),
      if (metrics?.monthOverMonthPercent != null)
        (
          'vs Bulan Lalu',
          '${metrics!.monthOverMonthPercent! >= 0 ? '+' : ''}${metrics!.monthOverMonthPercent}%',
        ),
      if (forecast != null)
        (
          forecast!.source == 'ridge'
              ? 'Perkiraan Akhir Bulan (Ridge)'
              : forecast!.source == 'actual'
                  ? 'Total Aktual Bulan'
                  : 'Perkiraan Akhir Bulan',
          formatRupiah(forecast!.projectedEndTotal),
        ),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items
          .map(
            (item) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.$1,
                    style: TextStyle(color: p.textMuted, fontSize: 10),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    item.$2,
                    style: AppTheme.tabularNumber.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.text,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
