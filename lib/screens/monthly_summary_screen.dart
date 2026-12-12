// File: lib/screens/monthly_summary_screen.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _monthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];
const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _taka(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '৳$b';
}

String _meals(double m) {
  final r = (m * 100).round() / 100;
  return r % 1 == 0 ? r.toInt().toString() : r.toString();
}

double _n(dynamic v) => v is num ? v.toDouble() : 0.0;
double _money(double v) => (v * 100).round() / 100;

String _firstName(String s) {
  final t = s.trim();
  return t.isEmpty ? '' : t.split(RegExp(r'\s+')).first;
}

// ───────── Model ─────────

class _Member {
  const _Member({
    required this.uid,
    required this.name,
    required this.meals,
    required this.paid,
    required this.rent,
    required this.utility,
    required this.mealRate,
    this.isMe = false,
  });

  final String uid;
  final String name;
  final double meals;
  final int? paid; // null = not visible to this user
  final int rent;
  final int utility;
  final double mealRate;
  final bool isMe;

  int get mealCost => (meals * mealRate).round();
  int get total => rent + utility + mealCost;
}

class _UtilItem {
  const _UtilItem(this.label, this.amount);
  final String label;
  final int amount;
}

typedef _Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

// ───────── Screen ─────────

class MonthlySummaryScreen extends StatefulWidget {
  const MonthlySummaryScreen({super.key});

  @override
  State<MonthlySummaryScreen> createState() => _MonthlySummaryScreenState();
}

class _MonthlySummaryScreenState extends State<MonthlySummaryScreen> {
  final _db = FirebaseFirestore.instance;

  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool _utilityOpen = false;

  String? _uid;
  String? _messId;
  bool _loading = true;
  bool _isManager = false;
  bool? _paySubManager;
  Object? _error;

  Map<String, dynamic> _monthData = {};
  List<_Doc> _memberDocs = [];
  List<_Doc> _mealDocs = [];
  List<_Doc> _payDocs = [];
  List<_Doc> _billDocs = [];

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _monthSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _membersSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _mealsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _paySub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _billSub;

  String get _monthKey =>
      '${_month.month.toString().padLeft(2, '0')}_${_month.year}';

  @override
  void initState() {
    super.initState();
    _uid = AuthService.instance.currentUser?.uid;
    if (_uid == null) {
      _loading = false;
    } else {
      _listenUser();
    }
  }

