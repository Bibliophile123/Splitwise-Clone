import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';

import '../core/category_icons.dart';
import '../core/haptics.dart';

import '../models/models.dart';
import '../services/expenses_service.dart';
import '../services/groups_service.dart';
import '../services/receipt_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';

/// Add / edit expense (PRD FR-1..FR-3, FR-16): amount, description, payer,
/// participants, and split strategy. Supports all five strategies — EQUAL,
/// EXACT, PERCENT, SHARES, ADJUSTMENT — with the same validation rules as
/// the backend split engine (ARCHITECTURE.md §4); the backend is the source
/// of truth (it recomputes and rejects on mismatch), this UI just tries to
/// catch mistakes before the round-trip.
class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({
    super.key,
    required this.groupId,
    this.currency = 'PKR',
    this.expenseId,
  });

  final String groupId;
  final String currency;

  /// Non-null when editing an existing expense.
  final String? expenseId;

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _descriptionController = TextEditingController();
  final _totalController = TextEditingController();
  final _perPersonControllers = <String, TextEditingController>{};
  final _paymentControllers = <String, TextEditingController>{};

  List<AppUser> _members = [];
  String? _payerId;
  bool _multiplePayers = false;
  Set<String> _participantIds = {};
  SplitStrategy _strategy = SplitStrategy.equal;
  ExpenseCategory _category = ExpenseCategory.general;
  String? _receiptUrl;

  bool _loading = true;
  bool _submitting = false;
  bool _uploadingReceipt = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _totalController.dispose();
    for (final c in _perPersonControllers.values) {
      c.dispose();
    }
    for (final c in _paymentControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final members = await GroupsService.members(widget.groupId);
      String? payerId = await UserService.currentPublicUserId();
      var participantIds = members.map((m) => m.id).toSet();
      var strategy = SplitStrategy.equal;

      if (widget.expenseId != null) {
        final expense = await ExpensesService.getExpense(widget.expenseId!);
        if (expense == null) throw StateError('Expense not found.');
        _descriptionController.text = expense.description;
        _totalController.text = expense.totalAmount.toString();
        payerId = expense.payerId;
        strategy = expense.splitStrategy;
        participantIds = expense.splits.map((s) => s.userId).toSet();
        _category = ExpenseCategoryJson.fromWire(expense.category);
        _receiptUrl = expense.receiptUrl;
        if (expense.payments.length > 1) {
          _multiplePayers = true;
          for (final p in expense.payments) {
            _paymentControllerFor(p.userId).text = p.amountPaid.toString();
          }
        }
        for (final split in expense.splits) {
          // ADJUSTMENT's per-person value isn't recoverable from the
          // response alone (it's folded into calculated_amount_owed along
          // with the base share) — left blank; the backend still validates
          // on save regardless of what the user retypes here.
          final prefill = switch (strategy) {
            SplitStrategy.exact => split.calculatedAmountOwed.toString(),
            SplitStrategy.percent || SplitStrategy.shares =>
              (split.shareCoefficient ?? Decimal.zero).toString(),
            SplitStrategy.adjustment || SplitStrategy.equal => '',
          };
          _perPersonControllerFor(split.userId).text = prefill;
        }
      }

      if (!mounted) return;
      setState(() {
        _members = members;
        _payerId = payerId ?? (members.isNotEmpty ? members.first.id : null);
        _participantIds = participantIds;
        _strategy = strategy;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  TextEditingController _perPersonControllerFor(String userId) {
    return _perPersonControllers.putIfAbsent(
      userId,
      () => TextEditingController(),
    );
  }

  TextEditingController _paymentControllerFor(String userId) {
    return _paymentControllers.putIfAbsent(userId, () => TextEditingController());
  }

  Decimal? _decimalOrNull(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    try {
      return Decimal.parse(t);
    } catch (_) {
      return null;
    }
  }

  Future<void> _submit() async {
    setState(() => _error = null);

    final total = _decimalOrNull(_totalController.text);
    if (total == null || total <= Decimal.zero) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    if (_descriptionController.text.trim().isEmpty) {
      setState(() => _error = 'Enter a description.');
      return;
    }
    if (_participantIds.isEmpty) {
      setState(() => _error = 'Select at least one participant.');
      return;
    }

    final Map<String, Decimal> payments;
    if (_multiplePayers) {
      final entered = <String, Decimal>{};
      for (final m in _members) {
        final v = _decimalOrNull(_paymentControllerFor(m.id).text);
        if (v != null && v > Decimal.zero) entered[m.id] = v;
      }
      final sum = entered.values.fold(Decimal.zero, (a, b) => a + b);
      if (entered.isEmpty) {
        setState(() => _error = 'Enter how much at least one person paid.');
        return;
      }
      if (sum != total) {
        setState(() => _error = 'Payments sum to $sum, expected $total.');
        return;
      }
      payments = entered;
    } else {
      if (_payerId == null) {
        setState(() => _error = 'Choose who paid.');
        return;
      }
      payments = {_payerId!: total};
    }

    Map<String, Decimal>? amounts;
    Map<String, Decimal>? percentages;
    Map<String, Decimal>? shares;
    Map<String, Decimal>? adjustments;

    if (_strategy != SplitStrategy.equal) {
      final values = <String, Decimal>{};
      for (final id in _participantIds) {
        final v = _decimalOrNull(_perPersonControllerFor(id).text);
        if (v == null) {
          setState(() => _error = 'Fill in a value for every participant.');
          return;
        }
        values[id] = v;
      }
      switch (_strategy) {
        case SplitStrategy.exact:
          amounts = values;
          final sum = values.values.fold(Decimal.zero, (a, b) => a + b);
          if (sum != total) {
            setState(
              () => _error = 'Exact amounts sum to $sum, expected $total.',
            );
            return;
          }
        case SplitStrategy.percent:
          percentages = values;
          final sum = values.values.fold(Decimal.zero, (a, b) => a + b);
          if (sum != Decimal.fromInt(100)) {
            setState(() => _error = 'Percentages sum to $sum, expected 100.');
            return;
          }
        case SplitStrategy.shares:
          shares = values;
        case SplitStrategy.adjustment:
          adjustments = values;
        case SplitStrategy.equal:
          break;
      }
    }

    setState(() => _submitting = true);
    try {
      if (widget.expenseId != null) {
        await ExpensesService.updateExpense(
          expenseId: widget.expenseId!,
          groupId: widget.groupId,
          payments: payments,
          description: _descriptionController.text.trim(),
          totalAmount: total,
          strategy: _strategy,
          participantIds: _strategy == SplitStrategy.equal ||
                  _strategy == SplitStrategy.adjustment
              ? _participantIds.toList()
              : null,
          amounts: amounts,
          percentages: percentages,
          shares: shares,
          adjustments: adjustments,
          category: _category.wireValue,
          receiptUrl: _receiptUrl,
        );
      } else {
        await ExpensesService.createExpense(
          groupId: widget.groupId,
          payments: payments,
          description: _descriptionController.text.trim(),
          totalAmount: total,
          strategy: _strategy,
          participantIds: _strategy == SplitStrategy.equal ||
                  _strategy == SplitStrategy.adjustment
              ? _participantIds.toList()
              : null,
          amounts: amounts,
          percentages: percentages,
          shares: shares,
          adjustments: adjustments,
          category: _category.wireValue,
          receiptUrl: _receiptUrl,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final labelColor = CupertinoColors.label.resolveFrom(context);
    final secondaryLabelColor = CupertinoColors.secondaryLabel.resolveFrom(context);

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.transparent,
      child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Custom Glass Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: GlassCard(
                    borderRadius: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          onPressed: () {
                            AppHaptics.light();
                            Navigator.of(context).pop();
                          },
                          child: const Text('Cancel', style: TextStyle(fontSize: 16)),
                        ),
                        Text(
                          widget.expenseId == null ? 'Add Expense' : 'Edit Expense',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: labelColor,
                          ),
                        ),
                        _submitting
                            ? const CupertinoActivityIndicator()
                            : CupertinoButton(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                onPressed: () {
                                  AppHaptics.medium();
                                  _submit();
                                },
                                child: const Text('Save', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                              ),
                      ],
                    ),
                  ),
                ),

                // Main Content Scroll
                Expanded(
                  child: _loading
                      ? const Center(child: CupertinoActivityIndicator())
                      : ListView(
                          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 40),
                          children: [
                            if (_error != null) ...[
                              ErrorBanner(message: _error),
                              const SizedBox(height: 16),
                            ],

                            // Hero Amount
                            GlassCard(
                              borderRadius: 24,
                              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        '${widget.currency} ',
                                        style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w600,
                                          color: secondaryLabelColor,
                                        ),
                                      ),
                                      IntrinsicWidth(
                                        child: CupertinoTextField(
                                          controller: _totalController,
                                          placeholder: '0.00',
                                          placeholderStyle: TextStyle(
                                            fontSize: 48,
                                            fontWeight: FontWeight.w800,
                                            color: labelColor.withValues(alpha: 0.2),
                                          ),
                                          style: TextStyle(
                                            fontSize: 48,
                                            fontWeight: FontWeight.w800,
                                            color: labelColor,
                                          ),
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          decoration: null,
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 24),
                                  
                                  // Description
                                  Container(
                                    decoration: BoxDecoration(
                                      color: isDark ? CupertinoColors.white.withValues(alpha: 0.05) : CupertinoColors.black.withValues(alpha: 0.03),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Row(
                                      children: [
                                        CupertinoButton(
                                          padding: const EdgeInsets.all(12),
                                          onPressed: _pickCategory,
                                          child: Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: CupertinoColors.activeBlue.withValues(alpha: 0.15),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(iconForCategory(_category.wireValue), size: 20),
                                          ),
                                        ),
                                        Expanded(
                                          child: CupertinoTextField(
                                            controller: _descriptionController,
                                            placeholder: 'What was this for?',
                                            style: TextStyle(fontSize: 16, color: labelColor),
                                            decoration: null,
                                          ),
                                        ),
                                        CupertinoButton(
                                          padding: const EdgeInsets.all(12),
                                          onPressed: _uploadingReceipt ? null : _pickReceipt,
                                          child: _uploadingReceipt 
                                              ? const CupertinoActivityIndicator() 
                                              : Icon(
                                                  CupertinoIcons.camera_fill,
                                                  color: _receiptUrl == null ? secondaryLabelColor : CupertinoColors.activeGreen,
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            
                            const SizedBox(height: 20),

                            // Split Summary (Tap to expand)
                            GestureDetector(
                              onTap: () {
                                AppHaptics.selection();
                                _showAdvancedSplitSheet(context);
                              },
                              child: GlassCard(
                                borderRadius: 16,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: CupertinoColors.activeGreen.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(CupertinoIcons.arrow_2_squarepath, color: CupertinoColors.activeGreen, size: 20),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _multiplePayers ? 'Multiple people paid' : 'Paid by ${_payerName()}',
                                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: labelColor),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Split ${_strategy.shortLabel.toLowerCase()}',
                                            style: TextStyle(fontSize: 13, color: secondaryLabelColor),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(CupertinoIcons.chevron_right, color: secondaryLabelColor, size: 16),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Participants Title
                            Padding(
                              padding: const EdgeInsets.only(left: 8, bottom: 12),
                              child: Text(
                                'Participants',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: secondaryLabelColor,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),

                            // Participants List
                            GlassCard(
                              borderRadius: 20,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                children: [
                                  for (int i = 0; i < _members.length; i++)
                                    _buildParticipantRow(context, _members[i], i < _members.length - 1),
                                ],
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

  String _payerName() {
    if (_payerId == null) return 'someone';
    final m = _members.firstWhere((m) => m.id == _payerId, orElse: () => AppUser(id: '', email: '', displayName: 'Someone', avatarUrl: null));
    return m.displayName;
  }

  Widget _buildParticipantRow(BuildContext context, AppUser m, bool hasBorder) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final labelColor = CupertinoColors.label.resolveFrom(context);
    final selected = _participantIds.contains(m.id);
    
    if (_strategy != SplitStrategy.equal && !selected) {
      _participantIds.add(m.id);
    }

    return Container(
      decoration: BoxDecoration(
        border: hasBorder ? Border(bottom: BorderSide(color: labelColor.withValues(alpha: 0.05), width: 1)) : null,
      ),
      child: CupertinoListTile.notched(
        leadingSize: 36,
        leadingToTitle: 12,
        leading: UserAvatar(url: m.avatarUrl, size: 36),
        title: Text(m.displayName, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: labelColor)),
        trailing: _strategy == SplitStrategy.equal
            ? CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                onPressed: () {
                  AppHaptics.selection();
                  setState(() {
                    if (selected) {
                      _participantIds.remove(m.id);
                    } else {
                      _participantIds.add(m.id);
                    }
                  });
                },
                child: Icon(
                  selected ? CupertinoIcons.checkmark_alt_circle_fill : CupertinoIcons.circle,
                  color: selected ? CupertinoColors.activeBlue : labelColor.withValues(alpha: 0.2),
                  size: 24,
                ),
              )
            : SizedBox(
                width: 100,
                child: CupertinoTextField(
                  controller: _perPersonControllerFor(m.id),
                  placeholder: _strategy == SplitStrategy.percent ? '0%' : '0.00',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: labelColor),
                  decoration: BoxDecoration(
                    color: isDark ? CupertinoColors.white.withValues(alpha: 0.05) : CupertinoColors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                ),
              ),
      ),
    );
  }

  void _showAdvancedSplitSheet(BuildContext context) {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = CupertinoTheme.brightnessOf(ctx) == Brightness.dark;
          final labelColor = CupertinoColors.label.resolveFrom(ctx);
          final bg = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7);

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.85,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Sheet Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: labelColor.withValues(alpha: 0.1))),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const SizedBox(width: 60),
                        Text('Split Options', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: labelColor)),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          onPressed: () {
                            AppHaptics.light();
                            Navigator.of(ctx).pop();
                            setState(() {}); // refresh parent
                          },
                          child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                  
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        // Who paid
                        Text('WHO PAID?', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: CupertinoColors.secondaryLabel.resolveFrom(ctx))),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF2C2C2E) : CupertinoColors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              CupertinoListTile.notched(
                                title: const Text('Multiple people paid'),
                                trailing: CupertinoSwitch(
                                  value: _multiplePayers,
                                  onChanged: (val) {
                                    AppHaptics.selection();
                                    setSheetState(() => _multiplePayers = val);
                                  },
                                ),
                              ),
                              if (_multiplePayers)
                                ..._members.map((m) => Container(
                                      decoration: BoxDecoration(
                                        border: Border(top: BorderSide(color: labelColor.withValues(alpha: 0.05))),
                                      ),
                                      child: CupertinoListTile.notched(
                                        title: Text(m.displayName, style: TextStyle(color: labelColor)),
                                        trailing: SizedBox(
                                          width: 100,
                                          child: CupertinoTextField(
                                            controller: _paymentControllerFor(m.id),
                                            placeholder: '0.00',
                                            textAlign: TextAlign.right,
                                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                            decoration: BoxDecoration(
                                              color: labelColor.withValues(alpha: 0.05),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ))
                              else
                                ..._members.map((m) => Container(
                                      decoration: BoxDecoration(
                                        border: Border(top: BorderSide(color: labelColor.withValues(alpha: 0.05))),
                                      ),
                                      child: CupertinoListTile.notched(
                                        title: Text(m.displayName, style: TextStyle(color: labelColor)),
                                        trailing: _payerId == m.id ? const Icon(CupertinoIcons.checkmark_alt, color: CupertinoColors.activeBlue) : null,
                                        onTap: () {
                                          AppHaptics.selection();
                                          setSheetState(() => _payerId = m.id);
                                        },
                                      ),
                                    )),
                            ],
                          ),
                        ),
                        
                        const SizedBox(height: 24),
                        
                        // Split Strategy
                        Text('HOW TO SPLIT?', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: CupertinoColors.secondaryLabel.resolveFrom(ctx))),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF2C2C2E) : CupertinoColors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: SplitStrategy.values.map((s) {
                              final isSelected = _strategy == s;
                              return Container(
                                decoration: BoxDecoration(
                                  border: s != SplitStrategy.values.first ? Border(top: BorderSide(color: labelColor.withValues(alpha: 0.05))) : null,
                                ),
                                child: CupertinoListTile.notched(
                                  title: Text(s.shortLabel, style: TextStyle(color: labelColor, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400)),
                                  subtitle: Text(_footerFor(s), style: TextStyle(fontSize: 12, color: CupertinoColors.secondaryLabel.resolveFrom(ctx))),
                                  trailing: isSelected ? const Icon(CupertinoIcons.checkmark_alt, color: CupertinoColors.activeBlue) : null,
                                  onTap: () {
                                    AppHaptics.selection();
                                    setSheetState(() => _strategy = s);
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickCategory() async {
    AppHaptics.light();
    final choice = await CupertinoSpringBottomSheet.show<ExpenseCategory>(
      context,
      title: 'Category',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in ExpenseCategory.values)
            CupertinoListTile.notched(
              leading: Icon(iconForCategory(c.wireValue), size: 18),
              title: Text(c.label),
              onTap: () => Navigator.of(context).pop(c),
            ),
        ],
      ),
    );
    if (choice != null) setState(() => _category = choice);
  }

  Future<void> _pickReceipt() async {
    AppHaptics.light();
    final source = await CupertinoSpringBottomSheet.show<ImageSource>(
      context,
      title: 'Receipt Source',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CupertinoListTile.notched(
            leading: const Icon(CupertinoIcons.camera),
            title: const Text('Take Photo'),
            onTap: () => Navigator.of(context).pop(ImageSource.camera),
          ),
          CupertinoListTile.notched(
            leading: const Icon(CupertinoIcons.photo),
            title: const Text('Choose from Library'),
            onTap: () => Navigator.of(context).pop(ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 82,
    );
    if (picked == null || !mounted) return;

    setState(() => _uploadingReceipt = true);
    try {
      final bytes = await picked.readAsBytes();
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last
          : 'jpg';
      final url = await ReceiptService.upload(
        groupId: widget.groupId,
        bytes: Uint8List.fromList(bytes),
        extension: ext,
      );
      if (mounted) setState(() => _receiptUrl = url);
    } catch (e) {
      if (mounted) setState(() => _error = 'Couldn’t upload receipt: $e');
    } finally {
      if (mounted) setState(() => _uploadingReceipt = false);
    }
  }

  String _footerFor(SplitStrategy s) => switch (s) {
    SplitStrategy.equal => 'Split evenly among the checked participants.',
    SplitStrategy.exact =>
      'Enter each person’s exact amount — must sum to the total.',
    SplitStrategy.percent =>
      'Enter each person’s percentage — must sum to 100.',
    SplitStrategy.shares =>
      'Enter each person’s weighted share (e.g. 1, 1, 2).',
    SplitStrategy.adjustment =>
      'Enter each person’s +/- adjustment from an equal split.',
  };
}

