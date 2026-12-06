// File: lib/screens/admin_panel_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'monthly_report_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

String _bn(Object v) => v.toString().split('').map((c) {
  final d = int.tryParse(c);
  return d == null ? c : _bnDigits[d];
}).join();

String _commas(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

String _taka(int n) => '${n < 0 ? '-' : ''}৳${_commas(n)}';
String _kTaka(int n) => '৳${(n / 1000).toStringAsFixed(1)}k';

const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
String _dayMon(DateTime d) => '${_monthsShort[d.month - 1]} ${d.day}';

String _first(String full) {
  final t = full.trim();
  return t.isEmpty ? '' : t.split(RegExp(r'\s+')).first;
}

String _initial(String name) {
  final t = name.trim();
  return t.isEmpty ? '?' : t.characters.first.toUpperCase();
}

const _pastel = <String, (Color, Color)>{
  'Akif': (Color(0xFFE3E8E6), Color(0xFF2F4A46)),
  'Rakib': (Color(0xFFD2F0EE), Color(0xFF127A78)),
  'Solikath': (Color(0xFFEBDDF7), Color(0xFF7B3FB0)),
  'Sourov': (Color(0xFFFDE3D3), Color(0xFFD2622A)),
  'Saiful': (Color(0xFFDDE9E1), Color(0xFF3E6B52)),
  'Mushfiq': (Color(0xFFF3DDE8), Color(0xFF9B2F63)),
  'Maruf': (Color(0xFFE4E6E8), Color(0xFF4A5560)),
};
const _pastelFallback = <(Color, Color)>[
  (Color(0xFFDDE6F7), Color(0xFF3558B0)),
  (Color(0xFFFFF0C9), Color(0xFFA06A00)),
  (Color(0xFFE0F4E6), Color(0xFF217A42)),
];

(Color, Color) _pastelFor(String name) {
  final f = _first(name);
  return _pastel[f] ??
      _pastelFallback[
      f.codeUnits.fold<int>(0, (a, b) => a + b) % _pastelFallback.length];
}

// ───────── Model ─────────

const double _mealRate = 56.12;
const int _bazarTotal = 10740;
const _monthTitleBn = 'আগস্ট ২০২৬';

class _Member {
  _Member(
      this.name,
      this.role,
      this.meals,
      this.rent,
      this.paid, {
        this.util = 390,
        this.rentPaid = true,
        this.utilPaid = true,
      });

  final String name;
  final String role;
  final double meals;
  int rent;
  int util;
  int paid;
  bool rentPaid;
  bool utilPaid;

  int get mealCost => (meals * _mealRate).round();
  int get total => mealCost + rent + util;
  int get balance => paid - total;
}

class _Deposit {
  _Deposit(this.name, this.note, this.date, this.amount);
  final String name;
  final String note;
  final DateTime date;
  final int amount;
}

class _Due {
  _Due({
    required this.id,
    required this.name,
    required this.desc,
    required this.month,
    required this.amount,
    this.resolved = false,
  });
  final int id;
  final String name;
  final String desc;
  final String month;
  final int amount;
  bool resolved;
}

// ───────── Screen ─────────

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  int _tab = 0; // 0 Balance, 1 Dues, 2 Month End
  bool _closed = false;
  bool _utilPublished = true;
  final _utilCtrl = TextEditingController(text: '390');
  int _nextDueId = 4;

  // Sample data until the admin data is stored in Firestore.
  final List<_Member> _members = [
    _Member('Akif Hossain', 'Student', 33.5, 2500, 4500),
    _Member('Rakib Hasan', 'Software Eng.', 28, 2500, 5000),
    _Member('Solikath Islam', 'Student', 31.5, 2800, 0,
        rentPaid: false, utilPaid: false),
    _Member('Sourov Ahmed', 'Freelancer', 25, 2500, 4000),
    _Member('Saiful Alam', 'Job Holder', 30, 2800, 5500),
    _Member('Mushfiq Ullah', 'Student', 27, 2500, 3000,
        rentPaid: false, utilPaid: false),
    _Member('Maruf Hossain', 'Job Holder', 16.5, 2800, 5000),
  ];

  final List<_Deposit> _deposits = [
    _Deposit('Akif', 'মাসিক জমা', DateTime(2026, 8, 1), 4500),
    _Deposit('Rakib', 'Cash', DateTime(2026, 8, 2), 5000),
    _Deposit('Sourov', 'Cash', DateTime(2026, 8, 3), 4000),
    _Deposit('Saiful', 'bKash', DateTime(2026, 8, 3), 5500),
    _Deposit('Mushfiq', 'Partial', DateTime(2026, 8, 5), 3000),
    _Deposit('Maruf', 'Cash', DateTime(2026, 8, 4), 5000),
  ];

  final List<_Due> _dues = [
    _Due(
      id: 1,
      name: 'Solikath',
      desc: 'July seat rent বকেয়া',
      month: 'July 2026',
      amount: 2500,
    ),
    _Due(
      id: 2,
      name: 'Mushfiq',
      desc: 'July utility বকেয়া',
      month: 'July 2026',
      amount: 714,
    ),
    _Due(
      id: 3,
      name: 'Solikath',
      desc: 'August deposit দেননি',
      month: 'Aug 2026',
      amount: 5000,
    ),
  ];

  @override
  void dispose() {
    _utilCtrl.dispose();
    super.dispose();
  }

  // ── derived ──

  int get _rentCollected =>
      _members.where((m) => m.rentPaid).fold(0, (s, m) => s + m.rent);
  int get _rentTotal => _members.fold(0, (s, m) => s + m.rent);
  int get _utilTotal => _members.fold(0, (s, m) => s + m.util);
  int get _depositTotal => _members.fold(0, (s, m) => s + m.paid);
  int get _rentPaidCount => _members.where((m) => m.rentPaid).length;
  int get _utilPaidCount => _members.where((m) => m.utilPaid).length;
  int get _overdueCount => _members.where((m) => m.balance < 0).length;

  List<_Due> get _activeDues => _dues.where((d) => !d.resolved).toList();
  List<_Due> get _resolvedDues => _dues.where((d) => d.resolved).toList();
  int get _activeDueTotal => _activeDues.fold(0, (s, d) => s + d.amount);

  // ── actions ──

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Returns false (and tells the admin) when the month is already closed.
  bool _editable() {
    if (!_closed) return true;
    _snack('এই মাস বন্ধ — data locked');
    return false;
  }

  Future<void> _applyUtility() async {
    if (!_editable()) return;
    final amount = int.tryParse(_utilCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      _snack('সঠিক Utility amount দাও');
      return;
    }
    FocusScope.of(context).unfocus();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apply to all members?'),
        content: Text(
          '${_taka(amount)} × ${_members.length} members = '
              '${_taka(amount * _members.length)}\n\n'
              'Every member\'s balance is updated and the utility bill is marked unpaid.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      for (final m in _members) {
        m.util = amount;
        m.utilPaid = false;
      }
      _utilPublished = true;
    });
    _snack('Utility ${_taka(amount)} সবার জন্য প্রয়োগ হয়েছে');
  }

  void _toggleRent(_Member m) {
    if (!_editable()) return;
    setState(() => m.rentPaid = !m.rentPaid);
  }

  void _toggleUtil(_Member m) {
    if (!_editable()) return;
    setState(() => m.utilPaid = !m.utilPaid);
  }

  Future<void> _addDeposit(_Member m) async {
    if (!_editable()) return;
    final r = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DepositSheet(member: m.name),
    );
    if (r == null || !mounted) return;
    setState(() {
      m.paid += r.$1;
      _deposits.insert(
        0,
        _Deposit(_first(m.name), r.$2, DateTime.now(), r.$1),
      );
    });
    _snack('${_first(m.name)}: ${_taka(r.$1)} জমা হয়েছে');
  }

  Future<void> _addDue() async {
    if (!_editable()) return;
    final d = await showModalBottomSheet<_Due>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DueSheet(
        names: [for (final m in _members) m.name],
        nextId: _nextDueId,
      ),
    );
    if (d == null || !mounted) return;
    setState(() {
      _dues.insert(0, d);
      _nextDueId++;
    });
  }

  void _resolveDue(_Due d) {
    if (!_editable()) return;
    setState(() => d.resolved = true);
  }

  Future<void> _deleteDue(_Due d) async {
    if (!_editable()) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('বকেয়া মুছবে?'),
        content: Text('${d.name} — ${d.desc} (${_taka(d.amount)})'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: MessLifeColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) setState(() => _dues.remove(d));
  }

  MonthReportData _buildReport() => MonthReportData(
    year: 2026,
    month: 8,
    bazar: _bazarTotal,
    totalMeals: _members.fold(0.0, (s, m) => s + m.meals),
    mealRate: _mealRate,
    isLive: false,
    members: [
      for (final m in _members)
        ReportMember(
          fullName: m.name,
          meals: m.meals,
          paid: m.paid,
          isYou: false,
        ),
    ],
  );

  void _openReport() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MonthlyReportScreen(report: _buildReport()),
      ),
    );
  }

  Future<void> _closeMonth() async {
    if (_closed) {
      _openReport();
      return;
    }
    final pending = <String>[
      if (_rentPaidCount < _members.length)
        'Rent collected (${_rentPaidCount}/${_members.length})',
      if (_utilPaidCount < _members.length)
        'Utility paid (${_utilPaidCount}/${_members.length})',
      if (_overdueCount > 0) 'Pending deposits ($_overdueCount)',
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('মাস বন্ধ করবে?'),
        content: Text(
          pending.isEmpty
              ? 'বন্ধ করলে এই মাসের সব data locked হয়ে যাবে।'
              : 'কিছু check পেন্ডিং আছে:\n• ${pending.join('\n• ')}\n\n'
              'তবুও বন্ধ করলে এই মাসের সব data locked হয়ে যাবে।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: MessLifeColors.danger),
            child: const Text('মাস বন্ধ করো'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _closed = true);
    _openReport();
  }

  void _onNav(int index) {
    Widget? target;
    switch (index) {
      case 0:
        Navigator.of(context).popUntil((r) => r.isFirst);
      case 1:
        target = const DailyScreen();
      case 2:
        target = const RequestsScreen();
      case 3:
        target = const ChatsScreen();
      case 4:
        target = const BazarScreen();
    }
    if (target != null) {
      final page = target;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => page),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MessLifeColors.background,
      body: Column(
        children: [
          _Header(
            tab: _tab,
            duesCount: _activeDues.length,
            onTab: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: switch (_tab) {
              0 => _balanceTab(),
              1 => _duesTab(),
              _ => _monthEndTab(),
            },
          ),
          DashboardBottomNavigation(selectedIndex: 0, onSelected: _onNav),
        ],
      ),
    );
  }

  // ───────── Balance tab ─────────

  Widget _balanceTab() {
    final amount = int.tryParse(_utilCtrl.text.trim()) ?? 0;
    final n = _members.length;

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _StatCard(
                label: 'RENT',
                value: _kTaka(_rentCollected),
                caption: '$_rentPaidCount/$n paid',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'UTILITY',
                value: '$_utilPaidCount/$n',
                caption: 'paid',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'DEPOSITS',
                value: _kTaka(_depositTotal),
                caption: 'জমা এ মাসে',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // ── mess-wide utility ──
        Container(
          decoration: _cardDecoration(),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                decoration:
                const BoxDecoration(gradient: MessLifeColors.headerGradient),
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.bolt_outlined,
                          color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MESS-WIDE BILLING',
                            style: TextStyle(
                              fontSize: 10.5,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF9DB8BD),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Set Utility for All Members',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '$n members',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: MessLifeColors.mint,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Enter the per-member utility amount. Applying it updates '
                          "every member's balance and marks the new utility bill as unpaid.",
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 52,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: MessLifeColors.mintTint,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: MessLifeColors.border),
                            ),
                            child: Row(
                              children: [
                                const Text(
                                  '৳',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: MessLifeColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _utilCtrl,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(6),
                                    ],
                                    onChanged: (_) => setState(() {}),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: MessLifeColors.textPrimary,
                                    ),
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      isDense: true,
                                      hintText: '0',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _applyUtility,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: MessLifeColors.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding:
                              const EdgeInsets.symmetric(horizontal: 20),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            child: const Text('Apply to All'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: MessLifeColors.border),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_taka(amount)} × $n members',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: MessLifeColors.textSecondary,
                            ),
                          ),
                        ),
                        Text(
                          'Total ${_taka(amount * n)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: MessLifeColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ── dues alert ──
        if (_activeDues.isNotEmpty)
          Material(
            color: MessLifeColors.dangerBackground,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _tab = 1),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFF3B5B8)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        color: MessLifeColors.danger, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_bn(_activeDues.length)}টি বকেয়া রয়েছে',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: MessLifeColors.danger,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'মোট ${_taka(_activeDueTotal)} — Dues ট্যাবে দেখো',
                            style: const TextStyle(
                              fontSize: 12,
                              color: MessLifeColors.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        color: MessLifeColors.danger),
                  ],
                ),
              ),
            ),
          ),

        const _SectionLabel('সদস্য ব্যালেন্স — $_monthTitleBn'),
        for (final m in _members)
          _MemberCard(
            member: m,
            onRent: () => _toggleRent(m),
            onUtil: () => _toggleUtil(m),
            onDeposit: () => _addDeposit(m),
          ),

        const _SectionLabel('সর্বশেষ জমা'),
        Container(
          decoration: _cardDecoration(),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < _deposits.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: MessLifeColors.paleGreen),
                _DepositRow(deposit: _deposits[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ───────── Dues tab ─────────

  Widget _duesTab() {
    final active = _activeDues;
    final resolved = _resolvedDues;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: MessLifeColors.dangerBackground,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFF3B5B8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'মোট বকেয়া',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: MessLifeColors.danger,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _taka(_activeDueTotal),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.danger,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${_bn(active.length)}টি active — ${_bn(resolved.length)}টি resolved',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: MessLifeColors.danger,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: _addDue,
          child: CustomPaint(
            painter: _DashedRRectPainter(
              color: MessLifeColors.primary.withValues(alpha: 0.45),
            ),
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_rounded,
                      size: 18, color: MessLifeColors.primary),
                  SizedBox(width: 6),
                  Text(
                    'নতুন বকেয়া যোগ করো',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: MessLifeColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _SectionLabel('Active Dues (${active.length})'),
        if (active.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'কোনো active বকেয়া নেই 🎉',
                style: TextStyle(color: MessLifeColors.textSecondary),
              ),
            ),
          ),
        for (final d in active)
          _DueCard(
            due: d,
            onResolve: () => _resolveDue(d),
            onDelete: () => _deleteDue(d),
          ),
        if (resolved.isNotEmpty) ...[
          _SectionLabel('Resolved (${resolved.length})'),
          for (final d in resolved)
            _DueCard(
              due: d,
              onResolve: null,
              onDelete: () => _deleteDue(d),
            ),
        ],
      ],
    );
  }

  // ───────── Month End tab ─────────

  Widget _monthEndTab() {
    final n = _members.length;
    final checks = <(bool, String)>[
      (true, 'Bazar entries complete'),
      (_utilPublished, 'Utility published'),
      (_rentPaidCount == n, 'Rent collected ($_rentPaidCount/$n)'),
      (_utilPaidCount == n, 'Utility paid ($_utilPaidCount/$n)'),
      (_overdueCount == 0, 'No pending deposits'),
    ];
    final allOk = checks.every((c) => c.$1);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3D6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF3D78F)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'মাস বন্ধ করার আগে নিশ্চিত করো',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFB36B00),
                ),
              ),
              SizedBox(height: 3),
              Text(
                'বন্ধ করলে এই মাসের সব data locked হয়ে যাবে।',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF8A5A10)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: _cardDecoration(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pre-close চেকলিস্ট',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              for (var i = 0; i < checks.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: MessLifeColors.paleGreen),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Icon(
                        checks[i].$1
                            ? Icons.check_circle_outline_rounded
                            : Icons.cancel_outlined,
                        size: 21,
                        color: checks[i].$1
                            ? MessLifeColors.success
                            : MessLifeColors.danger,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        checks[i].$2,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                          checks[i].$1 ? FontWeight.w700 : FontWeight.w500,
                          color: checks[i].$1
                              ? MessLifeColors.textPrimary
                              : MessLifeColors.danger,
                        ),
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
          decoration: _cardDecoration(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '$_monthTitleBn — সারসংক্ষেপ',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              _SummaryRow('মোট Bazar', _taka(_bazarTotal)),
              _SummaryRow('Meal Rate', '৳$_mealRate'),
              _SummaryRow('Rent (Total)', _taka(_rentTotal)),
              _SummaryRow('Utility', _taka(_utilTotal),
                  color: const Color(0xFF16A870)),
              _SummaryRow('Deposit জমা', _taka(_depositTotal)),
              _SummaryRow('বকেয়া', _taka(_activeDueTotal),
                  color: MessLifeColors.danger, last: true),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 58,
          child: ElevatedButton.icon(
            onPressed: _closeMonth,
            icon: Icon(
              _closed ? Icons.description_outlined : Icons.lock_rounded,
              size: 19,
            ),
            label: Text(
              _closed ? 'Report দেখো' : 'মাস বন্ধ করো ও Report তৈরি করো',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor:
              _closed ? MessLifeColors.navy : const Color(0xFFAE181F),
              foregroundColor: Colors.white,
              elevation: 6,
              shadowColor: const Color(0xFFAE181F).withValues(alpha: 0.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            _closed
                ? '🔒 এই মাস বন্ধ — data locked'
                : allOk
                ? 'সব check সম্পূর্ণ ✓'
                : '⚠ কিছু check পেন্ডিং আছে — তবুও বন্ধ করা যাবে',
            style: const TextStyle(
              fontSize: 12,
              color: MessLifeColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

// ───────── Shared decoration & small widgets ─────────

BoxDecoration _cardDecoration() => BoxDecoration(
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
);

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: MessLifeColors.textSecondary,
      ),
    ),
  );
}

class _SquareAvatar extends StatelessWidget {
  const _SquareAvatar({required this.name, this.size = 36});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = _pastelFor(name);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.$1,
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: p.$2.withValues(alpha: 0.3)),
      ),
      child: Text(
        _initial(name),
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
          color: p.$2,
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.caption,
  });
  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: _cardDecoration().copyWith(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            caption,
            style: const TextStyle(
              fontSize: 11,
              color: MessLifeColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value, {this.color, this.last = false});
  final String label;
  final String value;
  final Color? color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(
          bottom: BorderSide(color: MessLifeColors.paleGreen),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color ?? MessLifeColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Header ─────────

class _Header extends StatelessWidget {
  const _Header({
    required this.tab,
    required this.duesCount,
    required this.onTab,
  });

  final int tab;
  final int duesCount;
  final ValueChanged<int> onTab;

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
        alignment: const Alignment(0.95, 0.1),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 16,
            16,
            14,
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
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ADMIN ONLY',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9DB8BD),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Admin Panel',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5A623).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFF5A623).withValues(alpha: 0.6),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.shield_outlined,
                            size: 14, color: Color(0xFFF5A623)),
                        SizedBox(width: 5),
                        Text(
                          'Admin',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFF5A623),
                          ),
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
                  color: Colors.black.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    _SegTab(
                      label: 'Balance',
                      selected: tab == 0,
                      onTap: () => onTab(0),
                    ),
                    _SegTab(
                      label: 'Dues',
                      selected: tab == 1,
                      badge: duesCount,
                      onTap: () => onTab(1),
                    ),
                    _SegTab(
                      label: 'Month End',
                      selected: tab == 2,
                      onTap: () => onTab(2),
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

class _SegTab extends StatelessWidget {
  const _SegTab({
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEEF2F4) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? MessLifeColors.textPrimary
                      : const Color(0xFFC3D6D8),
                ),
              ),
              if (badge > 0) ...[
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(minWidth: 17),
                  height: 17,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: MessLifeColors.danger,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '$badge',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ───────── Member balance card ─────────

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.onRent,
    required this.onUtil,
    required this.onDeposit,
  });

  final _Member member;
  final VoidCallback onRent;
  final VoidCallback onUtil;
  final VoidCallback onDeposit;

  @override
  Widget build(BuildContext context) {
    final m = member;
    final bal = m.balance;
    final overdue = bal < 0;
    final edge = overdue ? MessLifeColors.danger : MessLifeColors.success;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A2B35),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: edge),
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _SquareAvatar(name: m.name, size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: MessLifeColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    m.role,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: MessLifeColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${bal < 0 ? '-' : '+'}${_commas(bal)}৳',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: edge,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: overdue
                                        ? MessLifeColors.dangerBackground
                                        : MessLifeColors.successBackground,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: edge.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Text(
                                    overdue ? 'Overdue' : 'Credit',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: edge,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _Chip(
                                label: 'Meals:',
                                value: _plainTaka(m.mealCost),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _Chip(
                                label: 'Rent:',
                                value: _plainTaka(m.rent),
                                bad: !m.rentPaid,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _Chip(
                                label: 'Util:',
                                value: _plainTaka(m.util),
                                bad: !m.utilPaid,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _Chip(
                                label: 'Paid:',
                                value: _plainTaka(m.paid),
                                muted: m.paid == 0,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 42,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _ActionCell(
                            icon: m.rentPaid
                                ? Icons.check_circle_outline_rounded
                                : Icons.cancel_outlined,
                            label: m.rentPaid ? 'Rent Paid' : 'Rent Unpaid',
                            ok: m.rentPaid,
                            onTap: onRent,
                          ),
                        ),
                        Expanded(
                          child: _ActionCell(
                            icon: m.utilPaid
                                ? Icons.check_circle_outline_rounded
                                : Icons.cancel_outlined,
                            label: m.utilPaid ? 'Util Paid' : 'Util Unpaid',
                            ok: m.utilPaid,
                            onTap: onUtil,
                          ),
                        ),
                        Expanded(
                          child: _ActionCell(
                            icon: Icons.add_rounded,
                            label: 'Deposit',
                            ok: true,
                            onTap: onDeposit,
                          ),
                        ),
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

  static String _plainTaka(int n) => '৳${_commas(n)}';
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.value,
    this.bad = false,
    this.muted = false,
  });
  final String label;
  final String value;
  final bool bad;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final Color bg = bad
        ? MessLifeColors.dangerBackground
        : muted
        ? const Color(0xFFEEF2F4)
        : MessLifeColors.mintTint;
    final Color border = bad
        ? const Color(0xFFF3B5B8)
        : muted
        ? const Color(0xFFD5DEE3)
        : MessLifeColors.border;
    final Color fg = bad
        ? MessLifeColors.danger
        : muted
        ? MessLifeColors.textSecondary
        : MessLifeColors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$label ',
                style: TextStyle(
                  fontSize: 10.5,
                  color: fg.withValues(alpha: 0.75),
                ),
              ),
              TextSpan(
                text: value,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCell extends StatelessWidget {
  const _ActionCell({
    required this.icon,
    required this.label,
    required this.ok,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool ok;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = ok ? MessLifeColors.primary : MessLifeColors.danger;
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: ok ? MessLifeColors.paleGreen : MessLifeColors.dangerBackground,
          border: const Border(
            left: BorderSide(color: Colors.white, width: 1),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DepositRow extends StatelessWidget {
  const _DepositRow({required this.deposit});
  final _Deposit deposit;

  @override
  Widget build(BuildContext context) {
    final d = deposit;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          _SquareAvatar(name: d.name, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.name,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: MessLifeColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${d.note} · ${_dayMon(d.date)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '+৳${_commas(d.amount)}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.success,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Due card ─────────

class _DueCard extends StatelessWidget {
  const _DueCard({
    required this.due,
    required this.onResolve,
    required this.onDelete,
  });

  final _Due due;
  final VoidCallback? onResolve; // null = already resolved
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final d = due;
    final resolved = d.resolved;
    final edge = resolved ? MessLifeColors.success : MessLifeColors.danger;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A2B35),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: edge),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    _SquareAvatar(name: d.name, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.name,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: MessLifeColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            d.desc,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: MessLifeColors.textSecondary,
                              decoration:
                              resolved ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF0C2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              d.month,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFB36B00),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _taka(d.amount),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: edge,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (onResolve != null)
                              Material(
                                color: MessLifeColors.paleGreen,
                                borderRadius: BorderRadius.circular(8),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: onResolve,
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    child: Text(
                                      'Resolve ✓',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: MessLifeColors.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else
                              const Text(
                                'Resolved ✓',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: MessLifeColors.success,
                                ),
                              ),
                            const SizedBox(width: 8),
                            Material(
                              color: const Color(0xFFEEF2F4),
                              borderRadius: BorderRadius.circular(8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: onDelete,
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 17,
                                    color: MessLifeColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────── Sheets ─────────

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.9),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: MessLifeColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: MessLifeColors.textPrimary,
                        ),
                      ),
                    ),
                    Material(
                      color: MessLifeColors.paleGreen,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).pop(),
                        child: const SizedBox(
                          width: 38,
                          height: 38,
                          child: Icon(Icons.close_rounded,
                              size: 20, color: MessLifeColors.primary),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

InputDecoration _fieldDecoration(String hint, {String? prefix}) {
  OutlineInputBorder b(Color c, [double w = 1.2]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint,
    prefixText: prefix,
    hintStyle: const TextStyle(
      color: MessLifeColors.textSecondary,
      fontWeight: FontWeight.w400,
    ),
    filled: true,
    fillColor: const Color(0xFFF7FBFA),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: b(MessLifeColors.border),
    enabledBorder: b(MessLifeColors.border),
    focusedBorder: b(MessLifeColors.primary, 1.6),
  );
}

ButtonStyle _primaryButton() => ElevatedButton.styleFrom(
  backgroundColor: MessLifeColors.primary,
  foregroundColor: Colors.white,
  disabledBackgroundColor: const Color(0xFFB9DCCF),
  disabledForegroundColor: const Color(0xFF3F7F68),
  elevation: 0,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
);

class _DepositSheet extends StatefulWidget {
  const _DepositSheet({required this.member});
  final String member;

  @override
  State<_DepositSheet> createState() => _DepositSheetState();
}

class _DepositSheetState extends State<_DepositSheet> {
  final _amount = TextEditingController();
  String _method = 'Cash';

  static const _methods = ['Cash', 'bKash', 'Bank', 'Partial'];

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_amount.text.trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Deposit — ${_first(widget.member)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'পরিমাণ (৳)',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(7),
            ],
            onChanged: (_) => setState(() {}),
            decoration: _fieldDecoration('0', prefix: '৳ '),
          ),
          const SizedBox(height: 14),
          const Text(
            'মাধ্যম',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in _methods)
                ChoiceChip(
                  label: Text(m),
                  selected: _method == m,
                  onSelected: (_) => setState(() => _method = m),
                  selectedColor: MessLifeColors.paleGreen,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _method == m
                        ? MessLifeColors.primary
                        : MessLifeColors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed:
              _value > 0 ? () => Navigator.pop(context, (_value, _method)) : null,
              icon: const Icon(Icons.check_rounded),
              label: const Text('জমা করো'),
              style: _primaryButton(),
            ),
          ),
        ],
      ),
    );
  }
}

class _DueSheet extends StatefulWidget {
  const _DueSheet({required this.names, required this.nextId});
  final List<String> names;
  final int nextId;

  @override
  State<_DueSheet> createState() => _DueSheetState();
}

class _DueSheetState extends State<_DueSheet> {
  String? _member;
  final _desc = TextEditingController();
  final _amount = TextEditingController();
  final _month = TextEditingController(text: 'Aug 2026');

  @override
  void dispose() {
    _desc.dispose();
    _amount.dispose();
    _month.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_amount.text.trim()) ?? 0;
  bool get _valid =>
      _member != null && _desc.text.trim().isNotEmpty && _value > 0;

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'নতুন বকেয়া',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'সদস্য',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _member,
            isExpanded: true,
            decoration: _fieldDecoration('সদস্য বেছে নাও...'),
            items: [
              for (final n in widget.names)
                DropdownMenuItem(value: n, child: Text(n)),
            ],
            onChanged: (v) => setState(() => _member = v),
          ),
          const SizedBox(height: 14),
          const Text(
            'বিবরণ',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _desc,
            onChanged: (_) => setState(() {}),
            decoration: _fieldDecoration('যেমন: July seat rent বকেয়া'),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'পরিমাণ (৳)',
                      style:
                      TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _amount,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(7),
                      ],
                      onChanged: (_) => setState(() {}),
                      decoration: _fieldDecoration('0', prefix: '৳ '),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'মাস',
                      style:
                      TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _month,
                      decoration: _fieldDecoration('Aug 2026'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _valid
                  ? () => Navigator.pop(
                context,
                _Due(
                  id: widget.nextId,
                  name: _first(_member!),
                  desc: _desc.text.trim(),
                  month: _month.text.trim().isEmpty
                      ? 'Aug 2026'
                      : _month.text.trim(),
                  amount: _value,
                ),
              )
                  : null,
              icon: const Icon(Icons.check_rounded),
              label: const Text('বকেয়া যোগ করো'),
              style: _primaryButton(),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) => old.color != color;
}