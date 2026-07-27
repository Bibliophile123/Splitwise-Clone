import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../core/theme.dart';

/// Premium frosted-glass card following Apple's liquid glass aesthetic.
///
/// Works in both light and dark mode — adapts glass surface colour,
/// border, and shimmer automatically. Place it on any background (solid
/// or gradient) for an elevated, translucent feel.
///
/// Use [GlassCard.interactive] to get a built-in scale press animation.
class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 18,
    this.blurSigma = 24, // increased blur for softer glass
    this.onTap,
    this.margin = EdgeInsets.zero,
    this.shadowOpacity = 0.06, // softer shadow
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blurSigma;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry margin;
  final double shadowOpacity;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scaleCtrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.965)
        .animate(CurvedAnimation(parent: _scaleCtrl, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _scaleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    // Reduce blur on Android for performance; iOS GPU handles it natively.
    final sigma = defaultTargetPlatform == TargetPlatform.iOS
        ? widget.blurSigma
        : widget.blurSigma * 0.5;

    final glassColor = AppColors.glass(context);
    final borderColor = AppColors.glassBorder(context);
    final shimmerColor = AppColors.glassShimmer(context);
    final shadowColor = isDark
        ? const Color(0xFF000000)
        : const Color(0xFF8A8A8A);

    Widget card = Container(
      margin: widget.margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        boxShadow: [
          BoxShadow(
            color: shadowColor.withValues(alpha: widget.shadowOpacity),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [shimmerColor, glassColor],
                stops: const [0.0, 0.4],
              ),
              border: Border.all(color: borderColor, width: 0.6),
            ),
            padding: widget.padding,
            child: widget.child,
          ),
        ),
      ),
    );

    if (widget.onTap == null) return card;

    return AnimatedBuilder(
      animation: _scale,
      builder: (_, child) => Transform.scale(scale: _scale.value, child: child),
      child: GestureDetector(
        onTapDown: (_) => _scaleCtrl.forward(),
        onTapUp: (_) {
          _scaleCtrl.reverse();
          widget.onTap?.call();
        },
        onTapCancel: () => _scaleCtrl.reverse(),
        child: card,
      ),
    );
  }
}
