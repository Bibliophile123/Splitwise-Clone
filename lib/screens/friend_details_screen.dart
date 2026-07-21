import 'dart:ui' as ui;

import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show AlwaysScrollableScrollPhysics, BouncingScrollPhysics, Colors;
import 'package:intl/intl.dart';

import '../core/category_icons.dart';
import '../core/currency.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/balances_service.dart';
import '../services/expenses_service.dart';
import '../services/friends_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';

import 'group_dashboard_screen.dart';
import 'settle_up_screen.dart';

class FriendDetailsScreen extends StatefulWidget {
  const FriendDetailsScreen({
    super.key,
    required this.friend,
    required this.directGroupId,
  });

  final AppUser friend;
  final String directGroupId;

  @override
  State<FriendDetailsScreen> createState() => _FriendDetailsScreenState();
}

class _FriendDetailsScreenState extends State<FriendDetailsScreen> {
  int _tabIndex = 0;
  bool _loading = true;
  Object? _error;

  String? _myId;
  Decimal? _friendBalance; // overall balance from getFriendBalances
  GroupBalances? _directBalances; // balance from direct group
  List<Expense> _expenses = [];
  List<Group> _sharedGroups = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final myId = await UserService.currentPublicUserId();
      if (myId == null) throw StateError('Not signed in.');

      final futures = await Future.wait([
        BalancesService.getFriendBalances(myId),
        BalancesService.getBalances(widget.directGroupId),
        ExpensesService.listExpenses(widget.directGroupId),
        GroupsService.getSharedGroups(widget.friend.id),
      ]);

      final allFriendBalances = futures[0] as FriendBalances;
      final directBalances = futures[1] as GroupBalances;
      final expenses = futures[2] as List<Expense>;
      final sharedGroups = futures[3] as List<Group>;

