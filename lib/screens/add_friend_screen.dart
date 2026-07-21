import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/haptics.dart';

import '../models/models.dart';
import '../services/friends_service.dart';
import '../widgets/widgets.dart';

class AddFriendScreen extends StatefulWidget {
  const AddFriendScreen({super.key});

  @override
  State<AddFriendScreen> createState() => _AddFriendScreenState();
}

class _AddFriendScreenState extends State<AddFriendScreen> {
  final _controller = TextEditingController();
  Future<List<AppUser>>? _results;
  final _sentTo = <String>{};
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search(String query) {
    setState(() {
      _query = query;
      if (query.trim().isEmpty) {
        _results = null;
      } else {
        _results = FriendsService.searchUsers(query);
      }
    });
  }

  Future<void> _send(AppUser user) async {
    AppHaptics.light();
    try {
      await FriendsService.sendRequest(user.id);
      if (mounted) setState(() => _sentTo.add(user.id));
      AppHaptics.medium();
    } catch (e) {
      if (mounted) {
        AppHaptics.error();
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Couldn\u2019t send request'),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return CupertinoPageScaffold(
      backgroundColor: isDark ? CupertinoColors.systemBackground : CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: Colors.transparent,
        border: null,
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).pop(_sentTo.isNotEmpty),
          child: Icon(CupertinoIcons.clear, color: CupertinoColors.label.resolveFrom(context)),
        ),
      ),
      child: SafeArea(
        child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add Friend',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: CupertinoColors.label.resolveFrom(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Find people to split expenses with',
                        style: TextStyle(
                          fontSize: 16,
                          color: CupertinoColors.secondaryLabel.resolveFrom(context),
                        ),
                      ),
                    ],
                  ),
                ),
                
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.white).withValues(alpha: isDark ? 0.15 : 0.6),
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                        width: 0.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 16),
                        Icon(CupertinoIcons.search, color: CupertinoColors.secondaryLabel.resolveFrom(context)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CupertinoTextField(
                            controller: _controller,
                            placeholder: 'Name, email or username',
                            placeholderStyle: TextStyle(color: CupertinoColors.tertiaryLabel.resolveFrom(context)),
                            style: TextStyle(color: CupertinoColors.label.resolveFrom(context)),
                            decoration: null,
                            autofocus: true,
                            onChanged: _search,
                            onSubmitted: _search,
                          ),
                        ),
                        if (_query.isNotEmpty)
                          CupertinoButton(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            onPressed: () {
                              _controller.clear();
                              _search('');
                            },
                            child: Icon(CupertinoIcons.clear_thick_circled, color: CupertinoColors.secondaryLabel.resolveFrom(context), size: 18),
                          ),
                      ],
                    ),
                  ),
                ),

                Expanded(
                  child: _buildResults(),
                ),

                // Secondary Actions
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _SecondaryActionButton(
                              icon: CupertinoIcons.link,
                              label: 'Copy Invite Link',
                              onTap: () {
                                Clipboard.setData(const ClipboardData(text: 'https://splitbot.app/invite'));
                                AppHaptics.medium();
                                showCupertinoDialog(
                                  context: context,
                                  builder: (_) => CupertinoAlertDialog(
                                    title: const Text('Link Copied'),
                                    content: const Text('Invite link copied to clipboard.'),
                                    actions: [
                                      CupertinoDialogAction(child: const Text('OK'), onPressed: () => Navigator.of(context).pop())
                                    ],
                                  )
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _SecondaryActionButton(
                              icon: CupertinoIcons.share,
                              label: 'Share Invite',
                              onTap: () async {
                                AppHaptics.light();
                                try {
                                  final box = context.findRenderObject() as RenderBox?;
                                  // ignore: deprecated_member_use
                                  await Share.share(
                                    'Join me on SplitBot! Use my invite link: https://splitbot.app/invite',
                                    sharePositionOrigin: box != null ? box.localToGlobal(Offset.zero) & box.size : null,
                                  );
                                } catch (e) {
                                  if (context.mounted) {
                                    showCupertinoDialog(
                                      context: context,
                                      builder: (_) => CupertinoAlertDialog(
                                        title: const Text('Error'),
                                        content: Text('Could not share: $e'),
                                        actions: [
                                          CupertinoDialogAction(
                                            child: const Text('OK'),
                                            onPressed: () => Navigator.of(context).pop(),
                                          )
                                        ],
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.of(context).pop(_sentTo.isNotEmpty),
                        child: Text(
                          'View Pending Requests',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: CupertinoTheme.of(context).primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      ),
    );
  }

  Widget _buildResults() {
    if (_results == null) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: CupertinoColors.activeBlue.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(CupertinoIcons.person_add_solid, size: 48, color: CupertinoColors.activeBlue),
              ),
              const SizedBox(height: 16),
              const Text(
                'Search for friends',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: CupertinoColors.systemGrey),
              ),
            ],
          ),
        ),
      );
    }

    return FutureBuilder<List<AppUser>>(
      future: _results,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CupertinoActivityIndicator(radius: 14));
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: CupertinoColors.systemRed)));
        }
        
        final results = snapshot.data ?? [];
        if (results.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.person_badge_minus, size: 48, color: CupertinoColors.systemGrey),
                SizedBox(height: 16),
                Text(
                  'No results found',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: CupertinoColors.systemGrey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          itemCount: results.length,
          itemBuilder: (context, index) {
            final u = results[index];
            final sent = _sentTo.contains(u.id);
            return GlassCard(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              borderRadius: 16,
              child: Row(
                children: [
                  UserAvatar(url: u.avatarUrl, size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(u.displayName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                        const SizedBox(height: 2),
                        Text(
                          u.email ?? u.whatsappPhone ?? '',
                          style: TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel.resolveFrom(context)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: sent
                        ? Container(
                            key: const ValueKey('sent'),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF30D158).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFF30D158).withValues(alpha: 0.3)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(CupertinoIcons.checkmark_alt, size: 14, color: Color(0xFF30D158)),
                                SizedBox(width: 4),
                                Text('Sent', style: TextStyle(color: Color(0xFF30D158), fontSize: 13, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          )
                        : CupertinoButton(
                            key: const ValueKey('add'),
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            onPressed: () => _send(u),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF32ADE6), Color(0xFF007AFF)],
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(CupertinoIcons.add, size: 14, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text('Add', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _SecondaryActionButton extends StatelessWidget {
  const _SecondaryActionButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: (isDark ? Colors.white : Colors.white).withValues(alpha: isDark ? 0.1 : 0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: CupertinoTheme.of(context).primaryColor, size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
