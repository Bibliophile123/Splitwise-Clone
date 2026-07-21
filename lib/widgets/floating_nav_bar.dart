import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../services/auth_service.dart';
import 'widgets.dart';

class FloatingNavBarItem {
  final IconData icon;
  final String label;

  const FloatingNavBarItem({
    required this.icon,
    required this.label,
  });
}

class FloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const List<FloatingNavBarItem> items = [
    FloatingNavBarItem(icon: CupertinoIcons.home, label: 'Home'),
    FloatingNavBarItem(icon: CupertinoIcons.person_3, label: 'Groups'),
    FloatingNavBarItem(icon: CupertinoIcons.person_2, label: 'Friends'),
    FloatingNavBarItem(icon: CupertinoIcons.list_bullet, label: 'Activity'),
    FloatingNavBarItem(icon: CupertinoIcons.person_crop_circle, label: 'Account'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    // A glassmorphism floating container at the bottom
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: GlassCard(
          borderRadius: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shadowOpacity: isDark ? 0.3 : 0.1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(items.length, (index) {
              final isSelected = index == currentIndex;
              final item = items[index];
              final isAccount = index == items.length - 1;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  AppHaptics.selection();
                  onTap(index);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected 
                        ? (isDark ? const Color(0xFF3A3A3C) : CupertinoColors.systemGrey5) 
                        : CupertinoColors.transparent,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Render avatar for the last tab, otherwise the icon
                      if (isAccount)
                        UserAvatar(
                          url: AuthService.currentUser?.userMetadata?['avatar_url'] as String?,
                          size: 24,
                          ring: isSelected,
                          fallbackIcon: item.icon,
                        )
                      else
                        Icon(
                          item.icon,
                          size: 24,
                          color: isSelected 
                              ? (isDark ? CupertinoColors.white : CupertinoColors.black) 
                              : CupertinoColors.systemGrey,
                        ),
                      // Expand to show label if selected
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        child: isSelected
                            ? Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Text(
                                  item.label,
                                  style: TextStyle(
                                    color: isDark ? CupertinoColors.white : CupertinoColors.black,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
