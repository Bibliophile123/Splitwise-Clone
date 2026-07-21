import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../core/theme_provider.dart';
import '../services/auth_service.dart';
import '../services/avatar_service.dart';
import '../services/supabase_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';
import 'account_settings_screens.dart';

/// Account tab: the signed-in user's identity, avatar upload, theme toggle,
/// and sign-out. Settings-style premium layout with glass card profile header.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _signingOut = false;
  bool _uploadingAvatar = false;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    final userId = await UserService.currentPublicUserId();
    if (userId == null) return;
    try {
      final row = await SupabaseService.client
          .from('users')
          .select('avatar_url')
          .eq('id', userId)
          .maybeSingle();
      if (mounted) setState(() => _avatarUrl = row?['avatar_url'] as String?);
    } catch (_) {
      // Avatar is decorative — silently keep the placeholder on failure.
    }
  }

  Future<void> _pickAvatar() async {
    AppHaptics.light();
    final source = await showCupertinoModalPopup<ImageSource>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        actions: [
          CupertinoActionSheetAction(
            onPressed: () =>
                Navigator.of(context).pop(ImageSource.camera),
            child: const Text('Take Photo'),
          ),
          CupertinoActionSheetAction(
            onPressed: () =>
                Navigator.of(context).pop(ImageSource.gallery),
            child: const Text('Choose from Library'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (source == null) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await picked.readAsBytes();
      final ext =
          picked.name.contains('.') ? picked.name.split('.').last : 'jpg';
      final url = await AvatarService.upload(
        bytes: Uint8List.fromList(bytes),
        extension: ext,
      );
      if (mounted) setState(() => _avatarUrl = url);
    } catch (e) {
      if (mounted) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Couldn\u2019t update photo'),
            content: Text('$e'),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _confirmSignOut() async {
    AppHaptics.light();
    final confirmed = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Sign out of SplitBot?'),
        message: const Text(
          'Your groups and balances stay safe — you can log back in anytime.',
        ),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    AppHaptics.medium();
    setState(() => _signingOut = true);
    try {
      await AuthService.signOut();
    } catch (_) {
      if (mounted) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Sign-out failed'),
            content: const Text('Check your connection and try again.'),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentUser;
    final displayName = AuthService.displayName ?? '\u2014';
    final email = user?.email ?? '\u2014';
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      child: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: AccountAppBar(
                  safeTop: MediaQuery.of(context).padding.top,
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      // ── Profile header card ──────────────────────────────
                      GlassCard(
                        borderRadius: 24,
                        padding: const EdgeInsets.symmetric(
                            vertical: 28, horizontal: 20),
                        child: Column(
                          children: [
                            // Avatar with camera badge
                            GestureDetector(
                              onTap: _uploadingAvatar ? null : _pickAvatar,
                              child: Stack(
                                alignment: Alignment.bottomRight,
                                children: [
                                  _uploadingAvatar
                                      ? const SizedBox(
                                          width: 96,
                                          height: 96,
                                          child: Center(
                                            child:
                                                CupertinoActivityIndicator(),
                                          ),
                                        )
                                      : UserAvatar(
                                          url: _avatarUrl,
                                          size: 96,
                                          ring: true,
                                          fallbackIcon: CupertinoIcons
                                              .person_crop_circle_fill,
                                        ),
                                  Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: CupertinoColors.activeBlue
                                          .resolveFrom(context),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color:
                                            CupertinoColors.systemBackground
                                                .resolveFrom(context),
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      CupertinoIcons.camera_fill,
                                      size: 14,
                                      color: CupertinoColors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Display name
                            Text(
                              displayName,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: CupertinoColors.label.resolveFrom(context),
                              ),
                            ),
                            const SizedBox(height: 4),

                            // Email
                            Text(
                              email,
                              style: TextStyle(
                                fontSize: 14,
                                color: CupertinoColors.secondaryLabel
                                    .resolveFrom(context),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ── Preferences card ──────────────────────────────────
                      GlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        child: Column(
                          children: [
                            _SettingsRow(
                              icon: CupertinoIcons.settings,
                              iconColor: CupertinoColors.systemGrey.resolveFrom(context),
                              label: 'Settings',
                              trailing: Icon(CupertinoIcons.chevron_forward, size: 18, color: CupertinoColors.tertiaryLabel.resolveFrom(context)),
                              onTap: () {
                                AppHaptics.light();
                                Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const GeneralSettingsScreen()));
                              },
                            ),
                            _Divider(),
                            _SettingsRow(
                              icon: CupertinoIcons.money_dollar_circle_fill,
                              iconColor: CupertinoColors.systemGreen.resolveFrom(context),
                              label: 'Currency',
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Change', style: TextStyle(color: CupertinoColors.secondaryLabel.resolveFrom(context), fontSize: 15)),
                                  const SizedBox(width: 4),
                                  Icon(CupertinoIcons.chevron_forward, size: 18, color: CupertinoColors.tertiaryLabel.resolveFrom(context)),
                                ],
                              ),
                              onTap: () {
                                AppHaptics.light();
                                Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const CurrencyScreen()));
                              },
                            ),
                            _Divider(),
                            _SettingsRow(
                              icon: CupertinoIcons.bell_fill,
                              iconColor: CupertinoColors.systemRed.resolveFrom(context),
                              label: 'Notifications',
                              trailing: Icon(CupertinoIcons.chevron_forward, size: 18, color: CupertinoColors.tertiaryLabel.resolveFrom(context)),
                              onTap: () {
                                AppHaptics.light();
                                Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const NotificationsSettingsScreen()));
                              },
                            ),
                            _Divider(),
                            _SettingsRow(
                              icon: isDark
                                  ? CupertinoIcons.moon_fill
                                  : CupertinoIcons.sun_max_fill,
                              iconColor: isDark
                                  ? const Color(0xFF5E5CE6)
                                  : const Color(0xFFFF9F0A),
                              label: 'Theme',
                              trailing: ValueListenableBuilder<Brightness>(
                                valueListenable: themeNotifier,
                                builder: (_, brightness, __) =>
                                    _ThemeToggle(brightness: brightness),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ── Support & Privacy card ──────────────────────────────────
                      GlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        child: Column(
                          children: [
                            _SettingsRow(
                              icon: CupertinoIcons.lock_fill,
                              iconColor: CupertinoColors.systemTeal.resolveFrom(context),
                              label: 'Privacy',
                              trailing: Icon(CupertinoIcons.chevron_forward, size: 18, color: CupertinoColors.tertiaryLabel.resolveFrom(context)),
                              onTap: () {
                                AppHaptics.light();
                                Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const PrivacyScreen()));
                              },
                            ),
                            _Divider(),
                            _SettingsRow(
                              icon: CupertinoIcons.question_circle_fill,
                              iconColor: CupertinoColors.activeBlue.resolveFrom(context),
                              label: 'Help & Support',
                              trailing: Icon(CupertinoIcons.chevron_forward, size: 18, color: CupertinoColors.tertiaryLabel.resolveFrom(context)),
                              onTap: () {
                                AppHaptics.light();
                                Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const SupportScreen()));
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ── Sign out card ────────────────────────────────────
                      GlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        onTap: _signingOut ? null : _confirmSignOut,
                        child: _SettingsRow(
                          icon: CupertinoIcons.square_arrow_left,
                          iconColor: CupertinoColors.systemRed.resolveFrom(context),
                          label: _signingOut ? 'Signing out…' : 'Sign Out',
                          labelColor: CupertinoColors.systemRed.resolveFrom(context),
                          trailing: _signingOut
                              ? const CupertinoActivityIndicator()
                              : null,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // App version footnote
                      Text(
                        'SplitBot · Built with ❤️',
                        style: TextStyle(
                          fontSize: 12,
                          color: CupertinoColors.tertiaryLabel.resolveFrom(context),
                        ),
                      ),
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

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.labelColor,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final Color? labelColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: labelColor ??
                    CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      );
    }
    return content;
  }
}

/// Animated light/dark toggle — sun slides to moon with a colour cross-fade.
class _ThemeToggle extends StatelessWidget {
  const _ThemeToggle({required this.brightness});
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final isDark = brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        AppHaptics.selection();
        themeNotifier.toggle();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        width: 62,
        height: 34,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          color: isDark
              ? const Color(0xFF3A3A3C)
              : const Color(0xFFE5E5EA),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              alignment:
                  isDark ? Alignment.centerRight : Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF5E5CE6)
                        : const Color(0xFFFF9F0A),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0x33000000),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    isDark ? CupertinoIcons.moon_fill : CupertinoIcons.sun_max_fill,
                    size: 14,
                    color: CupertinoColors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 46),
      child: Container(
        height: 0.5,
        color: CupertinoColors.separator.resolveFrom(context),
      ),
    );
  }
}

class AccountAppBar extends SliverPersistentHeaderDelegate {
  const AccountAppBar({required this.safeTop});

  final double safeTop;

  @override
  double get maxExtent => safeTop + 60.0;
  @override
  double get minExtent => safeTop + 60.0;

  @override
  bool shouldRebuild(AccountAppBar oldDelegate) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: AppColors.pageGradient(context)
                  .map((c) => c.withValues(alpha: 0.65))
                  .toList(),
            ),
            boxShadow: overlapsContent || shrinkOffset > 0 ? [
              BoxShadow(
                color: CupertinoColors.black.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ] : null,
          ),
          child: Padding(
            padding: EdgeInsets.only(top: safeTop, left: 16, right: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Account',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: isDark ? CupertinoColors.white : CupertinoColors.black,
                    letterSpacing: -0.5,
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
