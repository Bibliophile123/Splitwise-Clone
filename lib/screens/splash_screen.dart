import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';
import '../../core/theme_provider.dart';
import '../main_shell.dart';

/// Animated splash screen displayed once on cold launch.
///
/// Sequence:
///  0.2 s  — background + glow orbs are already visible
///  0–0.6s — logo scales in from 0.55 with spring + fade
///  0.3–0.7s — glow ring blooms
///  0.4–0.75s — app name slides up + fades
///  0.6–0.9s — tagline fades
///  0.9 s  — loading dots begin looping
///  2.5 s  — entire screen fades out → pushReplacement [AuthGate]
///
/// Auth state is checked via [AuthService.currentSession] at navigate time;
/// [AuthGate] then handles the stream-based changes (sign-in / sign-out).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // ── Controllers ─────────────────────────────────────────────────────────────
  late final AnimationController _entranceCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  late final AnimationController _dotsCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  late final AnimationController _exitCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  // ── Entrance animations ──────────────────────────────────────────────────────
  late final Animation<double> _logoScale = Tween<double>(
    begin: 0.55,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
    ),
  );

  late final Animation<double> _logoOpacity = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.0, 0.38, curve: Curves.easeOut),
    ),
  );

  late final Animation<double> _glowOpacity = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.28, 0.68, curve: Curves.easeOut),
    ),
  );

  late final Animation<double> _nameOpacity = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.38, 0.72, curve: Curves.easeOut),
    ),
  );

  late final Animation<Offset> _nameSlide = Tween<Offset>(
    begin: const Offset(0, 0.45),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.38, 0.72, curve: Curves.easeOut),
    ),
  );

  late final Animation<Offset> _logoSlide = Tween<Offset>(
    begin: const Offset(0, 0.25),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
    ),
  );

  late final Animation<double> _taglineOpacity = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.58, 0.90, curve: Curves.easeOut),
    ),
  );

  late final Animation<Offset> _taglineSlide = Tween<Offset>(
    begin: const Offset(0, 0.35),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.58, 0.90, curve: Curves.easeOut),
    ),
  );

  late final Animation<double> _exitOpacity = Tween<double>(
    begin: 1.0,
    end: 0.0,
  ).animate(
    CurvedAnimation(parent: _exitCtrl, curve: Curves.easeIn),
  );

  @override
  void initState() {
    super.initState();
    _runSequence();
  }

  Future<void> _runSequence() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;

    _entranceCtrl.forward();

    // Start loading dots slightly after logo settles
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    _dotsCtrl.repeat();

    // Ensure a minimum of ~2.5 s total display
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return;

    // Fade-out transition
    await _exitCtrl.forward();
    if (!mounted) return;

    // Navigate — AuthGate handles stream-based session changes from here on
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => const AuthGate(),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    _dotsCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = themeNotifier.isDark;

    return FadeTransition(
      opacity: _exitOpacity,
      child: CupertinoPageScaffold(
        backgroundColor: isDark ? CupertinoColors.systemBackground : CupertinoColors.systemGroupedBackground,
        child: SizedBox.expand(
          child: SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo + glow ring
                Stack(
                  alignment: Alignment.center,
                  children: [
                    FadeTransition(
                      opacity: _glowOpacity,
                      child: Container(
                        width: 190,
                        height: 190,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppColors.gradGreen.withValues(alpha: 0.28),
                              AppColors.gradGreen.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    ScaleTransition(
                      scale: _logoScale,
                      child: FadeTransition(
                        opacity: _logoOpacity,
                        child: SlideTransition(
                          position: _logoSlide,
                          child: _AppLogo(),
                        ),
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 32),

                // App name
                FadeTransition(
                  opacity: _nameOpacity,
                  child: SlideTransition(
                    position: _nameSlide,
                    child: Text(
                      'SplitBot',
                      style: TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                        color: isDark
                            ? CupertinoColors.white
                            : CupertinoColors.black,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // Tagline
                FadeTransition(
                  opacity: _taglineOpacity,
                  child: SlideTransition(
                    position: _taglineSlide,
                    child: Text(
                      'Split expenses, effortlessly.',
                      style: TextStyle(
                        fontSize: 16,
                        letterSpacing: 0.1,
                        color: isDark
                            ? const Color(0xFF8E8E93)
                            : const Color(0xFF6C6C70),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 60),

                // Animated loading dots
                _LoadingDots(
                  controller: _dotsCtrl,
                  color: isDark
                      ? const Color(0xFF30D158)
                      : const Color(0xFF25A244),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Private helpers ────────────────────────────────────────────────────────────

class _AppLogo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.gradGreen.withValues(alpha: 0.40),
            blurRadius: 36,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: 0.30),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Image.asset('assets/icon/app_icon.png', fit: BoxFit.cover),
      ),
    );
  }
}

/// Three dots that animate in a sine-wave sequence.
class _LoadingDots extends StatelessWidget {
  const _LoadingDots({required this.controller, required this.color});
  final AnimationController controller;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          _SineDot(controller: controller, index: i, color: color),
        ],
      ],
    );
  }
}

/// A single dot that pulses via a sine offset of its [index].
class _SineDot extends StatelessWidget {
  const _SineDot({
    required this.controller,
    required this.index,
    required this.color,
  });

  final AnimationController controller;
  final int index;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        // Phase offset: 0 → 0°, 1 → 120°, 2 → 240°
        final phase = (controller.value + index / 3.0) % 1.0;
        final sine = math.sin(phase * 2 * math.pi);
        // Map sine (-1…1) → scale (0.55…1.0) and opacity (0.35…1.0)
        final t = sine * 0.5 + 0.5; // 0…1
        final scale = 0.55 + t * 0.45;
        final opacity = 0.35 + t * 0.65;

        return Transform.scale(
          scale: scale,
          child: Opacity(
            opacity: opacity,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      },
    );
  }
}
