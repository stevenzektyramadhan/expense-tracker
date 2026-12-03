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
          fontWeight: FontWeight.w800,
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
  const BrandBadge({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.primary.withValues(alpha: 0.2)),
      ),
      child: Icon(
        Icons.account_balance_wallet_rounded,
        color: p.primaryStrong,
        size: size * 0.5,
      ),
    );
  }
}
