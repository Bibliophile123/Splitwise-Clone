import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/haptics.dart';

import '../services/auth_service.dart';
import '../services/supabase_service.dart';
import '../widgets/widgets.dart';

class AppCurrency {
  final String code;
  final String name;
  final String flag;
  const AppCurrency(this.code, this.name, this.flag);

  static const supportedCurrencies = [
    AppCurrency('PKR', 'Pakistani Rupee', '🇵🇰'),
    AppCurrency('USD', 'US Dollar', '🇺🇸'),
    AppCurrency('EUR', 'Euro', '🇪🇺'),
    AppCurrency('GBP', 'British Pound', '🇬🇧'),
    AppCurrency('INR', 'Indian Rupee', '🇮🇳'),
    AppCurrency('AUD', 'Australian Dollar', '🇦🇺'),
    AppCurrency('CAD', 'Canadian Dollar', '🇨🇦'),
  ];
}

// ── Currency Screen ────────────────────────────────────────────────────────
class CurrencyScreen extends StatefulWidget {
  const CurrencyScreen({super.key});

  @override
  State<CurrencyScreen> createState() => _CurrencyScreenState();
}

class _CurrencyScreenState extends State<CurrencyScreen> {
  String _selected = 'PKR';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _selected = prefs.getString('default_currency') ?? 'PKR';
    });
  }

  Future<void> _setCurrency(String code) async {
    AppHaptics.selection();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('default_currency', code);
    setState(() => _selected = code);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Currency'),
        previousPageTitle: 'Account',
      ),
      child: SafeArea(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: AppCurrency.supportedCurrencies.length,
              itemBuilder: (context, index) {
                final c = AppCurrency.supportedCurrencies[index];
                final isSelected = c.code == _selected;
                return GestureDetector(
                  onTap: () => _setCurrency(c.code),
                  child: GlassCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    borderRadius: 16,
                    child: Row(
                      children: [
                        Text(
                          c.flag,
                          style: const TextStyle(fontSize: 24),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.code, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                              const SizedBox(height: 2),
                              Text(c.name, style: TextStyle(color: CupertinoColors.secondaryLabel.resolveFrom(context), fontSize: 13)),
                            ],
                          ),
                        ),
                        if (isSelected)
                          const Icon(CupertinoIcons.checkmark_alt, color: CupertinoColors.activeBlue, size: 24),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
    );
  }
}

// ── Notifications Screen ───────────────────────────────────────────────────
class NotificationsSettingsScreen extends StatefulWidget {
  const NotificationsSettingsScreen({super.key});

  @override
  State<NotificationsSettingsScreen> createState() => _NotificationsSettingsScreenState();
}

class _NotificationsSettingsScreenState extends State<NotificationsSettingsScreen> {
  bool _push = true;
  bool _email = false;
  bool _weekly = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _push = prefs.getBool('notif_push') ?? true;
      _email = prefs.getBool('notif_email') ?? false;
      _weekly = prefs.getBool('notif_weekly') ?? true;
    });
  }

  Future<void> _save(String key, bool value) async {
    AppHaptics.light();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    
    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Notifications'),
        previousPageTitle: 'Account',
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: GlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildToggle('Push Notifications', 'Alerts on your device', _push, (v) {
                  setState(() => _push = v);
                  _save('notif_push', v);
                }),
                _Divider(),
                _buildToggle('Email Notifications', 'Important updates via email', _email, (v) {
                  setState(() => _email = v);
                  _save('notif_email', v);
                }),
                _Divider(),
                _buildToggle('Weekly Summary', 'A summary of your balances', _weekly, (v) {
                  setState(() => _weekly = v);
                  _save('notif_weekly', v);
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToggle(String title, String subtitle, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: CupertinoColors.secondaryLabel.resolveFrom(context), fontSize: 13)),
              ],
            ),
          ),
          CupertinoSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

// ── Static Text Screens ────────────────────────────────────────────────────
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Privacy Policy'),
        previousPageTitle: 'Account',
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: GlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(20),
            child: const Text(
              'Your privacy is very important to us.\n\n'
              'SplitBot stores your expense data securely and only shares it with the groups you explicitly join. '
              'We never sell your data to third parties.\n\n'
              'For any questions regarding your data, please contact our privacy team.',
              style: TextStyle(fontSize: 16, height: 1.5),
            ),
        ),
      ),
      ),
    );
  }
}

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Help & Support'),
        previousPageTitle: 'Account',
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(CupertinoIcons.chat_bubble_2_fill, size: 48, color: CupertinoColors.activeBlue),
                const SizedBox(height: 16),
                const Text(
                  'Need Help?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  'Reach out to our support team anytime.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: CupertinoColors.secondaryLabel.resolveFrom(context), fontSize: 16),
                ),
                const SizedBox(height: 24),
                CupertinoButton.filled(
                  child: const Text('Contact Us'),
                  onPressed: () {
                    AppHaptics.light();
                    showCupertinoDialog(
                      context: context,
                      builder: (context) => CupertinoAlertDialog(
                        title: const Text('Contact Support'),
                        content: const Text('Email us at support@splitbot.app'),
                        actions: [
                          CupertinoDialogAction(child: const Text('OK'), onPressed: () => Navigator.pop(context))
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
        ),
      ),
      ),
    );
  }
}