      if (mounted) {
        setState(() {
          _myId = myId;
          _friendBalance = allFriendBalances.balances[widget.friend.id];
          _directBalances = directBalances;
          _expenses = expenses;
          _sharedGroups = sharedGroups;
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

  Future<void> _openSettleUp() async {
    AppHaptics.light();
    
    String? debtorId;
    String? creditorId;
    Decimal? amount;
    
    // Use the direct group's suggested settlements if available
    final suggestions = _directBalances?.suggestedSettlements ?? [];
    if (suggestions.isNotEmpty) {
      final s = suggestions.first;
      debtorId = s.debtorId;
      creditorId = s.creditorId;
      amount = s.amount;
    }

    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => SettleUpScreen(
          groupId: widget.directGroupId,
          currency: 'PKR', // Assuming default currency for direct groups
          prefillDebtorId: debtorId,
          prefillCreditorId: creditorId,
          prefillAmount: amount,
        ),
      ),
    );
    _loadData();
  }

  void _showMoreOptions() {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext context) => CupertinoActionSheet(
        actions: <CupertinoActionSheetAction>[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(context);
              // Simple dialog for View Profile
              showCupertinoDialog(
                context: context,
                builder: (context) => CupertinoAlertDialog(
                  title: UserAvatar(url: widget.friend.avatarUrl, size: 64),
                  content: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      widget.friend.displayName,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                  actions: [
                    CupertinoDialogAction(
                      child: const Text('Close'),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              );
            },
            child: const Text('View Profile'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(context);
              final confirm = await showCupertinoDialog<bool>(
                context: context,
                builder: (ctx) => CupertinoAlertDialog(
                  title: const Text('Remove Friend?'),
                  content: Text('Are you sure you want to remove ${widget.friend.displayName} from your friends list?'),
                  actions: [
                    CupertinoDialogAction(
                      child: const Text('Cancel'),
                      onPressed: () => Navigator.pop(ctx, false),
                    ),
                    CupertinoDialogAction(
                      isDestructiveAction: true,
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              );

              if (confirm != true) return;

              final reqId = await FriendsService.getFriendRequestId(widget.friend.id);
              if (reqId != null) {
                await FriendsService.removeOrCancel(reqId);
                if (mounted) {
                  Navigator.of(this.context).pop();
                }
              }
            },
            child: const Text('Remove Friend'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(context);
              final confirm = await showCupertinoDialog<bool>(
                context: context,
                builder: (ctx) => CupertinoAlertDialog(
                  title: const Text('Block User?'),
                  content: Text('Are you sure you want to block ${widget.friend.displayName}? You will no longer be able to interact with them.'),
                  actions: [
                    CupertinoDialogAction(
                      child: const Text('Cancel'),
                      onPressed: () => Navigator.pop(ctx, false),
                    ),
                    CupertinoDialogAction(
                      isDestructiveAction: true,
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Block'),
                    ),
                  ],
                ),
              );

              if (confirm != true) return;

              await FriendsService.blockUser(widget.friend.id);
              if (mounted) {
                Navigator.of(this.context).pop();
             }
            },
            child: const Text('Block User'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () {
            Navigator.pop(context);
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
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: AppColors.pageGradient(context),
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                _buildHeader(isDark),
                CupertinoSliverRefreshControl(onRefresh: _loadData),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: CupertinoSlidingSegmentedControl<int>(
                        groupValue: _tabIndex,
                        onValueChanged: (v) {
                          if (v != null) {
                            AppHaptics.light();
                            setState(() => _tabIndex = v);
                          }
                        },
                        children: const {
                          0: Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('Overview')),
                          1: Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('Expenses')),
                          2: Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('Balances')),
                        },
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                  sliver: SliverToBoxAdapter(
                    child: _loading 
                        ? const Padding(
                            padding: EdgeInsets.only(top: 40),
                            child: Center(child: CupertinoActivityIndicator()),
                          )
                        : _error != null
                            ? Center(child: Text('Error: $_error'))
                            : _buildTabContent(isDark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    String balanceString = 'Settled up';
    Color balanceColor = isDark ? Colors.white70 : Colors.black54;

    if (_friendBalance != null && _friendBalance != Decimal.zero) {
      if (_friendBalance! > Decimal.zero) {
        balanceString = 'You are owed ${formatMoney(_friendBalance!, 'PKR')}';
        balanceColor = const Color(0xFF30D158);
      } else {
        balanceString = 'You owe ${formatMoney(_friendBalance!.abs(), 'PKR')}';
        balanceColor = const Color(0xFFFF9F0A);
      }
    }

    return SliverPersistentHeader(
      pinned: true,
      delegate: _FriendDetailsHeaderDelegate(
        friend: widget.friend,
        balanceString: balanceString,
        balanceColor: balanceColor,
        safeTop: MediaQuery.of(context).padding.top,
        onMoreOptions: _showMoreOptions,
      ),
    );
  }

  Widget _buildTabContent(bool isDark) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: switch (_tabIndex) {
        0 => _buildOverviewTab(isDark),
        1 => _buildExpensesTab(isDark),
        2 => _buildBalancesTab(isDark),
        _ => const SizedBox.shrink(),
      },
    );
  }

  // ── Overview Tab ────────────────────────────────────────────────────────
  Widget _buildOverviewTab(bool isDark) {
    return Column(
      key: const ValueKey('overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Text(
                'Your Balance',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Text(
                _friendBalance == null || _friendBalance == Decimal.zero
                    ? 'Settled up'
                    : formatMoney(_friendBalance!.abs(), 'PKR'),
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: _friendBalance == null || _friendBalance == Decimal.zero
                      ? CupertinoColors.label.resolveFrom(context)
                      : _friendBalance! > Decimal.zero
                          ? const Color(0xFF30D158)
                          : const Color(0xFFFF9F0A),
                ),
              ),
              if (_friendBalance != null && _friendBalance != Decimal.zero) ...[
                const SizedBox(height: 16),
                CupertinoButton(
                  color: CupertinoColors.activeBlue,
                  borderRadius: BorderRadius.circular(20),
                  onPressed: _openSettleUp,
                  child: const Text('Settle Up', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ]
            ],
          ),
        ),
        const SizedBox(height: 32),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Text(
            'SHARED GROUPS',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.8),
          ),
        ),
        if (_sharedGroups.isEmpty)
          EmptyState(
            icon: CupertinoIcons.group,
            message: 'No shared groups with ${widget.friend.displayName}.',
          )
        else
          GlassCard(
            borderRadius: 18,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < _sharedGroups.length; i++) ...[
                  if (i > 0)
                    Container(height: 1, color: CupertinoColors.separator.resolveFrom(context)),
                  CupertinoListTile.notched(
                    leadingSize: 36,
                    leading: Container(
                      decoration: BoxDecoration(
                        color: CupertinoColors.activeOrange.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(CupertinoIcons.group_solid, color: CupertinoColors.activeOrange, size: 20),
                    ),
                    title: Text(_sharedGroups[i].groupName),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () {
                      AppHaptics.light();
                      Navigator.of(context).push(
                        CupertinoPageRoute(
                          builder: (_) => GroupDashboardScreen(
                            groupId: _sharedGroups[i].id,
                            groupName: _sharedGroups[i].groupName,
                            currency: _sharedGroups[i].currency,
                          ),
                        ),
                      );
                    },
                  ),
                ]
              ],
            ),
          ),
      ],
    );
  }

  // ── Expenses Tab ────────────────────────────────────────────────────────
  Widget _buildExpensesTab(bool isDark) {
    if (_expenses.isEmpty) {
      return EmptyState(
        key: const ValueKey('expenses'),
        icon: CupertinoIcons.doc_plaintext,
        message: 'No direct expenses yet.',
      );
    }

    final grouped = <String, List<Expense>>{};
    for (final e in _expenses) {
      final key = DateFormat('MMMM yyyy').format(e.createdAt.toLocal());
      (grouped[key] ??= []).add(e);
    }

    return Column(
      key: const ValueKey('expenses'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in grouped.entries) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8, top: 16),
            child: Text(
              entry.key.toUpperCase(),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          GlassCard(
            borderRadius: 18,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < entry.value.length; i++) ...[
                  if (i > 0)
                    Container(height: 1, color: CupertinoColors.separator.resolveFrom(context)),
                  _buildExpenseTile(entry.value[i], isDark),
                ]
              ],
            ),
          ),
        ]
      ],
    );
  }

  Widget _buildExpenseTile(Expense expense, bool isDark) {
    final Map<String, String> nameOf = {
      if (_myId != null) _myId!: 'You',
      widget.friend.id: widget.friend.displayName,
    };
    
    String payerName = 'Someone';
    if (expense.payments.isNotEmpty) {
      payerName = nameOf[expense.payments.first.userId] ?? 'Unknown';
    }

    return CupertinoListTile.notched(
      leadingSize: 42,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0xFF5E5CE6).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          iconForCategory(expense.category),
          color: const Color(0xFF5E5CE6),
          size: 20,
        ),
      ),
      title: Text(expense.description, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('Paid by $payerName', style: const TextStyle(fontSize: 13)),
      additionalInfo: Text(
        formatMoney(expense.totalAmount, 'PKR'),
        style: const TextStyle(fontWeight: FontWeight.w600, color: CupertinoColors.label),
      ),
    );
  }

  // ── Balances Tab ────────────────────────────────────────────────────────
  Widget _buildBalancesTab(bool isDark) {
    if (_directBalances == null || _directBalances!.balances.isEmpty) {
      return EmptyState(
        key: const ValueKey('balances'),
        icon: CupertinoIcons.money_dollar_circle,
        message: 'No direct balances to show.',
      );
    }

    return Column(
      key: const ValueKey('balances'),
      children: [
        GlassCard(
          borderRadius: 18,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final entry in _directBalances!.balances.entries) ...[
                if (entry.key != _directBalances!.balances.keys.first)
                  Container(height: 1, color: CupertinoColors.separator.resolveFrom(context)),
                CupertinoListTile.notched(
                  leadingSize: 36,
                  leading: UserAvatar(
                    url: entry.key == widget.friend.id ? widget.friend.avatarUrl : null,
                    size: 36,
                  ),
                  title: Text(entry.key == _myId ? 'You' : widget.friend.displayName),
                  additionalInfo: Text(
                    formatMoney(entry.value, 'PKR'),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: entry.value >= Decimal.zero
                          ? const Color(0xFF30D158)
                          : const Color(0xFFFF9F0A),
                    ),
                  ),
                ),
              ]
            ],
          ),
        )
      ],
    );
  }
}

