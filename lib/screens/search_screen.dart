import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/groups_service.dart';
import '../services/friends_service.dart';
import '../widgets/widgets.dart';
import 'group_dashboard_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();
  
  List<Group> _allGroups = [];
  List<AppUser> _allFriends = [];
  
  List<Group> _filteredGroups = [];
  List<AppUser> _filteredFriends = [];
  
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchCtrl.addListener(_onSearchChanged);
    // Autofocus the search bar
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final groups = await GroupsService.myGroups();
      final friendReqs = await FriendsService.friends();
      final friends = friendReqs.map((f) => f.otherUser).toList();
      
      if (!mounted) return;
      setState(() {
        _allGroups = groups.where((g) => !g.isDirect).toList();
        _allFriends = friends;
        _filteredGroups = _allGroups;
        _filteredFriends = _allFriends;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged() {
    final q = _searchCtrl.text.toLowerCase().trim();
    if (q.isEmpty) {
      setState(() {
        _filteredGroups = _allGroups;
        _filteredFriends = _allFriends;
      });
      return;
    }
    
    setState(() {
      _filteredGroups = _allGroups
          .where((g) => g.groupName.toLowerCase().contains(q))
          .toList();
      _filteredFriends = _allFriends
          .where((f) => 
              f.displayName.toLowerCase().contains(q) || 
              (f.email ?? '').toLowerCase().contains(q))
          .toList();
    });
  }
  
  void _openGroup(Group group) {
    AppHaptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => GroupDashboardScreen(
          groupId: group.id,
          groupName: group.groupName,
          currency: group.currency,
        ),
      ),
    );
  }

  void _openFriend(AppUser friend) {
    AppHaptics.light();
    // Direct chat opens as a group dashboard in direct mode
    // (Assuming backend sets up a direct group automatically or we just use group dashboard)
    // Finding the direct group is complex in UI, so we just show an alert for this demo
    showCupertinoDialog(
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: Text(friend.displayName),
        content: Text('Direct messages/expenses with ${friend.displayName} will appear here.'),
        actions: [
          CupertinoDialogAction(
            child: const Text('OK'),
            onPressed: () => Navigator.of(context).pop(),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return CupertinoPageScaffold(
      backgroundColor: isDark ? CupertinoColors.systemBackground : CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          child: const Icon(CupertinoIcons.back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        middle: CupertinoSearchTextField(
          controller: _searchCtrl,
          focusNode: _focusNode,
          placeholder: 'Search groups & friends...',
          style: TextStyle(color: CupertinoColors.label.resolveFrom(context)),
        ),
      ),
      child: SafeArea(
        child: _loading 
            ? const Center(child: CupertinoActivityIndicator())
            : _buildResults(isDark),
      ),
    );
  }

  Widget _buildResults(bool isDark) {
    final noResults = _filteredGroups.isEmpty && _filteredFriends.isEmpty;
    
    if (noResults) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(CupertinoIcons.search, size: 60, color: CupertinoColors.systemGrey.withValues(alpha: 0.5)),
            const SizedBox(height: 16),
            const Text(
              'No results found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: CupertinoColors.systemGrey),
            ),
          ],
        ),
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (_filteredGroups.isNotEmpty) ...[
          _SectionTitle(title: 'Groups'),
          for (final g in _filteredGroups)
            _ResultTile(
              title: g.groupName,
              subtitle: '${g.currency} based group',
              icon: CupertinoIcons.person_3_fill,
              color: AppColors.gradGreen,
              onTap: () => _openGroup(g),
            ),
          const SizedBox(height: 16),
        ],
        
        if (_filteredFriends.isNotEmpty) ...[
          _SectionTitle(title: 'Friends'),
          for (final f in _filteredFriends)
            _ResultTile(
              title: f.displayName,
              subtitle: f.email ?? '',
              icon: CupertinoIcons.person_fill,
              color: AppColors.gradTeal,
              onTap: () => _openFriend(f),
              avatarUrl: f.avatarUrl,
            ),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
    this.avatarUrl,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      borderRadius: 16,
      onTap: onTap,
      child: Row(
        children: [
          if (avatarUrl != null)
            UserAvatar(url: avatarUrl, size: 40)
          else
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: CupertinoColors.secondaryLabel.resolveFrom(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(CupertinoIcons.chevron_right, size: 16, color: CupertinoColors.tertiaryLabel.resolveFrom(context)),
        ],
      ),
    );
  }
}
