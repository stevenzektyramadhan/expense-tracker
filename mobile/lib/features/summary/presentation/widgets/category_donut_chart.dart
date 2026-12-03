import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../dashboard/domain/models.dart';

const List<Color> summaryChartPalette = [
  Color(0xFF0088FE),
  Color(0xFF00C49F),
  Color(0xFFFFBB28),
  Color(0xFFFF8042),
  Color(0xFF8884D8),
  Color(0xFFEC4899),
];

Color getSummaryChartColor(String category, int index) {
  if (defaultExpenseCategories.contains(category)) {
    return getCategoryColor(category);
  }
  return summaryChartPalette[index % summaryChartPalette.length];
}

class CategoryDonutChart extends StatelessWidget {
  const CategoryDonutChart({
    super.key,
    required this.categories,
    required this.totalAmount,
  });

  final List<CategorySummaryItem> categories;
  final int totalAmount;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    if (categories.isEmpty || totalAmount <= 0) {
      return Container(
        width: 190,
        height: 190,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: p.surfaceSubtle,
        ),
        alignment: Alignment.center,
        child: Text(
          'Tidak ada data',
          style: TextStyle(color: p.textMuted, fontSize: 13),
        ),
      );
    }

    return SizedBox(
      width: 210,
      height: 210,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size.square(210),
            painter: _DonutChartPainter(
              categories: categories,
              totalAmount: totalAmount,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Total',
                style: TextStyle(color: p.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                formatRupiah(totalAmount),
                style: AppTheme.tabularNumber.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: p.text,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  _DonutChartPainter({
    required this.categories,
    required this.totalAmount,
  });

  final List<CategorySummaryItem> categories;
  final int totalAmount;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 34.0;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    var startAngle = -math.pi / 2;
    final gapAngle = categories.length > 1 ? 0.03 : 0.0;

    for (var i = 0; i < categories.length; i++) {
      final item = categories[i];
      if (item.amount <= 0) continue;

      final sweep = (item.amount / totalAmount) * (2 * math.pi);
      final paint = Paint()
        ..color = getSummaryChartColor(item.name, i)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        rect,
        startAngle,
        math.max(sweep - gapAngle, 0.02),
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.categories != categories ||
        oldDelegate.totalAmount != totalAmount;
  }
}
