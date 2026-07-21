import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:decimal/decimal.dart';
import 'package:intl/intl.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/activity_service.dart';
import '../services/auth_service.dart';
import '../services/balances_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';

import 'activity_screen.dart';
import 'add_expense_screen.dart';
import 'add_friend_screen.dart';
import 'create_group_screen.dart';
import 'group_dashboard_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;
  String? _error;

  Decimal _totalOwed = Decimal.zero;
  Decimal _totalOwing = Decimal.zero;
  Decimal _totalBalance = Decimal.zero;

  List<ActivityItem> _activities = [];
  List<Group> _groups = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      setState(() {
        _loading = true;
        _error = null;
      });

      final userId = await UserService.currentPublicUserId();
      if (userId == null) {
        throw StateError('User not logged in');
      }

      final results = await Future.wait([
        BalancesService.getFriendBalances(userId),
        ActivityService.getActivity(userId, limit: 5),
        GroupsService.myGroups(),
      ]);

      final balances = results[0] as FriendBalances;
      _activities = results[1] as List<ActivityItem>;
      _groups = results[2] as List<Group>;

      _totalOwed = Decimal.zero;
      _totalOwing = Decimal.zero;

      for (final balance in balances.balances.values) {
        if (balance > Decimal.zero) {
          _totalOwed += balance; // Others owe the user
        } else if (balance < Decimal.zero) {
          _totalOwing += balance; // User owes others
        }
      }
      _totalBalance = _totalOwed + _totalOwing;

    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _showAddExpenseActionSheet() {
    if (_groups.isEmpty) {
      showCupertinoDialog(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('No Groups Found'),
          content: const Text('You need to create or join a group before adding an expense.'),
          actions: [
            CupertinoDialogAction(
              child: const Text('OK'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      );
      return;
    }

    showCupertinoModalPopup(
      context: context,
      builder: (BuildContext context) => CupertinoActionSheet(
        title: const Text('Select a group for the expense'),
        actions: _groups.map((group) {
          return CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(context, rootNavigator: true).push(
                CupertinoPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => AddExpenseScreen(
                    groupId: group.id,
                    currency: group.currency,
                  ),
                ),
              );
            },
            child: Text(group.groupName),
          );
        }).toList(),
        cancelButton: CupertinoActionSheetAction(
          isDestructiveAction: true,
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, bool isDark) {
    final displayName = AuthService.displayName ?? 'there';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_getGreeting()}, $displayName 👋',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: CupertinoColors.label.resolveFrom(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Here’s your spending overview',
                        style: TextStyle(
                          fontSize: 14,
                          color: CupertinoColors.secondaryLabel.resolveFrom(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {
                        AppHaptics.light();
                        Navigator.of(context).push(
                          CupertinoPageRoute(builder: (_) => const NotificationsScreen()),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: CupertinoColors.activeBlue.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.bell_fill,
                          color: CupertinoColors.activeBlue,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTapDown: (details) {
                        showInteractiveProfile(context, tapPosition: details.globalPosition);
                      },
                      child: UserAvatar(
                        url: AuthService.currentUser?.userMetadata?['avatar_url'],
                        size: 44,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBalanceCard(BuildContext context) {
    final fmt = NumberFormat.currency(symbol: '', decimalDigits: 0);
    
    // Fallback currency format for overall dashboard display
    final String currencyCode = 'PKR';

    return GlassCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Balance',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
              ),
              Icon(
                CupertinoIcons.chart_pie_fill,
                color: CupertinoColors.activeBlue.resolveFrom(context),
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${_totalBalance < Decimal.zero ? "-" : ""}$currencyCode ${fmt.format(_totalBalance.abs().toDouble())}',
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w800,
              color: _totalBalance >= Decimal.zero
                  ? CupertinoColors.activeGreen.resolveFrom(context)
                  : CupertinoColors.systemRed.resolveFrom(context),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'You owe',
                      style: TextStyle(
                        fontSize: 13,
                        color: CupertinoColors.secondaryLabel.resolveFrom(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$currencyCode ${fmt.format(_totalOwing.abs().toDouble())}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.systemRed.resolveFrom(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: CupertinoColors.separator.resolveFrom(context),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'You are owed',
                      style: TextStyle(
                        fontSize: 13,
                        color: CupertinoColors.secondaryLabel.resolveFrom(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$currencyCode ${fmt.format(_totalOwed.toDouble())}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.activeGreen.resolveFrom(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionItem(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          AppHaptics.light();
          onTap();
        },
        child: Column(
          children: [
            GlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(16),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionsRow(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildQuickActionItem(
          context,
          icon: CupertinoIcons.money_dollar,
          color: CupertinoColors.activeBlue,
          label: 'Add Expense',
          onTap: _showAddExpenseActionSheet,
        ),
        const SizedBox(width: 12),
        _buildQuickActionItem(
          context,
          icon: CupertinoIcons.person_add_solid,
          color: CupertinoColors.activeGreen,
          label: 'Add Friend',
          onTap: () {
            Navigator.of(context, rootNavigator: true).push(
              CupertinoPageRoute(
                fullscreenDialog: true,
                builder: (_) => const AddFriendScreen(),
              ),
            );
          },
        ),
        const SizedBox(width: 12),
        _buildQuickActionItem(
          context,
          icon: CupertinoIcons.group_solid,
          color: CupertinoColors.activeOrange,
          label: 'New Group',
          onTap: () {
            Navigator.of(context, rootNavigator: true).push(
              CupertinoPageRoute(
                fullscreenDialog: true,
                builder: (_) => const CreateGroupScreen(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildRecentActivity(BuildContext context) {
    if (_activities.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Activity',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () {
                AppHaptics.light();
                Navigator.of(context).push(
                  CupertinoPageRoute(builder: (_) => const ActivityScreen()),
                );
              },
              child: const Text('See all', style: TextStyle(fontSize: 14)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GlassCard(
          borderRadius: 20,
          padding: EdgeInsets.zero,
          child: Column(
            children: _activities.map((activity) {
              final isLast = activity == _activities.last;
              return Column(
                children: [
                  CupertinoListTile.notched(
                    leadingSize: 40,
                    leading: const UserAvatar(url: null, size: 40),
                    title: Text(
                      activity.description ?? activity.type,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                    ),
                    subtitle: Text(
                      DateFormat.MMMd().format(activity.createdAt),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  if (!isLast)
                    Padding(
                      padding: const EdgeInsets.only(left: 56),
                      child: Container(
                        height: 1,
                        color: CupertinoColors.separator.resolveFrom(context),
                      ),
                    ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildYourGroups(BuildContext context) {
    if (_groups.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Your Groups',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 140,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _groups.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final group = _groups[index];
              return GestureDetector(
                onTap: () {
                  AppHaptics.light();
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (_) => GroupDashboardScreen(
                        groupId: group.id,
                        groupName: group.groupName,
                      ),
                    ),
                  );
                },
                child: GlassCard(
                  borderRadius: 20,
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: 120,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: CupertinoColors.activeOrange.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            CupertinoIcons.group_solid,
                            color: CupertinoColors.activeOrange,
                            size: 24,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          group.groupName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'View Group',
                          style: TextStyle(
                            fontSize: 13,
                            color: CupertinoColors.secondaryLabel.resolveFrom(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return CupertinoPageScaffold(
      backgroundColor: isDark ? CupertinoColors.systemBackground : CupertinoColors.systemGroupedBackground,
      child: SafeArea(
        bottom: false,
        child: _loading
                ? const Center(child: CupertinoActivityIndicator())
                : _error != null
                    ? Center(child: Text('Error: $_error'))
                    : CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          CupertinoSliverRefreshControl(
                            onRefresh: _loadData,
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.only(bottom: 120),
                            sliver: SliverList(
                              delegate: SliverChildListDelegate([
                                const SizedBox(height: 16),
                                _buildTopBar(context, isDark),
                                const SizedBox(height: 24),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                  child: _buildBalanceCard(context),
                                ),
                                const SizedBox(height: 24),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                  child: _buildQuickActionsRow(context),
                                ),
                                const SizedBox(height: 32),
                                _buildYourGroups(context),
                                const SizedBox(height: 32),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                  child: _buildRecentActivity(context),
                                ),
                              ]),
                            ),
                          ),
                        ],
                      ),
          ),
    );
  }
}

