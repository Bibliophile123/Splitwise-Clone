import 'dart:async';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/groups_service.dart';
import '../widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'create_group_screen.dart';
import 'group_dashboard_screen.dart';

enum GroupFilter { all, pinned, favorite }

/// Group list screen (PRD FR-16): all groups the signed-in user belongs to.
/// Tapping a group pushes [GroupDashboardScreen]. The "+" button presents
/// [CreateGroupScreen] as an iOS-style modal sheet — name + pick members
/// from your friends.
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  List<Group>? _allGroups;
  List<Group>? _groups;
  bool _loading = true;
  Object? _error;

  List<String> _pinnedIds = [];
  List<String> _favoriteIds = [];
  GroupFilter _filter = GroupFilter.all;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Load groups. Shows full-screen spinner only on first load (when _allGroups is null).
  Future<void> _load() async {
    if (_allGroups == null && mounted) setState(() => _loading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final pinned = prefs.getStringList('pinned_groups') ?? [];
      final favorite = prefs.getStringList('favorite_groups') ?? [];
      final groups = await GroupsService.myGroups();
      
      if (!mounted) return;
      setState(() {
        _pinnedIds = pinned;
        _favoriteIds = favorite;
        // Direct (friend-to-friend) groups are hidden here — reached from
        // the Friends tab instead.
        _allGroups = groups.where((g) => !g.isDirect).toList();
        _applyFilters();
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _applyFilters() {
    if (_allGroups == null) return;
    var filtered = _allGroups!.toList();

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtered = filtered.where((g) => g.groupName.toLowerCase().contains(q)).toList();
    }

    if (_filter == GroupFilter.pinned) {
      filtered = filtered.where((g) => _pinnedIds.contains(g.id)).toList();
    } else if (_filter == GroupFilter.favorite) {
      filtered = filtered.where((g) => _favoriteIds.contains(g.id)).toList();
    }

    filtered.sort((a, b) {
      final aFav = _favoriteIds.contains(a.id);
      final bFav = _favoriteIds.contains(b.id);
      final aPinned = _pinnedIds.contains(a.id);
      final bPinned = _pinnedIds.contains(b.id);
      
      if (aPinned && !bPinned) return -1;
      if (!aPinned && bPinned) return 1;
      if (aFav && !bFav) return -1;
      if (!aFav && bFav) return 1;
      
      return a.groupName.compareTo(b.groupName);
    });

    _groups = filtered;
  }

  Future<void> _togglePin(Group group) async {
    AppHaptics.selection();
    final prefs = await SharedPreferences.getInstance();
    final List<String> current = prefs.getStringList('pinned_groups') ?? [];
    if (current.contains(group.id)) {
      current.remove(group.id);
    } else {
      current.add(group.id);
    }
    await prefs.setStringList('pinned_groups', current);
    _load();
  }

  Future<void> _toggleFavorite(Group group) async {
    AppHaptics.selection();
    final prefs = await SharedPreferences.getInstance();
    final List<String> current = prefs.getStringList('favorite_groups') ?? [];
    if (current.contains(group.id)) {
      current.remove(group.id);
    } else {
      current.add(group.id);
    }
    await prefs.setStringList('favorite_groups', current);
    _load();
  }

  Future<void> _deleteGroup(Group group) async {
    AppHaptics.medium();
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text('Delete ${group.groupName}?'),
        content: const Text('This will permanently delete the group and all its expenses for everyone. Are you sure?'),
        actions: [
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      AppHaptics.selection();
      setState(() => _loading = true);
      try {
        await GroupsService.deleteGroup(group.id);
        _load();
      } catch (e) {
        if (!mounted) return;
        setState(() => _loading = false);
        showCupertinoDialog(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Error'),
            content: Text(e.toString()),
            actions: [
              CupertinoDialogAction(child: const Text('OK'), onPressed: () => Navigator.pop(context))
            ],
          ),
        );
      }
    }
  }

  Future<void> _createGroup() async {
    AppHaptics.light();
    final created = await Navigator.of(context, rootNavigator: true)
        .push<bool>(
          CupertinoPageRoute<bool>(
            fullscreenDialog: true,
            builder: (_) => const CreateGroupScreen(),
          ),
        );
    if (created == true && mounted) _load();
  }

  void _openGroup(Group group) {
    AppHaptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => GroupDashboardScreen(
          groupId: group.id,
          groupName: group.groupName,
          currency: group.currency,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 24, 16, 4),
                sliver: SliverToBoxAdapter(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.pageGradient(context).first.withValues(alpha: 0.75),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Your Groups',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: CupertinoColors.label.resolveFrom(context),
                              ),
                            ),
                            GestureDetector(
                              onTap: _createGroup,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: CupertinoColors.activeBlue.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  CupertinoIcons.add,
                                  color: CupertinoColors.activeBlue,
                                  size: 24,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                  child: CupertinoSearchTextField(
                    placeholder: 'Search groups...',
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                        _applyFilters();
                      });
                    },
                  ),
                ),
              ),
              CupertinoSliverRefreshControl(
                onRefresh: () async {
                  AppHaptics.medium();
                  await _load();
                },
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoSlidingSegmentedControl<GroupFilter>(
                          groupValue: _filter,
                          children: const {
                            GroupFilter.all: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('All')),
                            GroupFilter.pinned: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('Pinned')),
                            GroupFilter.favorite: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('Favorite')),
                          },
                          onValueChanged: (v) {
                            if (v != null) {
                              AppHaptics.selection();
                              setState(() => _filter = v);
                              _load();
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Builder(
                        builder: (context) {
                          if (_loading && _groups == null) {
                            return const Padding(
                              padding: EdgeInsets.only(top: 60),
                              child: Center(child: CupertinoActivityIndicator()),
                            );
                          }
                          if (_error != null && _groups == null) {
                            return Padding(
                              padding: const EdgeInsets.all(24),
                              child: Center(
                                child: Text('Couldn\u2019t load groups: $_error'),
                              ),
                            );
                          }
                          final groups = _groups ?? [];
                          if (groups.isEmpty) {
                            return EmptyState(
                              icon: CupertinoIcons.person_3,
                              message:
                                  'No groups match your filter.\nTap + to create one with your friends.',
                              actionLabel: 'New Group',
                              onAction: _createGroup,
                            );
                          }
                          return _AnimatedGroupList(
                            groups: groups,
                            pinnedIds: _pinnedIds,
                            favoriteIds: _favoriteIds,
                            onTap: _openGroup,
                            onPin: _togglePin,
                            onFavorite: _toggleFavorite,
                            onDelete: _deleteGroup,
                          );
                        },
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

// ── Animated list wrapper ──────────────────────────────────────────────────────

class _AnimatedGroupList extends StatefulWidget {
  const _AnimatedGroupList({
    required this.groups,
    required this.pinnedIds,
    required this.favoriteIds,
    required this.onTap,
    required this.onPin,
    required this.onFavorite,
    required this.onDelete,
  });

  final List<Group> groups;
  final List<String> pinnedIds;
  final List<String> favoriteIds;
  final void Function(Group) onTap;
  final void Function(Group) onPin;
  final void Function(Group) onFavorite;
  final void Function(Group) onDelete;

  @override
  State<_AnimatedGroupList> createState() => _AnimatedGroupListState();
}

class _AnimatedGroupListState extends State<_AnimatedGroupList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 300 + widget.groups.length * 40),
  )..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < widget.groups.length; i++)
          _AnimatedTileWrapper(
            controller: _ctrl,
            index: i,
            total: widget.groups.length,
            child: _GroupTile(
              group: widget.groups[i],
              isPinned: widget.pinnedIds.contains(widget.groups[i].id),
              isFavorite: widget.favoriteIds.contains(widget.groups[i].id),
              onTap: () => widget.onTap(widget.groups[i]),
              onPin: () => widget.onPin(widget.groups[i]),
              onFavorite: () => widget.onFavorite(widget.groups[i]),
              onDelete: () => widget.onDelete(widget.groups[i]),
            ),
          ),
      ],
    );
  }
}