  @override
  void dispose() {
    _userSub?.cancel();
    _cancelMessSubs();
    super.dispose();
  }

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _error = e;
      _loading = false;
    });
  }

  void _listenUser() {
    _userSub = _db.collection('users').doc(_uid).snapshots().listen((s) {
      final id = s.data()?['current_mess_id'] as String?;
      if (id != _messId) {
        _messId = id;
        _listenMess();
      } else if (_loading && id == null) {
        setState(() => _loading = false);
      }
    }, onError: _fail);
  }

  void _cancelMessSubs() {
    _monthSub?.cancel();
    _membersSub?.cancel();
    _mealsSub?.cancel();
    _paySub?.cancel();
    _billSub?.cancel();
    _monthSub = _membersSub = _mealsSub = _paySub = _billSub = null;
    _paySubManager = null;
  }

  void _listenMess() {
    _cancelMessSubs();
    _monthData = {};
    _memberDocs = [];
    _mealDocs = [];
    _payDocs = [];
    _billDocs = [];
    _error = null;

    final messId = _messId;
    if (messId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);

    final mess = _db.collection('messes').doc(messId);
    final month = mess.collection('months').doc(_monthKey);

    _membersSub = mess.collection('members').snapshots().listen((s) {
      _memberDocs = s.docs;
      Map<String, dynamic>? mine;
      for (final d in s.docs) {
        if (d.id == _uid) mine = d.data();
      }
      final mgr = mine != null &&
          mine['is_active'] == true &&
          (mine['role'] == 'admin' || mine['is_manager'] == true);
      _isManager = mgr;
      if (_paySubManager != mgr) _listenPayments();
      _refresh();
    }, onError: _fail);

    _monthSub = month.snapshots().listen((s) {
      _monthData = s.data() ?? {};
      _refresh();
    }, onError: _fail);

    _mealsSub = month.collection('meals').snapshots().listen((s) {
      _mealDocs = s.docs;
      _refresh();
    }, onError: _fail);

    _billSub = month.collection('utility_bills').snapshots().listen((s) {
      _billDocs = s.docs;
      _refresh();
    }, onError: _fail);
  }

  void _listenPayments() {
    _paySub?.cancel();
    final messId = _messId;
    if (messId == null) return;
    _paySubManager = _isManager;
    final col = _db
        .collection('messes')
        .doc(messId)
        .collection('months')
        .doc(_monthKey)
        .collection('payments');
    final Query<Map<String, dynamic>> q =
    _isManager ? col : col.where('member_id', isEqualTo: _uid);
    _paySub = q.snapshots().listen((s) {
      _payDocs = s.docs;
      _refresh();
    }, onError: _fail);
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = null;
    });
  }

  // ───── derived data ─────

  bool _isActive(Map<String, dynamic> d) {
    if (d['is_active'] != true) return false;
    final st = d['status'];
    return st == null || st == 'active';
  }

  List<_Doc> get _activeMemberDocs =>
      _memberDocs.where((d) => _isActive(d.data())).toList();

  Map<String, double> get _mealsByUid {
    final out = <String, double>{};
    for (final d in _mealDocs) {
      final mm = d.data()['member_meals'];
      if (mm is! Map) continue;
      mm.forEach((uid, v) {
        if (v is Map) out[uid as String] = (out[uid] ?? 0) + _n(v['total']);
      });
    }
    return out;
  }

  Map<String, double> get _paidByUid {
    final out = <String, double>{};
    for (final d in _payDocs) {
      final p = d.data();
      if (p['is_voided'] == true) continue;
      final id = p['member_id'] as String?;
      if (id == null) continue;
      final amt = _n(p['amount']);
      out[id] = (out[id] ?? 0) + (p['payment_type'] == 'refund' ? -amt : amt);
    }
    return out;
  }

  List<_Doc> get _publishedBills => _billDocs.where((d) {
    final st = d.data()['status'];
    return st == 'published' || st == 'locked';
  }).toList();

  double _utilityShare(Map<String, dynamic> bill, String uid) {
    if (bill['allocation_method'] == 'custom') {
      final shares = bill['member_shares'];
      return shares is Map ? _n(shares[uid]) : 0;
    }
    return _n(bill['per_member_amount']);
  }

  double _utilityFor(String uid) {
    var sum = 0.0;
    for (final b in _publishedBills) {
      sum += _utilityShare(b.data(), uid);
    }
    return _money(sum);
  }

  List<_UtilItem> _utilityItemsFor(String uid) => [
    for (final b in _publishedBills)
      if (_utilityShare(b.data(), uid) > 0)
        _UtilItem(
          (b.data()['title'] as String?) ?? 'Utility',
          _utilityShare(b.data(), uid).round(),
        ),
  ];

  double get _totalBazar => _n(_monthData['total_bazar_cost']);

  double get _messTotalMeals {
    final live = _mealsByUid.values.fold<double>(0, (a, b) => a + b);
    return live > 0 ? live : _n(_monthData['total_mess_meals']);
  }

  double get _mealRate {
    final cached = _n(_monthData['meal_rate']);
    if (cached > 0) return cached;
    final m = _messTotalMeals;
    return m > 0 ? _money(_totalBazar / m) : 0;
  }

  List<_Member> get _members {
    final meals = _mealsByUid;
    final paid = _paidByUid;
    final rate = _mealRate;
    final list = <_Member>[];
    for (final d in _activeMemberDocs) {
      final m = d.data();
      final uid = d.id;
      final isMe = uid == _uid;
      final visible = _isManager || isMe;
      list.add(_Member(
        uid: uid,
        name: _firstName((m['name'] as String?) ?? ''),
        meals: meals[uid] ?? 0,
        paid: visible ? (paid[uid] ?? 0).round() : null,
        rent: _n(m['seat_rent']).round(),
        utility: _utilityFor(uid).round(),
        mealRate: rate,
        isMe: isMe,
      ));
    }
    list.sort((a, b) {
      if (a.isMe != b.isMe) return a.isMe ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  // ───── month picker ─────

  List<DateTime> get _monthOptions {
    final n = DateTime.now();
    return [for (var i = 0; i < 12; i++) DateTime(n.year, n.month - i)];
  }

  String _short(DateTime d) => '${_monthsShort[d.month - 1]} ${d.year}';

  Future<void> _pickMonth() async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Theme(
        data: buildMessLifeTheme(),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: MessLifeColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Select month',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: MessLifeColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final m in _monthOptions)
                        ListTile(
                          title: Text(
                            '${_monthsFull[m.month - 1]} ${m.year}',
                            style: TextStyle(
                              fontWeight: m == _month
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: MessLifeColors.textPrimary,
                            ),
                          ),
                          trailing: m == _month
                              ? const Icon(Icons.check_circle_rounded,
                              color: MessLifeColors.primary)
                              : null,
                          onTap: () => Navigator.of(ctx).pop(m),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null && mounted && picked != _month) {
      setState(() {
        _month = picked;
        _utilityOpen = false;
      });
      _listenMess();
    }
  }

  // ───── navigation ─────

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

  // ───── build ─────

  Widget _body() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: MessLifeColors.primary),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load data.\n$_error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: MessLifeColors.textSecondary),
          ),
        ),
      );
    }
    if (_messId == null) {
      return const Center(
        child: Text(
          'You are not in a mess yet.',
          style: TextStyle(color: MessLifeColors.textSecondary),
        ),
      );
    }

    final members = _members;
    final meIdx = members.indexWhere((m) => m.isMe);
    final me = meIdx >= 0 ? members[meIdx] : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        _MessStatsCard(
          totalMeals: _messTotalMeals,
          mealRate: _mealRate,
          totalBazar: _totalBazar.round(),
        ),
        const SizedBox(height: 14),
        if (me != null)
          _MyCostCard(
            monthName: _monthsFull[_month.month - 1].toUpperCase(),
            year: _month.year,
            seatRent: me.rent,
            utility: me.utility,
            utilityItems: _utilityItemsFor(me.uid),
            meals: me.meals,
            mealRate: me.mealRate,
            mealCost: me.mealCost,
            total: me.total,
            utilityOpen: _utilityOpen,
            onUtility: () => setState(() => _utilityOpen = !_utilityOpen),
          ),
        const SizedBox(height: 20),
        const Padding(
          padding: EdgeInsets.only(left: 2, bottom: 10),
          child: Text(
            'Member Summary',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textPrimary,
            ),
          ),
        ),
        _MemberTable(members: members),
      ],
    );
  }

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
              _Header(monthLabel: _short(_month), onMonth: _pickMonth),
              Expanded(child: _body()),
              DashboardBottomNavigation(selectedIndex: 0, onSelected: _onNav),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────── Header ─────────

