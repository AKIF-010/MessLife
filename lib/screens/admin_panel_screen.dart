// File: lib/screens/admin_panel_screen.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'monthly_report_screen.dart';
import 'requests_screen.dart';


// ───────── Helpers ─────────

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
const _monthsBn = [
  'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
  'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
];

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

double _n(dynamic v) => v is num ? v.toDouble() : 0.0;
double _roundMoney(double v) => (v * 100).round() / 100;
String _nowIso() => DateTime.now().toUtc().toIso8601String();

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

typedef _Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

class _Member {
  const _Member({
    required this.uid,
    required this.name,
    required this.role,
    required this.meals,
    required this.mealCost,
    required this.rent,
    required this.util,
    required this.paid,
    required this.rentPaid,
    required this.utilPaid,
  });

  final String uid;
  final String name;
  final String role;
  final double meals;
  final int mealCost;
  final int rent;
  final int util;
  final int paid;
  final bool rentPaid;
  final bool utilPaid;

  int get total => mealCost + rent + util;
  int get balance => paid - total;
}

class _Deposit {
  const _Deposit(this.name, this.note, this.date, this.amount);
  final String name;
  final String note;
  final DateTime date;
  final int amount;
}

class _Due {
  const _Due({
    required this.id,
    required this.name,
    required this.desc,
    required this.month,
    required this.amount,
    required this.status,
    required this.createdAt,
  });
  final String id;
  final String name;
  final String desc;
  final String month;
  final int amount;
  final String status; // open | resolved | waived
  final String createdAt;

  bool get isOpen => status == 'open';
}

class _DueInput {
  const _DueInput(this.uid, this.name, this.desc, this.amount);
  final String uid;
  final String name;
  final String desc;
  final int amount;
}

