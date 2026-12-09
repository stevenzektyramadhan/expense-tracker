import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/app_theme.dart';
import 'brand_logo.dart';

/// Split-header scaffold inspired by editorial fintech auth cards:
/// a Deep Forest Teal curved header paired with a floating card on Warm Parchment.
class AuthSplitScaffold extends ConsumerWidget {
  const AuthSplitScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.showBackButton = false,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final bool showBackButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.ledger;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: p.canvas,
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [p.heroStart, p.heroEnd],
                ),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(LedgerRadius.sheet + 8),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    LedgerSpacing.lg,
                    LedgerSpacing.sm,
                    LedgerSpacing.lg,
                    54,
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (showBackButton)
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: IconButton.styleFrom(
                                backgroundColor:
                                    p.onHero.withValues(alpha: 0.14),
                                foregroundColor: p.onHero,
                              ),
                              icon: const Icon(Icons.arrow_back_rounded),
                            )
                          else
                            const SizedBox(width: 48, height: 48),
                          IconButton(
                            onPressed: () => ref
                                .read(themeModeProvider.notifier)
                                .toggleForBrightness(
                                  Theme.of(context).brightness,
                                ),
                            tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  p.onHero.withValues(alpha: 0.14),
                              foregroundColor: p.onHero,
                            ),
                            icon: Icon(
                              isDark
                                  ? Icons.light_mode_outlined
                                  : Icons.dark_mode_outlined,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const BrandBadge(size: 62),
                      const SizedBox(height: LedgerSpacing.md),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          color: p.onHero,
                        ),
                      ),
                      const SizedBox(height: LedgerSpacing.xs),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: p.onHeroMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -30),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: LedgerSpacing.xl,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Container(
                    padding: const EdgeInsets.all(LedgerSpacing.xl + 2),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(LedgerRadius.sheet),
                      border: Border.all(color: p.border),
                      boxShadow: isDark
                          ? null
                          : [
                              BoxShadow(
                                color: p.shadow,
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
