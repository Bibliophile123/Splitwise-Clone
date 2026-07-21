import 'dart:async';
import 'dart:ui' as ui;

import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Colors;

import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/balances_service.dart';
import '../services/friends_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';
import 'add_friend_screen.dart';
import 'friend_details_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

typedef _FriendsData = (
  List<FriendRequest>,
  List<FriendRequest>,
  List<FriendRequest>,
  Map<String, Decimal>,
);

class _FriendsScreenState extends State<FriendsScreen> {
  _FriendsData? _data;
  bool _loading = true;
  Object? _error;
  String _searchQuery = '';
  final Set<String> _pendingDeletions = {};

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

  Future<_FriendsData> _fetch() async {
    final results = await (
      FriendsService.friends(),
      FriendsService.incomingRequests(),
      FriendsService.outgoingRequests(),
    ).wait;
    var balances = <String, Decimal>{};
    final myId = await UserService.currentPublicUserId();
    if (myId != null) {
      try {
        balances = (await BalancesService.getFriendBalances(myId)).balances;
      } catch (_) {
        // Suppress errors for balances
      }
    }
    return (results.$1, results.$2, results.$3, balances);
  }

  Future<void> _openAddFriend() async {
    AppHaptics.light();
    final sent = await Navigator.of(context, rootNavigator: true).push<bool>(
      CupertinoPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => const AddFriendScreen(),
      ),
    );
    if (sent == true) unawaited(_load());
  }

  Future<void> _respond(FriendRequest request, bool accept) async {
    AppHaptics.light();
    try {
      if (accept) {
        await FriendsService.acceptRequest(request.id);
      } else {
        await FriendsService.declineRequest(request.id);
      }
      unawaited(_load());
    } catch (e) {
      if (mounted) _showError(context, e);
    }
  }

  Future<void> _removeOrCancelOptimistically(FriendRequest request) async {
    setState(() => _pendingDeletions.add(request.id));
    try {
      await FriendsService.removeOrCancel(request.id);
      AppHaptics.medium();
    } catch (e) {
      AppHaptics.error();
      setState(() => _pendingDeletions.remove(request.id));
      if (mounted) _showError(context, e);
    }
  }

  Future<void> _removeOrCancel(FriendRequest request) async {
    try {
      await FriendsService.removeOrCancel(request.id);
      unawaited(_load());
    } catch (e) {
      if (mounted) _showError(context, e);
    }
  }

  static void _showError(BuildContext context, Object e) {
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Something went wrong'),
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

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return CupertinoPageScaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      child: CustomScrollView(
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _FriendsHeaderDelegate(
              safeTop: MediaQuery.of(context).padding.top,
              onAddTap: _openAddFriend,
              onSearchChanged: (q) => setState(() => _searchQuery = q.toLowerCase()),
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
              child: Builder(builder: _buildBody),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading && _data == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 60),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }
    if (_error != null && _data == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text('Couldn\u2019t load friends: $_error')),
      );
    }

    final (allFriends, allIncoming, allOutgoing, balances) = _data!;
    
    // Filter out deletions and apply search query
    var friends = allFriends.where((r) => !_pendingDeletions.contains(r.id)).toList();
    var incoming = allIncoming.where((r) => !_pendingDeletions.contains(r.id)).toList();
    var outgoing = allOutgoing.where((r) => !_pendingDeletions.contains(r.id)).toList();

    if (_searchQuery.isNotEmpty) {
      friends = friends.where((f) => 
        f.otherUser.displayName.toLowerCase().contains(_searchQuery) ||
        (f.otherUser.email?.toLowerCase().contains(_searchQuery) ?? false)
      ).toList();
      incoming = incoming.where((f) => 
        f.otherUser.displayName.toLowerCase().contains(_searchQuery) ||
        (f.otherUser.email?.toLowerCase().contains(_searchQuery) ?? false)
      ).toList();
      outgoing = outgoing.where((f) => 
        f.otherUser.displayName.toLowerCase().contains(_searchQuery) ||
        (f.otherUser.email?.toLowerCase().contains(_searchQuery) ?? false)
      ).toList();
    }

    if (friends.isEmpty && incoming.isEmpty && outgoing.isEmpty) {
      if (_searchQuery.isNotEmpty) {
        return EmptyState(
          icon: CupertinoIcons.search,
          message: 'No friends found matching "$_searchQuery".',
        );
      }
      return EmptyState(
        icon: CupertinoIcons.person_2,
        message: 'No friends yet.\nFind people to split expenses with.',
        actionLabel: 'Add Friend',
        onAction: _openAddFriend,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (incoming.isNotEmpty) ...[
          _SectionHeader(label: 'REQUESTS', count: incoming.length),
          for (final r in incoming)
            _RequestTile(
              request: r,
              onAccept: () => _respond(r, true),
              onDecline: () => _respond(r, false),
            ),
          const SizedBox(height: 8),
        ],
        if (outgoing.isNotEmpty) ...[
          const _SectionHeader(label: 'SENT'),
          for (final r in outgoing)
            _OutgoingTile(
              request: r,
              onCancel: haptic(() => _removeOrCancel(r)),
            ),
          const SizedBox(height: 8),
        ],
        if (friends.isNotEmpty) ...[
          const _SectionHeader(label: 'FRIENDS'),
          for (final r in friends)
            Dismissible(
              key: Key(r.id),
              direction: DismissDirection.endToStart,
              background: Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: CupertinoColors.destructiveRed,
                  borderRadius: BorderRadius.circular(18),
                ),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(CupertinoIcons.delete, color: CupertinoColors.white),
              ),
              confirmDismiss: (_) async {
                AppHaptics.light();
                await _removeOrCancelOptimistically(r);
                return true;
              },
              child: GestureDetector(
                onLongPress: () => _confirmRemove(r),
                child: _FriendTile(
                  request: r,
                  balance: balances[r.otherUser.id],
                  onTap: () => _openFriend(r.otherUser),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _openFriend(AppUser friend) async {
    AppHaptics.light();
    showCupertinoDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CupertinoActivityIndicator()),
    );
    try {
      final group = await GroupsService.getOrCreateDirectGroup(friend.id);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      Navigator.of(context).push(
        CupertinoPageRoute<void>(
          builder: (_) => FriendDetailsScreen(
            friend: friend,
            directGroupId: group.id,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      _showError(context, e);
    }
  }

  Future<void> _confirmRemove(FriendRequest r) async {
    AppHaptics.light();
    final confirmed = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text('Remove ${r.otherUser.displayName}?'),
        message: const Text('Existing shared groups will be unaffected.'),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (confirmed == true) {
      AppHaptics.medium();
      _removeOrCancelOptimistically(r);
    }
  }
}

class _FriendsHeaderDelegate extends SliverPersistentHeaderDelegate {
  _FriendsHeaderDelegate({required this.safeTop, required this.onAddTap, required this.onSearchChanged});
  final double safeTop;
  final VoidCallback onAddTap;
  final ValueChanged<String> onSearchChanged;

  @override
  double get minExtent => safeTop + 88.0; 
  @override
  double get maxExtent => safeTop + 100.0;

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
          padding: EdgeInsets.fromLTRB(16, safeTop + 8, 16, ui.lerpDouble(12, 6, t)!),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Friends',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: CupertinoColors.label.resolveFrom(context),
                        ),
                      ),
                      Text(
                        'Your expense circle',
                        style: TextStyle(
                          fontSize: 14,
                          color: CupertinoColors.secondaryLabel.resolveFrom(context),
                        ),
                      ),
                    ],
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: onAddTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF32ADE6), Color(0xFF007AFF)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.add, color: Colors.white, size: 16),
                          SizedBox(width: 4),
                          Text('Add', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _FriendsHeaderDelegate oldDelegate) => true;
}