class GeneralSettingsScreen extends StatelessWidget {
  const GeneralSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Settings'),
        previousPageTitle: 'Account',
      ),
      child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      onPressed: () {
                        AppHaptics.light();
                        Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const EditProfileScreen()));
                      },
                      child: const Text('Edit Profile'),
                    ),
                    _Divider(),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      onPressed: () {
                        AppHaptics.light();
                        Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const ChangePasswordScreen()));
                      },
                      child: const Text('Change Password'),
                    ),
                    _Divider(),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      onPressed: () {
                        AppHaptics.light();
                        Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const TwoFactorAuthScreen()));
                      },
                      child: const Text('Two-Factor Authentication', style: TextStyle(color: CupertinoColors.systemGrey)),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 0.5,
      margin: const EdgeInsets.symmetric(vertical: 8),
      color: CupertinoColors.separator.resolveFrom(context),
    );
  }
}

// ── Edit Profile Screen ───────────────────────────────────────────────────
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _nameController = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = AuthService.displayName ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    setState(() => _saving = true);
    try {
      final user = AuthService.currentUser;
      if (user != null) {
        await SupabaseService.client.from('users').update({
          'display_name': name,
        }).eq('id', user.id);
        
        await SupabaseService.client.auth.updateUser(
          UserAttributes(data: {'display_name': name}),
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        showCupertinoDialog(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Update failed'),
            content: Text(e.toString()),
            actions: [
              CupertinoDialogAction(child: const Text('OK'), onPressed: () => Navigator.pop(context))
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Edit Profile'),
        previousPageTitle: 'Settings',
        trailing: _saving
            ? const CupertinoActivityIndicator()
            : CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: _save,
                child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
      ),
      child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Display Name', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 8),
                    CupertinoTextField(
                      controller: _nameController,
                      placeholder: 'Your Name',
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CupertinoColors.tertiarySystemBackground.resolveFrom(context).withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CupertinoColors.separator.resolveFrom(context)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

// ── Change Password Screen ─────────────────────────────────────────────────
class ChangePasswordScreen extends StatelessWidget {
  const ChangePasswordScreen({super.key});

  void _onSave(BuildContext context) {
    AppHaptics.light();
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Managed by Google'),
        content: const Text('Your SplitBot account is connected via Google Sign-In. Please update your password in your Google Account settings.'),
        actions: [
          CupertinoDialogAction(child: const Text('OK'), onPressed: () => Navigator.pop(context))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Change Password'),
        previousPageTitle: 'Settings',
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => _onSave(context),
          child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
      child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Current Password', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 8),
                    CupertinoTextField(
                      obscureText: true,
                      placeholder: '••••••••',
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CupertinoColors.tertiarySystemBackground.resolveFrom(context).withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CupertinoColors.separator.resolveFrom(context)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('New Password', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 8),
                    CupertinoTextField(
                      obscureText: true,
                      placeholder: '••••••••',
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CupertinoColors.tertiarySystemBackground.resolveFrom(context).withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CupertinoColors.separator.resolveFrom(context)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Confirm New Password', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 8),
                    CupertinoTextField(
                      obscureText: true,
                      placeholder: '••••••••',
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CupertinoColors.tertiarySystemBackground.resolveFrom(context).withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CupertinoColors.separator.resolveFrom(context)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

// ── Two Factor Auth Screen ─────────────────────────────────────────────────
class TwoFactorAuthScreen extends StatefulWidget {
  const TwoFactorAuthScreen({super.key});

  @override
  State<TwoFactorAuthScreen> createState() => _TwoFactorAuthScreenState();
}

class _TwoFactorAuthScreenState extends State<TwoFactorAuthScreen> {
  bool _enabled = false;

  void _onToggle(bool value) {
    AppHaptics.light();
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Managed by Google'),
        content: const Text('Your SplitBot account is connected via Google Sign-In. Two-factor authentication is handled by your Google Account security settings.'),
        actions: [
          CupertinoDialogAction(child: const Text('OK'), onPressed: () {
            Navigator.pop(context);
            setState(() => _enabled = false);
          })
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Two-Factor Auth'),
        previousPageTitle: 'Settings',
      ),
      child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Enable 2FA', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                              const SizedBox(height: 2),
                              Text('Add an extra layer of security to your account.', style: TextStyle(color: CupertinoColors.secondaryLabel.resolveFrom(context), fontSize: 13)),
                            ],
                          ),
                        ),
                        CupertinoSwitch(value: _enabled, onChanged: _onToggle),
                      ],
                    ),
                    if (_enabled) ...[
                      const SizedBox(height: 24),
                      Container(
                        height: 0.5,
                        color: CupertinoColors.separator.resolveFrom(context),
                      ),
                      const SizedBox(height: 16),
                      const Text('Authenticator App', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text('Use an app like Google Authenticator or Authy to generate verification codes.', style: TextStyle(color: CupertinoColors.secondaryLabel.resolveFrom(context), fontSize: 13)),
                      const SizedBox(height: 16),
                      CupertinoButton.filled(
                        child: const Text('Set Up App'),
                        onPressed: () {},
                      ),
                    ]
                  ],
                ),
              ),
            ),
          ),
    );
  }
}
