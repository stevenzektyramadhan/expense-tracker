import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Branded `kiteCatat` title matching the Calm Ledger web/mobile header.
class BrandTitle extends StatelessWidget {
  const BrandTitle({super.key, this.fontSize = 22});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return RichText(
      text: TextSpan(
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        children: [
          TextSpan(
            text: 'kite',
            style: TextStyle(color: p.brandWarm),
          ),
          TextSpan(
            text: 'Catat',
            style: TextStyle(color: p.primary),
          ),
        ],
      ),
    );
  }
}

class BrandBadge extends StatelessWidget {
  const BrandBadge({super.key, this.size = 68});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(LedgerRadius.card),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/images/kitecatat_logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}
