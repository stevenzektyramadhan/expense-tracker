import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/models.dart';

class SpendingInsightsCard extends StatelessWidget {
  const SpendingInsightsCard({
    super.key,
    required this.largestCategory,
    required this.sevenDayComparison,
  });

  final LargestCategoryInsight? largestCategory;
  final SevenDayComparisonInsight? sevenDayComparison;

  @override
  Widget build(BuildContext context) {
    if (largestCategory == null && sevenDayComparison == null) {
      return const SizedBox.shrink();
    }

    final p = context.ledger;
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
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: p.primaryStrong,
              ),
              const SizedBox(width: 8),
              Text(
                'Insight Pengeluaran',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: LedgerSpacing.md),
          if (largestCategory != null)
            _LargestCategorySection(insight: largestCategory!),
          if (largestCategory != null && sevenDayComparison != null)
            Divider(height: 22, color: p.border),
          if (sevenDayComparison != null)
            _SevenDayTrendSection(insight: sevenDayComparison!),
        ],
      ),
    );
  }
}

class _LargestCategorySection extends StatelessWidget {
  const _LargestCategorySection({required this.insight});

  final LargestCategoryInsight insight;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final pct = (insight.share * 100).round();
    final color = getCategoryColor(insight.category, palette: p);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Kategori Terbesar Bulan Ini',
              style: TextStyle(color: p.textMuted, fontSize: 11.5),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: p.primarySoft,
                borderRadius: BorderRadius.circular(LedgerRadius.pill),
              ),
              child: Text(
                '$pct%',
                style: AppTheme.tabularNumber.copyWith(
                  color: p.primaryStrong,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                insight.category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
            ),
            Text(
              formatRupiah(insight.amount),
              style: AppTheme.tabularNumber.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(LedgerRadius.pill),
          child: LinearProgressIndicator(
            value: insight.share.clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: p.surfaceSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _SevenDayTrendSection extends StatelessWidget {
  const _SevenDayTrendSection({required this.insight});

  final SevenDayComparisonInsight insight;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final (label, fg, bg, icon) = switch (insight.comparison) {
      SevenDayTrend.higher => (
        'Meningkat',
        p.warningStrong,
        p.warningSoft,
        Icons.trending_up_rounded,
      ),
      SevenDayTrend.lower => (
        'Lebih hemat',
        p.incomeStrong,
        p.incomeSoft,
        Icons.trending_down_rounded,
      ),
      SevenDayTrend.equal => (
        'Stabil',
        p.textMuted,
        p.surfaceSubtle,
        Icons.remove_rounded,
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Tren 7 Hari Terakhir',
              style: TextStyle(color: p.textMuted, fontSize: 11.5),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(LedgerRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 12, color: fg),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      color: fg,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          formatRupiah(insight.currentTotal),
          style: AppTheme.tabularNumber.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: p.text,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'vs ${formatRupiah(insight.previousTotal)} pada 7 hari sebelumnya',
          style: TextStyle(color: p.textMuted, fontSize: 11.5),
        ),
      ],
    );
  }
}
