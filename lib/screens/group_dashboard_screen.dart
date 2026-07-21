import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/category_icons.dart';
import '../core/currency.dart';
import '../core/env.dart';
import '../core/haptics.dart';
import '../core/route_transition_mixin.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/balances_service.dart';
import '../services/expenses_service.dart';
import '../services/groups_service.dart';
import '../services/realtime_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';
import 'add_expense_screen.dart';
import 'expense_comments_screen.dart';
import 'group_settings_screen.dart';
import 'settle_up_screen.dart';

// ─── Payer label (reused from expenses_screen logic) ────────────────────────────
String _payerLabel(Expense e, Map<String, String> nameOf) {
  if (e.payments.length <= 1) return nameOf[e.payerId] ?? 'Someone';
  final first = nameOf[e.payments.first.userId] ?? e.payments.first.userId;
  final rest = e.payments.length - 1;
  return '$first & ${rest == 1 ? (nameOf[e.payments[1].userId] ?? 'other') : '$rest others'}';
}

// ─── Color helper (stable per group name) ───────────────────────────────────────
List<Color> _groupGradient(String name) {
  final h = name.hashCode.abs() % 360;
  return [
    HSLColor.fromAHSL(1, h.toDouble(), 0.65, 0.40).toColor(),
    HSLColor.fromAHSL(1, ((h + 40) % 360).toDouble(), 0.60, 0.30).toColor(),
  ];
}

// ════════════════════════════════════════════════════════════════════════════════
// Group Dashboard Screen
// ════════════════════════════════════════════════════════════════════════════════

class GroupDashboardScreen extends StatefulWidget {
  const GroupDashboardScreen({
    super.key,
    required this.groupId,
    required this.groupName,
    this.currency = 'PKR',
    this.isDirect = false,
  });

  final String groupId;
  final String groupName;
  final String currency;
  final bool isDirect;

  @override
  State<GroupDashboardScreen> createState() => _GroupDashboardScreenState();
}