class _Header extends StatelessWidget {
  const _Header({required this.monthLabel, required this.onMonth});
  final String monthLabel;
  final VoidCallback onMonth;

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
                  'Monthly Summary',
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
              Material(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(99),
                child: InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: onMonth,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          monthLabel,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ],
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

// ───────── Mess-wide stats ─────────

class _MessStatsCard extends StatelessWidget {
  const _MessStatsCard({
    required this.totalMeals,
    required this.mealRate,
    required this.totalBazar,
  });

  final double totalMeals;
  final double mealRate;
  final int totalBazar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MESS-WIDE STATS',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: MessLifeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              children: [
                _Stat(value: _meals(totalMeals), label: 'TOTAL MEALS'),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: MessLifeColors.border,
                ),
                _Stat(
                  value: '৳${mealRate.toStringAsFixed(2)}',
                  label: 'MEAL RATE',
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: MessLifeColors.border,
                ),
                _Stat(value: _taka(totalBazar), label: 'TOTAL BAZAR'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.navy,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: MessLifeColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── My cost ─────────

class _MyCostCard extends StatelessWidget {
  const _MyCostCard({
    required this.monthName,
    required this.year,
    required this.seatRent,
    required this.utility,
    required this.utilityItems,
    required this.meals,
    required this.mealRate,
    required this.mealCost,
    required this.total,
    required this.utilityOpen,
    required this.onUtility,
  });

  final String monthName;
  final int year;
  final int seatRent;
  final int utility;
  final List<_UtilItem> utilityItems;
  final double meals;
  final double mealRate;
  final int mealCost;
  final int total;
  final bool utilityOpen;
  final VoidCallback onUtility;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: MessLifeColors.mint, width: 1.6),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14073847),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MY COST — $monthName $year',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: MessLifeColors.primary,
            ),
          ),
          const SizedBox(height: 10),
          _CostRow(title: 'Seat Rent', amount: _taka(seatRent)),
          const _DashedLine(),
          InkWell(
            onTap: utilityItems.isEmpty ? null : onUtility,
            child: _CostRow(
              title: 'Utility (per head)',
              amount: _taka(utility),
              trailing: utilityItems.isEmpty
                  ? null
                  : AnimatedRotation(
                turns: utilityOpen ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: MessLifeColors.textSecondary,
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: utilityOpen && utilityItems.isNotEmpty
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 4),
              child: Column(
                children: [
                  for (final u in utilityItems)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              u.label,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: MessLifeColors.textSecondary,
                              ),
                            ),
                          ),
                          Text(
                            _taka(u.amount),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: MessLifeColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const _DashedLine(),
          _CostRow(
            title:
            'Meal Cost (${_meals(meals)} meals × ৳${mealRate.toStringAsFixed(2)})',
            amount: _taka(mealCost),
          ),
          const _DashedLine(),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              gradient: MessLifeColors.headerGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x38073847),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: RingsOverlay(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 20,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'TOTAL THIS MONTH',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: Color(0xB3FFFFFF),
                        ),
                      ),
                    ),
                    Text(
                      _taka(total),
                      style: const TextStyle(
                        fontSize: 30,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CostRow extends StatelessWidget {
  const _CostRow({required this.title, required this.amount, this.trailing});
  final String title;
  final String amount;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 4),
            trailing!,
          ],
          const Spacer(),
          Text(
            amount,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final count = (c.maxWidth / 6).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
                (_) => const SizedBox(
              width: 3,
              height: 1,
              child: ColoredBox(color: MessLifeColors.border),
            ),
          ),
        );
      },
    );
  }
}

