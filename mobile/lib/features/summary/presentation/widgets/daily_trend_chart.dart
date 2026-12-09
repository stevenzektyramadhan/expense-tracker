import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../dashboard/domain/models.dart';

enum DailyTrendRange { month, sevenDays }

class DailyTrendPoint {
  const DailyTrendPoint({
    required this.date,
    required this.amount,
    required this.label,
  });

  final DateTime date;
  final int amount;
  final String label;
}

class DailyTrendChart extends StatefulWidget {
  const DailyTrendChart({
    super.key,
    required this.expenses,
    required this.monthKey,
    this.referenceNow,
  });

  final List<ExpenseModel> expenses;
  final String monthKey;
  final DateTime? referenceNow;

  @override
  State<DailyTrendChart> createState() => _DailyTrendChartState();
}

class _DailyTrendChartState extends State<DailyTrendChart> {
  DailyTrendRange _range = DailyTrendRange.month;

  List<DailyTrendPoint> _buildPoints() {
    final parts = widget.monthKey.split('-');
    final now = (widget.referenceNow ?? DateTime.now()).toLocal();
    final year = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? now.year;
    final month = int.tryParse(parts.length > 1 ? parts[1] : '') ?? now.month;

    if (_range == DailyTrendRange.sevenDays) {
      final isCurrentMonth = year == now.year && month == now.month;
      final lastDayOfMonth = DateTime(year, month + 1, 0).day;
      final anchorDay = isCurrentMonth ? now.day : lastDayOfMonth;
      final anchor = DateTime(year, month, anchorDay);
      final totalsByDay = <String, int>{};

      for (final e in widget.expenses) {
        if (e.amount <= 0) continue;
        final d = e.date.toLocal();
        final key = '${d.year}-${d.month}-${d.day}';
        totalsByDay[key] = (totalsByDay[key] ?? 0) + e.amount;
      }

      const weekdayShort = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
      return List.generate(7, (index) {
        final day = anchor.subtract(Duration(days: 6 - index));
        final key = '${day.year}-${day.month}-${day.day}';
        return DailyTrendPoint(
          date: day,
          amount: totalsByDay[key] ?? 0,
          label: weekdayShort[(day.weekday - 1).clamp(0, 6)],
        );
      });
    }

    final daysInMonth = DateTime(year, month + 1, 0).day;
    final isCurrentMonth = year == now.year && month == now.month;
    final maxDay = isCurrentMonth ? math.max(now.day, 1) : daysInMonth;
    final totalsByDayNum = <int, int>{};

    for (final e in widget.expenses) {
      if (e.amount <= 0) continue;
      final d = e.date.toLocal();
      if (d.year == year && d.month == month) {
        totalsByDayNum[d.day] = (totalsByDayNum[d.day] ?? 0) + e.amount;
      }
    }

    return List.generate(maxDay, (index) {
      final dayNum = index + 1;
      return DailyTrendPoint(
        date: DateTime(year, month, dayNum),
        amount: totalsByDayNum[dayNum] ?? 0,
        label: '$dayNum',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final points = _buildPoints();
    final hasAnySpend = points.any((pt) => pt.amount > 0);
    final peakPoint = hasAnySpend
        ? points.reduce((a, b) => a.amount >= b.amount ? a : b)
        : null;

    return Container(
      padding: const EdgeInsets.all(18),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tren Harian',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      peakPoint != null
                          ? 'Puncak tgl ${peakPoint.date.day}: ${formatRupiah(peakPoint.amount)}'
                          : 'Pergerakan pengeluaran harian',
                      style: AppTheme.tabularNumber.copyWith(
                        fontSize: 12,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _RangePill(
                      label: 'Bulan',
                      selected: _range == DailyTrendRange.month,
                      onTap: () =>
                          setState(() => _range = DailyTrendRange.month),
                    ),
                    _RangePill(
                      label: '7 Hari',
                      selected: _range == DailyTrendRange.sevenDays,
                      onTap: () =>
                          setState(() => _range = DailyTrendRange.sevenDays),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!hasAnySpend)
            SizedBox(
              height: 120,
              child: Center(
                child: Text(
                  'Belum ada tren pengeluaran di periode ini.',
                  style: TextStyle(color: p.textMuted, fontSize: 12.5),
                ),
              ),
            )
          else
            SizedBox(
              height: 170,
              child: CustomPaint(
                painter: _DailyTrendPainter(
                  points: points,
                  lineColor: p.primary,
                  peakColor: p.brandWarm,
                  onPeakColor: p.onBrandWarm,
                  gridColor: p.border,
                  labelColor: p.textMuted,
                  surfaceColor: p.surface,
                ),
                child: const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }
}

class _RangePill extends StatelessWidget {
  const _RangePill({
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
        constraints: const BoxConstraints(minHeight: 36),
        child: AnimatedContainer(
          duration: LedgerMotion.duration(context, 160),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? p.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(LedgerRadius.pill),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: selected ? p.onPrimary : p.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _DailyTrendPainter extends CustomPainter {
  _DailyTrendPainter({
    required this.points,
    required this.lineColor,
    required this.peakColor,
    required this.onPeakColor,
    required this.gridColor,
    required this.labelColor,
    required this.surfaceColor,
  });

  final List<DailyTrendPoint> points;
  final Color lineColor;
  final Color peakColor;
  final Color onPeakColor;
  final Color gridColor;
  final Color labelColor;
  final Color surfaceColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const leftPad = 42.0;
    const rightPad = 14.0;
    const topPad = 24.0;
    const bottomPad = 24.0;

    final chartWidth = math.max(size.width - leftPad - rightPad, 10.0);
    final chartHeight = math.max(size.height - topPad - bottomPad, 10.0);

    final maxAmount = points.fold<int>(0, (m, pt) => math.max(m, pt.amount));
    final yMax = maxAmount <= 0 ? 100000.0 : (maxAmount * 1.18);

    // Draw horizontal gridlines + Y-axis labels
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.7)
      ..strokeWidth = 1;

    for (var i = 0; i <= 2; i++) {
      final ratio = i / 2;
      final y = topPad + chartHeight * (1 - ratio);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartWidth, y),
        gridPaint,
      );

      final val = (yMax * ratio).round();
      final label = i == 0 ? '0' : formatCompactRupiah(val);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: labelColor,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftPad - 6);
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height / 2));
    }

    // Compute coordinates
    final coords = <Offset>[];
    final divisor = points.length > 1 ? points.length - 1 : 1;
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? leftPad + chartWidth / 2
          : leftPad + (i / divisor) * chartWidth;
      final normalized = (points[i].amount / yMax).clamp(0.0, 1.0);
      final y = topPad + chartHeight * (1 - normalized);
      coords.add(Offset(x, y));
    }

    // Smooth cubic bezier path
    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 0; i < coords.length - 1; i++) {
      final p0 = coords[i];
      final p1 = coords[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    // Fill area under curve
    final fillPath = Path.from(linePath)
      ..lineTo(coords.last.dx, topPad + chartHeight)
      ..lineTo(coords.first.dx, topPad + chartHeight)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.24),
          lineColor.withValues(alpha: 0.01),
        ],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartWidth, chartHeight));
    canvas.drawPath(fillPath, fillPaint);

    // Stroke curve
    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    // Find peak index
    var peakIdx = 0;
    for (var i = 1; i < points.length; i++) {
      if (points[i].amount > points[peakIdx].amount) {
        peakIdx = i;
      }
    }

    // Draw subtle dots for sparse series & highlight peak
    if (points.length <= 12) {
      final dotPaint = Paint()..color = lineColor;
      final dotBorder = Paint()..color = surfaceColor;
      for (var i = 0; i < coords.length; i++) {
        if (i == peakIdx) continue;
        canvas.drawCircle(coords[i], 3.8, dotBorder);
        canvas.drawCircle(coords[i], 2.5, dotPaint);
      }
    }

    final peakCoord = coords[peakIdx];
    final peakAmount = points[peakIdx].amount;
    if (peakAmount > 0) {
      canvas.drawCircle(peakCoord, 6.0, Paint()..color = surfaceColor);
      canvas.drawCircle(peakCoord, 4.2, Paint()..color = peakColor);

      final pillText = formatCompactRupiah(peakAmount);
      final tp = TextPainter(
        text: TextSpan(
          text: pillText,
          style: TextStyle(
            color: onPeakColor,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final pillW = tp.width + 12;
      final pillH = tp.height + 6;
      final pillX = (peakCoord.dx - pillW / 2)
          .clamp(leftPad, leftPad + chartWidth - pillW);
      final pillY = math.max(2.0, peakCoord.dy - pillH - 8);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pillX, pillY, pillW, pillH),
        const Radius.circular(999),
      );
      canvas.drawRRect(rrect, Paint()..color = peakColor);
      tp.paint(canvas, Offset(pillX + 6, pillY + 3));
    }

    // Draw X-axis labels
    final xIndices = <int>{};
    if (points.length <= 7) {
      for (var i = 0; i < points.length; i++) {
        xIndices.add(i);
      }
    } else {
      const steps = 4;
      for (var s = 0; s <= steps; s++) {
        xIndices.add(((points.length - 1) * (s / steps)).round());
      }
    }

    for (final idx in xIndices) {
      final tp = TextPainter(
        text: TextSpan(
          text: points[idx].label,
          style: TextStyle(
            color: labelColor,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (coords[idx].dx - tp.width / 2)
          .clamp(leftPad - 4, leftPad + chartWidth - tp.width + 4);
      tp.paint(canvas, Offset(x, topPad + chartHeight + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _DailyTrendPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.peakColor != peakColor ||
        oldDelegate.onPeakColor != onPeakColor ||
        oldDelegate.gridColor != gridColor;
  }
}
