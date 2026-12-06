// File: lib/screens/account_screen.dart
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];
const _monthShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct',
  'Nov', 'Dec',
];

/// 5181 -> ৳5,181
String _taka(int v) {
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '৳$b';
}

String _signedTaka(int v) => v < 0 ? '−${_taka(v)}' : '+${_taka(v)}';

String _num(double v) => v % 1 == 0 ? v.toInt().toString() : v.toString();

// ───────── Model (local, in-memory for now) ─────────

class _Member {
  _Member(
      this.fullName, {
        required this.meals,
        required this.mealCost,
        required this.mealDeposit,
        required this.rent,
        this.rentPaidOn,
        this.utilityPaidOn,
        this.isAdmin = false,
      });

  final String fullName;
  final double meals;
  final int mealCost;
  int mealDeposit;
  int rent;
  String? rentPaidOn;
  String? utilityPaidOn;
  final bool isAdmin;

  String get firstName => fullName.split(' ').first;
  bool get rentPaid => rentPaidOn != null;
  bool get utilityPaid => utilityPaidOn != null;
}

class _UtilityItem {
  _UtilityItem(this.name, this.amount);
  String name;
  int amount;
}

class _Deposit {
  const _Deposit(this.memberName, this.note, this.amount, this.date);
  final String memberName;
  final String note;
  final int amount;
  final String date;
}

