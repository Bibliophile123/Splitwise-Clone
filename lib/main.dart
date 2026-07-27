import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'core/env.dart';
import 'core/theme.dart';
import 'core/theme_provider.dart';
import 'main_shell.dart' show AuthGate; // re-export for deep_link_handler
import 'screens/not_configured_screen.dart';
import 'screens/splash_screen.dart';
import 'services/push_service.dart';
import 'services/supabase_service.dart';
import 'widgets/animated_background.dart';
import 'core/deep_link_handler.dart';

/// Root navigator key — allows notification-tap deep-linking from
/// [PushService] and [DeepLinkHandler] without requiring a BuildContext.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Lets deep-link handler switch tabs programmatically (e.g. jump to Friends
/// when a friend-request notification is tapped).
final homeTabController = CupertinoTabController();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait
  unawaited(
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]),
  );

  // Request max display refresh rate where available (120 Hz, 90 Hz…).
  try {
    const platform = MethodChannel('com.splitbot.splitbot/display');
    await platform.invokeMethod('setMaxRefreshRate');
  } catch (e) {
    debugPrint('High refresh rate not available: $e');
  }

  await SupabaseService.init();
  await PushService.init();

  PushService.onNotificationTap.listen(
    (data) => handleNotificationTap(data, rootNavigatorKey),
  );
  final initialNotification = PushService.initialNotificationData;
  if (initialNotification != null) {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => handleNotificationTap(initialNotification, rootNavigatorKey),
    );
  }

  runApp(const SplitBotApp());
}

/// Forces iOS bouncing scroll physics everywhere — including Android.
class _AppScrollBehavior extends CupertinoScrollBehavior {
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}

/// Root widget.
///
/// Listens to [themeNotifier] so the entire tree rebuilds when the user
/// toggles the light/dark theme from the Account tab.
///
/// On cold start the app goes through:
///   [SplashScreen] (2.5 s) → [AuthGate] → [HomeShell] or [WelcomeScreen]
class SplitBotApp extends StatelessWidget {
  const SplitBotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Brightness>(
      valueListenable: themeNotifier,
      builder: (context, brightness, _) {
        final theme =
            brightness == Brightness.dark ? AppTheme.dark : AppTheme.light;
        return CupertinoApp(
          debugShowCheckedModeBanner: false,
          title: 'SplitBot',
          navigatorKey: rootNavigatorKey,
          theme: theme,
          builder: (context, child) => AnimatedAppBackground(
            child: ScrollConfiguration(
              behavior: _AppScrollBehavior(),
              child: child!,
            ),
          ),
          // Cold-start → SplashScreen → AuthGate → WelcomeScreen or HomeShell
          home: Env.isConfigured
              ? const SplashScreen()
              : const NotConfiguredScreen(),
        );
      },
    );
  }
}
