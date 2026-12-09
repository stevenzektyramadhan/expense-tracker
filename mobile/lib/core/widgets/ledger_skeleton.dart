import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shape-matched skeleton placeholder block that respects reduced motion.
class LedgerSkeletonBox extends StatefulWidget {
  const LedgerSkeletonBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.radius = LedgerRadius.control,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<LedgerSkeletonBox> createState() => _LedgerSkeletonBoxState();
}

class _LedgerSkeletonBoxState extends State<LedgerSkeletonBox>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller?.dispose();
      _controller = null;
    } else {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1100),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final baseColor = p.surfaceSubtle;
    final highlightColor = p.border;

    if (_controller == null) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller!,
      builder: (context, _) {
        final color =
            Color.lerp(baseColor, highlightColor, _controller!.value * 0.45) ??
                baseColor;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Surface card container for grouped skeleton rows.
class LedgerSkeletonCard extends StatelessWidget {
  const LedgerSkeletonCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(LedgerSpacing.lg),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(LedgerRadius.card),
        border: Border.all(color: p.border),
      ),
      child: child,
    );
  }
}