// ───────── Screen ─────────

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static const _tabs = ['Statement', 'Deposits', 'Rent', 'Utility'];
  static const _mealRate = 53.47;
  static const _bazarTotal = 10740;

  static final _latestMonth = DateTime(2026, 8);
  static final _earliestMonth = DateTime(2026, 1);

  int _tab = 0;
  DateTime _month = DateTime(2026, 8);
  int? _openLedger;
  bool _published = true;

  // Sample data until accounts are stored in Firestore. The same sample is
  // shown for every month.
  late final List<_Member> _members = [
    _Member('Akif Hossain', meals: 33.5, mealCost: 1791, mealDeposit: 2000,
        rent: 3000, rentPaidOn: 'Aug 1', utilityPaidOn: 'Aug 1', isAdmin: true),
    _Member('Rakib Hasan', meals: 24.5, mealCost: 1310, mealDeposit: 1500,
        rent: 2500, rentPaidOn: 'Aug 1'),
    _Member('Solikath Islam', meals: 18, mealCost: 963, mealDeposit: 1000,
        rent: 2500),
    _Member('Sourov Ahmed', meals: 21.5, mealCost: 1150, mealDeposit: 1200,
        rent: 2700),
    _Member('Saiful Alam', meals: 28, mealCost: 1497, mealDeposit: 1800,
        rent: 2500),
    _Member('Mushfiq Ullah', meals: 22, mealCost: 1176, mealDeposit: 2200,
        rent: 2500),
    _Member('Maruf Hossain', meals: 24, mealCost: 1283, mealDeposit: 1400,
        rent: 2700),
  ];

  late final List<_UtilityItem> _utility = [
    _UtilityItem('Current Bill', 1200),
    _UtilityItem('WiFi Bill', 650),
    _UtilityItem('Cleaner', 500),
    _UtilityItem('Gas Bill', 380),
  ];

  late final List<_Deposit> _history = [
    const _Deposit('Maruf Hossain', '', 1400, 'Aug 6'),
    const _Deposit('Mushfiq Ullah', '', 2200, 'Aug 4'),
    const _Deposit('Saiful Alam', '', 1800, 'Aug 5'),
    const _Deposit('Sourov Ahmed', '', 1200, 'Aug 3'),
    const _Deposit('Solikath Islam', 'Partial', 1000, 'Aug 2'),
    const _Deposit('Rakib Hasan', '', 1500, 'Aug 2'),
    const _Deposit('Akif Hossain', 'Monthly', 2000, 'Aug 1'),
  ];

  // ── Derived numbers ──
  int get _utilityTotal => _utility.fold(0, (a, u) => a + u.amount);
  int get _perHead =>
      _members.isEmpty ? 0 : (_utilityTotal / _members.length).round();
  int _due(_Member m) => m.rent + _perHead + m.mealCost;
  int _balance(_Member m) => m.mealDeposit - _due(m);

  String get _today =>
      '${_monthShort[_month.month - 1]} ${DateTime.now().day}';
  String get _monthLabel =>
      '${_monthShort[_month.month - 1]} ${_month.year}';
  String get _monthLong =>
      '${_monthNames[_month.month - 1]} ${_month.year}';

  // ── Actions ──
  void _prevMonth() {
    if (!_month.isAfter(_earliestMonth)) return;
    setState(() {
      _month = DateTime(_month.year, _month.month - 1);
      _openLedger = null;
    });
  }

  void _nextMonth() {
    if (!_month.isBefore(_latestMonth)) return;
    setState(() {
      _month = DateTime(_month.year, _month.month + 1);
      _openLedger = null;
    });
  }

  Future<void> _addDeposit() async {
    final input = await _showSheet<_DepositInput>(
      context,
      _DepositSheet(members: _members),
    );
    if (input == null || !mounted) return;
    setState(() {
      input.member.mealDeposit += input.amount;
      _history.insert(
        0,
        _Deposit(
          input.member.fullName,
          input.note,
          input.amount,
          _today,
        ),
      );
    });
  }

  void _toggleRent(_Member m) {
    setState(() => m.rentPaidOn = m.rentPaid ? null : _today);
  }

  void _toggleUtility(_Member m) {
    setState(() => m.utilityPaidOn = m.utilityPaid ? null : _today);
  }

  Future<void> _editRent(_Member m) async {
    final result = await showDialog<_NameAmount>(
      context: context,
      builder: (_) => _themed(
        _NameAmountDialog(
          title: 'Rent — ${m.firstName}',
          askName: false,
          initialAmount: m.rent,
          action: 'Save',
        ),
      ),
    );
    if (result != null && mounted) setState(() => m.rent = result.amount);
  }

  Future<void> _addCategory() async {
    final result = await showDialog<_NameAmount>(
      context: context,
      builder: (_) => _themed(
        const _NameAmountDialog(title: 'Add Category', action: 'Add'),
      ),
    );
    if (result != null && mounted) {
      setState(() => _utility.add(_UtilityItem(result.name, result.amount)));
    }
  }

  Future<void> _editCategory(_UtilityItem item) async {
    final result = await showDialog<_NameAmount>(
      context: context,
      builder: (_) => _themed(
        _NameAmountDialog(
          title: 'Edit Category',
          initialName: item.name,
          initialAmount: item.amount,
          action: 'Save',
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        item.name = result.name;
        item.amount = result.amount;
      });
    }
  }

  Future<void> _deleteCategory(_UtilityItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _themed(
        AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Remove ${item.name}?',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: const Text(
            'The per-head utility share will be recalculated.',
            style: TextStyle(color: MessLifeColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(
                'Remove',
                style: TextStyle(
                  color: MessLifeColors.danger,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) setState(() => _utility.remove(item));
  }

  void _onNav(int index) {
    final nav = Navigator.of(context);
    switch (index) {
      case 0:
        nav.pop();
      case 1:
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => const DailyScreen()));
      case 2:
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => const RequestsScreen()));
      case 3:
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => const ChatsScreen()));
      default:
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Coming soon')));
    }
  }

  // ── Build ──
  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    final children = switch (_tab) {
      0 => _statementTab(),
      1 => _depositsTab(),
      2 => _rentTab(),
      _ => _utilityTab(),
    };

    return Theme(
      data: buildMessLifeTheme(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: MessLifeColors.background,
          body: Column(
            children: [
              _AccountHeader(
                tabs: _tabs,
                tab: _tab,
                onTab: (i) => setState(() => _tab = i),
                monthLabel: _monthLabel,
                canPrev: _month.isAfter(_earliestMonth),
                canNext: _month.isBefore(_latestMonth),
                onPrev: _prevMonth,
                onNext: _nextMonth,
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(overscroll: false),
                  child: ListView(
                    key: ValueKey(_tab), // each tab starts at the top
                    physics: const ClampingScrollPhysics(),
                    keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 22),
                    children: children,
                  ),
                ),
              ),
              if (!keyboardOpen)
                DashboardBottomNavigation(
                  selectedIndex: 0,
                  onSelected: _onNav,
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────── Statement tab ─────────

  List<Widget> _statementTab() {
    final deposited = _members.fold(0, (a, m) => a + m.mealDeposit);
    final totalMeals = _members.fold(0.0, (a, m) => a + m.meals);
    final fundBalance = (deposited - totalMeals * _mealRate).round();

    final settled = _members.where((m) => _balance(m) == 0).length;
    final inCredit = _members.where((m) => _balance(m) > 0).length;
    final overdue = _members.where((m) => _balance(m) < 0).length;

    return [
      _CardShell(
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: MessLifeColors.headerGradient,
              ),
              child: RingsOverlay(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'MESS OVERVIEW',
                              style: TextStyle(
                                color: Color(0x8CFFFFFF),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _monthLong,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _OverviewChip(value: _num(totalMeals), label: 'MEALS'),
                      const SizedBox(width: 6),
                      _OverviewChip(
                        value: '৳$_mealRate',
                        label: 'RATE',
                      ),
                      const SizedBox(width: 6),
                      _OverviewChip(value: _taka(_bazarTotal), label: 'BAZAR'),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _BigFigure(
                          label: 'TOTAL DEPOSITED',
                          value: _taka(deposited),
                          color: MessLifeColors.navy,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 46,
                        margin: const EdgeInsets.symmetric(horizontal: 14),
                        color: MessLifeColors.border,
                      ),
                      Expanded(
                        child: _BigFigure(
                          label: 'MEAL FUND BALANCE',
                          value: _signedTaka(fundBalance),
                          color: fundBalance >= 0
                              ? MessLifeColors.success
                              : MessLifeColors.danger,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _Tag(
                        '$settled Settled',
                        background: MessLifeColors.successBackground,
                        foreground: MessLifeColors.success,
                      ),
                      _Tag(
                        '$inCredit In Credit',
                        background: MessLifeColors.mintTint,
                        foreground: MessLifeColors.primary,
                      ),
                      _Tag(
                        '$overdue Overdue',
                        background: MessLifeColors.dangerBackground,
                        foreground: MessLifeColors.danger,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      _SectionLabel('MEMBER LEDGER', trailing: '${_members.length} members'),
      const SizedBox(height: 10),
      _CardShell(
        child: Column(
          children: [
            const _LedgerHeader(),
            for (var i = 0; i < _members.length; i++) ...[
              _LedgerRow(
                member: _members[i],
                index: i,
                due: _due(_members[i]),
                balance: _balance(_members[i]),
                perHead: _perHead,
                open: _openLedger == i,
                onToggle: () => setState(
                      () => _openLedger = _openLedger == i ? null : i,
                ),
              ),
              if (i < _members.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
    ];
  }

  // ───────── Deposits tab ─────────

  List<Widget> _depositsTab() {
    return [
      GestureDetector(
        onTap: _addDeposit,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: MessLifeColors.primary,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x330B7A50),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, size: 20, color: Colors.white),
              SizedBox(width: 6),
              Text(
                'Add Meal Deposit',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      _SectionLabel('DEPOSIT HISTORY — ${_monthLong.toUpperCase()}'),
      const SizedBox(height: 10),
      _CardShell(
        child: Column(
          children: [
            for (var i = 0; i < _history.length; i++) ...[
              Container(
                constraints: const BoxConstraints(minHeight: 56),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _history[i].memberName,
                            style: const TextStyle(
                              color: MessLifeColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (_history[i].note.isNotEmpty) ...[
                            const SizedBox(height: 1),
                            Text(
                              _history[i].note,
                              style: TextStyle(
                                color:
                                _history[i].note.toLowerCase() == 'partial'
                                    ? MessLifeColors.information
                                    : MessLifeColors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '+${_taka(_history[i].amount)}',
                          style: const TextStyle(
                            color: MessLifeColors.success,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          _history[i].date,
                          style: const TextStyle(
                            color: MessLifeColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (i < _history.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
      const SizedBox(height: 18),
      const _SectionLabel('MEAL BALANCES'),
      const SizedBox(height: 10),
      _CardShell(
        child: Column(
          children: [
            for (var i = 0; i < _members.length; i++) ...[
              _MealBalanceRow(
                member: _members[i],
                index: i,
                tinted: i.isOdd,
              ),
              if (i < _members.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
    ];
  }

  // ───────── Rent tab ─────────

  List<Widget> _rentTab() {
    final total = _members.fold(0, (a, m) => a + m.rent);
    final collected =
    _members.where((m) => m.rentPaid).fold(0, (a, m) => a + m.rent);
    final paidCount = _members.where((m) => m.rentPaid).length;

    return [
      _CardShell(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: _BigFigure(
                      label: 'TOTAL RENT',
                      value: _taka(total),
                      color: MessLifeColors.navy,
                      size: 28,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Collected',
                        style: TextStyle(
                          color: MessLifeColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _taka(collected),
                        style: const TextStyle(
                          color: MessLifeColors.success,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ProgressBar(total == 0 ? 0 : collected / total),
              const SizedBox(height: 8),
              Text(
                '$paidCount/${_members.length} members paid · '
                    '${_taka(total - collected)} pending',
                style: const TextStyle(
                  color: MessLifeColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      _SectionLabel('INDIVIDUAL SEAT RENTS — ${_monthLong.toUpperCase()}'),
      const SizedBox(height: 10),
      _CardShell(
        child: Column(
          children: [
            for (var i = 0; i < _members.length; i++) ...[
              Container(
                color: i.isOdd
                    ? MessLifeColors.alternateSurface
                    : Colors.white,
                padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
                child: Row(
                  children: [
                    _Avatar(name: _members[i].fullName, index: i),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _NameBlock(
                        name: _members[i].fullName,
                        subtitle: _members[i].rentPaid
                            ? 'Paid ${_members[i].rentPaidOn}'
                            : 'Not paid',
                      ),
                    ),
                    Text(
                      _taka(_members[i].rent),
                      style: const TextStyle(
                        color: MessLifeColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _editRent(_members[i]),
                      behavior: HitTestBehavior.opaque,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 15,
                          color: MessLifeColors.textSecondary,
                        ),
                      ),
                    ),
                    _StatusPill(
                      paid: _members[i].rentPaid,
                      onTap: () => _toggleRent(_members[i]),
                    ),
                  ],
                ),
              ),
              if (i < _members.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
    ];
  }

  // ───────── Utility tab ─────────

  List<Widget> _utilityTab() {
    final paidCount = _members.where((m) => m.utilityPaid).length;
    final collected = paidCount * _perHead;

    return [
      Container(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        decoration: BoxDecoration(
          color: _published
              ? const Color(0xFFE3F5EC)
              : MessLifeColors.warningBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _published
                ? const Color(0xFFBFE7D2)
                : const Color(0xFFF2D9A8),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _published ? '✓ Published to members' : 'Not published',
                    style: TextStyle(
                      color: _published
                          ? MessLifeColors.success
                          : MessLifeColors.warning,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _published
                        ? '${_taka(_perHead)}/head · ${_utility.length} categories'
                        : "Members can't see this month's utility yet",
                    style: const TextStyle(
                      color: MessLifeColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => setState(() => _published = !_published),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _published
                      ? const Color(0xFFF1DEDE)
                      : MessLifeColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _published ? 'Unpublish' : 'Publish',
                  style: TextStyle(
                    color: _published ? MessLifeColors.danger : Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      _SectionLabel('UTILITY CATEGORIES — ${_monthLong.toUpperCase()}'),
      const SizedBox(height: 10),
      _CardShell(
        child: Column(
          children: [
            for (final item in _utility) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
                child: SizedBox(
                  height: 50,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: const TextStyle(
                            color: MessLifeColors.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        _taka(item.amount),
                        style: const TextStyle(
                          color: MessLifeColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _editCategory(item),
                        behavior: HitTestBehavior.opaque,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(
                            Icons.edit_outlined,
                            size: 15,
                            color: MessLifeColors.textSecondary,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _deleteCategory(item),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            Icons.close_rounded,
                            size: 17,
                            color:
                            MessLifeColors.danger.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
            ],
            InkWell(
              onTap: _addCategory,
              child: const SizedBox(
                width: double.infinity,
                height: 48,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.add_rounded,
                        size: 18,
                        color: MessLifeColors.primary,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Add Category',
                        style: TextStyle(
                          color: MessLifeColors.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              decoration: BoxDecoration(
                gradient: MessLifeColors.headerGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              clipBehavior: Clip.antiAlias,
              child: RingsOverlay(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'TOTAL · PER HEAD',
                              style: TextStyle(
                                color: Color(0xA6FFFFFF),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '÷ ${_members.length} members',
                              style: const TextStyle(
                                color: Color(0x8CFFFFFF),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _taka(_utilityTotal),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              height: 1,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_taka(_perHead)}/head',
                            style: const TextStyle(
                              color: MessLifeColors.mint,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      const _SectionLabel('MEMBER UTILITY PAYMENTS'),
      const SizedBox(height: 10),
      _CardShell(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$paidCount/${_members.length} paid · '
                          '${_taka(collected)} collected',
                      style: const TextStyle(
                        color: MessLifeColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${_taka(collected)}/${_taka(_utilityTotal)}',
                    style: const TextStyle(
                      color: MessLifeColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _ProgressBar(_utilityTotal == 0 ? 0 : collected / _utilityTotal),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      _CardShell(
        child: Column(
          children: [
            for (var i = 0; i < _members.length; i++) ...[
              Container(
                color: i.isOdd
                    ? MessLifeColors.alternateSurface
                    : Colors.white,
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                child: Row(
                  children: [
                    _Avatar(name: _members[i].fullName, index: i),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _NameBlock(
                        name: _members[i].fullName,
                        subtitle: _members[i].utilityPaid
                            ? '${_taka(_perHead)} · Paid ${_members[i].utilityPaidOn}'
                            : _taka(_perHead),
                      ),
                    ),
                    _StatusPill(
                      paid: _members[i].utilityPaid,
                      onTap: () => _toggleUtility(_members[i]),
                    ),
                  ],
                ),
              ),
              if (i < _members.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
    ];
  }
}

Widget _themed(Widget child) =>
    Theme(data: buildMessLifeTheme(), child: child);

// ───────── Header (back, month picker, tabs) ─────────

class _AccountHeader extends StatelessWidget {
  const _AccountHeader({
    required this.tabs,
    required this.tab,
    required this.onTab,
    required this.monthLabel,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
    required this.onBack,
  });

  final List<String> tabs;
  final int tab;
  final ValueChanged<int> onTab;
  final String monthLabel;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: MessLifeColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      clipBehavior: Clip.antiAlias,
      child: RingsOverlay(
        alignment: const Alignment(0.95, 0.1),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, top + 28, 16, 14),
          child: Column(
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: onBack,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0x1FFFFFFF),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: const Color(0x24FFFFFF)),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        size: 22,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AL-AMIN MESS',
                          style: TextStyle(
                            color: Color(0x8CFFFFFF),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          'Account',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0x1FFFFFFF),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: const Color(0x24FFFFFF)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MonthArrow(
                          icon: Icons.chevron_left_rounded,
                          enabled: canPrev,
                          onTap: onPrev,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            monthLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        _MonthArrow(
                          icon: Icons.chevron_right_rounded,
                          enabled: canNext,
                          onTap: onNext,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0x33051928),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < tabs.length; i++)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => onTab(i),
                          behavior: HitTestBehavior.opaque,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: i == tab
                                  ? const Color(0xFFE8F0EE)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              tabs[i],
                              style: TextStyle(
                                color: i == tab
                                    ? MessLifeColors.textPrimary
                                    : const Color(0xCCFFFFFF),
                                fontSize: 12.5,
                                fontWeight: i == tab
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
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

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(
          color: Color(0x1FFFFFFF),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled ? Colors.white : const Color(0x4DFFFFFF),
        ),
      ),
    );
  }
}

// ───────── Shared small widgets ─────────

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14073847),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: MessLifeColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: const TextStyle(
                color: MessLifeColors.textSecondary,
                fontSize: 11,
              ),
            ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.index, this.size = 34});

  final String name;
  final int index;
  final double size;

  static const _bg = [
    Color(0xFFE4EAEC),
    Color(0xFFD3EEEA),
    Color(0xFFEBDDF5),
    Color(0xFFFFE4D6),
    Color(0xFFDDEBDD),
    Color(0xFFF3DDE8),
  ];
  static const _fg = [
    Color(0xFF34505A),
    Color(0xFF14707A),
    Color(0xFF7B3FA8),
    Color(0xFFD9622B),
    Color(0xFF2E7D4F),
    Color(0xFF9B2C6B),
  ];

  @override
  Widget build(BuildContext context) {
    final i = index % _bg.length;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _bg[i],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _fg[i].withValues(alpha: 0.28)),
      ),
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
        style: TextStyle(
          color: _fg[i],
          fontSize: size * 0.4,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _NameBlock extends StatelessWidget {
  const _NameBlock({required this.name, required this.subtitle});

  final String name;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: MessLifeColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: MessLifeColors.textSecondary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.paid, required this.onTap});

  final bool paid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: paid
              ? MessLifeColors.successBackground
              : MessLifeColors.dangerBackground,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          paid ? 'Paid' : 'Unpaid',
          style: TextStyle(
            color: paid ? MessLifeColors.success : MessLifeColors.danger,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.background, required this.foreground});

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: foreground.withValues(alpha: 0.18)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _BigFigure extends StatelessWidget {
  const _BigFigure({
    required this.label,
    required this.value,
    required this.color,
    this.size = 24,
  });

  final String label;
  final String value;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: MessLifeColors.textSecondary,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: size,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _OverviewChip extends StatelessWidget {
  const _OverviewChip({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x24FFFFFF)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: const TextStyle(
              color: Color(0x8CFFFFFF),
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar(this.value);

  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0).toDouble(),
        minHeight: 6,
        backgroundColor: MessLifeColors.paleGreen,
        valueColor: const AlwaysStoppedAnimation(MessLifeColors.navy),
      ),
    );
  }
}

// ───────── Statement ledger ─────────

const double _wBalance = 74;
const double _wFlag = 34;
const double _wChevron = 22;

class _LedgerHeader extends StatelessWidget {
  const _LedgerHeader();

  @override
  Widget build(BuildContext context) {
    Widget label(String t, double w, Alignment a) => SizedBox(
      width: w,
      child: Align(
        alignment: a,
        child: Text(
          t,
          style: const TextStyle(
            color: MessLifeColors.textSecondary,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );

    return ColoredBox(
      color: MessLifeColors.paleGreen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            const Expanded(child: SizedBox()),
            label('BALANCE', _wBalance, Alignment.centerRight),
            label('RENT', _wFlag, Alignment.center),
            label('UTIL', _wFlag, Alignment.center),
            const SizedBox(width: _wChevron),
          ],
        ),
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.member,
    required this.index,
    required this.due,
    required this.balance,
    required this.perHead,
    required this.open,
    required this.onToggle,
  });

  final _Member member;
  final int index;
  final int due;
  final int balance;
  final int perHead;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final negative = balance < 0;

    return Column(
      children: [
        InkWell(
          onTap: onToggle,
          child: Container(
            color: index.isOdd ? MessLifeColors.alternateSurface : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                _Avatar(name: member.fullName, index: index, size: 32),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              member.firstName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: MessLifeColors.textPrimary,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (member.isAdmin) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: MessLifeColors.mintTint,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: MessLifeColors.mint,
                                ),
                              ),
                              child: const Text(
                                'ADMIN',
                                style: TextStyle(
                                  color: MessLifeColors.success,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        '${_taka(due)} due · ${_taka(member.mealDeposit)} paid',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: MessLifeColors.textSecondary,
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: _wBalance,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: negative
                            ? MessLifeColors.dangerBackground
                            : MessLifeColors.successBackground,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: (negative
                              ? MessLifeColors.danger
                              : MessLifeColors.success)
                              .withValues(alpha: 0.18),
                        ),
                      ),
                      child: Text(
                        _signedTaka(balance),
                        style: TextStyle(
                          color: negative
                              ? MessLifeColors.danger
                              : MessLifeColors.success,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: _wFlag,
                  child: Center(child: _Flag(member.rentPaid)),
                ),
                SizedBox(
                  width: _wFlag,
                  child: Center(child: _Flag(member.utilityPaid)),
                ),
                SizedBox(
                  width: _wChevron,
                  child: Icon(
                    open
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              ? _LedgerDetails(member: member, perHead: perHead, due: due)
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _Flag extends StatelessWidget {
  const _Flag(this.ok);

  final bool ok;

  @override
  Widget build(BuildContext context) {
    return Icon(
      ok ? Icons.check_rounded : Icons.close_rounded,
      size: 19,
      color: ok ? MessLifeColors.success : MessLifeColors.danger,
    );
  }
}

class _LedgerDetails extends StatelessWidget {
  const _LedgerDetails({
    required this.member,
    required this.perHead,
    required this.due,
  });

  final _Member member;
  final int perHead;
  final int due;

  @override
  Widget build(BuildContext context) {
    Widget line(String label, String value, {Color? color, bool bold = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: MessLifeColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: color ?? MessLifeColors.textPrimary,
                fontSize: 12,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      color: MessLifeColors.mintTint,
      padding: const EdgeInsets.fromLTRB(60, 8, 16, 10),
      child: Column(
        children: [
          line(
            'Seat rent (${member.rentPaid ? 'paid' : 'unpaid'})',
            _taka(member.rent),
          ),
          line(
            'Utility (${member.utilityPaid ? 'paid' : 'unpaid'})',
            _taka(perHead),
          ),
          line(
            'Meal cost · ${_num(member.meals)} meals',
            _taka(member.mealCost),
          ),
          const Divider(height: 10),
          line('Total due', _taka(due), bold: true),
          line(
            'Meal deposit',
            _taka(member.mealDeposit),
            color: MessLifeColors.success,
          ),
        ],
      ),
    );
  }
}

// ───────── Deposits: meal balances ─────────

class _MealBalanceRow extends StatelessWidget {
  const _MealBalanceRow({
    required this.member,
    required this.index,
    required this.tinted,
  });

  final _Member member;
  final int index;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final balance = member.mealDeposit - member.mealCost;
    final positive = balance >= 0;

    return Container(
      color: tinted ? MessLifeColors.alternateSurface : Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      child: Row(
        children: [
          _Avatar(name: member.fullName, index: index),
          const SizedBox(width: 10),
          Expanded(
            child: _NameBlock(
              name: member.fullName,
              subtitle:
              '${_num(member.meals)} meals · cost ${_taka(member.mealCost)}',
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Paid ${_taka(member.mealDeposit)}',
                style: const TextStyle(
                  color: MessLifeColors.textSecondary,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: positive
                      ? MessLifeColors.successBackground
                      : MessLifeColors.dangerBackground,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _signedTaka(balance),
                  style: TextStyle(
                    color: positive
                        ? MessLifeColors.success
                        : MessLifeColors.danger,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────── Dialog: name + amount ─────────

class _NameAmount {
  const _NameAmount(this.name, this.amount);
  final String name;
  final int amount;
}

class _NameAmountDialog extends StatefulWidget {
  const _NameAmountDialog({
    required this.title,
    required this.action,
    this.initialName = '',
    this.initialAmount,
    this.askName = true,
  });

  final String title;
  final String action;
  final String initialName;
  final int? initialAmount;
  final bool askName;

  @override
  State<_NameAmountDialog> createState() => _NameAmountDialogState();
}

class _NameAmountDialogState extends State<_NameAmountDialog> {
  late final TextEditingController _name =
  TextEditingController(text: widget.initialName);
  late final TextEditingController _amount = TextEditingController(
    text: widget.initialAmount?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final amount = int.tryParse(_amount.text.trim());
    if (widget.askName && name.isEmpty) {
      setState(() => _error = 'Enter a name');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount');
      return;
    }
    Navigator.of(context).pop(_NameAmount(name, amount));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.askName) ...[
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Category name'),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _amount,
            autofocus: !widget.askName,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: 'Amount (৳)',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(
            widget.action,
            style: const TextStyle(
              color: MessLifeColors.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

// ───────── Add Meal Deposit bottom sheet ─────────

/// Same height as DashboardBottomNavigation, so the bottom bar stays visible.
const double _kNavHeight = 72;

Future<T?> _showSheet<T>(BuildContext context, Widget sheet) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, _, _) => sheet,
    transitionBuilder: (ctx, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final keyboard = MediaQuery.viewInsetsOf(ctx).bottom;
      final nav = MediaQuery.paddingOf(ctx).bottom + _kNavHeight;

      return Padding(
        padding: EdgeInsets.only(bottom: keyboard > 0 ? keyboard : nav),
        child: Stack(
          children: [
            Positioned.fill(
              child: FadeTransition(
                opacity: curved,
                child: GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: const ColoredBox(color: Color(0x66073847)),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 1),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _DepositInput {
  const _DepositInput(this.member, this.amount, this.note);
  final _Member member;
  final int amount;
  final String note;
}

class _DepositSheet extends StatefulWidget {
  const _DepositSheet({required this.members});

  final List<_Member> members;

  @override
  State<_DepositSheet> createState() => _DepositSheetState();
}

class _DepositSheetState extends State<_DepositSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  int? _selected;
  String? _memberError;
  String? _amountError;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final amount = int.tryParse(_amount.text.trim());
    setState(() {
      _memberError = _selected == null ? 'Select a member' : null;
      _amountError = (amount == null || amount <= 0) ? 'Enter an amount' : null;
    });
    if (_selected == null || amount == null || amount <= 0) return;
    Navigator.of(context).pop(
      _DepositInput(widget.members[_selected!], amount, _note.text.trim()),
    );
  }

  InputDecoration _decoration(String hint, {String? error}) {
    OutlineInputBorder border(Color c, [double w = 1.2]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: MessLifeColors.textSecondary,
        fontSize: 14,
      ),
      errorText: error,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      enabledBorder: border(MessLifeColors.border),
      focusedBorder: border(MessLifeColors.primary, 1.6),
      errorBorder: border(MessLifeColors.error),
      focusedErrorBorder: border(MessLifeColors.error, 1.6),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: buildMessLifeTheme(),
      child: Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: MessLifeColors.mint,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Add Meal Deposit',
                style: TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              InputDecorator(
                decoration: _decoration('', error: _memberError).copyWith(
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    isExpanded: true,
                    value: _selected,
                    borderRadius: BorderRadius.circular(14),
                    dropdownColor: Colors.white,
                    hint: const Text(
                      'Select member...',
                      style: TextStyle(
                        color: MessLifeColors.textPrimary,
                        fontSize: 14.5,
                      ),
                    ),
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: MessLifeColors.textSecondary,
                    ),
                    items: [
                      for (var i = 0; i < widget.members.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            widget.members[i].fullName,
                            style: const TextStyle(
                              color: MessLifeColors.textPrimary,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      _selected = v;
                      _memberError = null;
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_amountError != null) setState(() => _amountError = null);
                },
                style: const TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 15,
                ),
                decoration: _decoration('Amount (৳)', error: _amountError),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _save(),
                style: const TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 15,
                ),
                decoration: _decoration('Note (optional)'),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: _save,
                child: Container(
                  width: double.infinity,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: MessLifeColors.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'Save Deposit',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}