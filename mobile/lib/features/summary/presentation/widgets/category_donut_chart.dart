import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../dashboard/domain/models.dart';

Color getSummaryChartColor(BuildContext context, String category, int index) {
  final p = context.ledger;
  if (defaultExpenseCategories.contains(category)) {
    return p.categoryColor(category);
  }
  return p.chartColors[index % p.chartColors.length];
}

class CategoryDonutChart extends StatelessWidget {
  const CategoryDonutChart({
    super.key,
    required this.categories,
    required this.totalAmount,
    this.size = 210,
    this.strokeWidth = 34,
  });

  final List<CategorySummaryItem> categories;
  final int totalAmount;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final isCompact = size <= 150;

    if (categories.isEmpty || totalAmount <= 0) {
      return Container(
        width: isCompact ? size : 190,
        height: isCompact ? size : 190,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: p.surfaceSubtle,
        ),
        alignment: Alignment.center,
        child: Text(
          'Tidak ada data',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textMuted, fontSize: isCompact ? 11 : 13),
        ),
      );
    }

    final segmentColors = List<Color>.generate(
      categories.length,
      (i) => getSummaryChartColor(context, categories[i].name, i),
    );

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _DonutChartPainter(
              categories: categories,
              colors: segmentColors,
              totalAmount: totalAmount,
              strokeWidth: strokeWidth,
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: strokeWidth * 0.7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Total',
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: isCompact ? 11 : 12,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatRupiah(totalAmount),
                    style: AppTheme.tabularNumber.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: isCompact ? 12 : 14,
                      color: p.text,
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

class _DonutChartPainter extends CustomPainter {
  _DonutChartPainter({
    required this.categories,
    required this.colors,
    required this.totalAmount,
    required this.strokeWidth,
  });

  final List<CategorySummaryItem> categories;
  final List<Color> colors;
  final int totalAmount;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    var startAngle = -math.pi / 2;
    final gapAngle = categories.length > 1 ? 0.03 : 0.0;

    for (var i = 0; i < categories.length; i++) {
      final item = categories[i];
      if (item.amount <= 0) continue;

      final sweep = (item.amount / totalAmount) * (2 * math.pi);
      final paint = Paint()
        ..color = colors[i]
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
        oldDelegate.colors != colors ||
        oldDelegate.totalAmount != totalAmount ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
