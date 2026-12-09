import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Soft tinted rounded badge displaying a category or income icon.
class CategoryIconBadge extends StatelessWidget {
  const CategoryIconBadge({
    super.key,
    required this.category,
    this.size = 40,
    this.iconSize = 20,
    this.radius = LedgerRadius.control,
  }) : _isIncome = false;

  const CategoryIconBadge.income({
    super.key,
    this.size = 40,
    this.iconSize = 20,
    this.radius = LedgerRadius.control,
  })  : category = 'Pemasukan',
        _isIncome = true;

  final String category;
  final double size;
  final double iconSize;
  final double radius;
  final bool _isIncome;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color iconColor;
    final Color bgColor;
    final IconData icon;

    if (_isIncome) {
      iconColor = p.incomeStrong;
      bgColor = p.incomeSoft;
      icon = Icons.south_west_rounded;
    } else {
      final baseColor = getCategoryColor(category, palette: p);
      iconColor = baseColor;
      bgColor = baseColor.withValues(alpha: isDark ? 0.22 : 0.14);
      icon = getCategoryIcon(category);
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: iconColor, size: iconSize),
    );
  }
}
