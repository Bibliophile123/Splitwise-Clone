import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Colors, Material;
import '../core/haptics.dart';
import '../services/auth_service.dart';
import '../services/groups_service.dart';
import 'widgets.dart';

void showInteractiveProfile(BuildContext context, {required Offset tapPosition}) {
  AppHaptics.medium();
  showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: 0.2),
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, animation, secondaryAnimation) {
      return _QuickProfileOverlay(animation: animation, tapPosition: tapPosition);
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      );
    },
  );
}

class _QuickProfileOverlay extends StatefulWidget {
  const _QuickProfileOverlay({required this.animation, required this.tapPosition});

  final Animation<double> animation;
  final Offset tapPosition;

  @override
  State<_QuickProfileOverlay> createState() => _QuickProfileOverlayState();
}

class _QuickProfileOverlayState extends State<_QuickProfileOverlay> {
  int _groupCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final groups = await GroupsService.myGroups();
      if (mounted) {
        setState(() {
          _groupCount = groups.where((g) => !g.isDirect).length;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentUser;
    final displayName = AuthService.displayName ?? 'Friend';
    final email = user?.email ?? '';
    final avatarUrl = user?.userMetadata?['avatar_url'] as String?;

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background blur
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: const SizedBox.expand(),
            ),
          ),
          
          // The Card
          Positioned(
            top: widget.tapPosition.dy,
            left: 16,
            right: 16,
            child: AnimatedBuilder(
              animation: widget.animation,
              builder: (context, child) {
                final curvedValue = Curves.easeOutBack.transform(widget.animation.value);
                return Transform.scale(
                  scale: 0.8 + (0.2 * curvedValue),
                  alignment: Alignment.topLeft,
                  child: Transform.translate(
                    offset: Offset(0, 20 * (1 - curvedValue)),
                    child: Opacity(
                      opacity: widget.animation.value,
                      child: child,
                    ),
                  ),
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  color: CupertinoTheme.brightnessOf(context) == Brightness.dark 
                      ? CupertinoColors.systemBackground.withValues(alpha: 0.8)
                      : CupertinoColors.white.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: CupertinoColors.white.withValues(alpha: 0.2),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    )
                  ],
                ),
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Avatar with pulse effect
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.8, end: 1.0),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.elasticOut,
                      builder: (context, val, child) {
                        return Transform.scale(
                          scale: val,
                          child: child,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: CupertinoColors.activeBlue.withValues(alpha: 0.5),
                            width: 2,
                          ),
                        ),
                        child: UserAvatar(
                          url: avatarUrl,
                          size: 80,
                          ring: false,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: TextStyle(
                          fontSize: 14,
                          color: CupertinoColors.secondaryLabel.resolveFrom(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    
                    // Stats Row
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: CupertinoColors.systemGrey6.resolveFrom(context).withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _StatColumn(
                            title: 'Groups',
                            value: _loading ? '-' : _groupCount.toString(),
                            icon: CupertinoIcons.person_3_fill,
                            color: CupertinoColors.activeBlue,
                          ),
                          Container(width: 1, height: 40, color: CupertinoColors.separator.resolveFrom(context)),
                          const _StatColumn(
                            title: 'Status',
                            value: 'Active',
                            icon: CupertinoIcons.check_mark_circled_solid,
                            color: CupertinoColors.activeGreen,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Close Button
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        color: CupertinoColors.activeBlue,
                        borderRadius: BorderRadius.circular(16),
                        child: const Text('Close', style: TextStyle(fontWeight: FontWeight.w600)),
                        onPressed: () {
                          AppHaptics.light();
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.title, required this.value, required this.icon, required this.color});
  
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            color: CupertinoColors.secondaryLabel.resolveFrom(context),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
