import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState, Session;

import 'main.dart' show homeTabController;
import 'screens/account_screen.dart';
import 'screens/activity_screen.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/friends_screen.dart';
import 'screens/groups_screen.dart';
import 'screens/home_screen.dart';
import 'services/auth_service.dart';
import 'widgets/floating_nav_bar.dart';

// ── Auth Gate ──────────────────────────────────────────────────────────────────

/// Listens to Supabase auth-state changes and swaps between [WelcomeScreen]
/// and [HomeShell]. The splash screen navigates here after its sequence ends;
/// from this point on [AuthGate] owns the auth routing for the session lifetime.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _authSub;
  Session? _session;

  @override
  void initState() {
    super.initState();
    _session = AuthService.currentSession;
    _authSub = AuthService.onAuthStateChange.listen((state) {
      if (!mounted) return;
      setState(() => _session = state.session);
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _session == null ? const WelcomeScreen() : const HomeShell();
}

// ── Home Shell ─────────────────────────────────────────────────────────────────

/// Five-tab root shell for authenticated users.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = homeTabController.index;
    homeTabController.addListener(_onTabControllerChanged);
  }

  @override
  void dispose() {
    homeTabController.removeListener(_onTabControllerChanged);
    super.dispose();
  }

  void _onTabControllerChanged() {
    if (homeTabController.index != _currentIndex) {
      setState(() => _currentIndex = homeTabController.index);
    }
  }

  void _onTabTapped(int index) {
    homeTabController.index = index;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Tab content
        IndexedStack(
          index: _currentIndex,
          children: [
            CupertinoTabView(builder: (_) => const HomeScreen()),
            CupertinoTabView(builder: (_) => const GroupsScreen()),
            CupertinoTabView(builder: (_) => const FriendsScreen()),
            CupertinoTabView(builder: (_) => const ActivityScreen()),
            CupertinoTabView(builder: (_) => const AccountScreen()),
          ],
        ),
        // Floating bottom navigation bar
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: FloatingNavBar(
            currentIndex: _currentIndex,
            onTap: _onTabTapped,
          ),
        ),
      ],
    );
  }
}
