// File: lib/screens/statistics_screen.dart
//
// Admin / manager only. The same five sections as the previous Statistics
// screen, in the new MessLife look and fed from the plan v2.3 schema:
//
//   0. Daily Overview      - meals per day (messes/{id}/months/{MM_YYYY}/meals/{YYYY-MM-DD})
//   1. Financial Overview  - deposits, bazar cost, net balance, total due
//   2. Meal Analytics      - member-wise meal bars + cost breakdown
//   3. Bazar Analytics     - entry-wise bars, top spender, most frequent buyer
//   4. Member Comparison   - paid vs cost vs balance
//
// Every read is allowed by firestore.rules for an admin / manager:
//   members (list), months/{key} (get), meals (list), expenses (list),
//   payments (list, manager), utility_bills (list).
//
// The month arrows in the header switch the month; the data is read-only.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart'; // MessLifeColors, RingsOverlay, DashboardBottomNavigation
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const _hint = Color(0xFF7C979E);

const _avatarColors = [
  Color(0xFF0B3A4A),
  Color(0xFF0E96A6),
  Color(0xFF7B1FA2),
  Color(0xFFE85D04),
  Color(0xFF1B5E20),
  Color(0xFF8E1050),
  Color(0xFF37474F),
];

String _taka(num n) {
  final s = n.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '৳$b';
}

String _signed(num n) {
  final r = n.round();
  if (r == 0) return _taka(0);
  return r < 0 ? '−${_taka(r)}' : '+${_taka(r)}';
}

String _meals(double m) =>
    m % 1 == 0 ? m.toInt().toString() : m.toStringAsFixed(1);

double _num(dynamic v) => v is num ? v.toDouble() : 0.0;

/// Same meaning as `activeData()` in the Security Rules.
bool _isActive(Map<String, dynamic> m) =>
    m['is_active'] == true && (m['status'] == null || m['status'] == 'active');

/// Plan 15: months are keyed "MM_YYYY".
String _monthKey(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}_${d.year}';

// ───────── Models ─────────

class _Mem {
  _Mem({
    required this.uid,
    required this.name,
    required this.color,
    required this.seatRent,
    required this.isDummy,
  });

  final String uid;
  final String name;
  final Color color;
  final double seatRent;
  final bool isDummy;

  double deposit = 0; // payments this month (voided ones excluded)
  double meals = 0; // meals this month
  bool rentPaid = false;
  double rentAmount = 0;
  bool utilPaid = false;

  String get first => name.trim().split(RegExp(r'\s+')).first;
}

class _Buy {
  const _Buy(this.date, this.buyers, this.total);
  final String date; // "Dec 14"
  final List<String> buyers;
  final double total;
}