class _AnimatedTileWrapper extends StatelessWidget {
  const _AnimatedTileWrapper({
    required this.controller,
    required this.index,
    required this.total,
    required this.child,
  });

  final AnimationController controller;
  final int index;
  final int total;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = (index / (total + 1)).clamp(0.0, 0.8);
    final end = ((index + 1) / (total + 1) + 0.2).clamp(0.0, 1.0);

    final opacity = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: controller,
        curve: Interval(start, end, curve: Curves.easeOut),
      ),
    );
    final slide = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: controller,
        curve: Interval(start, end, curve: Curves.easeOut),
      ),
    );

    return FadeTransition(
      opacity: opacity,
      child: SlideTransition(position: slide, child: child),
    );
  }
}

// ── Group tile ────────────────────────────────────────────────────────────────

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.group,
    required this.isPinned,
    required this.isFavorite,
    required this.onTap,
    required this.onPin,
    required this.onFavorite,
    required this.onDelete,
  });

  final Group group;
  final bool isPinned;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onPin;
  final VoidCallback onFavorite;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final initial = group.groupName.isNotEmpty ? group.groupName[0].toUpperCase() : '?';
    final gradIndex = group.id.hashCode % 3;
    final grad = [
      [const Color(0xFF64D2FF), const Color(0xFF2998FF)],
      [const Color(0xFFFF7A96), const Color(0xFFFF4D79)],
      [const Color(0xFF7AE096), const Color(0xFF4DD86D)],
    ][gradIndex];

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Slidable(
        key: ValueKey(group.id),
        startActionPane: ActionPane(
          motion: const ScrollMotion(),
          extentRatio: 0.5,
          children: [
            SlidableAction(
              onPressed: (_) => onPin(),
              backgroundColor: CupertinoColors.systemYellow,
              foregroundColor: Colors.white,
              icon: isPinned ? CupertinoIcons.pin_slash_fill : CupertinoIcons.pin_fill,
              label: isPinned ? 'Unpin' : 'Pin',
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(24)),
            ),
            SlidableAction(
              onPressed: (_) => onFavorite(),
              backgroundColor: CupertinoColors.systemPurple,
              foregroundColor: Colors.white,
              icon: isFavorite ? CupertinoIcons.heart_slash_fill : CupertinoIcons.heart_solid,
              label: isFavorite ? 'Unfave' : 'Favorite',
            ),
          ],
        ),
        endActionPane: ActionPane(
          motion: const ScrollMotion(),
          extentRatio: 0.25,
          children: [
            SlidableAction(
              onPressed: (_) => onDelete(),
              backgroundColor: CupertinoColors.destructiveRed,
              foregroundColor: Colors.white,
              icon: CupertinoIcons.delete_solid,
              label: 'Delete',
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(24)),
            ),
          ],
        ),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 110,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: grad,
              ),
              boxShadow: [
                BoxShadow(
                  color: grad.first.withValues(alpha: 0.40),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Decorative circles
            Positioned(
              right: -28,
              top: -28,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                    width: 18,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 28,
              bottom: -16,
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 18),
              child: Row(
                children: [
                  // Group initial avatar
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.5),
                          width: 1.5),
                    ),
                    child: Center(
                      child: Text(
                        initial,
                        style: const TextStyle(
                          color: CupertinoColors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Name + currency
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                group.groupName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: CupertinoColors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            if (isPinned) ...[
                              const SizedBox(width: 6),
                              const Icon(CupertinoIcons.pin_fill, color: Colors.white, size: 14),
                            ],
                            if (isFavorite) ...[
                              const SizedBox(width: 6),
                              const Icon(CupertinoIcons.heart_solid, color: Colors.white, size: 14),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            group.currency,
                            style: const TextStyle(
                              color: CupertinoColors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Icon(
                    CupertinoIcons.chevron_right,
                    color: Colors.white.withValues(alpha: 0.70),
                    size: 18,
                  ),
                ],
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