class _FriendDetailsHeaderDelegate extends SliverPersistentHeaderDelegate {
  _FriendDetailsHeaderDelegate({
    required this.friend,
    required this.balanceString,
    required this.balanceColor,
    required this.safeTop,
    required this.onMoreOptions,
  });

  final AppUser friend;
  final String balanceString;
  final Color balanceColor;
  final double safeTop;
  final VoidCallback onMoreOptions;

  @override
  double get minExtent => safeTop + 54;
  @override
  double get maxExtent => safeTop + 260; // Increased for large hero header

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final expandedOpacity = (1 - t * 2.0).clamp(0.0, 1.0);
    final collapsedOpacity = ((t - 0.7) * 3.0).clamp(0.0, 1.0);
    final avatarSize = ui.lerpDouble(96, 32, t)!;
    final titleSize = ui.lerpDouble(28, 17, t)!;

    // Helper to generate a stable, vibrant gradient based on the friend's name
    final h = friend.displayName.hashCode.abs() % 360;
    final gradient = [
      HSLColor.fromAHSL(1, h.toDouble(), 0.70, 0.45).toColor(),
      HSLColor.fromAHSL(1, ((h + 60) % 360).toDouble(), 0.65, 0.35).toColor(),
    ];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
      ),
      padding: EdgeInsets.only(top: safeTop),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Decorative Shape 1: Top Right Circle
          Positioned(
            top: -40,
            right: -20,
            child: Opacity(
              opacity: expandedOpacity * 0.4,
              child: Container(
                width: 150,
                height: 150,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white24,
                ),
              ),
            ),
          ),
          // Decorative Shape 2: Bottom Left Blob/Circle
          Positioned(
            bottom: -30,
            left: -40,
            child: Opacity(
              opacity: expandedOpacity * 0.3,
              child: Container(
                width: 200,
                height: 200,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white24,
                ),
              ),
            ),
          ),
          // Back Button
          Positioned(
            top: 0,
            left: 0,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              onPressed: () => Navigator.of(context).pop(),
              child: const Icon(CupertinoIcons.back, color: CupertinoColors.white),
            ),
          ),
          // More Options Button
          Positioned(
            top: 0,
            right: 0,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              onPressed: onMoreOptions,
              child: const Icon(CupertinoIcons.ellipsis_vertical, color: CupertinoColors.white),
            ),
          ),
          // Collapsed Title
          if (collapsedOpacity > 0)
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Opacity(
                  opacity: collapsedOpacity,
                  child: Text(
                    friend.displayName,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: CupertinoColors.white,
                    ),
                  ),
                ),
              ),
            ),
          // Expanded Hero Content
          if (expandedOpacity > 0)
            Align(
              alignment: Alignment.center,
              child: Opacity(
                opacity: expandedOpacity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: UserAvatar(url: friend.avatarUrl, size: avatarSize),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      friend.displayName,
                      style: TextStyle(
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: CupertinoColors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        balanceString,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: balanceColor,
                        ),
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

  @override
  bool shouldRebuild(covariant _FriendDetailsHeaderDelegate oldDelegate) =>
      friend != oldDelegate.friend ||
      balanceString != oldDelegate.balanceString ||
      balanceColor != oldDelegate.balanceColor;
}