// ───────── Screen ─────────

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final _db = FirebaseFirestore.instance;

  bool _checking = true; // finding out who I am / my role
  bool _loading = false; // loading the selected month
  bool _allowed = false;
  Object? _error;
  String _messId = '';
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  List<_Mem> _members = [];
  Map<int, double> _daily = {};
  int _days = 30;
  double _totalMeals = 0;
  double _totalBazar = 0;
  double _totalUtility = 0;
  List<_Buy> _bazar = [];

  bool get _isCurrentMonth {
    final n = DateTime.now();
    return _month.year == n.year && _month.month == n.month;
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  // ───────── loading ─────────

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _error = e;
      _checking = false;
      _loading = false;
    });
  }

  Future<void> _init() async {
    final user = AuthService.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _checking = false);
      return;
    }
    try {
      final u = (await _db.collection('users').doc(user.uid).get()).data();
      final messId = (u?['current_mess_id'] as String?) ?? '';
      if (messId.isEmpty) {
        if (mounted) setState(() => _checking = false);
        return;
      }
      final me = (await _db
          .collection('messes')
          .doc(messId)
          .collection('members')
          .doc(user.uid)
          .get())
          .data();
      final allowed = me != null &&
          _isActive(me) &&
          (me['role'] == 'admin' || me['is_manager'] == true);
      if (!mounted) return;
      setState(() {
        _messId = messId;
        _allowed = allowed;
        _checking = false;
      });
      if (allowed) await _loadMonth();
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _loadMonth() async {
    if (_messId.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final y = _month.year;
      final mo = _month.month;
      final mm = mo.toString().padLeft(2, '0');
      final days = DateTime(y, mo + 1, 0).day;
      final mess = _db.collection('messes').doc(_messId);
      final monthRef = mess.collection('months').doc(_monthKey(_month));

      final r = await Future.wait<Object?>([
        mess.collection('members').where('is_active', isEqualTo: true).get(),
        monthRef.get(),
        monthRef.collection('meals').get(),
        monthRef.collection('expenses').where('status', isEqualTo: 'approved').get(),
        monthRef.collection('payments').get(),
        monthRef.collection('utility_bills').get(),
      ]);
      final membersSnap = r[0] as QuerySnapshot<Map<String, dynamic>>;
      final monthSnap = r[1] as DocumentSnapshot<Map<String, dynamic>>;
      final mealsSnap = r[2] as QuerySnapshot<Map<String, dynamic>>;
      final expSnap = r[3] as QuerySnapshot<Map<String, dynamic>>;
      final paySnap = r[4] as QuerySnapshot<Map<String, dynamic>>;
      final billSnap = r[5] as QuerySnapshot<Map<String, dynamic>>;

      // members
      final members = <_Mem>[];
      for (final d in membersSnap.docs) {
        final data = d.data();
        if (!_isActive(data)) continue;
        final name = ((data['name'] as String?) ?? '').trim();
        members.add(_Mem(
          uid: d.id,
          name: name.isEmpty ? 'Member' : name,
          color: _avatarColors[members.length % _avatarColors.length],
          seatRent: _num(data['seat_rent']),
          isDummy: data['is_dummy'] == true || data['role'] == 'dummy',
        ));
      }
      final byUid = {for (final m in members) m.uid: m};

      // rent / utility paid flags (months/{key}.rent_member_status / utility_member_paid)
      final monthData = monthSnap.data() ?? const <String, dynamic>{};
      final rentMap = (monthData['rent_member_status'] as Map?) ?? const {};
      final utilMap = (monthData['utility_member_paid'] as Map?) ?? const {};
      for (final m in members) {
        final ri = rentMap[m.uid];
        if (ri is Map) {
          m.rentPaid = ri['paid'] == true;
          m.rentAmount =
          ri['rent_amount'] is num ? _num(ri['rent_amount']) : m.seatRent;
        } else {
          m.rentAmount = m.seatRent;
        }
        final ui = utilMap[m.uid];
        m.utilPaid = ui is Map && ui['paid'] == true;
      }

      // meals: one document per day (id = YYYY-MM-DD)
      final daily = <int, double>{for (var d = 1; d <= days; d++) d: 0.0};
      var totalMeals = 0.0;
      final prefix = '$y-$mm-';
      for (final doc in mealsSnap.docs) {
        if (!doc.id.startsWith(prefix)) continue;
        final memberMeals = (doc.data()['member_meals'] as Map?) ?? const {};
        var dayTotal = 0.0;
        memberMeals.forEach((uid, v) {
          final t = v is Map ? _num(v['total']) : 0.0;
          final mem = byUid['$uid'];
          if (mem != null) mem.meals += t;
          totalMeals += t;
          dayTotal += t;
        });
        final dn = int.tryParse(doc.id.split('-').last);
        if (dn != null && daily.containsKey(dn)) daily[dn] = dayTotal;
      }

      // bazar: approved entries only (soft-deleted ones excluded)
      final expDocs = expSnap.docs
          .where((d) => d.data()['is_deleted'] != true)
          .toList()
        ..sort((a, b) => ('${a.data()['date'] ?? ''}')
            .compareTo('${b.data()['date'] ?? ''}'));
      var totalBazar = 0.0;
      final bazar = <_Buy>[];
      for (final d in expDocs) {
        final data = d.data();
        final amount = _num(data['amount']);
        totalBazar += amount;
        final names = [
          for (final n in (data['buyer_names'] as List? ?? const [])) '$n',
        ];
        final date = DateTime.tryParse('${data['date'] ?? ''}');
        bazar.add(_Buy(
          date == null ? '' : '${_monthsShort[date.month - 1]} ${date.day}',
          names,
          amount,
        ));
      }

      // deposits: payments, voided ones excluded, refunds subtract
      for (final doc in paySnap.docs) {
        final d = doc.data();
        if (d['is_voided'] == true) continue;
        var amt = _num(d['amount']);
        if (d['payment_type'] == 'refund') amt = -amt;
        final mem = byUid['${d['member_id']}'];
        if (mem != null) mem.deposit += amt;
      }

      // utility: only published bills count (a draft is 0)
      var totalUtility = 0.0;
      for (final doc in billSnap.docs) {
        final d = doc.data();
        if (((d['status'] as String?) ?? 'published') != 'published') continue;
        totalUtility += _num(d['total_amount']);
      }

      if (!mounted) return;
      setState(() {
        _members = members;
        _daily = daily;
        _days = days;
        _totalMeals = totalMeals;
        _totalBazar = totalBazar;
        _totalUtility = totalUtility;
        _bazar = bazar;
        _loading = false;
      });
    } catch (e) {
      _fail(e);
    }
  }

  void _changeMonth(int delta) {
    if (delta > 0 && _isCurrentMonth) return;
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _loadMonth();
  }

  // ───────── numbers ─────────

  int get _activeCount => _members.where((m) => !m.isDummy).length;
  double get _utilPerHead =>
      _activeCount > 0 ? _totalUtility / _activeCount : 0;
  double get _mealRate => _totalMeals > 0 ? _totalBazar / _totalMeals : 0;

  double get _totalDeposited =>
      _members.fold<double>(0, (s, m) => s + m.deposit);
  double get _totalRent => _members.fold<double>(0, (s, m) => s + m.seatRent);
  double get _totalMealCost => _totalMeals * _mealRate;
  double get _grandCost => _totalMealCost + _totalRent + _totalUtility;

  /// TOTAL INCOME - TOTAL COST (deposits minus this month's bazar).
  double get _net => _totalDeposited - _totalBazar;

  double _memberUtil(_Mem m) => m.isDummy ? 0 : _utilPerHead;
  double _memberCost(_Mem m) => m.meals * _mealRate + m.seatRent + _memberUtil(m);
  double _memberBalance(_Mem m) => m.deposit - _memberCost(m);

  /// Outstanding due = meal shortfall + unpaid rent + unpaid utility.
  /// Offline (dummy) members never owe rent / utility.
  double _memberDue(_Mem m) {
    if (m.isDummy) return 0;
    var due = 0.0;
    final mealBalance = m.deposit - m.meals * _mealRate;
    if (mealBalance < 0) due += -mealBalance;
    if (!m.rentPaid) due += m.rentAmount;
    if (!m.utilPaid) due += _utilPerHead;
    return due;
  }

  double get _totalDue => _members.fold<double>(0, (s, m) => s + _memberDue(m));
  int get _dueCount => _members.where((m) => _memberDue(m) > 0).length;

  // ───────── navigation ─────────

  void _go(Widget screen) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => screen),
          (route) => route.isFirst,
    );
  }

  void _onNav(int index) {
    switch (index) {
      case 0:
        Navigator.of(context).popUntil((route) => route.isFirst);
      case 1:
        _go(const DailyScreen());
      case 2:
        _go(const RequestsScreen());
      case 3:
        _go(const ChatsScreen());
      case 4:
        _go(const BazarScreen());
    }
  }

  // ───────── build ─────────

  @override
  Widget build(BuildContext context) {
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
              _Header(
                month: _month,
                canNext: !_isCurrentMonth && _allowed,
                canPrev: _allowed,
                onPrev: () => _changeMonth(-1),
                onNext: () => _changeMonth(1),
              ),
              Expanded(child: _body()),
              DashboardBottomNavigation(selectedIndex: 0, onSelected: _onNav),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_checking || (_loading && _members.isEmpty && _error == null)) {
      return const Center(
        child: CircularProgressIndicator(color: MessLifeColors.primary),
      );
    }
    if (_error != null) {
      final denied = _error is FirebaseException &&
          (_error as FirebaseException).code == 'permission-denied';
      return _Message(
        icon: Icons.cloud_off_rounded,
        title: denied ? 'Not allowed to load this' : "Couldn't load statistics",
        text: denied
            ? 'Only the admin or the manager can see statistics. Also check '
            'that the latest Firestore rules are published.'
            : 'Check your connection and try again.',
        action: 'Retry',
        onAction: () {
          setState(() => _error = null);
          _messId.isEmpty ? _init() : _loadMonth();
        },
      );
    }
    if (_messId.isEmpty) {
      return const _Message(
        icon: Icons.home_work_outlined,
        title: "You're not in a mess yet",
        text: 'Join or create a mess to see its statistics.',
      );
    }
    if (!_allowed) {
      return const _Message(
        icon: Icons.lock_outline_rounded,
        title: 'Admin and manager only',
        text: 'Statistics are available to the mess admin and the manager.',
      );
    }

    return RefreshIndicator(
      color: MessLifeColors.primary,
      onRefresh: _loadMonth,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          _dailyOverview(),
          const SizedBox(height: 18),
          _financialOverview(),
          const SizedBox(height: 18),
          _mealAnalytics(),
          const SizedBox(height: 18),
          _bazarAnalytics(),
          const SizedBox(height: 18),
          _memberComparison(),
        ],
      ),
    );
  }

  // ───────── 0. Daily overview ─────────

  Widget _dailyOverview() {
    final maxVal = _daily.values.fold<double>(1, (m, v) => v > m ? v : m);
    final now = DateTime.now();
    const barMax = 90.0;

    return _Section(
      title: '📊 Daily Overview — Meals per Day',
      child: _Card(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Meals per Day',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                Text(
                  '$_days days',
                  style: const TextStyle(fontSize: 11, color: _hint),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: barMax + 44,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(_days, (i) {
                    final day = i + 1;
                    final value = _daily[day] ?? 0.0;
                    final ratio = maxVal > 0 ? value / maxVal : 0.0;
                    final isToday = _isCurrentMonth && day == now.day;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            height: 12,
                            child: value > 0
                                ? Text(
                              _meals(value),
                              style: const TextStyle(
                                fontSize: 8,
                                color: _hint,
                              ),
                            )
                                : null,
                          ),
                          const SizedBox(height: 3),
                          Container(
                            width: 12,
                            height: (barMax * ratio).clamp(3.0, barMax),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: isToday
                                    ? const [
                                  MessLifeColors.warning,
                                  Color(0xFFE67E22),
                                ]
                                    : const [
                                  MessLifeColors.brandGreen,
                                  MessLifeColors.primary,
                                ],
                              ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: 20,
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            alignment: Alignment.center,
                            decoration: isToday
                                ? BoxDecoration(
                              color: MessLifeColors.warning
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            )
                                : null,
                            child: Text(
                              '$day',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: isToday
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isToday
                                    ? MessLifeColors.warning
                                    : MessLifeColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────── 1. Financial overview ─────────

  Widget _financialOverview() {
    final net = _net;
    return _Section(
      title: '💰 Financial Overview',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _Kpi(
                  label: 'TOTAL DEPOSITS',
                  value: _taka(_totalDeposited),
                  sub: 'meal deposits (this month)',
                  color: MessLifeColors.success,
                  bg: MessLifeColors.successBackground,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Kpi(
                  label: 'TOTAL COST',
                  value: _taka(_totalBazar),
                  sub: 'total bazar (this month)',
                  color: MessLifeColors.primary,
                  bg: MessLifeColors.mintTint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Kpi(
                  label: 'NET BALANCE',
                  value: _signed(net),
                  sub: net >= 0 ? 'Surplus ✅' : 'Deficit ⚠',
                  color: net >= 0
                      ? MessLifeColors.success
                      : MessLifeColors.danger,
                  bg: net >= 0
                      ? MessLifeColors.successBackground
                      : MessLifeColors.dangerBackground,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Kpi(
                  label: 'TOTAL DUE',
                  value: _taka(_totalDue),
                  sub: '$_dueCount pending',
                  color: MessLifeColors.danger,
                  bg: MessLifeColors.dangerBackground,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ───────── 2. Meal analytics ─────────

  Widget _mealAnalytics() {
    if (_members.isEmpty) {
      return const _Section(
        title: '🍽️ Meal Analytics',
        child: _EmptyCard('No members yet this month.'),
      );
    }
    final sorted = [..._members]..sort((a, b) => b.meals.compareTo(a.meals));
    final maxMeals = sorted.first.meals < 1 ? 1.0 : sorted.first.meals;
    final avgMeals =
        _members.fold<double>(0, (s, m) => s + m.meals) / _members.length;

    int pct(double v) => _grandCost > 0 ? (v / _grandCost * 100).round() : 0;

    return _Section(
      title: '🍽️ Meal Analytics',
      child: Column(
        children: [
          _Card(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Member-wise Meal Count',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: MessLifeColors.mintTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Avg ${avgMeals.toStringAsFixed(1)}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: MessLifeColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final m in sorted)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 60,
                          child: Text(
                            m.first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: MessLifeColors.textPrimary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Stack(
                              children: [
                                Container(
                                  height: 16,
                                  color: MessLifeColors.paleGreen,
                                ),
                                FractionallySizedBox(
                                  widthFactor:
                                  (m.meals / maxMeals).clamp(0.0, 1.0),
                                  child: Container(
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: m.color.withValues(alpha: 0.85),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 36,
                          child: Text(
                            _meals(m.meals),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: m.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _Card(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cost Breakdown',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                _costRow('Meal Cost', _totalMealCost, '${pct(_totalMealCost)}%',
                    MessLifeColors.primary, MessLifeColors.mintTint),
                _costRow('Seat Rent', _totalRent, '${pct(_totalRent)}%',
                    MessLifeColors.information,
                    MessLifeColors.informationBackground),
                _costRow('Utility', _totalUtility, '${pct(_totalUtility)}%',
                    const Color(0xFF7C3AED), const Color(0xFFEDE9FE)),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Divider(height: 1, color: MessLifeColors.border),
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Grand Total',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: MessLifeColors.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      _taka(_grandCost),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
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
    );
  }

  Widget _costRow(String label, double amount, String pct, Color color, Color bg) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: MessLifeColors.textPrimary,
              ),
            ),
          ),
          Text(
            _taka(amount),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 38,
            padding: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              pct,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────── 3. Bazar analytics ─────────

  Widget _bazarAnalytics() {
    if (_bazar.isEmpty) {
      return const _Section(
        title: '🛒 Bazar Analytics',
        child: _EmptyCard('No bazar entries yet this month.'),
      );
    }

    final maxAmount =
    _bazar.fold<double>(0, (m, e) => e.total > m ? e.total : m);
    final avg = _totalBazar / _bazar.length;

    final freq = <String, int>{};
    for (final e in _bazar) {
      for (final n in e.buyers) {
        freq[n] = (freq[n] ?? 0) + 1;
      }
    }
    final mostFreq = freq.entries.isEmpty
        ? null
        : freq.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final top = _bazar.reduce((a, b) => a.total >= b.total ? a : b);
    final topName = top.buyers.isNotEmpty ? top.buyers.first : '—';
    final chart = _bazar.length > 10 ? _bazar.sublist(_bazar.length - 10) : _bazar;

    return _Section(
      title: '🛒 Bazar Analytics',
      child: Column(
        children: [
          _Card(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Entry-wise Bazar Cost',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 110,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final e in chart)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '৳${(e.total / 1000).toStringAsFixed(1)}k',
                                  style: const TextStyle(
                                    fontSize: 7,
                                    color: _hint,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Flexible(
                                  child: FractionallySizedBox(
                                    heightFactor: maxAmount > 0
                                        ? (e.total / maxAmount).clamp(0.02, 1.0)
                                        : 0.02,
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        gradient: MessLifeColors.headerGradient,
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(5),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  e.date,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 7,
                                    color: _hint,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'TOTAL BAZAR',
                  value: _taka(_totalBazar),
                  sub: '${_bazar.length} entries',
                  color: MessLifeColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStat(
                  label: 'AVG PER TRIP',
                  value: _taka(avg),
                  sub: 'per entry',
                  color: MessLifeColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Card(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _highlight('🏆 Top Spender', topName, _taka(top.total),
                    MessLifeColors.warning),
                if (mostFreq != null) ...[
                  const SizedBox(height: 10),
                  _highlight('📅 Most Frequent Buyer', mostFreq.key,
                      '${mostFreq.value} times', MessLifeColors.primary),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _highlight(String label, String name, String value, Color color) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: _hint)),
              Text(
                name.split(' ').first,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  // ───────── 4. Member comparison ─────────

  Widget _memberComparison() {
    if (_members.isEmpty) return const SizedBox.shrink();
    final list = [..._members]
      ..sort((a, b) => _memberBalance(a).compareTo(_memberBalance(b)));

    Widget head(String t, double w, {TextAlign align = TextAlign.center}) =>
        SizedBox(
          width: w,
          child: Text(
            t,
            textAlign: align,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textSecondary,
            ),
          ),
        );

    return _Section(
      title: '👥 Member Comparison',
      child: _Card(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Column(
            children: [
              Container(
                color: MessLifeColors.paleGreen,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  children: [
                    const SizedBox(width: 32),
                    const Expanded(
                      child: Text(
                        'NAME',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: MessLifeColors.textSecondary,
                        ),
                      ),
                    ),
                    head('PAID', 62),
                    head('COST', 62),
                    head('BALANCE', 64, align: TextAlign.right),
                  ],
                ),
              ),
              for (var i = 0; i < list.length; i++)
                _comparisonRow(list[i], i.isOdd),
            ],
          ),
        ),
      ),
    );
  }

  Widget _comparisonRow(_Mem m, bool tinted) {
    final bal = _memberBalance(m);
    final color = bal > 0
        ? MessLifeColors.success
        : bal < 0
        ? MessLifeColors.danger
        : _hint;
    final initials = m.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((s) => s.isNotEmpty ? s[0] : '')
        .join()
        .toUpperCase();

    return Container(
      color: tinted ? MessLifeColors.alternateSurface : Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: m.color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: m.color.withValues(alpha: 0.27)),
            ),
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                color: m.color,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              m.first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: MessLifeColors.textPrimary,
              ),
            ),
          ),
          SizedBox(
            width: 62,
            child: Text(
              _taka(m.deposit),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                color: MessLifeColors.textPrimary,
              ),
            ),
          ),
          SizedBox(
            width: 62,
            child: Text(
              _taka(_memberCost(m)),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: _hint),
            ),
          ),
          SizedBox(
            width: 64,
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _signed(bal),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ),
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
    required this.month,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime month;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;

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
            22,
          ),
          child: Row(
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
                child: Text(
                  'Statistics',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(99),
                      onTap: canPrev ? onPrev : null,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          Icons.chevron_left_rounded,
                          size: 20,
                          color: canPrev ? Colors.white : Colors.white24,
                        ),
                      ),
                    ),
                    Text(
                      '${_monthsShort[month.month - 1]} ${month.year}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(99),
                      onTap: canNext ? onNext : null,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: canNext ? Colors.white : Colors.white24,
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

// ───────── Small widgets ─────────

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
              color: MessLifeColors.textSecondary,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2B35),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
    required this.bg,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(color: color, width: 3),
          top: const BorderSide(color: MessLifeColors.border),
          right: const BorderSide(color: MessLifeColors.border),
          bottom: const BorderSide(color: MessLifeColors.border),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2B35),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: MessLifeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _Card(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: _hint,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          Text(sub, style: const TextStyle(fontSize: 10, color: _hint)),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return _Card(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            color: MessLifeColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 38, color: MessLifeColors.primary),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: MessLifeColors.textSecondary,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: MessLifeColors.primary,
                  side: const BorderSide(color: MessLifeColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(action!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}