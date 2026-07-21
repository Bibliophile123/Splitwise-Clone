import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Global theme notifier — access it from anywhere without BuildContext.
///
/// Persists the user's light/dark preference to [SharedPreferences] under the
/// key `'sb_brightness'`. Defaults to [Brightness.dark] on first run.
final themeNotifier = ThemeNotifier();

class ThemeNotifier extends ValueNotifier<Brightness> {
  ThemeNotifier() : super(Brightness.dark) {
    _load();
  }

  static const _prefKey = 'sb_brightness';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_prefKey);
    final b = stored == 'light' ? Brightness.light : Brightness.dark;
    if (b != value) value = b;
  }

  /// Toggles between light and dark and persists the new choice.
  Future<void> toggle() async {
    value = value == Brightness.dark ? Brightness.light : Brightness.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, value == Brightness.dark ? 'dark' : 'light');
  }

  bool get isDark => value == Brightness.dark;
}
