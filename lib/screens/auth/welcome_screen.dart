import 'package:flutter/cupertino.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../core/theme_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/widgets.dart';

/// Premium onboarding / landing screen for signed-out users.
///
/// Design highlights:
/// - Adaptive gradient background (dark-mode by default → system-override via
///   [themeNotifier]).
/// - Staggered entrance animations: app icon → title/tagline → sign-in button.
/// - Glass-morphism card around the sign-in CTA.
/// - Standard [GoogleSignInButton] branding.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  bool _googleInFlight = false;
  String? _error;

  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  // Icon block: 0–35 %
  late final Animation<double> _iconOpacity = _curved(0.00, 0.35);
  late final Animation<Offset> _iconSlide = _slideY(0.00, 0.35, 0.18);

  // Title + tagline: 28–65 %
  late final Animation<double> _titleOpacity = _curved(0.28, 0.65);
  late final Animation<Offset> _titleSlide = _slideY(0.28, 0.65, 0.14);

  // Button card: 55–100 %
  late final Animation<double> _btnOpacity = _curved(0.55, 1.00);
  late final Animation<Offset> _btnSlide = _slideY(0.55, 1.00, 0.10);

  Animation<double> _curved(double start, double end) =>
      Tween<double>(begin: 0, end: 1).animate(
        CurvedAnimation(
          parent: _ctrl,
          curve: Interval(start, end, curve: Curves.easeOut),
        ),
      );

  Animation<Offset> _slideY(double start, double end, double from) =>
      Tween<Offset>(begin: Offset(0, from), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _ctrl,
          curve: Interval(start, end, curve: Curves.easeOut),
        ),
      );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _continueWithGoogle() async {
    AppHaptics.light();
    setState(() {
      _googleInFlight = true;
      _error = null;
    });
    try {
      await AuthService.signInWithGoogle();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Couldn\u2019t open Google sign-in. Try again.');
      }
    } finally {
      if (mounted) setState(() => _googleInFlight = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = themeNotifier.isDark;

    // Gradient adapts to current theme
    final gradColors = isDark
        ? const [Color(0xFF050505), Color(0xFF0C1F18), Color(0xFF081420)]
        : const [Color(0xFFF0F6F2), Color(0xFFE6F0FB), Color(0xFFF5F5F5)];

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Gradient background ──────────────────────────────────────────
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradColors,
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),

          // ── Subtle glow accents (decorative circles) ─────────────────────
          Positioned(
            top: -120,
            right: -80,
            child: _GlowCircle(
              color: isDark
                  ? const Color(0x2230D158)
                  : const Color(0x1830D158),
              size: 360,
            ),
          ),
          Positioned(
            bottom: -80,
            left: -60,
            child: _GlowCircle(
              color: isDark
                  ? const Color(0x18007AFF)
                  : const Color(0x14007AFF),
              size: 280,
            ),
          ),

          // ── Main content ─────────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(flex: 3),

                  // App icon
                  FadeTransition(
                    opacity: _iconOpacity,
                    child: SlideTransition(
                      position: _iconSlide,
                      child: Center(
                        child: _AppIcon(),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Title + tagline
                  FadeTransition(
                    opacity: _titleOpacity,
                    child: SlideTransition(
                      position: _titleSlide,
                      child: Column(
                        children: [
                          Text(
                            'SplitBot',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1.0,
                              color: isDark
                                  ? CupertinoColors.white
                                  : CupertinoColors.black,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Split expenses with friends —\nright from WhatsApp.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.45,
                              color: isDark
                                  ? const Color(0xFF8E8E93)
                                  : const Color(0xFF6C6C70),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(flex: 4),

                  // Sign-in card
                  FadeTransition(
                    opacity: _btnOpacity,
                    child: SlideTransition(
                      position: _btnSlide,
                      child: GlassCard(
                        borderRadius: 24,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Get started',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: isDark
                                    ? const Color(0xFF8E8E93)
                                    : const Color(0xFF6C6C70),
                              ),
                            ),
                            const SizedBox(height: 14),
                            ErrorBanner(message: _error),
                            GoogleSignInButton(
                              onPressed: _continueWithGoogle,
                              isLoading: _googleInFlight,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Legal footnote
                  FadeTransition(
                    opacity: _btnOpacity,
                    child: Text(
                      'By continuing, you agree to our Terms and Privacy Policy.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? const Color(0xFF48484A)
                            : const Color(0xFFAEAEB2),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Private sub-widgets ────────────────────────────────────────────────────────

class _AppIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 110,
      height: 110,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.gradGreen.withValues(alpha: 0.35),
            blurRadius: 32,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Image.asset('assets/icon/app_icon.png', fit: BoxFit.cover),
      ),
    );
  }
}

/// Soft blurred gradient circle for background depth.
class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}
