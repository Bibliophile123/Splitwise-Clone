import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'push_service.dart';
import 'supabase_service.dart';
import 'user_service.dart';

/// Deep link Supabase redirects back to after the Google OAuth flow
/// on Android and iOS.
///
/// Registered in AndroidManifest.xml (intent-filter) and ios/Runner/Info.plist
/// (CFBundleURLTypes), and it must be added to the Supabase dashboard under
/// Auth -> URL Configuration -> Redirect URLs (see SETUP_AUTH_PUSH.md).
///
/// On **web** this is NOT used — the redirect URL is the current page origin
/// (e.g. `http://localhost:PORT/`), which must also be in the Supabase
/// Redirect URLs list.
const String kAuthRedirectUrl = 'splitbot://auth-callback';

/// Thin wrapper around Supabase Auth (GoTrue).
///
/// All methods assume [SupabaseService.init] has completed with real
/// credentials — the auth UI is only reachable when `Env.isConfigured` is
/// true (see the auth gate in `main.dart`).
///
/// **Google-only** (decided 2026-07-14 — email/password auth was removed;
/// see frontend/MEMORY.md). Sign-in uses the **web OAuth flow via deep
/// link** (`signInWithOAuth` -> external browser -> `splitbot://auth-callback`).
/// A future upgrade is native `google_sign_in` + `signInWithIdToken`, which
/// skips the browser round-trip — documented in SETUP_AUTH_PUSH.md, not
/// implemented yet.
abstract final class AuthService {
  static GoTrueClient? get _auth => SupabaseService.clientOrNull?.auth;

  /// The signed-in auth user, or null.
  static User? get currentUser => _auth?.currentUser;

  /// Current session, or null when signed out.
  static Session? get currentSession => _auth?.currentSession;

  /// Auth state stream (also emits the initial session on subscribe).
  static Stream<AuthState> get onAuthStateChange =>
      _auth?.onAuthStateChange ?? const Stream<AuthState>.empty();

  /// Display name from Google's `name`/`full_name` metadata claims.
  static String? get displayName {
    final meta = currentUser?.userMetadata;
    if (meta == null) return null;
    for (final key in ['display_name', 'full_name', 'name']) {
      final value = meta[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  /// Google sign-in via the Supabase-hosted web OAuth flow.
  ///
  /// On **mobile** (Android/iOS): opens the external browser; Supabase
  /// redirects back to [kAuthRedirectUrl], which `supabase_flutter` picks up
  /// via `app_links` and turns into a session + `signedIn` auth event.
  ///
  /// On **web**: passes `redirectTo: null` so `supabase_flutter` uses the
  /// current page URL automatically. Supabase redirects back to the same
  /// page with the session tokens in the URL fragment, which the SDK picks
  /// up and fires an `onAuthStateChange` event for. The web redirect URL
  /// (e.g. `http://localhost:PORT/`) must be added to the Supabase dashboard
  /// under Auth → URL Configuration → Redirect URLs.
  ///
  /// Returns true if the browser launch succeeded (NOT that sign-in completed
  /// — completion arrives asynchronously via [onAuthStateChange]).
  static Future<bool> signInWithGoogle() {
    final auth = _auth;
    if (auth == null) return Future.value(false);
    return auth.signInWithOAuth(
      OAuthProvider.google,
      // On web, passing null lets supabase_flutter redirect back to the
      // current page URL automatically (it reads window.location.origin).
      // On mobile, use the custom scheme deep link.
      redirectTo: kIsWeb ? null : kAuthRedirectUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  /// Signs out. Removes this device's FCM token row first (while the JWT is
  /// still valid — RLS would reject the delete after sign-out).
  static Future<void> signOut() async {
    final auth = _auth;
    if (auth == null) return;
    await PushService.unregisterCurrentToken();
    await auth.signOut();
    UserService.clearCache();
  }
}
