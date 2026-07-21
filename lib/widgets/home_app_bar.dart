import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Colors;

import 'package:shared_preferences/shared_preferences.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../screens/account_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/search_screen.dart';
import '../services/activity_service.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import 'widgets.dart';

class HomeAppBar extends SliverPersistentHeaderDelegate {
  const HomeAppBar({
    required this.safeTop,
    required this.onAvatarTap,
  });

  final double safeTop;
  final VoidCallback onAvatarTap;

  @override
  double get maxExtent => safeTop + 100.0;
  @override
  double get minExtent => safeTop + 88.0; // Top row 44 + Search 36 + Margins 8

  @override
  bool shouldRebuild(HomeAppBar oldDelegate) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    
    final displayName = AuthService.displayName ?? 'Friend';
    final firstName = displayName.split(' ').first;
    final titleOpacity = (1 - t * 2).clamp(0.0, 1.0);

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
            boxShadow: overlapsContent || t > 0 ? [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ] : null,
          ),
          child: Stack(
            children: [
              // Geometric backgrounds
              if (!isDark) ...[
                Positioned(
                  right: -40,
                  top: -20,
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                ),
                Positioned(
                  left: -30,
                  bottom: -10,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                ),
              ],
              
              Padding(
                padding: EdgeInsets.only(top: safeTop, left: 16, right: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Top Row
                    SizedBox(
                      height: 44,
                      child: Row(
                        children: [
                          GestureDetector(
                            onTapDown: (details) {
                              showInteractiveProfile(context, tapPosition: details.globalPosition);
                            },
                            child: UserAvatar(
                              url: AuthService.currentUser?.userMetadata?['avatar_url'],
                              size: 38,
                              ring: true,
                              ringColor: CupertinoColors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Opacity(
                              opacity: titleOpacity,
                              child: TweenAnimationBuilder<double>(
                                    tween: Tween(begin: 0.0, end: 1.0),
                                    duration: const Duration(milliseconds: 800),
                                    curve: Curves.easeOutCubic,
                                    builder: (context, val, child) {
                                      return Transform.translate(
                                        offset: Offset(-20 * (1 - val), 0),
                                        child: Opacity(opacity: val, child: child),
                                      );
                                    },
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                          Text(
                                            'Welcome back,',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: isDark 
                                                  ? Colors.white.withValues(alpha: 0.7) 
                                                  : CupertinoColors.secondaryLabel.resolveFrom(context),
                                            ),
                                          ),
                                        Text(
                                          'Hi, $firstName!',
                                          style: TextStyle(
                                            fontSize: 17,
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
                          
                          // Settings Button
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              AppHaptics.light();
                              Navigator.of(context).push(
                                CupertinoPageRoute(builder: (_) => const AccountScreen()),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                CupertinoIcons.gear_alt_fill,
                                size: 18,
                                color: isDark ? CupertinoColors.white : CupertinoColors.black,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          
                          // Notifications Button
                          const _NotificationButton(),
                        ],
                      ),
                    ),
                    
                    if (t < 1.0) const Spacer(),
                    
                    // Search Bar
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 1000),
                      curve: Curves.elasticOut,
                      builder: (context, val, child) {
                        return Transform.scale(
                          scale: 0.95 + (0.05 * val),
                          child: Opacity(opacity: val.clamp(0.0, 1.0), child: child),
                        );
                      },
                      child: GestureDetector(
                        onTap: () {
                          AppHaptics.light();
                          Navigator.of(context).push(
                            PageRouteBuilder(
                              pageBuilder: (context, animation, secondaryAnimation) => const SearchScreen(),
                              transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                return FadeTransition(opacity: animation, child: child);
                              },
                            ),
                          );
                        },
                        child: Container(
                          height: lerpDouble(44, 36, t),
                          margin: EdgeInsets.only(bottom: lerpDouble(12, 6, t)!),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.15 : 0.08),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.3 : 0.1),
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                CupertinoIcons.search,
                                size: 18,
                                color: isDark ? Colors.white.withValues(alpha: 0.8) : Colors.black.withValues(alpha: 0.6),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Search groups, expenses, friends...',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: isDark ? Colors.white.withValues(alpha: 0.8) : Colors.black.withValues(alpha: 0.6),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationButton extends StatefulWidget {
  const _NotificationButton();

  @override
  State<_NotificationButton> createState() => _NotificationButtonState();
}

class _NotificationButtonState extends State<_NotificationButton> {
  bool _hasUnread = false;

  @override
  void initState() {
    super.initState();
    _checkUnread();
  }

  Future<void> _checkUnread() async {
    try {
      final userId = await UserService.currentPublicUserId();
      if (userId == null) return;
      final prefs = await SharedPreferences.getInstance();
      final lastClearedStr = prefs.getString('notifications_cleared_$userId');
      final lastCleared = lastClearedStr != null ? DateTime.parse(lastClearedStr) : null;

      final items = await ActivityService.getActivity(userId, limit: 1);
      if (items.isNotEmpty) {
        if (lastCleared == null || items.first.createdAt.isAfter(lastCleared)) {
          if (mounted) setState(() => _hasUnread = true);
          return;
        }
      }
      if (mounted) setState(() => _hasUnread = false);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: () async {
        AppHaptics.light();
        await Navigator.of(context).push(
          CupertinoPageRoute(builder: (_) => const NotificationsScreen()),
        );
        _checkUnread(); // Re-check after returning from notifications screen
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              CupertinoIcons.bell_fill,
              size: 18,
              color: CupertinoColors.white,
            ),
          ),
          if (_hasUnread)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: CupertinoColors.systemRed,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