class _GroupDashboardScreenState extends State<GroupDashboardScreen>
    with TickerProviderStateMixin, RouteTransitionMixin<GroupDashboardScreen> {
  // ── Data ────────────────────────────────────────────────────────────────────
  GroupBalances? _balances;
  List<AppUser> _members = [];
  List<Expense> _expenses = [];
  String? _myId;
  bool _loading = true;
  Object? _error;
  GroupRealtimeSubscription? _sub;
  final Set<String> _deletingIds = {};

  // ── Pending (deferred until transition complete) ─────────────────────────────
  ({GroupBalances b, List<AppUser> m, List<Expense> e, String? myId})? _pending;
  Object? _pendingError;

  // ── UI ───────────────────────────────────────────────────────────────────────
  late final TabController _tabCtrl =
      TabController(length: 4, vsync: this)..addListener(_onTabChange);
  late final AnimationController _fabCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );
  final _scrollCtrl = ScrollController();
  bool _fabExtended = true;
  int _tab = 0;

  void _onTabChange() => setState(() => _tab = _tabCtrl.index);

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _load();
    _sub = GroupRealtimeSubscription(widget.groupId, _load);
  }

  void _onScroll() {
    final ext = _scrollCtrl.offset < 80;
    if (ext != _fabExtended) {
      setState(() => _fabExtended = ext);
      if (ext) {
        _fabCtrl.forward();
      } else {
        _fabCtrl.reverse();
      }
    }
  }

  @override
  void onTransitionComplete() {
    if (!mounted) return;
    if (_pending != null) {
      final p = _pending!;
      setState(() {
        _balances = p.b;
        _members = p.m;
        _expenses = p.e;
        _myId = p.myId;
        _error = null;
        _loading = false;
      });
      _pending = null;
    } else if (_pendingError != null) {
      setState(() {
        _error = _pendingError;
        _loading = false;
      });
      _pendingError = null;
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _fabCtrl.dispose();
    _scrollCtrl.dispose();
    _sub?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_balances == null && mounted) setState(() => _loading = true);
    try {
      final myId = await UserService.currentPublicUserId();
      final (bal, mem, exp) = await (
        BalancesService.getBalances(widget.groupId),
        GroupsService.members(widget.groupId),
        ExpensesService.listExpenses(widget.groupId),
      ).wait;
      if (!mounted) return;
      if (!transitionCompleted) {
        _pending = (b: bal, m: mem, e: exp, myId: myId);
        return;
      }
      setState(() {
        _balances = bal;
        _members = mem;
        _expenses = exp;
        _myId = myId;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (!transitionCompleted) {
        _pendingError = e;
        return;
      }
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  // ── Navigation ───────────────────────────────────────────────────────────────
  Future<void> _openAddExpense() async {
    AppHaptics.light();
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AddExpenseScreen(
          groupId: widget.groupId,
          currency: widget.currency,
        ),
      ),
    );
    _load();
  }

  void _openExpenseDetail(Expense expense) {
    AppHaptics.light();
    final nameOf = {for (final m in _members) m.id: m.displayName};
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => _ExpenseDetailPage(
          expense: expense,
          groupId: widget.groupId,
          currency: widget.currency,
          nameOf: nameOf,
          onDeleted: _load,
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    AppHaptics.light();
    final gone = await Navigator.of(context, rootNavigator: true)
        .push<bool>(CupertinoPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) => GroupSettingsScreen(
        groupId: widget.groupId,
        groupName: widget.groupName,
      ),
    ));
    if (!mounted) return;
    if (gone == true) {
      Navigator.of(context).pop();
    } else {
      _load();
    }
  }

  Future<void> _settleSuggestion(SuggestedSettlement s) async {
    AppHaptics.light();
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => SettleUpScreen(
          groupId: widget.groupId,
          currency: widget.currency,
          prefillDebtorId: s.debtorId,
          prefillCreditorId: s.creditorId,
          prefillAmount: s.amount,
        ),
      ),
    );
    _load();
  }

  Future<void> _deleteExpense(Expense expense) async {
    final confirm = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Delete Expense?'),
        content: const Text('This action cannot be undone. Are you sure you want to permanently delete this expense?'),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _deletingIds.add(expense.id));
    try {
      await ExpensesService.deleteExpense(expense.id);
      AppHaptics.medium();
      _load();
    } catch (e) {
      AppHaptics.warning();
      if (mounted) setState(() => _deletingIds.remove(expense.id));
    }
  }

  // ── Computed ─────────────────────────────────────────────────────────────────
  Decimal? get _myBalance =>
      (_myId != null && _balances != null) ? _balances!.balances[_myId] : null;

  Map<String, String> get _nameOf =>
      {for (final m in _members) m.id: m.displayName};

  // ── Build ─────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (!Env.isApiConfigured) {
      return CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          middle: Text(widget.groupName),
        ),
        child: EmptyState(
          icon: CupertinoIcons.wifi_slash,
          message: 'Backend not configured.',
        ),
      );
    }

    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final gradient = _groupGradient(widget.groupName);
    final safeTop = MediaQuery.of(context).padding.top;

    return CupertinoPageScaffold(
      backgroundColor:
          isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      child: Stack(
        children: [
          // ── Main scroll ────────────────────────────────────────────────────
          CustomScrollView(
            controller: _scrollCtrl,
            physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              // Collapsible group header
              SliverPersistentHeader(
                pinned: true,
                delegate: _GroupHeaderDelegate(
                  groupName: widget.groupName,
                  gradient: gradient,
                  myBalance: _myBalance,
                  currency: widget.currency,
                  isDirect: widget.isDirect,
                  isDark: isDark,
                  safeTop: safeTop,
                  maxExtent: 270,
                  minExtent: safeTop + 54,
                  onBack: () => Navigator.of(context).pop(),
                  onSettings: _openSettings,
                ),
              ),

              // Balance summary card
              SliverToBoxAdapter(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: (_loading && _balances == null)
                      ? _ShimmerBox(height: 90, margin: const EdgeInsets.fromLTRB(16, 12, 16, 0))
                      : _BalanceSummaryCard(
                          myBalance: _myBalance,
                          currency: widget.currency,
                          isDark: isDark,
                        ),
                ),
              ),

              // Sticky tab bar
              SliverPersistentHeader(
                pinned: true,
                delegate: _DashTabBarDelegate(
                  tabCtrl: _tabCtrl,
                  isDark: isDark,
                ),
              ),

              // Pull-to-refresh
              CupertinoSliverRefreshControl(
                onRefresh: () async {
                  AppHaptics.medium();
                  await _load();
                },
              ),

              // ── Tab content ────────────────────────────────────────────────
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                sliver: SliverToBoxAdapter(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: KeyedSubtree(
                      key: ValueKey(_tab),
                      child: _buildTabContent(isDark),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // ── FAB ───────────────────────────────────────────────────────────
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 100, // Positioned above the bottom nav bar
            right: 20,
            child: _AddExpenseFAB(
              extended: _fabExtended,
              onTap: _openAddExpense,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent(bool isDark) {
    if (_loading && _balances == null) return _buildShimmer();
    if (_error != null && _balances == null) return _buildError();

    return switch (_tab) {
      0 => _buildExpensesTab(isDark),
      1 => _buildBalancesTab(isDark),
      2 => _buildSettleUpTab(isDark),
      _ => _buildTotalsTab(isDark),
    };
  }

  Widget _buildShimmer() => Column(
        children: [
          for (int i = 0; i < 5; i++)
            _ShimmerBox(
              height: 72,
              margin: const EdgeInsets.only(bottom: 10),
            ),
        ],
      );

  Widget _buildError() => Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Center(
          child: Column(
            children: [
              const Icon(CupertinoIcons.exclamationmark_circle,
                  size: 40, color: CupertinoColors.systemRed),
              const SizedBox(height: 12),
              const Text('Unable to load',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              const SizedBox(height: 6),
              Text('$_error',
                  style: const TextStyle(color: CupertinoColors.systemGrey),
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              CupertinoButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );

  // ── Tab: Expenses ────────────────────────────────────────────────────────────
  Widget _buildExpensesTab(bool isDark) {
    final visible = _expenses.where((e) => !_deletingIds.contains(e.id)).toList();
    if (visible.isEmpty) {
      return EmptyState(
        icon: CupertinoIcons.doc_plaintext,
        message: 'Nothing here yet.\nAdd your first expense to start tracking.',
      );
    }

    // Group by month
    final grouped = <String, List<Expense>>{};
    for (final e in visible) {
      final key = DateFormat('MMMM yyyy').format(e.createdAt.toLocal());
      (grouped[key] ??= []).add(e);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in grouped.entries) ...[
          _MonthHeader(label: entry.key.toUpperCase()),
          for (int i = 0; i < entry.value.length; i++)
            _ExpenseTile(
              expense: entry.value[i],
              nameOf: _nameOf,
              myId: _myId,
              currency: widget.currency,
              isDark: isDark,
              isLast: i == entry.value.length - 1,
              onTap: () => _openExpenseDetail(entry.value[i]),
              onDelete: () => _deleteExpense(entry.value[i]),
            ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  // ── Tab: Balances ────────────────────────────────────────────────────────────
  Widget _buildBalancesTab(bool isDark) {
    final bal = _balances?.balances ?? {};
    if (bal.isEmpty) {
      return EmptyState(
        icon: CupertinoIcons.money_dollar_circle,
        message: 'No expenses yet.',
      );
    }
    return Column(
      children: [
        for (final entry in bal.entries)
          _MemberBalanceTile(
            name: _nameOf[entry.key] ?? entry.key,
            amount: entry.value,
            currency: widget.currency,
            isDark: isDark,
            isMe: entry.key == _myId,
          ),
      ],
    );
  }

  // ── Tab: Settle Up ───────────────────────────────────────────────────────────
  Widget _buildSettleUpTab(bool isDark) {
    final suggestions = _balances?.suggestedSettlements ?? [];
    if (suggestions.isEmpty) {
      return EmptyState(
        icon: CupertinoIcons.checkmark_seal_fill,
        message: 'All settled up! 🎉\nNo outstanding balances.',
      );
    }
    return Column(
      children: [
        for (final s in suggestions)
          _SettlementCard(
            debtor: _nameOf[s.debtorId] ?? s.debtorId,
            creditor: _nameOf[s.creditorId] ?? s.creditorId,
            amount: s.amount,
            currency: widget.currency,
            isDark: isDark,
            onSettle: () => _settleSuggestion(s),
          ),
      ],
    );
  }

  // ── Tab: Totals ──────────────────────────────────────────────────────────────
  Widget _buildTotalsTab(bool isDark) {
    if (_expenses.isEmpty) {
      return EmptyState(icon: CupertinoIcons.chart_bar, message: 'No data yet.');
    }

    // Compute totals
    var totalSpent = Decimal.zero;
    var myShare = Decimal.zero;
    final categoryTotals = <String, Decimal>{};

    for (final e in _expenses) {
      totalSpent += e.totalAmount;
      for (final split in e.splits) {
        if (split.userId == _myId) myShare += split.calculatedAmountOwed;
      }
      categoryTotals[e.category] =
          (categoryTotals[e.category] ?? Decimal.zero) + e.totalAmount;
    }

    final sortedCats = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final border = isDark ? AppColors.glassBorderDark : AppColors.glassBorderLight;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Summary row
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Total Spent',
                value: formatMoney(totalSpent, widget.currency),
                icon: CupertinoIcons.money_dollar_circle_fill,
                color: const Color(0xFF5E5CE6),
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Your Share',
                value: formatMoney(myShare, widget.currency),
                icon: CupertinoIcons.person_fill,
                color: myShare > Decimal.zero
                    ? const Color(0xFFFF9F0A)
                    : const Color(0xFF30D158),
                isDark: isDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Count card
        _StatCard(
          label: 'Total Expenses',
          value: '${_expenses.length}',
          icon: CupertinoIcons.doc_text_fill,
          color: const Color(0xFF32ADE6),
          isDark: isDark,
          fullWidth: true,
        ),

        const SizedBox(height: 20),
        _SectionTitle(label: 'BY CATEGORY'),

        // Category breakdown
        GlassCard(
          padding: const EdgeInsets.all(0),
          borderRadius: 18,
          child: Column(
            children: [
              for (int i = 0; i < sortedCats.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    color: border.withValues(alpha: 0.5),
                    indent: 56,
                  ),
                _CategoryRow(
                  category: sortedCats[i].key,
                  amount: sortedCats[i].value,
                  total: totalSpent,
                  currency: widget.currency,
                  isDark: isDark,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════════
// Collapsible Group Header — SliverPersistentHeaderDelegate
// ════════════════════════════════════════════════════════════════════════════════

class _GroupHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _GroupHeaderDelegate({
    required this.groupName,
    required this.gradient,
    required this.myBalance,
    required this.currency,
    required this.isDirect,
    required this.isDark,
    required this.safeTop,
    required this.maxExtent,
    required this.minExtent,
    required this.onBack,
    required this.onSettings,
  });

  final String groupName;
  final List<Color> gradient;
  final Decimal? myBalance;
  final String currency;
  final bool isDirect;
  final bool isDark;
  final double safeTop;
  @override
  final double maxExtent;
  @override
  final double minExtent;
  final VoidCallback onBack;
  final VoidCallback onSettings;

  @override
  bool shouldRebuild(_GroupHeaderDelegate old) =>
      groupName != old.groupName ||
      myBalance != old.myBalance ||
      isDark != old.isDark;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final expandedOpacity = (1 - t * 1.5).clamp(0.0, 1.0);
    final collapsedOpacity = ((t - 0.6) * 2.5).clamp(0.0, 1.0);
    final avatarSize = lerpDouble(72, 32, t)!;
    final titleSize = lerpDouble(26, 17, t)!;

    final bal = myBalance;
    final balColor = bal == null || bal == Decimal.zero
        ? CupertinoColors.white
        : bal > Decimal.zero
            ? const Color(0xFF30D158)
            : const Color(0xFFFF9F0A);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // ── Gradient background ────────────────────────────────────────────
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradient,
              ),
            ),
          ),
        ),

        // ── Geometric decoration ───────────────────────────────────────────
        Positioned(
          right: -30,
          top: -30,
          child: _GeomCircle(size: 200, color: Colors.white.withValues(alpha: 0.07)),
        ),
        Positioned(
          left: -20,
          bottom: 0,
          child: _GeomCircle(size: 140, color: Colors.white.withValues(alpha: 0.05)),
        ),
        Positioned(
          right: 60,
          bottom: 20,
          child: _GeomCircle(size: 80, color: Colors.white.withValues(alpha: 0.06)),
        ),

        // ── Collapsed bar (fades in) ───────────────────────────────────────
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            height: safeTop + 54,
            color: Colors.black.withValues(alpha: collapsedOpacity * 0.3),
          ),
        ),

        // Safe-area spacing
        Positioned(
          top: safeTop,
          left: 0,
          right: 0,
          bottom: 0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                // ── Nav row ───────────────────────────────────────────────
                SizedBox(
                  height: 54,
                  child: Row(
                    children: [
                      // Back button
                      _NavButton(
                        icon: CupertinoIcons.back,
                        onTap: onBack,
                      ),
                      const SizedBox(width: 8),

                      // Collapsed avatar + name
                      Opacity(
                        opacity: collapsedOpacity,
                        child: Row(
                          children: [
                            _GroupAvatar(
                              name: groupName,
                              gradient: gradient,
                              size: 28,
                              collapsed: true,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              groupName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),

                      if (!isDirect)
                        _NavButton(
                          icon: CupertinoIcons.gear_alt,
                          onTap: onSettings,
                        ),
                    ],
                  ),
                ),

                // ── Expanded content (fades out on collapse) ──────────────
                Expanded(
                  child: Opacity(
                    opacity: expandedOpacity,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _GroupAvatar(
                          name: groupName,
                          gradient: gradient,
                          size: avatarSize,
                          collapsed: false,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          groupName,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: titleSize,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (bal != null && bal != Decimal.zero) ...[
                          const SizedBox(height: 6),
                          Text(
                            bal > Decimal.zero
                                ? 'You are owed ${formatMoney(bal, currency)}'
                                : 'You owe ${formatMoney(bal.abs(), currency)}',
                            style: TextStyle(
                              color: balColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ] else if (bal == Decimal.zero) ...[
                          const SizedBox(height: 6),
                          const Text(
                            'All settled up ✓',
                            style: TextStyle(
                              color: Color(0xBBFFFFFF),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

double? lerpDouble(double a, double b, double t) => a + (b - a) * t;

// ════════════════════════════════════════════════════════════════════════════════
// Tab bar delegate
// ════════════════════════════════════════════════════════════════════════════════

class _DashTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _DashTabBarDelegate({required this.tabCtrl, required this.isDark});
  final TabController tabCtrl;
  final bool isDark;

  static const _height = 60.0;
  static const _tabs = ['Expenses', 'Balances', 'Settle Up', 'Totals'];

  @override
  double get minExtent => _height;
  @override
  double get maxExtent => _height;

  @override
  bool shouldRebuild(_DashTabBarDelegate old) =>
      tabCtrl.index != old.tabCtrl.index || isDark != old.isDark;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final bg = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7);
    return Container(
      height: _height,
      color: bg,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: AnimatedBuilder(
        animation: tabCtrl,
        builder: (_, __) => Row(
          children: [
            for (int i = 0; i < _tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              _DashTab(
                label: _tabs[i],
                selected: tabCtrl.index == i,
                isDark: isDark,
                onTap: () {
                  AppHaptics.selection();
                  tabCtrl.animateTo(i);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DashTab extends StatelessWidget {
  const _DashTab({
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          height: 36,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.gradGreen
                : (isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                color: selected
                    ? CupertinoColors.white
                    : (isDark
                        ? const Color(0xFF8E8E93)
                        : const Color(0xFF3C3C43)),
                fontSize: 11.5,
                fontWeight:
                    selected ? FontWeight.w700 : FontWeight.w500,
              ),
              child: Text(label, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════════
// Sub-widgets
// ════════════════════════════════════════════════════════════════════════════════

// ── Balance summary card ────────────────────────────────────────────────────────
class _BalanceSummaryCard extends StatelessWidget {
  const _BalanceSummaryCard({
    required this.myBalance,
    required this.currency,
    required this.isDark,
  });
  final Decimal? myBalance;
  final String currency;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final bal = myBalance;
    if (bal == null) return const SizedBox.shrink();

    final isOwed = bal > Decimal.zero;
    final isEven = bal == Decimal.zero;
    final color = isEven
        ? AppColors.gradTeal
        : isOwed
            ? AppColors.positive
            : const Color(0xFFFF9F0A);
    final icon = isEven
        ? CupertinoIcons.checkmark_seal_fill
        : isOwed
            ? CupertinoIcons.arrow_down_circle_fill
            : CupertinoIcons.arrow_up_circle_fill;
    final label = isEven
        ? 'You\'re all settled up'
        : isOwed
            ? 'You are owed'
            : 'You owe';

    return GlassCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      borderRadius: 18,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isEven
                      ? 'No outstanding balance'
                      : formatMoney(bal.abs(), currency),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isEven
                        ? CupertinoColors.label.resolveFrom(context)
                        : color,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Expense tile ─────────────────────────────────────────────────────────────
class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({
    required this.expense,
    required this.nameOf,
    required this.myId,
    required this.currency,
    required this.isDark,
    required this.isLast,
    required this.onTap,
    required this.onDelete,
  });

  final Expense expense;
  final Map<String, String> nameOf;
  final String? myId;
  final String currency;
  final bool isDark;
  final bool isLast;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  Decimal? get _myShare {
    if (myId == null) return null;
    for (final s in expense.splits) {
      if (s.userId == myId) return s.calculatedAmountOwed;
    }
    return null;
  }

  bool get _iPaid => expense.payerId == myId;

  @override
  Widget build(BuildContext context) {
    final myShare = _myShare;
    final iconColor = const Color(0xFF5E5CE6);
    final borderColor = isDark
        ? const Color(0x18FFFFFF)
        : const Color(0x12000000);

    final shareColor = myShare == null
        ? CupertinoColors.secondaryLabel.resolveFrom(context)
        : _iPaid
            ? AppColors.positive
            : const Color(0xFFFF9F0A);
    final shareLabel = myShare == null
        ? ''
        : _iPaid
            ? 'You lent'
            : 'You borrowed';

    return Dismissible(
      key: Key(expense.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: CupertinoColors.systemRed,
          borderRadius: BorderRadius.circular(18),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.delete, color: CupertinoColors.white),
            Text('Delete',
                style: TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
      confirmDismiss: (_) async {
        AppHaptics.medium();
        onDelete();
        return false; // optimistic handled in parent
      },
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1C1E) : CupertinoColors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                // Category icon
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    iconForCategory(expense.category),
                    color: iconColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),

                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        expense.description,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_payerLabel(expense, nameOf)} · '
                        '${DateFormat.MMMd().format(expense.createdAt.toLocal())}',
                        style: TextStyle(
                          fontSize: 12,
                          color: CupertinoColors.secondaryLabel.resolveFrom(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Amount + share
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatMoney(expense.totalAmount, currency),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    if (myShare != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        shareLabel,
                        style: TextStyle(
                          fontSize: 10,
                          color: shareColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        formatMoney(myShare, currency),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: shareColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Member balance tile ─────────────────────────────────────────────────────
class _MemberBalanceTile extends StatelessWidget {
  const _MemberBalanceTile({
    required this.name,
    required this.amount,
    required this.currency,
    required this.isDark,
    required this.isMe,
  });
  final String name;
  final Decimal amount;
  final String currency;
  final bool isDark;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final h = name.hashCode.abs() % 360;
    final avatarColor = HSLColor.fromAHSL(1, h.toDouble(), 0.55, 0.45).toColor();
    final balColor = amount > Decimal.zero
        ? AppColors.positive
        : amount < Decimal.zero
            ? const Color(0xFFFF9F0A)
            : CupertinoColors.secondaryLabel.resolveFrom(context);

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 18,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: avatarColor.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(
                  color: avatarColor.withValues(alpha: 0.4), width: 1),
            ),
            child: Center(
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: TextStyle(
                    color: avatarColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 15),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isMe ? '$name (you)' : name,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: balColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: balColor.withValues(alpha: 0.3), width: 0.8),
            ),
            child: Text(
              formatMoney(amount, currency),
              style: TextStyle(
                  color: balColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Settlement card ──────────────────────────────────────────────────────────
class _SettlementCard extends StatelessWidget {
  const _SettlementCard({
    required this.debtor,
    required this.creditor,
    required this.amount,
    required this.currency,
    required this.isDark,
    required this.onSettle,
  });
  final String debtor;
  final String creditor;
  final Decimal amount;
  final String currency;
  final bool isDark;
  final VoidCallback onSettle;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      borderRadius: 20,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _InitialBadge(name: debtor),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(CupertinoIcons.arrow_right,
                          size: 14, color: CupertinoColors.systemGrey),
                    ),
                    _InitialBadge(name: creditor),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '$debtor pays $creditor',
                  style: TextStyle(
                    fontSize: 13,
                    color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  ),
                ),
                Text(
                  formatMoney(amount, currency),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: onSettle,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  AppColors.gradGreen,
                  AppColors.gradTeal,
                ]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Settle',
                style: TextStyle(
                    color: CupertinoColors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Totals helpers ────────────────────────────────────────────────────────────
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.isDark,
    this.fullWidth = false,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isDark;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 0),
      padding: const EdgeInsets.all(16),
      borderRadius: 18,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        color: CupertinoColors.secondaryLabel.resolveFrom(context)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.amount,
    required this.total,
    required this.currency,
    required this.isDark,
  });
  final String category;
  final Decimal amount;
  final Decimal total;
  final String currency;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final pct = total == Decimal.zero
        ? 0.0
        : (amount / total).toDouble().clamp(0.0, 1.0);
    final catEnum = ExpenseCategoryJson.fromWire(category);
    final h = category.hashCode.abs() % 360;
    final color = HSLColor.fromAHSL(1, h.toDouble(), 0.7, 0.50).toColor();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(iconForCategory(category), size: 16, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(catEnum.label,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 4,
                    backgroundColor: isDark
                        ? const Color(0xFF3A3A3C)
                        : const Color(0xFFE5E5EA),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            formatMoney(amount, currency),
            style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 14),
          ),
        ],
      ),
    );
  }
}

// ── Month header ─────────────────────────────────────────────────────────────
class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8, left: 2),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 2),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
        ),
      ),
    );
  }
}

// ── Group avatar ──────────────────────────────────────────────────────────────
class _GroupAvatar extends StatelessWidget {
  const _GroupAvatar({
    required this.name,
    required this.gradient,
    required this.size,
    required this.collapsed,
  });
  final String name;
  final List<Color> gradient;
  final double size;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: collapsed
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradient.map((c) => c.withValues(alpha: 0.8)).toList(),
              ),
        color: collapsed ? Colors.white.withValues(alpha: 0.25) : null,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.6),
          width: collapsed ? 1.5 : 2.5,
        ),
      ),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(
            color: CupertinoColors.white,
            fontWeight: FontWeight.w800,
            fontSize: size * 0.40,
          ),
        ),
      ),
    );
  }
}

// ── Nav button ────────────────────────────────────────────────────────────────
class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.25),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: CupertinoColors.white, size: 18),
      ),
    );
  }
}

// ── Geometric decoration circle ───────────────────────────────────────────────
class _GeomCircle extends StatelessWidget {
  const _GeomCircle({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: size * 0.05),
        color: color.withValues(alpha: 0.3),
      ),
    );
  }
}

// ── Initial badge ─────────────────────────────────────────────────────────────
class _InitialBadge extends StatelessWidget {
  const _InitialBadge({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final h = name.hashCode.abs() % 360;
    final c = HSLColor.fromAHSL(1, h.toDouble(), 0.55, 0.45).toColor();
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.2),
        shape: BoxShape.circle,
        border: Border.all(color: c.withValues(alpha: 0.4)),
      ),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(
              color: c, fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
    );
  }
}

// ── Shimmer box ────────────────────────────────────────────────────────────────
class _ShimmerBox extends StatefulWidget {
  const _ShimmerBox({required this.height, this.margin});
  final double height;
  final EdgeInsets? margin;

  @override
  State<_ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<_ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final base = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);
    final hi = isDark ? const Color(0xFF3A3A3C) : const Color(0xFFF5F5F5);

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final pos = _ctrl.value * 3 - 1;
        return Container(
          height: widget.height,
          margin: widget.margin,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment(pos - 1, 0),
              end: Alignment(pos + 1, 0),
              colors: [base, hi, base],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

// ── Floating Add Expense button ───────────────────────────────────────────────
class _AddExpenseFAB extends StatelessWidget {
  const _AddExpenseFAB({required this.extended, required this.onTap});
  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOut,
        height: 52,
        width: extended ? 170 : 52,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF34C759), Color(0xFF30D158)],
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF30D158).withValues(alpha: 0.4),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRect(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(CupertinoIcons.add, color: CupertinoColors.white, size: 22),
              AnimatedSize(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOut,
                child: extended
                    ? const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Text(
                          'Add Expense',
                          style: TextStyle(
                            color: CupertinoColors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════════
// Expense Detail Page (thin wrapper around existing expense detail logic)
// ════════════════════════════════════════════════════════════════════════════════

class _ExpenseDetailPage extends StatefulWidget {
  const _ExpenseDetailPage({
    required this.expense,
    required this.groupId,
    required this.currency,
    required this.nameOf,
    required this.onDeleted,
  });
  final Expense expense;
  final String groupId;
  final String currency;
  final Map<String, String> nameOf;
  final VoidCallback onDeleted;

  @override
  State<_ExpenseDetailPage> createState() => _ExpenseDetailPageState();
}

class _ExpenseDetailPageState extends State<_ExpenseDetailPage> {
  bool _deleting = false;

  Future<void> _delete() async {
    AppHaptics.medium();
    final ok = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (_) => CupertinoActionSheet(
        title: const Text('Delete expense?'),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await ExpensesService.deleteExpense(widget.expense.id);
      if (mounted) {
        Navigator.of(context).pop();
        widget.onDeleted();
      }
    } catch (e) {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _edit() async {
    AppHaptics.light();
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AddExpenseScreen(
          groupId: widget.groupId,
          currency: widget.currency,
          expenseId: widget.expense.id,
        ),
      ),
    );
    if (mounted) Navigator.of(context).pop();
    widget.onDeleted();
  }

  void _openComments() {
    AppHaptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => ExpenseCommentsScreen(expenseId: widget.expense.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.expense;
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final gradient = _groupGradient(e.description);

    return CupertinoPageScaffold(
      backgroundColor:
          isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: const Color(0x00000000),
        middle: Text(e.description),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _deleting ? null : _delete,
          child: _deleting
              ? const CupertinoActivityIndicator()
              : const Icon(CupertinoIcons.delete, color: CupertinoColors.systemRed),
        ),
      ),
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
            child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header card
              GlassCard(
                padding: const EdgeInsets.all(20),
                borderRadius: 24,
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: gradient),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(iconForCategory(e.category),
                          color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.description,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat.yMMMMd()
                                .format(e.createdAt.toLocal()),
                            style: TextStyle(
                                color: CupertinoColors.secondaryLabel
                                    .resolveFrom(context)),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatMoney(e.totalAmount, widget.currency),
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Splits
              if (e.splits.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text('SPLITS',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: CupertinoColors.secondaryLabel
                              .resolveFrom(context))),
                ),
                GlassCard(
                  padding: const EdgeInsets.all(0),
                  borderRadius: 18,
                  child: Column(
                    children: [
                      for (int i = 0; i < e.splits.length; i++) ...[
                        if (i > 0)
                          Divider(
                              height: 1,
                              color: isDark
                                  ? const Color(0x18FFFFFF)
                                  : const Color(0x12000000),
                              indent: 56),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              _InitialBadge(
                                  name: widget.nameOf[e.splits[i].userId] ??
                                      e.splits[i].userId),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  widget.nameOf[e.splits[i].userId] ??
                                      e.splits[i].userId,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500),
                                ),
                              ),
                              Text(
                                formatMoney(e.splits[i].calculatedAmountOwed,
                                    widget.currency),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 15),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: GlassCard(
                      padding: EdgeInsets.zero,
                      borderRadius: 16,
                      onTap: _edit,
                      child: const SizedBox(
                        height: 48,
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.pencil, size: 18),
                              SizedBox(width: 6),
                              Text('Edit',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassCard(
                      padding: EdgeInsets.zero,
                      borderRadius: 16,
                      onTap: _openComments,
                      child: const SizedBox(
                        height: 48,
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.chat_bubble, size: 18),
                              SizedBox(width: 6),
                              Text('Comments',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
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