// ── Tile sub-widgets ───────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, this.count});
  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: CupertinoTheme.of(context).primaryColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: CupertinoTheme.of(context).primaryColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.request, required this.onAccept, required this.onDecline});
  final FriendRequest request;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
      child: Row(
        children: [
          UserAvatar(url: request.otherUser.avatarUrl, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(request.otherUser.displayName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                Text(request.otherUser.email ?? '', style: TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel.resolveFrom(context))),
              ],
            ),
          ),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: CupertinoColors.activeGreen,
            minimumSize: Size.zero,
            borderRadius: BorderRadius.circular(20),
            onPressed: onAccept,
            child: const Text('Accept', style: TextStyle(color: CupertinoColors.white, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: CupertinoColors.systemRed.withValues(alpha: 0.12),
            minimumSize: Size.zero,
            borderRadius: BorderRadius.circular(20),
            onPressed: onDecline,
            child: Text('Decline', style: TextStyle(color: CupertinoColors.systemRed.resolveFrom(context), fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _OutgoingTile extends StatelessWidget {
  const _OutgoingTile({required this.request, required this.onCancel});
  final FriendRequest request;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderRadius: 18,
      child: Row(
        children: [
          UserAvatar(url: request.otherUser.avatarUrl, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(request.otherUser.displayName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                Text('Pending', style: TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel.resolveFrom(context))),
              ],
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: onCancel,
            child: Text('Cancel', style: TextStyle(color: CupertinoColors.secondaryLabel.resolveFrom(context))),
          ),
        ],
      ),
    );
  }
}

class _FriendTile extends StatelessWidget {
  const _FriendTile({required this.request, required this.balance, required this.onTap});
  final FriendRequest request;
  final Decimal? balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gradIndex = request.otherUser.id.hashCode % 3;
    final grad = [
      [const Color(0xFF64D2FF), const Color(0xFF2998FF)],
      [const Color(0xFFFF7A96), const Color(0xFFFF4D79)],
      [const Color(0xFF7AE096), const Color(0xFF4DD86D)],
    ][gradIndex];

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
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
                      ),
                      child: UserAvatar(url: request.otherUser.avatarUrl, size: 52),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            request.otherUser.displayName,
                            style: const TextStyle(
                              color: CupertinoColors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          if (request.otherUser.email?.isNotEmpty == true) ...[
                            const SizedBox(height: 2),
                            Text(
                              request.otherUser.email!,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 13,
                              ),
                            ),
                          ]
                        ],
                      ),
                    ),
                    _BalanceBadge(balance: balance),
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

class _BalanceBadge extends StatelessWidget {
  const _BalanceBadge({required this.balance});
  final Decimal? balance;

  @override
  Widget build(BuildContext context) {
    if (balance == null || balance == Decimal.zero) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.20),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'settled',
          style: TextStyle(fontSize: 12, color: CupertinoColors.white, fontWeight: FontWeight.w600),
        ),
      );
    }

    final owesYou = balance! > Decimal.zero;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: owesYou ? 0.30 : 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            owesYou ? 'owes you' : 'you owe', 
            style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.8), fontWeight: FontWeight.w600),
          ),
          Text(
            balance!.abs().toStringAsFixed(2), 
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
