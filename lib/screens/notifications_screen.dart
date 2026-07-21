import 'package:flutter/cupertino.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/haptics.dart';

import '../models/models.dart';
import '../services/activity_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';
import 'group_dashboard_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<ActivityItem>? _items;
  final Set<String> _readItemIds = {};
  final Set<String> _deletedItemIds = {};
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_items == null && mounted) setState(() => _loading = true);
    try {
      final userId = await UserService.currentPublicUserId();
      if (userId == null) throw Exception('Not signed in');
      
      final prefs = await SharedPreferences.getInstance();
      final lastClearedStr = prefs.getString('notifications_cleared_$userId');
      final lastCleared = lastClearedStr != null ? DateTime.parse(lastClearedStr) : null;
      
      final items = await ActivityService.getActivity(userId, limit: 30);
      final filteredItems = lastCleared != null 
          ? items.where((i) => i.createdAt.isAfter(lastCleared)).toList()
          : items;

      if (mounted) {
        setState(() {
          _items = filteredItems;
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  void _openGroup(ActivityItem item) {
    AppHaptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => GroupDashboardScreen(
          groupId: item.groupId,
          groupName: item.groupName,
          currency: item.currency,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return CupertinoPageScaffold(
      backgroundColor: isDark ? CupertinoColors.systemBackground : CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Notifications'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          child: const Text('Clear', style: TextStyle(fontSize: 14)),
          onPressed: () async {
            AppHaptics.medium();
            if (_items == null || _items!.isEmpty) return; // Nothing to clear
            
            final userId = await UserService.currentPublicUserId();
            if (userId != null) {
              final prefs = await SharedPreferences.getInstance();
              final newest = _items!.first.createdAt.toUtc().toIso8601String();
              await prefs.setString('notifications_cleared_$userId', newest);
            }
            if (mounted) setState(() => _items = []);
          },
        ),
      ),
      child: SafeArea(
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    if (_loading && _items == null) {
      return const Center(child: CupertinoActivityIndicator());
    }
    if (_error != null && _items == null) {
      return Center(child: Text('Error: $_error'));
    }
    
    final items = _items ?? [];
    if (items.isEmpty) {
      return EmptyState(
        icon: CupertinoIcons.bell_slash_fill,
        message: 'No notifications right now.\nEverything is up to date!',
      );
    }
    
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        if (_deletedItemIds.contains(item.id)) return const SizedBox.shrink();
        
        final isRead = _readItemIds.contains(item.id);
        final isExpense = item.type == 'expense';
        
        final iconColor = isExpense ? const Color(0xFF5E5CE6) : const Color(0xFF30D158);
        final icon = isExpense ? CupertinoIcons.doc_text_fill : CupertinoIcons.money_dollar_circle_fill;
        
        final title = isExpense 
            ? 'New expense in ${item.groupName}'
            : 'Payment in ${item.groupName}';
        
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Slidable(
            key: ValueKey(item.id),
            startActionPane: ActionPane(
              motion: const ScrollMotion(),
              extentRatio: 0.25,
              children: [
                SlidableAction(
                  onPressed: (_) {
                    setState(() { _readItemIds.add(item.id); });
                    AppHaptics.light();
                  },
                  backgroundColor: CupertinoColors.activeBlue,
                  foregroundColor: CupertinoColors.white,
                  icon: CupertinoIcons.envelope_open_fill,
                  label: 'Read',
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
                ),
              ],
            ),
            endActionPane: ActionPane(
              motion: const ScrollMotion(),
              extentRatio: 0.25,
              children: [
                SlidableAction(
                  onPressed: (_) {
                    setState(() { _deletedItemIds.add(item.id); });
                    AppHaptics.light();
                  },
                  backgroundColor: CupertinoColors.destructiveRed,
                  foregroundColor: CupertinoColors.white,
                  icon: CupertinoIcons.delete_solid,
                  label: 'Delete',
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(16)),
                ),
              ],
            ),
            child: GlassCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(16),
              borderRadius: 16,
              onTap: () => _openGroup(item),
              child: Row(
                children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                      item.description ?? '',
                      style: TextStyle(
                        color: CupertinoColors.secondaryLabel.resolveFrom(context),
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    DateFormat.MMMEd().format(item.createdAt.toLocal()),
                    style: TextStyle(
                      fontSize: 11,
                      color: CupertinoColors.secondaryLabel.resolveFrom(context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (!isRead)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: CupertinoColors.systemBlue,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  },
    );
  }
}
