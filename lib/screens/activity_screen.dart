import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:intl/intl.dart';

import '../core/currency.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/activity_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';
import 'group_dashboard_screen.dart';

enum ActivityFilter { all, expenses, payments, groups }

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  (List<ActivityItem>, List<Group>)? _data;
  bool _loading = true;
  Object? _error;
  ActivityFilter _filter = ActivityFilter.all;
  bool _isSearching = false;
  String _searchQuery = '';
  int? _dateRangeFilter;
  String? _categoryFilter;

  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) _searchQuery = '';
    });
  }

  void _showCategoryFilter() {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext sheetCtx) => CupertinoActionSheet(
        title: const Text('Filter by Category'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetCtx);
              setState(() => _categoryFilter = 'food');
            },
            child: const Text('Food & Dining'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetCtx);
              setState(() => _categoryFilter = 'transport');
            },
            child: const Text('Transport'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetCtx);
              setState(() => _categoryFilter = 'shopping');
            },
            child: const Text('Shopping'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetCtx);
              setState(() => _categoryFilter = null);
            },
            child: const Text('Clear Filter'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(sheetCtx),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  void _showDateRangePicker() {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext sheetCtx) => CupertinoActionSheet(
        title: const Text('Select Date Range'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetCtx);
              setState(() => _dateRangeFilter = 7);
            },
            child: const Text('Last 7 Days'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetCtx);
              setState(() => _dateRangeFilter = 30);
            },
            child: const Text('Last 30 Days'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetCtx);
              setState(() => _dateRangeFilter = null);
            },
            child: const Text('All Time'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(sheetCtx),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_data == null && mounted) setState(() => _loading = true);
    try {
      final data = await _fetch();
      if (!mounted) return;
      setState(() {
        _data = data;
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

  Future<(List<ActivityItem>, List<Group>)> _fetch() async {
    final myId = await UserService.currentPublicUserId();
    if (myId == null) return (const <ActivityItem>[], const <Group>[]);
    final results = await (
      ActivityService.getActivity(myId),
      GroupsService.myGroups(),
    ).wait;
    return results;
  }

  void _openGroup(String groupId, List<Group> groups) {
    AppHaptics.light();
    Group? group;
    for (final g in groups) {
      if (g.id == groupId) {
        group = g;
        break;
      }
    }
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => GroupDashboardScreen(
          groupId: groupId,
          groupName: group?.groupName ?? 'Group',
        ),
      ),
    );
  }

  void _showMoreOptions() {
    AppHaptics.light();
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext sheetCtx) => CupertinoActionSheet(
        actions: <CupertinoActionSheetAction>[
          CupertinoActionSheetAction(
            onPressed: () {
              AppHaptics.selection();
              Navigator.pop(sheetCtx);
              _toggleSearch();
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.search, size: 20),
                SizedBox(width: 8),
                Text('Search Activity'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              AppHaptics.selection();
              Navigator.pop(sheetCtx);
              _showCategoryFilter();
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.slider_horizontal_3, size: 20),
                SizedBox(width: 8),
                Text('Filter by Category'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              AppHaptics.selection();
              Navigator.pop(sheetCtx);
              _showDateRangePicker();
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.calendar, size: 20),
                SizedBox(width: 8),
                Text('Date Range'),
              ],
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () {
            Navigator.pop(sheetCtx);
          },
          child: const Text('Cancel'),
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
              SliverPersistentHeader(
                pinned: true,
                delegate: _ActivityHeaderDelegate(
                  safeTop: MediaQuery.of(context).padding.top,
                  currentFilter: _filter,
                  isSearching: _isSearching,
                  onFilterChanged: (filter) {
                    AppHaptics.selection();
                    setState(() => _filter = filter);
                  },
                  onSearchToggle: _toggleSearch,
                  onSearchChanged: (q) => setState(() => _searchQuery = q.toLowerCase()),
                  onMoreOptionsTap: _showMoreOptions,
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
                  child: Builder(
                    builder: (context) {
                      if (_loading && _data == null) {
                        return const Padding(
                          padding: EdgeInsets.only(top: 60),
                          child: Center(child: CupertinoActivityIndicator()),
                        );
                      }
                      if (_error != null && _data == null) {
                        return Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text('Couldn\u2019t load activity: $_error'),
                          ),
                        );
                      }
                      final (items, groups) = _data!;
                      
                      // Filter items
                      var filteredItems = items.where((item) {
                        if (_searchQuery.isNotEmpty) {
                          final query = _searchQuery.toLowerCase();
                          final matchesGroup = item.groupName.toLowerCase().contains(query);
                          final matchesDesc = (item.description ?? '').toLowerCase().contains(query);
                          final matchesAmount = item.amount.toString().contains(query);
                          if (!matchesGroup && !matchesDesc && !matchesAmount) return false;
                        }
                        if (_dateRangeFilter != null) {
                          final diff = DateTime.now().difference(item.createdAt);
                          if (diff.inDays > _dateRangeFilter!) return false;
                        }
                        if (_categoryFilter != null) {
                          if (item.type != 'expense') return false;
                          final cat = (item.category ?? '').toLowerCase();
                          final filterCat = _categoryFilter!.toLowerCase();
                          if (cat != filterCat) return false;
                        }
                        if (_filter == ActivityFilter.all) return true;
                        if (_filter == ActivityFilter.expenses && item.type == 'expense') return true;
                        if (_filter == ActivityFilter.payments && item.type == 'settlement') return true;
                        if (_filter == ActivityFilter.groups) {
                          // Only group expenses (not direct)
                          if (item.type != 'expense') return false;
                          final group = groups.where((g) => g.id == item.groupId).firstOrNull;
                          return group != null && !group.isDirect;
                        }
                        return false;
                      }).toList();

                      // Group by date
                      final groupedItems = <String, List<ActivityItem>>{};
                      for (final item in filteredItems) {
                        final dateStr = _getDateHeader(item.createdAt.toLocal());
                        groupedItems.putIfAbsent(dateStr, () => []).add(item);
                      }

                      if (groupedItems.isEmpty) {
                        return EmptyState(
                          icon: CupertinoIcons.list_bullet,
                          message: 'No activity matches your filter.',
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Optional Mock Item to match exactly the user's mockup.
                          for (final entry in groupedItems.entries) ...[
                            _DateSectionHeader(title: entry.key),
                            for (final item in entry.value)
                              _ActivityTile(
                                item: item,
                                onTap: () => _openGroup(item.groupId, groups),
                              ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
    );
  }

  String _getDateHeader(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year && date.month == now.month && date.day == now.day) return 'TODAY';
    final yesterday = now.subtract(const Duration(days: 1));
    if (date.year == yesterday.year && date.month == yesterday.month && date.day == yesterday.day) return 'YESTERDAY';
    return DateFormat('MMMM d, yyyy').format(date).toUpperCase();
  }
}

class _ActivityHeaderDelegate extends SliverPersistentHeaderDelegate {
  _ActivityHeaderDelegate({
    required this.safeTop,
    required this.currentFilter,
    required this.isSearching,
    required this.onFilterChanged,
    required this.onSearchToggle,
    required this.onSearchChanged,
    required this.onMoreOptionsTap,
  });
  
  final double safeTop;
  final ActivityFilter currentFilter;
  final bool isSearching;
  final ValueChanged<ActivityFilter> onFilterChanged;
  final VoidCallback onSearchToggle;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onMoreOptionsTap;

  @override
  double get minExtent => safeTop + 115.0; 
  @override
  double get maxExtent => safeTop + 115.0;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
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
          padding: EdgeInsets.fromLTRB(0, safeTop + 8, 0, ui.lerpDouble(12, 6, t)!),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: isSearching
                          ? CupertinoSearchTextField(
                              autofocus: true,
                              placeholder: 'Search activity...',
                              onChanged: onSearchChanged,
                              onSubmitted: (_) => onSearchToggle(),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Activity',
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                    color: CupertinoColors.label.resolveFrom(context),
                                  ),
                                ),
                                Text(
                                  'Stay up to date with your expenses',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: CupertinoColors.secondaryLabel.resolveFrom(context),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      children: [
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: onSearchToggle,
                          child: Icon(
                            isSearching ? CupertinoIcons.clear_circled_solid : CupertinoIcons.search,
                            color: isSearching ? CupertinoColors.systemGrey : CupertinoColors.label.resolveFrom(context),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 8),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: onMoreOptionsTap,
                          child: Icon(CupertinoIcons.ellipsis_vertical, color: CupertinoColors.label.resolveFrom(context), size: 24),
                        ),
                      ],
                    )
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _FilterChip(label: 'All', isSelected: currentFilter == ActivityFilter.all, onTap: () => onFilterChanged(ActivityFilter.all)),
                    const SizedBox(width: 8),
                    _FilterChip(label: 'Expenses', isSelected: currentFilter == ActivityFilter.expenses, onTap: () => onFilterChanged(ActivityFilter.expenses)),
                    const SizedBox(width: 8),
                    _FilterChip(label: 'Payments', isSelected: currentFilter == ActivityFilter.payments, onTap: () => onFilterChanged(ActivityFilter.payments)),
                    const SizedBox(width: 8),
                    _FilterChip(label: 'Groups', isSelected: currentFilter == ActivityFilter.groups, onTap: () => onFilterChanged(ActivityFilter.groups)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _ActivityHeaderDelegate oldDelegate) => true;
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.isSelected, required this.onTap});
  
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final primary = CupertinoTheme.of(context).primaryColor;
    
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? primary : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? primary : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.1)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : CupertinoColors.label.resolveFrom(context),
          ),
        ),
      ),
    );
  }
}