// ───────── Screen ─────────

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  static const _billId = 'main';

  final _db = FirebaseFirestore.instance;
  final _utilCtrl = TextEditingController();
  late final DateTime _now = DateTime.now();

  int _tab = 0; // 0 Balance, 1 Dues, 2 Month End
  bool _utilEdited = false;

  String? _uid;
  String? _messId;
  bool _loading = true;
  bool _isManager = false;
  bool _isAdmin = false;
  bool _monthSubbed = false;
  Object? _error;

  bool _monthExists = false;
  Map<String, dynamic> _monthData = {};
  Map<String, dynamic>? _bill;
  List<_Doc> _memberDocs = [];
  List<_Doc> _mealDocs = [];
  List<_Doc> _payDocs = [];
  List<_Doc> _dueDocs = [];
  List<_Doc> _pendingExpenseDocs = [];

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _membersSub;
  final List<StreamSubscription<dynamic>> _monthSubs = [];

  String get _monthKey =>
      '${_now.month.toString().padLeft(2, '0')}_${_now.year}';
  String get _monthLabel => '${_monthsShort[_now.month - 1]} ${_now.year}';
  String get _monthTitleBn =>
      '${_monthsBn[_now.month - 1]} ${_bn(_now.year)}';

  DocumentReference<Map<String, dynamic>> get _messRef =>
      _db.collection('messes').doc(_messId);
  DocumentReference<Map<String, dynamic>> get _monthRef =>
      _messRef.collection('months').doc(_monthKey);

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
    _utilCtrl.dispose();
    _userSub?.cancel();
    _membersSub?.cancel();
    _cancelMonthSubs();
    super.dispose();
  }

  // ───── listeners ─────

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _error = e;
      _loading = false;
    });
  }

  void _refresh() {
    if (!mounted) return;
    if (!_utilEdited && _perHead > 0) {
      final t = '$_perHead';
      if (_utilCtrl.text != t) _utilCtrl.text = t;
    }
    setState(() {
      _loading = false;
      _error = null;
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

  void _cancelMonthSubs() {
    for (final s in _monthSubs) {
      s.cancel();
    }
    _monthSubs.clear();
    _monthSubbed = false;
  }

  void _listenMess() {
    _membersSub?.cancel();
    _membersSub = null;
    _cancelMonthSubs();
    _memberDocs = [];
    _mealDocs = [];
    _payDocs = [];
    _dueDocs = [];
    _pendingExpenseDocs = [];
    _monthData = {};
    _monthExists = false;
    _bill = null;
    _isManager = false;
    _isAdmin = false;
    _error = null;

    if (_messId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);

    _membersSub = _messRef.collection('members').snapshots().listen((s) {
      _memberDocs = s.docs;
      Map<String, dynamic>? mine;
      for (final d in s.docs) {
        if (d.id == _uid) mine = d.data();
      }
      final active = mine != null &&
          mine['is_active'] == true &&
          (mine['status'] == null || mine['status'] == 'active');
      _isAdmin = active && mine['role'] == 'admin';
      _isManager = active && (_isAdmin || mine['is_manager'] == true);

      // Only managers may read payments / dues / pending expenses.
      if (_isManager && !_monthSubbed) {
        _listenMonth();
      } else if (!_isManager && _monthSubbed) {
        _cancelMonthSubs();
      }
      _refresh();
    }, onError: _fail);
  }

  void _listenMonth() {
    _monthSubbed = true;

    _monthSubs.add(_monthRef.snapshots().listen((s) {
      _monthExists = s.exists;
      _monthData = s.data() ?? {};
      _refresh();
    }, onError: _fail));

    _monthSubs.add(_monthRef.collection('meals').snapshots().listen((s) {
      _mealDocs = s.docs;
      _refresh();
    }, onError: _fail));

    _monthSubs.add(_monthRef.collection('payments').snapshots().listen((s) {
      _payDocs = s.docs;
      _refresh();
    }, onError: _fail));

    _monthSubs.add(_monthRef
        .collection('utility_bills')
        .doc(_billId)
        .snapshots()
        .listen((s) {
      _bill = s.data();
      _refresh();
    }, onError: _fail));

    _monthSubs.add(_monthRef.collection('dues').snapshots().listen((s) {
      _dueDocs = s.docs;
      _refresh();
    }, onError: _fail));

    _monthSubs.add(_monthRef
        .collection('expenses')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen((s) {
      _pendingExpenseDocs = s.docs;
      _refresh();
    }, onError: _fail));
  }

  // ───── derived data ─────

  bool get _closed =>
      _monthData['status'] == 'locked' || _monthData['is_closed'] == true;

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

  double get _bazarTotal => _n(_monthData['total_bazar_cost']);

  double get _totalMeals {
    final live = _mealsByUid.values.fold<double>(0, (a, b) => a + b);
    return live > 0 ? live : _n(_monthData['total_mess_meals']);
  }

  double get _mealRate {
    final cached = _n(_monthData['meal_rate']);
    if (cached > 0) return cached;
    final m = _totalMeals;
    return m > 0 ? _roundMoney(_bazarTotal / m) : 0;
  }

  int get _utilTotal {
    final raw = _bill?['items'];
    if (raw is! List) return 0;
    var sum = 0;
    for (final e in raw) {
      if (e is Map) sum += _n(e['amount']).round();
    }
    return sum;
  }

  int get _headCount => _activeMemberDocs.length;
  int get _perHead =>
      _headCount == 0 ? 0 : (_utilTotal / _headCount).round();
  bool get _utilPublished => _bill?['status'] == 'published';

  List<_Doc> get _activeMemberDocs => _memberDocs.where((d) {
    final m = d.data();
    if (m['is_active'] != true) return false;
    final st = m['status'];
    return st == null || st == 'active';
  }).toList();

  Map<dynamic, dynamic> _flag(String field, String uid) {
    final m = _monthData[field];
    if (m is Map) {
      final v = m[uid];
      if (v is Map) return v;
    }
    return const {};
  }

  List<_Member> get _members {
    final meals = _mealsByUid;
    final paid = _paidByUid;
    final rate = _mealRate;
    final per = _perHead;
    final list = <_Member>[];
    for (final d in _activeMemberDocs) {
      final m = d.data();
      final uid = d.id;
      final mealCount = meals[uid] ?? 0;
      final role = m['role'] == 'admin'
          ? 'Admin'
          : (m['is_manager'] == true ? 'Manager' : 'Member');
      list.add(_Member(
        uid: uid,
        name: ((m['name'] as String?) ?? '').trim(),
        role: role,
        meals: mealCount,
        mealCost: (mealCount * rate).round(),
        rent: _n(m['seat_rent']).round(),
        util: per,
        paid: (paid[uid] ?? 0).round(),
        rentPaid: _flag('rent_member_status', uid)['paid'] == true,
        utilPaid: _flag('utility_member_paid', uid)['paid'] == true,
      ));
    }
    list.sort((a, b) {
      final ar = a.role == 'Admin' ? 0 : 1;
      final br = b.role == 'Admin' ? 0 : 1;
      if (ar != br) return ar.compareTo(br);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  static String _methodLabel(String? m) => switch (m) {
    'bkash' => 'bKash',
    'nagad' => 'Nagad',
    'rocket' => 'Rocket',
    'bank' => 'Bank',
    'other' => 'Other',
    _ => 'Cash',
  };

  List<_Deposit> get _deposits {
    final docs = _payDocs.where((d) => d.data()['is_voided'] != true).toList()
      ..sort((a, b) => ((b.data()['timestamp'] as String?) ?? '')
          .compareTo((a.data()['timestamp'] as String?) ?? ''));
    return [
      for (final d in docs.take(8))
        _Deposit(
          _first((d.data()['member_name'] as String?) ?? ''),
          d.data()['payment_type'] == 'partial'
              ? 'Partial'
              : _methodLabel(d.data()['method'] as String?),
          DateTime.tryParse((d.data()['timestamp'] as String?) ?? '')
              ?.toLocal() ??
              DateTime.now(),
          (d.data()['payment_type'] == 'refund' ? -1 : 1) *
              _n(d.data()['amount']).round(),
        ),
    ];
  }

  List<_Due> get _dues {
    final out = [
      for (final d in _dueDocs)
        _Due(
          id: d.id,
          name: _first((d.data()['member_name'] as String?) ?? ''),
          desc: (d.data()['desc'] as String?) ?? '',
          month: _monthLabel,
          amount: _n(d.data()['amount']).round(),
          status: (d.data()['status'] as String?) ?? 'open',
          createdAt: (d.data()['created_at'] as String?) ?? '',
        ),
    ];
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  List<_Due> get _activeDues => _dues.where((d) => d.isOpen).toList();
  List<_Due> get _resolvedDues => _dues.where((d) => !d.isOpen).toList();
  int get _activeDueTotal => _activeDues.fold(0, (s, d) => s + d.amount);

  int get _rentTotal => _members.fold(0, (s, m) => s + m.rent);
  int get _rentCollected =>
      _members.where((m) => m.rentPaid).fold(0, (s, m) => s + m.rent);
  int get _depositTotal => _members.fold(0, (s, m) => s + m.paid);
  int get _rentPaidCount => _members.where((m) => m.rentPaid).length;
  int get _utilPaidCount => _members.where((m) => m.utilPaid).length;
  int get _overdueCount => _members.where((m) => m.balance < 0).length;

  // ───── actions ─────

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _run(Future<void> Function() fn) async {
    try {
      await fn();
      return true;
    } on FirebaseException catch (e) {
      _snack(e.code == 'permission-denied'
          ? 'Not allowed (month may be closed, or admin approval needed).'
          : (e.message ?? 'Something went wrong'));
    } catch (_) {
      _snack('Something went wrong');
    }
    return false;
  }

  /// Security Rules read the month document, so it must exist first.
  Future<void> _ensureMonth() async {
    if (_monthExists) return;
    await _monthRef.set({
      'month_key': _monthKey,
      'status': 'open',
      'is_closed': false,
    }, SetOptions(merge: true));
  }

  bool _editable() {
    if (!_closed) return true;
    _snack('এই মাস বন্ধ — data locked');
    return false;
  }

  String get _myName {
    for (final d in _memberDocs) {
      if (d.id == _uid) return ((d.data()['name'] as String?) ?? '').trim();
    }
    return '';
  }

  Future<void> _applyUtility() async {
    if (!_editable()) return;
    final amount = int.tryParse(_utilCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      _snack('সঠিক Utility amount দাও');
      return;
    }
    FocusScope.of(context).unfocus();
    final members = _activeMemberDocs;
    final n = members.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apply to all members?'),
        content: Text(
          '${_taka(amount)} × $n members = ${_taka(amount * n)}\n\n'
              "Every member's balance is updated, the utility bill is "
              'published and marked unpaid. Existing utility categories are '
              'replaced by this single amount.',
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

    final done = await _run(() async {
      await _ensureMonth();
      final total = _roundMoney((amount * n).toDouble());
      final now = _nowIso();
      final batch = _db.batch();

      batch.set(
        _monthRef.collection('utility_bills').doc(_billId),
        {
          'title': '$_monthLabel utility',
          'items': [
            {
              'label': 'Utility',
              'amount': total,
              'sort_order': 0.0,
            },
          ],
          'total_amount': total,
          'allocation_method': 'equal_per_active_member',
          'per_member_amount': amount.toDouble(),
          'status': 'published',
          'published_at': now,
          'published_by': _uid,
          'updated_at': now,
          if (_bill == null) 'created_at': now,
        },
        SetOptions(merge: true),
      );

      batch.set(
        _monthRef,
        {
          'utility_published': true,
          'total_utility_cost': total,
          'utility_member_paid': {
            for (final d in members) d.id: {'paid': false, 'paid_date': null},
          },
        },
        SetOptions(merge: true),
      );

      await batch.commit();
    });
    if (done) {
      _utilEdited = false;
      _snack('Utility ${_taka(amount)} সবার জন্য প্রয়োগ হয়েছে');
    }
  }

  Future<void> _toggleRent(_Member m) async {
    if (!_editable()) return;
    await _run(() async {
      await _ensureMonth();
      final paid = !m.rentPaid;
      await _monthRef.set({
        'rent_member_status': {
          m.uid: {
            'paid': paid,
            'paid_date': paid ? _nowIso() : null,
            'rent_amount': m.rent.toDouble(),
          },
        },
      }, SetOptions(merge: true));
    });
  }

  Future<void> _toggleUtil(_Member m) async {
    if (!_editable()) return;
    await _run(() async {
      await _ensureMonth();
      final paid = !m.utilPaid;
      await _monthRef.set({
        'utility_member_paid': {
          m.uid: {
            'paid': paid,
            'paid_date': paid ? _nowIso() : null,
          },
        },
      }, SetOptions(merge: true));
    });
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

    final method = switch (r.$2) {
      'bKash' => 'bkash',
      'Bank' => 'bank',
      _ => 'cash',
    };
    final ok = await _run(() async {
      await _ensureMonth();
      final ref = _monthRef.collection('payments').doc();
      await ref.set({
        'payment_id': ref.id,
        'member_id': m.uid,
        'member_name': m.name,
        'amount': r.$1.toDouble(),
        'payment_type': r.$2 == 'Partial' ? 'partial' : 'full',
        'method': method,
        'note': '',
        'recorded_by_id': _uid,
        'recorded_by_name': _myName,
        'timestamp': _nowIso(),
        'is_voided': false,
        'schema_version': 1.0,
      });
    });
    if (ok) _snack('${_first(m.name)}: ${_taka(r.$1)} জমা হয়েছে');
  }

  Future<void> _addDue() async {
    if (!_editable()) return;
    final input = await showModalBottomSheet<_DueInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DueSheet(
        members: [for (final m in _members) (m.uid, m.name)],
      ),
    );
    if (input == null || !mounted) return;
    await _run(() async {
      await _ensureMonth();
      final ref = _monthRef.collection('dues').doc();
      await ref.set({
        'due_id': ref.id,
        'member_id': input.uid,
        'member_name': input.name,
        'amount': input.amount.toDouble(),
        'desc': input.desc,
        'created_at': _nowIso(),
        'created_by_id': _uid,
        'created_by_name': _myName,
        'type': 'due',
        'status': 'open',
        'source_type': 'manual',
        'schema_version': 1.0,
      });
    });
  }

  Future<void> _resolveDue(_Due d) async {
    if (!_editable()) return;
    await _run(() async {
      await _monthRef.collection('dues').doc(d.id).update({
        'status': 'resolved',
        'resolved_at': _nowIso(),
        'resolved_by': _uid,
      });
    });
  }

  /// Dues can never be deleted (Security Rules). The admin can waive them.
  Future<void> _waiveDue(_Due d) async {
    if (!_editable()) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('বকেয়া মওকুফ করবে?'),
        content: Text('${d.name} — ${d.desc} (${_taka(d.amount)})'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: MessLifeColors.danger),
            child: const Text('Waive'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await _monthRef.collection('dues').doc(d.id).update({
        'status': 'waived',
        'waived_by': _uid,
        'waive_reason': 'Waived by admin',
        'resolved_at': _nowIso(),
        'resolved_by': _uid,
      });
    });
  }

  MonthReportData _buildReport() => MonthReportData(
    year: _now.year,
    month: _now.month,
    bazar: _bazarTotal.round(),
    totalMeals: _totalMeals,
    mealRate: _mealRate,
    isLive: !_closed,
    members: [
      for (final m in _members)
        ReportMember(
          fullName: m.name,
          meals: m.meals,
          paid: m.paid,
          cost: m.total,     // meals + rent + utility
          balance: m.balance, // paid - total
          isYou: m.uid == _uid,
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
    final n = _members.length;
    final pending = <String>[
      if (_pendingExpenseDocs.isNotEmpty)
        'Pending bazar entries (${_pendingExpenseDocs.length})',
      if (!_utilPublished) 'Utility not published',
      if (_rentPaidCount < n) 'Rent collected ($_rentPaidCount/$n)',
      if (_utilPaidCount < n) 'Utility paid ($_utilPaidCount/$n)',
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

    final done = await _run(() async {
      await _ensureMonth();
      final checklist = {
        'bazar_complete': _pendingExpenseDocs.isEmpty,
        'meals_finalized': true,
        'rent_processed': _rentPaidCount == n,
        'utility_published': _utilPublished,
        'no_pending_approvals': _pendingExpenseDocs.isEmpty,
      };
      if (_monthData['status'] != 'closing') {
        await _monthRef.update({
          'status': 'closing',
          'is_closed': false,
          'close_checklist': checklist,
        });
      }
      await _monthRef.update({
        'status': 'locked',
        'is_closed': true,
        'closed_at': _nowIso(),
        'closed_by_id': _uid,
        'close_checklist': checklist,
      });
    });
    if (done && mounted) _openReport();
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

  // ───── build ─────

  Widget _stateMessage(String text, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 34, color: MessLifeColors.primary),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: MessLifeColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: MessLifeColors.primary),
      );
    }
    if (_error != null) {
      return _stateMessage(
        "Couldn't load admin data.",
        Icons.cloud_off_rounded,
      );
    }
    if (_messId == null) {
      return _stateMessage("You're not in a mess yet.", Icons.home_work_outlined);
    }
    if (!_isManager) {
      return _stateMessage(
        'Only the admin or a manager can open this panel.',
        Icons.lock_outline_rounded,
      );
    }
    return switch (_tab) {
      0 => _balanceTab(),
      1 => _duesTab(),
      _ => _monthEndTab(),
    };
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
              _Header(
                tab: _tab,
                duesCount: _activeDues.length,
                onTab: (i) => setState(() => _tab = i),
              ),
              Expanded(child: _body()),
              DashboardBottomNavigation(selectedIndex: 0, onSelected: _onNav),
            ],
          ),
        ),
      ),
    );
  }

  // ───────── Balance tab ─────────

  Widget _balanceTab() {
    final amount = int.tryParse(_utilCtrl.text.trim()) ?? 0;
    final members = _members;
    final n = members.length;
    final deposits = _deposits;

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
                // UI: Figma uses the brighter green for this card.
                valueColor: const Color(0xFF16A870),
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
                // UI: decorative rings like the other gradient surfaces.
                child: RingsOverlay(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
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
                                    onChanged: (_) => setState(
                                          () => _utilEdited = true,
                                    ),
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

        _SectionLabel('সদস্য ব্যালেন্স — $_monthTitleBn'),
        for (final m in members)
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
          child: deposits.isEmpty
              ? const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: Text(
                'এ মাসে কোনো জমা নেই',
                style: TextStyle(color: MessLifeColors.textSecondary),
              ),
            ),
          )
              : Column(
            children: [
              for (var i = 0; i < deposits.length; i++) ...[
                if (i > 0)
                  const Divider(
                      height: 1, color: MessLifeColors.border),
                _DepositRow(deposit: deposits[i]),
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
        _SectionLabel('Active Dues (${active.length})', strong: true),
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
            onWaive: _isAdmin ? () => _waiveDue(d) : null,
          ),
        if (resolved.isNotEmpty) ...[
          _SectionLabel('Resolved (${resolved.length})', strong: true),
          for (final d in resolved)
            _DueCard(due: d, onResolve: null, onWaive: null),
        ],
      ],
    );
  }

  // ───────── Month End tab ─────────

  Widget _monthEndTab() {
    final n = _members.length;
    final pendingBazar = _pendingExpenseDocs.length;
    final checks = <(bool, String)>[
      (
      pendingBazar == 0,
      pendingBazar == 0
          ? 'Bazar entries complete'
          : 'Bazar entries pending ($pendingBazar)'
      ),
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
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
                  const Divider(height: 1, color: MessLifeColors.border),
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
                      Expanded(
                        child: Text(
                          checks[i].$2,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: checks[i].$1
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: checks[i].$1
                                ? MessLifeColors.textPrimary
                                : MessLifeColors.danger,
                          ),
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
              Text(
                '$_monthTitleBn — সারসংক্ষেপ',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              _SummaryRow('মোট Bazar', _taka(_bazarTotal.round())),
              _SummaryRow('Meal Rate', '৳${_mealRate.toStringAsFixed(2)}'),
              _SummaryRow('Rent (Total)', _taka(_rentTotal)),
              _SummaryRow('Utility', _taka(_utilTotal),
                  color: const Color(0xFF16A870)),
              _SummaryRow('Deposit জমা', _taka(_depositTotal)),
              _SummaryRow('বকেয়া', _taka(_activeDueTotal),
                  color: MessLifeColors.danger),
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
                : _isAdmin
                ? '⚠ কিছু check পেন্ডিং আছে — তবুও বন্ধ করা যাবে'
                : '⚠ কিছু check পেন্ডিং — admin ছাড়া বন্ধ করা যাবে না',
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
  const _SectionLabel(this.text, {this.strong = false});
  final String text;

  /// Darker, bolder variant used by the Dues tab.
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: strong ? FontWeight.w800 : FontWeight.w700,
        color: strong
            ? MessLifeColors.textPrimary
            : MessLifeColors.textSecondary,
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
    this.valueColor = MessLifeColors.primary,
  });
  final String label;
  final String value;
  final String caption;
  final Color valueColor;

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
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: valueColor,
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
  const _SummaryRow(this.label, this.value, {this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    // UI: Figma draws a divider under every row, including the last one.
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: MessLifeColors.border),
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
          // UI: the badge sits at the top-right corner of the label
          // (superscript style, as in Figma) instead of inline.
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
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
              if (badge > 0)
                Positioned(
                  top: -8,
                  right: -20,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 16),
                    height: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: MessLifeColors.danger,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(
                        fontSize: 9.5,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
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
                            divider: false,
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
                            strong: true,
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
    this.strong = false,
    this.divider = true,
  });
  final IconData icon;
  final String label;
  final bool ok;
  final VoidCallback onTap;

  /// Slightly deeper green (used by the "+ Deposit" cell).
  final bool strong;

  /// Thin separator on the left edge (hidden on the first cell).
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final fg = ok ? MessLifeColors.primary : MessLifeColors.danger;
    final bg = !ok
        ? MessLifeColors.dangerBackground
        : strong
        ? MessLifeColors.paleGreen
        : MessLifeColors.mintTint;
    final line = MessLifeColors.border.withValues(alpha: 0.7);
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            top: BorderSide(color: line),
            left: divider ? BorderSide(color: line) : BorderSide.none,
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
    final negative = d.amount < 0;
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
            '${negative ? '−' : '+'}৳${_commas(d.amount)}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: negative ? MessLifeColors.danger : MessLifeColors.success,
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
    required this.onWaive,
  });

  final _Due due;
  final VoidCallback? onResolve; // null = already closed
  final VoidCallback? onWaive; // null = not allowed (not admin / closed)

  @override
  Widget build(BuildContext context) {
    final d = due;
    final done = !d.isOpen;
    final edge = done ? MessLifeColors.success : MessLifeColors.danger;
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
                              done ? TextDecoration.lineThrough : null,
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
                            if (!done && onResolve != null)
                              Material(
                                color: MessLifeColors.paleGreen,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: const BorderSide(
                                    color: MessLifeColors.border,
                                  ),
                                ),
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
                            else if (done)
                              Text(
                                d.status == 'waived'
                                    ? 'Waived ✓'
                                    : 'Resolved ✓',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: MessLifeColors.success,
                                ),
                              ),
                            if (!done && onWaive != null) ...[
                              const SizedBox(width: 8),
                              Material(
                                color: const Color(0xFFEEF2F4),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: const BorderSide(
                                    color: Color(0xFFD5DEE3),
                                  ),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: onWaive,
                                  child: const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: Icon(
                                      Icons.block_rounded,
                                      size: 17,
                                      color: MessLifeColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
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
    return Theme(
      data: buildMessLifeTheme(),
      child: Padding(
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
              onPressed: _value > 0
                  ? () => Navigator.pop(context, (_value, _method))
                  : null,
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
  const _DueSheet({required this.members});
  final List<(String, String)> members; // (uid, full name)

  @override
  State<_DueSheet> createState() => _DueSheetState();
}

class _DueSheetState extends State<_DueSheet> {
  String? _uid;
  final _desc = TextEditingController();
  final _amount = TextEditingController();

  @override
  void dispose() {
    _desc.dispose();
    _amount.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_amount.text.trim()) ?? 0;
  bool get _valid =>
      _uid != null && _desc.text.trim().isNotEmpty && _value > 0;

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
            initialValue: _uid,
            isExpanded: true,
            decoration: _fieldDecoration('সদস্য বেছে নাও...'),
            items: [
              for (final m in widget.members)
                DropdownMenuItem(value: m.$1, child: Text(m.$2)),
            ],
            onChanged: (v) => setState(() => _uid = v),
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
            decoration: _fieldDecoration('যেমন: seat rent বকেয়া'),
          ),
          const SizedBox(height: 14),
          const Text(
            'পরিমাণ (৳)',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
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
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _valid
                  ? () {
                final name = widget.members
                    .firstWhere((m) => m.$1 == _uid)
                    .$2;
                Navigator.pop(
                  context,
                  _DueInput(_uid!, name, _desc.text.trim(), _value),
                );
              }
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