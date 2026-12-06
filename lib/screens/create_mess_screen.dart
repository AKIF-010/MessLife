// File: lib/screens/create_mess_screen.dart
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../services/mess_service.dart';
import '../services/user_service.dart';
import 'dashboard_screen.dart';
import 'home_screen.dart';

String _commas(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

String _ordinal(int n) {
  if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}

/// (label shown, value stored)
const _cutoffs = <(String, String)>[
  ('6:00 PM', '18:00'),
  ('7:00 PM', '19:00'),
  ('8:00 PM', '20:00'),
  ('9:00 PM', '21:00'),
  ('10:00 PM', '22:00'),
  ('11:00 PM', '23:00'),
  ('11:59 PM', '23:59'),
];

const _types = <(String, String, String)>[
  // (value, emoji, label)
  ('boys', '👦', 'Boys'),
  ('girls', '👧', 'Girls'),
  ('family', '🏡', 'Family'),
  ('coliving', '👥', 'Co-living'),
];

class CreateMessScreen extends StatefulWidget {
  const CreateMessScreen({super.key});

  @override
  State<CreateMessScreen> createState() => _CreateMessScreenState();
}

class _CreateMessScreenState extends State<CreateMessScreen> {
  int _step = 0; // 0..2
  bool _showErrors = false;
  bool _creating = false;
  MessCreated? _created;

  // Step 1
  final _nameCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  String _type = 'boys';

  // Step 2
  int _rooms = 3;
  int _seats = 8;
  final _rentCtrl = TextEditingController(text: '3000');
  final _utilCtrl = TextEditingController(text: '500');
  final Map<String, bool> _meals = {
    'breakfast': true,
    'lunch': true,
    'dinner': true,
  };

  // Step 3
  int _rentDay = 5;
  String _cutoff = '22:00';
  final _ruleCtrl = TextEditingController();
  final List<String> _rules = [
    'Keep common areas clean',
    'Pay rent within the due date',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _areaCtrl.dispose();
    _addressCtrl.dispose();
    _rentCtrl.dispose();
    _utilCtrl.dispose();
    _ruleCtrl.dispose();
    super.dispose();
  }

  // ── validation ──

  String? get _nameError {
    final t = _nameCtrl.text.trim();
    if (t.isEmpty) return 'Enter your mess name';
    if (t.length < 3) return 'Use at least 3 characters';
    return null;
  }

  int get _rent => int.tryParse(_rentCtrl.text.trim()) ?? 0;
  int get _util => int.tryParse(_utilCtrl.text.trim()) ?? 0;

  String? get _rentError => _rent > 0 ? null : 'Enter the seat rent';
  String? get _utilError =>
      _utilCtrl.text.trim().isEmpty ? 'Enter 0 if none' : null;
  String? get _mealError =>
      _meals.values.any((v) => v) ? null : 'Choose at least one meal';

  bool _stepValid(int step) => switch (step) {
    0 => _nameError == null,
    1 => _rentError == null && _utilError == null && _mealError == null,
    _ => true,
  };

  // ── navigation ──

  void _next() {
    FocusScope.of(context).unfocus();
    if (!_stepValid(_step)) {
      setState(() => _showErrors = true);
      return;
    }
    if (_step < 2) {
      setState(() {
        _step++;
        _showErrors = false;
      });
    } else {
      _create();
    }
  }

  void _back() {
    FocusScope.of(context).unfocus();
    if (_creating) return;
    if (_step == 0) {
      Navigator.of(context).maybePop();
    } else {
      setState(() {
        _step--;
        _showErrors = false;
      });
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _create() async {
    final user = AuthService.instance.currentUser;
    if (user == null) {
      _snack('Please sign in again.');
      return;
    }
    setState(() => _creating = true);
    try {
      // Name shown in the members list: the user's registered full name.
      var memberName = (user.displayName ?? '').trim();
      try {
        final p = await UserService.instance.getUser(user.uid);
        final first = (p?['first_name'] as String?)?.trim() ?? '';
        final last = (p?['last_name'] as String?)?.trim() ?? '';
        final full = '$first $last'.trim();
        if (full.isNotEmpty) memberName = full;
      } catch (_) {}
      if (memberName.isEmpty) memberName = 'Admin';

      final cutoffLabel =
          _cutoffs.firstWhere((c) => c.$2 == _cutoff, orElse: () => _cutoffs[4]).$1;

      final created = await MessService.instance.createMess(
        user,
        MessDraft(
          name: _nameCtrl.text.trim(),
          type: _type,
          area: _areaCtrl.text.trim(),
          address: _addressCtrl.text.trim(),
          rooms: _rooms,
          seats: _seats,
          seatRent: _rent,
          utilityPerHead: _util,
          meals: Map<String, bool>.from(_meals),
          rentDueDay: _rentDay,
          mealCutoff: _cutoff,
          mealCutoffLabel: cutoffLabel,
          rules: List<String>.from(_rules),
        ),
        memberName: memberName,
      );
      if (!mounted) return;
      setState(() {
        _created = created;
        _creating = false;
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      _snack(
        e.code == 'permission-denied'
            ? 'Permission denied. Publish the Firestore rules for messes first.'
            : e.code == 'unavailable'
            ? 'No connection. Check your internet and try again.'
            : 'Could not create the mess (${e.code}).',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      _snack('Could not create the mess. Please try again.');
    }
  }

  void _openDashboard() {
    // Fresh dashboard: it loads the user's new mess from Firestore.
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
          (_) => false,
    );
  }

  // ── build ──

  @override
  Widget build(BuildContext context) {
    final created = _created;
    if (created != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _openDashboard();
        },
        child: _SuccessView(created: created, onOpen: _openDashboard),
      );
    }

    return PopScope(
      canPop: _step == 0 && !_creating,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: MessLifeColors.background,
        body: Column(
          children: [
            _Header(step: _step, onBack: _back),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: switch (_step) {
                      0 => _stepOne(),
                      1 => _stepTwo(),
                      _ => _stepThree(),
                    },
                  ),
                ),
              ),
            ),
            _BottomBar(
              showBack: _step > 0,
              loading: _creating,
              label: _step == 2 ? 'Create mess' : 'Continue',
              icon: _step == 2
                  ? Icons.apartment_rounded
                  : Icons.arrow_forward_rounded,
              onBack: _back,
              onNext: _next,
            ),
          ],
        ),
      ),
    );
  }

  // ───────── Step 1 ─────────

  Widget _stepOne() {
    return Column(
      children: [
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: MessLifeColors.mintTint,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.apartment_rounded,
                        color: MessLifeColors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mess identity',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: MessLifeColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Members will see these details.',
                          style: TextStyle(
                            fontSize: 12,
                            color: MessLifeColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const _FieldLabel('MESS NAME'),
              TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 40,
                onChanged: (_) => setState(() {}),
                decoration: _fieldDecoration(
                  'e.g. Shapla Bachelor Mess',
                  error: _showErrors ? _nameError : null,
                ),
              ),
              const SizedBox(height: 12),
              const _FieldLabel('MESS TYPE'),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 3.2,
                children: [
                  for (final t in _types)
                    _TypeTile(
                      emoji: t.$2,
                      label: t.$3,
                      selected: _type == t.$1,
                      onTap: () => setState(() => _type = t.$1),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.location_on_outlined,
                      color: MessLifeColors.primary, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'Location',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: MessLifeColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const _FieldLabel('AREA'),
              TextField(
                controller: _areaCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 60,
                decoration: _fieldDecoration('e.g. Mirpur-10, Dhaka'),
              ),
              const SizedBox(height: 12),
              const _FieldLabel('FULL ADDRESS'),
              TextField(
                controller: _addressCtrl,
                minLines: 3,
                maxLines: 4,
                maxLength: 160,
                textCapitalization: TextCapitalization.sentences,
                decoration: _fieldDecoration(
                  'House, road, floor and a nearby landmark',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ───────── Step 2 ─────────

  Widget _stepTwo() {
    return Column(
      children: [
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardTitle(icon: Icons.meeting_room_outlined, text: 'Capacity'),
              const SizedBox(height: 10),
              _StepperRow(
                title: 'Rooms',
                subtitle: 'You can name them later',
                value: _rooms,
                onMinus: _rooms > 1
                    ? () => setState(() => _rooms--)
                    : null,
                onPlus: _rooms < 50
                    ? () => setState(() {
                  _rooms++;
                  if (_seats < _rooms) _seats = _rooms;
                })
                    : null,
              ),
              const Divider(height: 22, color: MessLifeColors.paleGreen),
              _StepperRow(
                title: 'Total seats',
                subtitle: 'Occupied and vacant combined',
                value: _seats,
                onMinus: _seats > _rooms
                    ? () => setState(() => _seats--)
                    : null,
                onPlus: _seats < 200 ? () => setState(() => _seats++) : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardTitle(
                icon: Icons.account_balance_wallet_outlined,
                text: 'Monthly costs',
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _FieldLabel('SEAT RENT'),
                        TextField(
                          controller: _rentCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          onChanged: (_) => setState(() {}),
                          decoration: _fieldDecoration(
                            '0',
                            prefix: '৳  ',
                            error: _showErrors ? _rentError : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _FieldLabel('UTILITY / HEAD'),
                        TextField(
                          controller: _utilCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          onChanged: (_) => setState(() {}),
                          decoration: _fieldDecoration(
                            '0',
                            prefix: '৳  ',
                            error: _showErrors ? _utilError : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardTitle(icon: Icons.restaurant_menu, text: 'Meal service'),
              const SizedBox(height: 4),
              const Text(
                'Choose the meals your mess normally serves.',
                style: TextStyle(
                  fontSize: 12,
                  color: MessLifeColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              for (final m in const [
                ('breakfast', 'Breakfast'),
                ('lunch', 'Lunch'),
                ('dinner', 'Dinner'),
              ]) ...[
                const Divider(height: 1, color: MessLifeColors.paleGreen),
                _MealSwitch(
                  label: m.$2,
                  value: _meals[m.$1]!,
                  onChanged: (v) => setState(() => _meals[m.$1] = v),
                ),
              ],
              if (_showErrors && _mealError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _mealError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: MessLifeColors.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ───────── Step 3 ─────────

  void _addRule() {
    final t = _ruleCtrl.text.trim();
    if (t.isEmpty) return;
    if (_rules.length >= 15) {
      _snack('You can add up to 15 rules');
      return;
    }
    if (_rules.any((r) => r.toLowerCase() == t.toLowerCase())) {
      _snack('That rule is already added');
      return;
    }
    setState(() {
      _rules.add(t);
      _ruleCtrl.clear();
    });
  }

  Widget _stepThree() {
    final area = _areaCtrl.text.trim();
    return Column(
      children: [
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardTitle(icon: Icons.schedule_rounded, text: 'Monthly routine'),
              const SizedBox(height: 14),
              const _FieldLabel('RENT DUE DAY'),
              DropdownButtonFormField<int>(
                initialValue: _rentDay,
                isExpanded: true,
                decoration: _fieldDecoration(''),
                items: [
                  for (var d = 1; d <= 28; d++)
                    DropdownMenuItem(
                      value: d,
                      child: Text('${_ordinal(d)} of every month'),
                    ),
                ],
                onChanged: (v) => setState(() => _rentDay = v ?? 5),
              ),
              const SizedBox(height: 14),
              const _FieldLabel('DAILY MEAL CHANGE CUTOFF'),
              DropdownButtonFormField<String>(
                initialValue: _cutoff,
                isExpanded: true,
                decoration: _fieldDecoration(''),
                items: [
                  for (final c in _cutoffs)
                    DropdownMenuItem(value: c.$2, child: Text(c.$1)),
                ],
                onChanged: (v) => setState(() => _cutoff = v ?? '22:00'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'House rules',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'Set clear expectations before members join.',
                style: TextStyle(
                  fontSize: 12,
                  color: MessLifeColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ruleCtrl,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addRule(),
                      decoration: _fieldDecoration('Add a rule'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: MessLifeColors.primary,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _addRule,
                      child: const SizedBox(
                        width: 52,
                        height: 52,
                        child: Icon(Icons.add_rounded,
                            color: Colors.white, size: 24),
                      ),
                    ),
                  ),
                ],
              ),
              for (var i = 0; i < _rules.length; i++) ...[
                const Divider(height: 1, color: MessLifeColors.paleGreen),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.check_rounded,
                          size: 18, color: MessLifeColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _rules[i],
                          style: const TextStyle(
                            fontSize: 14,
                            color: MessLifeColors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 20, color: MessLifeColors.danger),
                        onPressed: () => setState(() => _rules.removeAt(i)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: MessLifeColors.headerGradient,
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: RingsOverlay(
            alignment: const Alignment(0.95, 0.9),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              child: Column(
                children: [
                  const Row(
                    children: [
                      Icon(Icons.auto_awesome_outlined,
                          color: MessLifeColors.mint, size: 22),
                      SizedBox(width: 10),
                      Text(
                        'Ready to create',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SummaryLine(
                    'Mess',
                    _nameCtrl.text.trim().isEmpty
                        ? 'Not set'
                        : _nameCtrl.text.trim(),
                  ),
                  _SummaryLine('Location', area.isEmpty ? 'Not set' : area),
                  _SummaryLine(
                    'Capacity',
                    '$_rooms ${_rooms == 1 ? 'room' : 'rooms'} · $_seats seats',
                  ),
                  _SummaryLine('Rent', '৳${_commas(_rent)} / seat'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ───────── Header & bottom bar ─────────

class _Header extends StatelessWidget {
  const _Header({required this.step, required this.onBack});
  final int step;
  final VoidCallback onBack;

  static const _titles = [
    'Tell us about the place',
    'Set up rooms and costs',
    'Finish the house rules',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: MessLifeColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      clipBehavior: Clip.antiAlias,
      child: RingsOverlay(
        alignment: const Alignment(0.95, -0.2),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 16,
            16,
            16,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Material(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onBack,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white, size: 22),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CREATE A MESS',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w800,
                            color: MessLifeColors.mint,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _titles[step],
                          style: const TextStyle(
                            fontSize: 21,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${step + 1}/3',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= step
                              ? MessLifeColors.brandGreen
                              : Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.showBack,
    required this.loading,
    required this.label,
    required this.icon,
    required this.onBack,
    required this.onNext,
  });

  final bool showBack;
  final bool loading;
  final String label;
  final IconData icon;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Row(
          children: [
            if (showBack) ...[
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: loading ? null : onBack,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: MessLifeColors.border),
                    ),
                    child: const Icon(Icons.arrow_back_rounded,
                        color: MessLifeColors.textPrimary),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: loading ? null : onNext,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MessLifeColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: MessLifeColors.primary,
                    disabledForegroundColor: Colors.white70,
                    elevation: 4,
                    shadowColor:
                    MessLifeColors.primary.withValues(alpha: 0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: loading
                      ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                      : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(label),
                      const SizedBox(width: 8),
                      Icon(icon, size: 19),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────── Small widgets ─────────

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2B35),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: MessLifeColors.primary, size: 22),
        const SizedBox(width: 10),
        Text(
          text,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: MessLifeColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w800,
        color: Color(0xFF5E7B80),
      ),
    ),
  );
}

InputDecoration _fieldDecoration(String hint, {String? prefix, String? error}) {
  OutlineInputBorder b(Color c, [double w = 1.2]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint.isEmpty ? null : hint,
    prefixText: prefix,
    errorText: error,
    counterText: '',
    hintStyle: const TextStyle(
      color: Color(0xFF8AA0A5),
      fontWeight: FontWeight.w400,
    ),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    border: b(MessLifeColors.border),
    enabledBorder: b(MessLifeColors.border),
    focusedBorder: b(MessLifeColors.primary, 1.6),
    errorBorder: b(MessLifeColors.error),
    focusedErrorBorder: b(MessLifeColors.error, 1.6),
  );
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? MessLifeColors.mintTint : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? MessLifeColors.primary : MessLifeColors.border,
            width: selected ? 1.6 : 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: selected
                    ? MessLifeColors.primary
                    : MessLifeColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String title;
  final String subtitle;
  final int value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, VoidCallback? onTap, {required bool filled}) {
      final enabled = onTap != null;
      return Material(
        color: filled
            ? (enabled ? MessLifeColors.primary : const Color(0xFFB9DCCF))
            : MessLifeColors.paleGreen,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              size: 20,
              color: filled
                  ? Colors.white
                  : (enabled
                  ? MessLifeColors.primary
                  : MessLifeColors.primary.withValues(alpha: 0.35)),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: MessLifeColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        btn(Icons.remove_rounded, onMinus, filled: false),
        SizedBox(
          width: 44,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textPrimary,
            ),
          ),
        ),
        btn(Icons.add_rounded, onPlus, filled: true),
      ],
    );
  }
}

class _MealSwitch extends StatelessWidget {
  const _MealSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: MessLifeColors.textPrimary,
                ),
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: MessLifeColors.primary,
              activeThumbColor: Colors.white,
              inactiveTrackColor: const Color(0xFFD7E5DE),
              inactiveThumbColor: Colors.white,
              trackOutlineColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.selected)
                    ? MessLifeColors.mint
                    : MessLifeColors.border,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: Color(0xB3FFFFFF)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Success screen ─────────

class _SuccessView extends StatelessWidget {
  const _SuccessView({required this.created, required this.onOpen});

  final MessCreated created;
  final VoidCallback onOpen;

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: created.code));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Join code copied')));
  }

  void _share(BuildContext context) {
    // Copies a ready-to-send invite. Swap for the share sheet once the
    // share_plus package is added.
    Clipboard.setData(
      ClipboardData(
        text: 'Join "${created.name}" on MessLife BD with code ${created.code}',
      ),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Invite message copied. Paste it to share')),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF073847), Color(0xFF0A4A55), Color(0xFF0B6F6B)],
          ),
        ),
        child: RingsOverlay(
          alignment: const Alignment(0.95, 0.95),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 96,
                        height: 96,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: const BoxDecoration(
                            color: MessLifeColors.brandGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 32,
                            color: MessLifeColors.navy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'MESS CREATED',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                          color: MessLifeColors.mint,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${created.name} is ready.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 28,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Invite your members with this code. You can change '
                            'rooms, rent and meal settings later.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: Color(0xCCFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 26),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x40051928),
                              blurRadius: 30,
                              offset: Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'JOIN CODE',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 1.1,
                                fontWeight: FontWeight.w800,
                                color: MessLifeColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                created.code,
                                style: const TextStyle(
                                  fontSize: 38,
                                  letterSpacing: 3,
                                  fontWeight: FontWeight.w800,
                                  color: MessLifeColors.navy,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: OutlinedButton.icon(
                                      onPressed: () => _copy(context),
                                      icon: const Icon(Icons.copy_rounded,
                                          size: 18),
                                      label: const Text('Copy code'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                        MessLifeColors.primary,
                                        backgroundColor:
                                        MessLifeColors.mintTint,
                                        side: const BorderSide(
                                          color: MessLifeColors.border,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(14),
                                        ),
                                        textStyle: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: ElevatedButton.icon(
                                      onPressed: () => _share(context),
                                      icon: const Icon(Icons.share_outlined,
                                          size: 18),
                                      label: const Text('Share'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                        MessLifeColors.primary,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(14),
                                        ),
                                        textStyle: const TextStyle(
                                          fontWeight: FontWeight.w800,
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
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: onOpen,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: MessLifeColors.brandGreen,
                            foregroundColor: MessLifeColors.navy,
                            elevation: 8,
                            shadowColor: MessLifeColors.brandGreen
                                .withValues(alpha: 0.45),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('Open dashboard'),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward_rounded, size: 19),
                            ],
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
      ),
    );
  }
}