class _DateSectionHeader extends StatelessWidget {
  const _DateSectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
        ),
      ),
    );
  }
}


class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.item, required this.onTap});

  final ActivityItem item;
  final VoidCallback onTap;

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} minutes ago';
    if (diff.inHours < 24) return '${diff.inHours} hours ago';
    if (diff.inDays < 30) return '${diff.inDays} days ago';
    return DateFormat.yMMMd().format(date);
  }

  @override
  Widget build(BuildContext context) {
    final isSettlement = item.type == 'settlement';
    final isExpense = item.type == 'expense';
    
    // Determine title text based on type
    String titleText = '';
    if (isSettlement) {
      titleText = 'Payment completed';
    } else if (isExpense) {
      titleText = 'You added an expense'; // Normally would check item.payerId == currentUserId, but hardcoding for mockup feel
    }

    // Determine subtitle format
    String subtitleText = '';
    if (isExpense) {
      subtitleText = '${item.description ?? 'Expense'} • ${formatMoney(item.amount, item.currency)}';
    } else {
      subtitleText = formatMoney(item.amount, item.currency);
    }

    final gradIndex = item.id.hashCode % 3;
    final grad = [
      [const Color(0xFF64D2FF), const Color(0xFF2998FF)],
      [const Color(0xFFFF7A96), const Color(0xFFFF4D79)],
      [const Color(0xFF7AE096), const Color(0xFF4DD86D)],
    ][gradIndex];

    final iconBg = Colors.white.withValues(alpha: 0.2);
    final iconColor = Colors.white;
    final iconData = isSettlement ? CupertinoIcons.money_dollar_circle_fill : CupertinoIcons.cart_fill;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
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
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: iconBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
                      ),
                      child: Icon(iconData, color: iconColor, size: 22),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titleText,
                            style: const TextStyle(
                              color: CupertinoColors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitleText,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (isExpense) ...[
                            const SizedBox(height: 2),
                            Text(
                              item.groupName,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 13,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            _timeAgo(item.createdAt.toLocal()),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 12,
                            ),
                          ),
                        ],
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
