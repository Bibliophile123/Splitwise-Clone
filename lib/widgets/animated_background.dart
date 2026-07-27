import 'package:flutter/cupertino.dart';
import '../core/theme.dart';

/// A global wrapper that provides a smoothly animating gradient background
/// for the entire application, reacting elegantly to light/dark mode changes.
class AnimatedAppBackground extends StatelessWidget {
  const AnimatedAppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.pageGradient(context),
        ),
      ),
      child: child,
    );
  }
}