// ───────── Member table ─────────

class _MemberTable extends StatelessWidget {
  const _MemberTable({required this.members});
  final List<_Member> members;

  @override
  Widget build(BuildContext context) {
    return Container(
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
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: MessLifeColors.paleGreen,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: const Row(
              children: [
                Expanded(flex: 34, child: _TH('MEMBER')),
                Expanded(flex: 14, child: _TH('MEALS', right: true)),
                Expanded(flex: 19, child: _TH('TOTAL', right: true)),
                Expanded(flex: 19, child: _TH('PAID', right: true)),
                Expanded(flex: 20, child: _TH('BAL', right: true)),
              ],
            ),
          ),
          for (final m in members) _row(m),
        ],
      ),
    );
  }

  Widget _row(_Member m) {
    final t = m.total;
    final paid = m.paid;
    final bal = paid == null ? null : paid - t;
    final negative = bal != null && bal < 0;

    Widget cell(int flex, String text, {Color? color, FontWeight? weight}) {
      return Expanded(
        flex: flex,
        child: Align(
          alignment: Alignment.centerRight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: weight ?? FontWeight.w600,
                color: color ?? MessLifeColors.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: m.isMe ? MessLifeColors.mintTint : Colors.white,
        border: const Border(
          top: BorderSide(color: MessLifeColors.paleGreen),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 34,
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: MessLifeColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    m.name.isEmpty ? '?' : m.name.characters.first.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    m.isMe ? '${m.name} (me)' : m.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: m.isMe ? FontWeight.w800 : FontWeight.w500,
                      color: MessLifeColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          cell(14, _meals(m.meals), weight: FontWeight.w500),
          cell(19, _taka(t)),
          cell(
            19,
            paid == null ? '—' : _taka(paid),
            color: MessLifeColors.success,
          ),
          cell(
            20,
            bal == null
                ? '—'
                : (negative ? '−${_taka(bal)}' : '+${_taka(bal)}'),
            color: bal == null
                ? MessLifeColors.textSecondary
                : (negative ? MessLifeColors.danger : MessLifeColors.success),
            weight: FontWeight.w800,
          ),
        ],
      ),
    );
  }
}

class _TH extends StatelessWidget {
  const _TH(this.text, {this.right = false});
  final String text;
  final bool right;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: right ? TextAlign.right : TextAlign.left,
    style: const TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.4,
      color: MessLifeColors.textSecondary,
    ),
  );
}