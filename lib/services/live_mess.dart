// File: lib/services/live_mess.dart
//
// ONE realtime source of truth for every screen (Home, Daily, Requests,
// Chats, Bazar, Archive).  It listens to Firestore and rebuilds a single
// [LiveMessState] whenever anything changes, so:
//   * a new mess shows its admin (you) immediately, everywhere;
//   * a member who joins appears on every screen without a refresh;
//   * only THIS month is live; the first month of a mess is the month it was
//     created, so nothing "from before" can ever show up.
//
// Schema: Final Plan v2.3 section 3 (messes / members / months / expenses /
// payments / meals).  No extra packages needed.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'chat_live.dart';
import 'month_service.dart';
import 'user_service.dart';

// ───────────────────────── small helpers ─────────────────────────

/// "MM_YYYY", e.g. 12_2026 (plan 3.3 monthKey).
String liveMonthKey(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}_${d.year}';

DateTime? liveParseDate(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v)?.toLocal();
  return null;
}

double _n(dynamic v) => v is num ? v.toDouble() : 0.0;
int _r(double v) => v.round();
String _s(dynamic v) => v is String ? v : '';

const _kMonthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];

String liveMonthLabel(DateTime d) => '${_kMonthNames[d.month - 1]} ${d.year}';

String liveFirstWord(String full) {
  final t = full.trim();
  return t.isEmpty ? '' : t.split(RegExp(r'\s+')).first;
}

// ───────────────────────── models ─────────────────────────

class LiveMember {
  const LiveMember({
    required this.uid,
    required this.name,
    required this.role,
    required this.isManager,
    required this.isMe,
    required this.allocated,
    required this.joinedAt,
    required this.activeFraction,
    required this.rent,
    required this.utility,
    required this.meals,
    required this.mealCost,
    required this.paid,
    required this.cost,
    required this.balance,
    required this.mealPref,
    this.photoUrl,
  });

  final String uid;
  final String name;
  final String role; // admin | general | dummy
  final bool isManager;
  final bool isMe;
  final bool allocated; // has a seat
  final DateTime? joinedAt;

  /// Share of THIS month the member belongs to the mess (0..1). A member who
  /// joins on the 20th pays 12/31 of the rent, not the whole month.
  final double activeFraction;
  final int rent;
  final int utility;
  final double meals;
  final int mealCost;
  final int paid;
  final int cost;
  final int balance;
  final Map<String, bool> mealPref; // breakfast / lunch / dinner
  final String? photoUrl;

  bool get isAdmin => role == 'admin';
  bool get isPartialMonth => activeFraction < 0.999;
  String get firstName => liveFirstWord(name);
}

/// One line of a bazar entry.
class LiveLine {
  const LiveLine(this.name, this.qty, this.price);
  final String name;
  final String qty; // "5 kg"
  final int price;
}

/// One bazar entry (months/{key}/expenses/{id}).
class LiveExpense {
  const LiveExpense({
    required this.id,
    required this.date,
    required this.amount,
    required this.buyerIds,
    required this.buyerNames,
    required this.status,
    required this.createdBy,
    required this.lines,
  });

  final String id;
  final DateTime date;
  final int amount;
  final List<String> buyerIds;
  final List<String> buyerNames;
  final String status; // pending | approved | rejected
  final String createdBy;
  final List<LiveLine> lines;
}

/// A request shown on the Requests screen: somebody asking to join the mess,
/// or a meal request from a member.
class LiveRequest {
  const LiveRequest({
    required this.id,
    required this.isJoin,
    required this.name,
    required this.detail,
    required this.phone,
    required this.when,
    required this.status,
    required this.mealOn,
    required this.monthKey,
  });

  final String id;
  final bool isJoin;
  final String name;
  final String detail;
  final String phone;
  final DateTime? when; // requested time (pending) / decision time (history)
  final String status; // pending | approved | rejected
  final bool mealOn;
  final String monthKey; // meal requests only
}

String liveDateId(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class LiveMessState {
  const LiveMessState({
    required this.expenses,
    required this.todayId,
    required this.todayMine,
    required this.todayGuests,
    required this.todayMenu,
    required this.requireApproval,
    required this.monthDocExists,
    required this.eatersToday,
    required this.guestsToday,
    required this.messId,
    required this.messName,
    required this.code,
    required this.adminId,
    required this.createdAt,
    required this.monthKey,
    required this.monthStart,
    required this.members,
    required this.bazarTotal,
    required this.totalMeals,
    required this.mealRate,
    required this.totalDeposit,
    required this.net,
    required this.utilityPerHead,
    required this.slots,
    required this.myUid,
    required this.expensesCount,
  });

  final String messId;
  final String messName;
  final String code;
  final String adminId;
  final DateTime? createdAt;
  final String monthKey;
  final DateTime monthStart; // first day of the current month
  final List<LiveMember> members;
  final int bazarTotal;
  final double totalMeals;
  final double mealRate;
  final int totalDeposit;
  final int net;
  final int utilityPerHead;
  final Map<String, bool> slots; // enabled meal slots of the mess
  final String myUid;
  final int expensesCount;

  /// This month's bazar entries (approved + pending), newest first.
  final List<LiveExpense> expenses;
  final String todayId; // YYYY-MM-DD
  /// My meals for today, from meals/{today}.member_meals[me]; null = no
  /// one-day override (the "Always" preference applies).
  final Map<String, double>? todayMine;
  final Map<String, double> todayGuests; // my guests today, per slot
  final Map<String, List<String>> todayMenu;
  final bool requireApproval;
  final bool monthDocExists;

  /// Members eating each slot today (one-day entry wins over the plan).
  final Map<String, int> eatersToday;

  /// All guests (everybody's) per slot today.
  final Map<String, int> guestsToday;

  /// Is [slot] on for me today? One-day entry wins over the permanent plan.
  bool myMealToday(String slot) {
    final t = todayMine;
    if (t != null) return (t[slot] ?? 0) > 0;
    return me?.mealPref[slot] ?? false;
  }

  LiveMember? get me {
    for (final m in members) {
      if (m.isMe) return m;
    }
    return null;
  }

  bool get iAmManager => (me?.isManager ?? false) || (me?.isAdmin ?? false);
  bool get iAmAdmin => me?.isAdmin ?? false;

  /// First month that can ever hold data: the month the mess was created.
  DateTime get firstMonth => createdAt == null
      ? monthStart
      : DateTime(createdAt!.year, createdAt!.month);

  /// A month the mess already existed in (never earlier than creation, never
  /// later than the current month).
  bool monthIsInRange(DateTime m) {
    final x = DateTime(m.year, m.month);
    return !x.isBefore(firstMonth) && !x.isAfter(monthStart);
  }

  LiveMember? memberByUid(String uid) {
    for (final m in members) {
      if (m.uid == uid) return m;
    }
    return null;
  }

  /// Display name for a uid; "You" for the signed-in user is the caller's job.
  String nameOf(String uid) => memberByUid(uid)?.name ?? '';

  List<String> get enabledSlotNames => [
    for (final s in const ['breakfast', 'lunch', 'dinner'])
      if (slots[s] ?? false) s,
  ];

  /// How many active members eat [slot] (from their meal_preference).
  int eatersFor(String slot) =>
      members.where((m) => m.mealPref[slot] ?? false).length;
}

/// A closed (locked) past month, for the archive.
class LiveClosedMonth {
  const LiveClosedMonth({
    required this.monthKey,
    required this.month,
    required this.mealRate,
    required this.meals,
    required this.bazar,
    required this.deposit,
    required this.dueTotal,
    required this.creditCount,
    required this.overdueCount,
  });

  final String monthKey;
  final DateTime month;
  final double mealRate;
  final double meals;
  final int bazar;
  final int deposit;
  final int dueTotal;
  final int creditCount;
  final int overdueCount;
}

// ───────────────────────── controller ─────────────────────────

class LiveMess extends ChangeNotifier {
  LiveMess._();
  static final LiveMess instance = LiveMess._();

  final _db = FirebaseFirestore.instance;

  LiveMessState? state;
  bool loading = true;
  Object? error;

  // listeners
  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _messSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _membersSub;
  final List<StreamSubscription<dynamic>> _monthSubs = [];
  Timer? _clock;
  bool _wasLocked = false;

  // raw data
  String? _uid;
  String? _messId;
  String _monthKey = liveMonthKey(DateTime.now());
  bool _subscribedAsManager = false;
  Map<String, dynamic>? _mess;
  final Map<String, Map<String, dynamic>> _members = {};
  Map<String, dynamic> _month = const {};
  List<Map<String, dynamic>> _expenses = const [];
  List<Map<String, dynamic>> _payments = const [];
  List<Map<String, dynamic>> _meals = const [];
  List<Map<String, dynamic>> _guests = const [];
  bool _monthLoaded = false;
  String? _ensuredKey;
  List<Map<String, dynamic>> _joinReqs = const [];
  List<Map<String, dynamic>> _mealReqs = const [];

  /// Join + meal requests, newest first (managers only; empty for members).
  List<LiveRequest> requests = const [];

  /// Call from every screen's initState. Safe to call many times.
  void start() {
    ChatLive.instance.start();
    if (_authSub != null) return;
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_onAuth);
    // Month roll-over (the 1st at midnight): switch to the new month.
    // Also flips the meal-cutoff lock on / off without needing a Firestore
    // change (10 PM lock, 12 AM unlock).
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      final k = liveMonthKey(DateTime.now());
      if (k != _monthKey) {
        _monthKey = k;
        _subscribeMonth();
        _rebuild();
      }
      final l = mealsLocked;
      if (l != _wasLocked) {
        _wasLocked = l;
        notifyListeners();
      }
    });
  }

  /// Re-attach every listener (used by the Retry button).
  void restart() {
    _authSub?.cancel();
    _authSub = null;
    _clock?.cancel();
    _cancelAll();
    error = null;
    loading = true;
    notifyListeners();
    start();
  }

  @override
  void dispose() {
    _cancelAll();
    _authSub?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  void _cancelMess() {
    _messSub?.cancel();
    _membersSub?.cancel();
    _messSub = null;
    _membersSub = null;
    _cancelMonth();
    _mess = null;
    _members.clear();
    _month = const {};
    _expenses = const [];
    _payments = const [];
    _meals = const [];
    _guests = const [];
    _joinReqs = const [];
    _mealReqs = const [];
    requests = const [];
  }

  void _cancelMonth() {
    for (final s in _monthSubs) {
      s.cancel();
    }
    _monthSubs.clear();
  }

  void _cancelAll() {
    _userSub?.cancel();
    _userSub = null;
    _cancelMess();
    _messId = null;
  }

  void _onAuth(User? user) {
    _cancelAll();
    _uid = user?.uid;
    state = null;
    error = null;
    if (user == null) {
      loading = false;
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    _userSub = _db.collection('users').doc(user.uid).snapshots().listen(
          (snap) {
        final id = (snap.data()?['current_mess_id'] as String?) ?? '';
        if (id.isEmpty) {
          _cancelMess();
          _messId = null;
          state = null;
          loading = false;
          notifyListeners();
        } else if (id != _messId) {
          _messId = id;
          _subscribeMess(id);
        }
      },
      onError: (Object e) {
        debugPrint('LiveMess user stream: $e');
        error = e;
        loading = false;
        notifyListeners();
      },
    );
  }

  void _subscribeMess(String id) {
    _cancelMess();
    _monthKey = liveMonthKey(DateTime.now());
    final messRef = _db.collection('messes').doc(id);
    _messSub = messRef.snapshots().listen(
          (snap) {
        _mess = snap.data();
        _rebuild();
      },
      onError: _onStreamError,
    );
    _membersSub = messRef
        .collection('members')
        .where('is_active', isEqualTo: true)
        .snapshots()
        .listen(
          (snap) {
        _members
          ..clear()
          ..addEntries(snap.docs.map((d) => MapEntry(d.id, d.data())));
        final mgr = _isManagerNow();
        if (mgr != _subscribedAsManager || _monthSubs.isEmpty) {
          _subscribeMonth();
        }
        _rebuild();
      },
      onError: _onStreamError,
    );
  }

  void _onStreamError(Object e) {
    debugPrint('LiveMess stream error: $e');
    error = e;
    loading = false;
    notifyListeners();
  }

  bool _isManagerNow() {
    final me = _members[_uid];
    if (me == null) return false;
    return me['role'] == 'admin' || me['is_manager'] == true;
  }

  /// Month sub-collections. Managers read everything; a plain member can
  /// only read approved expenses and their own payments (Security Rules).
  void _subscribeMonth() {
    final id = _messId;
    final uid = _uid;
    if (id == null || uid == null) return;
    _cancelMonth();
    _month = const {};
    _expenses = const [];
    _payments = const [];
    _meals = const [];
    _guests = const [];
    _joinReqs = const [];
    _mealReqs = const [];
    final mgr = _isManagerNow();
    _subscribedAsManager = mgr;

    final base =
    _db.collection('messes').doc(id).collection('months').doc(_monthKey);

    _monthLoaded = false;
    _monthSubs.add(base.snapshots().listen((s) {
      _month = s.data() ?? const {};
      _monthLoaded = true;
      _rebuild();
      _ensureMonthDoc();
    }, onError: _onStreamError));

    Query<Map<String, dynamic>> expenses = base.collection('expenses');
    if (!mgr) expenses = expenses.where('status', isEqualTo: 'approved');
    _monthSubs.add(expenses.snapshots().listen((s) {
      _expenses = s.docs.map((d) => {...d.data(), '_id': d.id}).toList();
      _rebuild();
    }, onError: _onStreamError));

    Query<Map<String, dynamic>> payments = base.collection('payments');
    if (!mgr) payments = payments.where('member_id', isEqualTo: uid);
    _monthSubs.add(payments.snapshots().listen((s) {
      _payments = s.docs.map((d) => d.data()).toList();
      _rebuild();
    }, onError: _onStreamError));

    _monthSubs.add(base.collection('meals').snapshots().listen((s) {
      _meals = s.docs.map((d) => d.data()).toList();
      _rebuild();
    }, onError: _onStreamError));

    _monthSubs.add(base.collection('guest_meals').snapshots().listen((s) {
      _guests = s.docs.map((d) => d.data()).toList();
      _rebuild();
    }, onError: _onStreamError));

    // Requests are for the admin / managers (Security Rules).
    if (mgr) {
      _monthSubs.add(_db
          .collection('join_requests')
          .where('mess_id', isEqualTo: id)
          .snapshots()
          .listen((s) {
        _joinReqs = s.docs.map((d) => {...d.data(), '_id': d.id}).toList();
        _rebuild();
      }, onError: _onStreamError));
      _monthSubs.add(base.collection('meal_requests').snapshots().listen((s) {
        _mealReqs = s.docs.map((d) => {...d.data(), '_id': d.id}).toList();
        _rebuild();
      }, onError: _onStreamError));
    }
  }

  // ───────────── calculation ─────────────

  /// Share of the month [start]..[end] covered by the membership periods.
  /// Periods are {from: "YYYY-MM-DD", to: "YYYY-MM-DD"?}; to == null = still in.
  double _fraction(
      List<dynamic>? periods,
      DateTime? joinedAt,
      DateTime start,
      DateTime end,
      ) {
    final days = end.day;
    var list = <Map<dynamic, dynamic>>[
      for (final p in periods ?? const []) if (p is Map) p,
    ];
    if (list.isEmpty && joinedAt != null) {
      list = [
        {'from': joinedAt.toIso8601String(), 'to': null},
      ];
    }
    if (list.isEmpty) return 1.0;
    final counted = <int>{};
    for (final p in list) {
      final from = liveParseDate(p['from']);
      final to = liveParseDate(p['to']) ?? end;
      if (from == null) continue;
      final a = DateTime(from.year, from.month, from.day);
      final b = DateTime(to.year, to.month, to.day);
      for (var d = 1; d <= days; d++) {
        final day = DateTime(start.year, start.month, d);
        if (!day.isBefore(a) && !day.isAfter(b)) counted.add(d);
      }
    }
    return (counted.length / days).clamp(0.0, 1.0);
  }

  double _mealTotal(dynamic entry) {
    if (entry is! Map) return 0;
    if (entry['total'] is num) return _n(entry['total']);
    return _n(entry['breakfast']) +
        _n(entry['lunch']) +
        _n(entry['dinner']) +
        _n(entry['guest']);
  }

  LiveMessState? _compute() {
    final mess = _mess;
    final id = _messId;
    final uid = _uid;
    if (mess == null || id == null || uid == null) return null;

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month);
    final monthEnd = DateTime(now.year, now.month + 1, 0);

    // bazar: only approved, non-deleted entries count (plan 3.3.1)
    var bazar = 0.0;
    var expenseCount = 0;
    for (final e in _expenses) {
      if (e['is_deleted'] == true) continue;
      final st = _s(e['status']);
      if (st.isNotEmpty && st != 'approved') continue;
      bazar += _n(e['amount']);
      expenseCount++;
    }
    if (_expenses.isEmpty && _n(_month['total_bazar_cost']) > 0) {
      bazar = _n(_month['total_bazar_cost']);
    }

    // meals per member
    final mealsBy = <String, double>{};
    var totalMeals = 0.0;
    for (final day in _meals) {
      final mm = day['member_meals'];
      if (mm is! Map) continue;
      mm.forEach((k, v) {
        final t = _mealTotal(v);
        mealsBy[k as String] = (mealsBy[k] ?? 0) + t;
        totalMeals += t;
      });
    }
    if (_meals.isEmpty && _n(_month['total_mess_meals']) > 0) {
      totalMeals = _n(_month['total_mess_meals']);
    }
    final rate = totalMeals > 0 ? bazar / totalMeals : 0.0;

    // deposits per member (voided ones are ignored, refunds subtract)
    final paidBy = <String, double>{};
    var totalDeposit = 0.0;
    for (final p in _payments) {
      if (p['is_voided'] == true) continue;
      var amt = _n(p['amount']);
      if (_s(p['payment_type']) == 'refund') amt = -amt;
      final who = _s(p['member_id']);
      paidBy[who] = (paidBy[who] ?? 0) + amt;
      totalDeposit += amt;
    }
    if (_n(_month['total_deposit']) > totalDeposit) {
      totalDeposit = _n(_month['total_deposit']);
    }

    final finance = (mess['finance_settings'] as Map?) ?? const {};
    final utilityEstimate = _n(finance['utility_estimate_per_member']);

    final members = <LiveMember>[];
    _members.forEach((memberUid, m) {
      if (m['is_active'] != true) return;
      final joined = liveParseDate(m['joined_at']);
      final frac = _fraction(
        m['membership_periods'] as List<dynamic>?,
        joined,
        monthStart,
        monthEnd,
      );
      final allocated = _s(m['seat_id']).isNotEmpty;
      final rent = allocated ? _r(_n(m['seat_rent']) * frac) : 0;
      final utility = allocated ? _r(utilityEstimate * frac) : 0;
      final meals = mealsBy[memberUid] ?? 0.0;
      final mealCost = _r(meals * rate);
      final paid = _r(paidBy[memberUid] ?? 0.0);
      final cost = rent + utility + mealCost;
      final pref = (m['meal_preference'] as Map?) ?? const {};
      members.add(LiveMember(
        uid: memberUid,
        name: _s(m['name']).isEmpty ? 'Member' : _s(m['name']),
        role: _s(m['role']).isEmpty ? 'general' : _s(m['role']),
        isManager: m['is_manager'] == true,
        isMe: memberUid == uid,
        allocated: allocated,
        joinedAt: joined,
        activeFraction: frac,
        rent: rent,
        utility: utility,
        meals: meals,
        mealCost: mealCost,
        paid: paid,
        cost: cost,
        balance: paid - cost,
        mealPref: {
          for (final s in const ['breakfast', 'lunch', 'dinner'])
            s: pref[s] == true,
        },
        photoUrl: m['photo_url'] as String?,
      ));
    });
    // admin first, then in the order people joined
    members.sort((a, b) {
      if (a.isAdmin != b.isAdmin) return a.isAdmin ? -1 : 1;
      final ja = a.joinedAt ?? DateTime(2100);
      final jb = b.joinedAt ?? DateTime(2100);
      return ja.compareTo(jb);
    });

    // bazar entries for the list
    final expenseList = <LiveExpense>[];
    for (final e in _expenses) {
      if (e['is_deleted'] == true) continue;
      final st = _s(e['status']);
      final dt = DateTime.tryParse(_s(e['date'])) ??
          liveParseDate(e['timestamp']) ??
          monthStart;
      final lines = <LiveLine>[];
      final items = e['items'];
      if (items is List) {
        for (final it in items) {
          if (it is! Map) continue;
          final q = _n(it['quantity']);
          final qs = q == 0
              ? ''
              : '${q % 1 == 0 ? q.toInt() : q} ${_s(it['unit'])}'.trim();
          lines.add(LiveLine(
              _s(it['display_name']), qs, _r(_n(it['price']))));
        }
      }
      expenseList.add(LiveExpense(
        id: _s(e['_id']),
        date: DateTime(dt.year, dt.month, dt.day),
        amount: _r(_n(e['amount'])),
        buyerIds: [for (final b in (e['buyer_ids'] as List? ?? const [])) '$b'],
        buyerNames: [
          for (final b in (e['buyer_names'] as List? ?? const [])) '$b'
        ],
        status: st.isEmpty ? 'approved' : st,
        createdBy: _s(e['created_by']),
        lines: lines,
      ));
    }
    expenseList.sort((a, b) => b.date.compareTo(a.date));

    // today's meal sheet + my guests
    final todayId = liveDateId(now);
    Map<String, double>? todayMine;
    final todayMenu = <String, List<String>>{};
    for (final day in _meals) {
      if (_s(day['date']) != todayId) continue;
      final mm = day['member_meals'];
      if (mm is Map && mm[uid] is Map) {
        final e = mm[uid] as Map;
        todayMine = {
          for (final s in const ['breakfast', 'lunch', 'dinner'])
            s: _n(e[s]),
        };
      }
      final menu = day['menu'];
      if (menu is Map) {
        menu.forEach((k, v) {
          if (v is List) todayMenu['$k'] = [for (final x in v) '$x'];
        });
      }
    }
    final todayGuests = <String, double>{
      for (final s in const ['breakfast', 'lunch', 'dinner']) s: 0.0,
    };
    for (final g in _guests) {
      if (_s(g['date']) != todayId) continue;
      final by = g['by_user'];
      if (by is Map && by[uid] is Map) {
        final e = by[uid] as Map;
        for (final s in const ['breakfast', 'lunch', 'dinner']) {
          todayGuests[s] = _n(e[s]);
        }
      }
    }

    final slotsRaw = (mess['meal_slots'] as Map?) ?? const {};
    final slots = <String, bool>{
      for (final s in const ['breakfast', 'lunch', 'dinner'])
        s: ((slotsRaw[s] as Map?)?['enabled'] as bool?) ?? false,
    };

    // who eats what today, and every member's guests
    Map? todayMM;
    for (final day in _meals) {
      if (_s(day['date']) == todayId && day['member_meals'] is Map) {
        todayMM = day['member_meals'] as Map;
      }
    }
    final eatersToday = {
      for (final k in const ['breakfast', 'lunch', 'dinner']) k: 0,
    };
    for (final m in members) {
      final entry = todayMM?[m.uid];
      for (final k in const ['breakfast', 'lunch', 'dinner']) {
        if (!(slots[k] ?? false)) continue;
        final eats = entry is Map ? _n(entry[k]) > 0 : (m.mealPref[k] ?? false);
        if (eats) eatersToday[k] = eatersToday[k]! + 1;
      }
    }
    final guestsToday = {
      for (final k in const ['breakfast', 'lunch', 'dinner']) k: 0,
    };
    for (final g in _guests) {
      if (_s(g['date']) != todayId || g['by_user'] is! Map) continue;
      (g['by_user'] as Map).forEach((_, v) {
        if (v is! Map) return;
        for (final k in const ['breakfast', 'lunch', 'dinner']) {
          if (slots[k] ?? false) {
            guestsToday[k] = guestsToday[k]! + _n(v[k]).round();
          }
        }
      });
    }

    return LiveMessState(
      messId: id,
      messName: _s(mess['mess_name']),
      code: _s(mess['mess_code']),
      adminId: _s(mess['admin_id']),
      createdAt: liveParseDate(mess['created_at']),
      monthKey: _monthKey,
      monthStart: monthStart,
      members: members,
      bazarTotal: _r(bazar),
      totalMeals: totalMeals,
      mealRate: rate,
      totalDeposit: _r(totalDeposit),
      net: _r(totalDeposit - bazar),
      utilityPerHead: _r(utilityEstimate),
      slots: slots,
      myUid: uid,
      expensesCount: expenseCount,
      expenses: expenseList,
      todayId: todayId,
      todayMine: todayMine,
      todayGuests: todayGuests,
      todayMenu: todayMenu,
      requireApproval:
      (finance['require_bazar_approval'] as bool?) ?? false,
      monthDocExists: _month.isNotEmpty,
      eatersToday: eatersToday,
      guestsToday: guestsToday,
    );
  }

  List<LiveRequest> _buildRequests() {
    final out = <LiveRequest>[];
    for (final j in _joinReqs) {
      final raw = _s(j['status']);
      // cancelled / auto-cancelled are not decisions of the admin: hide them
      if (raw == 'cancelled_by_user' || raw == 'auto_cancelled') continue;
      final pending = raw == 'pending';
      final status = pending
          ? 'pending'
          : (raw == 'rejected' ? 'rejected' : 'approved');
      final gender = _s(j['requester_gender']);
      final msg = _s(j['message']).trim();
      out.add(LiveRequest(
        id: _s(j['_id']),
        isJoin: true,
        name: _s(j['requester_name']).isEmpty ? 'New member' : _s(j['requester_name']),
        detail: msg.isNotEmpty
            ? msg
            : (gender.isEmpty ? 'Wants to join' : '${gender[0].toUpperCase()}${gender.substring(1)}'),
        phone: _s(j['requester_phone']),
        when: pending
            ? liveParseDate(j['requested_at'])
            : liveParseDate(j['responded_at']) ?? liveParseDate(j['requested_at']),
        status: status,
        mealOn: false,
        monthKey: '',
      ));
    }
    for (final m in _mealReqs) {
      final raw = _s(m['status']);
      final status =
      raw == 'pending' ? 'pending' : (raw == 'rejected' ? 'rejected' : 'approved');
      final type = _s(m['type']);
      String detail;
      var on = false;
      if (type == 'guest') {
        detail = 'Guests · ${_s(m['date'])}';
      } else if (type == 'pause') {
        detail = 'Pause all meals · ${_s(m['effective_from'])} – ${_s(m['effective_until'])}';
      } else if (type == 'meal_schedule') {
        final meals = [for (final x in (m['meals'] as List? ?? const [])) '$x'].join(' & ');
        on = m['value'] == true;
        detail = '$meals · ${_s(m['effective_from'])}';
      } else {
        on = m['new_value'] == true;
        detail = '${_s(m['meal'])} · ${_s(m['scope'])}';
      }
      out.add(LiveRequest(
        id: _s(m['_id']),
        isJoin: false,
        name: _s(m['user_name']).isEmpty ? 'Member' : _s(m['user_name']),
        detail: detail,
        phone: '',
        when: status == 'pending'
            ? liveParseDate(m['request_timestamp'])
            : liveParseDate(m['responded_at']) ?? liveParseDate(m['request_timestamp']),
        status: status,
        mealOn: on,
        monthKey: _monthKey,
      ));
    }
    out.sort((a, b) => (b.when ?? DateTime(2000)).compareTo(a.when ?? DateTime(2000)));
    return out;
  }

  /// Admin / manager answers a request. Join: accepted_pending_entry lets the
  /// applicant press "Enter the Mess"; they then appear on every screen.
  Future<void> decideRequest(LiveRequest r, {required bool approve}) async {
    final s = state;
    if (s == null || !s.iAmManager) {
      throw StateError('Only the admin or a manager can answer requests.');
    }
    final now = UserService.nowIso();
    if (r.isJoin) {
      await _db.collection('join_requests').doc(r.id).update({
        'status': approve ? 'accepted_pending_entry' : 'rejected',
        if (approve) 'accepted_at': now,
        'responded_at': now,
        'responded_by': s.myUid,
      });
    } else {
      await _monthRef(s.messId, r.monthKey)
          .collection('meal_requests')
          .doc(r.id)
          .update({
        'status': approve ? 'accepted' : 'rejected',
        'responded_by_id': s.myUid,
        'responded_at': now,
      });
    }
  }

  void _rebuild() {
    requests = _buildRequests();
    state = _compute();
    final st = state;
    if (st != null) ChatLive.instance.sync(st);
    loading = state == null && _messId != null && _mess == null && error == null;
    if (state != null) error = null;
    notifyListeners();
  }

  // ───────────── meal cutoff ─────────────

  /// True after the mess's `meal_cutoff_time` (Asia/Dhaka) until midnight,
  /// for plain members. Admin / managers are never locked. At 12:00 AM the
  /// new day starts and the lock lifts. Accepts "22:00" and "10:00 PM".
  bool get mealsLocked {
    final st = state;
    final cutoff = _mess?['meal_cutoff_time'];
    if (st == null || st.iAmManager || cutoff is! String) return false;
    final m = RegExp(r'^\s*(\d{1,2}):(\d{2})\s*([AaPp][Mm])?')
        .firstMatch(cutoff);
    if (m == null) return false;
    var h = int.parse(m[1]!);
    final ap = m[3]?.toLowerCase();
    if (ap == 'pm' && h < 12) h += 12;
    if (ap == 'am' && h == 12) h = 0;
    final cut = h * 60 + int.parse(m[2]!);
    final t = DateTime.now().toUtc().add(const Duration(hours: 6)); // Dhaka
    return t.hour * 60 + t.minute > cut;
  }

  void _checkCutoff() {
    if (mealsLocked) {
      throw StateError(
          'Meal changes are closed after the cutoff time. They reopen at 12:00 AM.');
    }
  }

  // ───────────── writes ─────────────

  DocumentReference<Map<String, dynamic>> _monthRef(String messId, String key) =>
      _db.collection('messes').doc(messId).collection('months').doc(key);

  /// A new calendar month has no document yet. The first admin / manager who
  /// opens the app creates it (never overwrites an existing one).
  Future<void> _ensureMonthDoc() async {
    final s = state;
    if (s == null || !_monthLoaded || _month.isNotEmpty) return;
    if (!s.iAmManager || _ensuredKey == '${s.messId}|${s.monthKey}') return;
    _ensuredKey = '${s.messId}|${s.monthKey}';
    try {
      final ref = _monthRef(s.messId, s.monthKey);
      if ((await ref.get()).exists) return;
      await ref.set(newMonthData(s.monthKey, UserService.nowIso(),
          carryOverApplied: false));
    } catch (e) {
      debugPrint('ensure month failed: $e');
      _ensuredKey = null;
    }
  }

  LiveMessState _need() {
    final s = state;
    if (s == null) throw StateError('You are not in a mess yet.');
    if (!s.monthDocExists) {
      throw StateError('This month is still being set up. Try again in a moment.');
    }
    return s;
  }

  static (double, String) _splitQty(String q) {
    final m = RegExp(r'^\s*([0-9]*\.?[0-9]+)\s*(.*)$').firstMatch(q);
    if (m == null) return (0, q.trim());
    return (double.tryParse(m.group(1)!) ?? 0, (m.group(2) ?? '').trim());
  }

  /// Saves a bazar entry. Counts toward this month's total straight away
  /// unless the mess requires approval (then it waits as "pending").
  /// The month's cached total_bazar_cost / meal_rate are updated in the SAME
  /// transaction, exactly as the Security Rules demand.
  Future<void> addExpense({
    required DateTime date,
    required List<String> buyerUids,
    required List<LiveLine> lines,
  }) async {
    final s = _need();
    final d = DateTime(date.year, date.month, date.day);
    final today = DateTime.now();
    if (DateTime(d.year, d.month).isBefore(s.firstMonth)) {
      throw ArgumentError('This mess did not exist in that month.');
    }
    if (d.isAfter(DateTime(today.year, today.month, today.day))) {
      throw ArgumentError('Bazar date cannot be in the future.');
    }
    if (lines.isEmpty) throw ArgumentError('Add at least one item.');

    final amount = lines.fold<int>(0, (a, l) => a + l.price);
    final approved = !(s.requireApproval && !s.iAmManager);
    final base = _monthRef(s.messId, liveMonthKey(d));
    final ref = base.collection('expenses').doc();
    final now = UserService.nowIso();

    await _db.runTransaction((tx) async {
      var total = 0.0;
      var meals = 0.0;
      if (approved) {
        final m = (await tx.get(base)).data() ?? const {};
        total = _n(m['total_bazar_cost']);
        meals = _n(m['total_mess_meals']);
      }
      tx.set(ref, {
        'expense_id': ref.id,
        'entry_mode': 'itemized',
        'items': [
          for (final l in lines)
                () {
              final q = _splitQty(l.qty);
              return {
                'item_key': null,
                'variety_key': null,
                'display_name': l.name,
                'quantity': q.$1,
                'unit': q.$2,
                'price': l.price.toDouble(),
              };
            }(),
        ],
        'amount': amount.toDouble(),
        'buyer_ids': buyerUids,
        'buyer_names': [for (final u in buyerUids) s.nameOf(u)],
        'date': liveDateId(d),
        'timestamp': now,
        'status': approved ? 'approved' : 'pending',
        'is_verified': false,
        'created_by': s.myUid,
        'is_deleted': false,
      });
      if (approved) {
        final nb = total + amount;
        final rate =
        meals > 0 ? double.parse((nb / meals).toStringAsFixed(2)) : 0.0;
        tx.update(base, {'total_bazar_cost': nb, 'meal_rate': rate});
      }
    });
  }

  /// Permanent plan ("Always"): users' meal_preference on my member document.
  /// Blocked for members after the daily cutoff.
  Future<void> setMealPreference(String slot, bool value) async {
    final s = state;
    if (s == null) throw StateError('You are not in a mess yet.');
    _checkCutoff();
    await _db
        .collection('messes')
        .doc(s.messId)
        .collection('members')
        .doc(s.myUid)
        .update({'meal_preference.$slot': value});
  }

  /// One-day plan ("Today only") and guests, written together so the day's
  /// meal total (my meals + my guests) is always consistent. The month's
  /// cached total_mess_meals / meal_rate move by the same amount in the same
  /// transaction (Security Rules require them to agree).
  /// Blocked for members after the daily cutoff.
  Future<void> setToday({
    Map<String, bool>? mine,
    Map<String, int>? guests,
  }) async {
    final s = _need();
    _checkCutoff();
    final mess = _mess;
    if (mess == null) throw StateError('You are not in a mess yet.');
    final base = _monthRef(s.messId, s.monthKey);
    final id = s.todayId;
    final slotsRaw = mess['meal_slots'];

    final mineNow = {
      for (final k in const ['breakfast', 'lunch', 'dinner'])
        k: (mine ?? {})[k] ?? s.myMealToday(k),
    };
    final guestsNow = {
      for (final k in const ['breakfast', 'lunch', 'dinner'])
        k: (guests ?? {})[k] ?? (s.todayGuests[k] ?? 0).round(),
    };
    double mealsOf(String k) =>
        (s.slots[k] ?? false) && mineNow[k]! ? 1.0 : 0.0;
    final guestTotal = [
      for (final k in const ['breakfast', 'lunch', 'dinner'])
        if (s.slots[k] ?? false) guestsNow[k]!,
    ].fold<int>(0, (a, b) => a + b);
    final own = ['breakfast', 'lunch', 'dinner']
        .fold<double>(0, (a, k) => a + mealsOf(k));

    final entry = {
      'breakfast': mealsOf('breakfast'),
      'lunch': mealsOf('lunch'),
      'dinner': mealsOf('dinner'),
      'guest': guestTotal.toDouble(),
      'total': own + guestTotal,
      'source': 'member_change',
    };

    final mealsRef = base.collection('meals').doc(id);
    await _db.runTransaction((tx) async {
      final monthSnap = await tx.get(base);
      final daySnap = await tx.get(mealsRef);
      final month = monthSnap.data() ?? const {};

      var oldTotal = 0.0;
      final mm = daySnap.data()?['member_meals'];
      if (mm is Map && mm[s.myUid] is Map) {
        oldTotal = _n((mm[s.myUid] as Map)['total']);
      }
      final delta = (own + guestTotal) - oldTotal;

      if (daySnap.exists) {
        tx.update(mealsRef, {'member_meals.${s.myUid}': entry});
      } else {
        tx.set(mealsRef, {
          'date': id,
          'is_locked': false,
          'status': 'open',
          // must equal the mess's meal_slots exactly (Security Rules)
          'slots_snapshot': slotsRaw,
          'member_meals': {s.myUid: entry},
        });
      }
      if (guests != null) {
        tx.set(
          base.collection('guest_meals').doc(id),
          {
            'date': id,
            'by_user': {
              s.myUid: {
                for (final k in const ['breakfast', 'lunch', 'dinner'])
                  k: (s.slots[k] ?? false) ? guestsNow[k]!.toDouble() : 0.0,
              },
            },
          },
          SetOptions(merge: true),
        );
      }
      if (delta != 0) {
        final bazar = _n(month['total_bazar_cost']);
        final newMeals =
        (_n(month['total_mess_meals']) + delta).clamp(0.0, double.infinity);
        final rate = newMeals > 0
            ? double.parse((bazar / newMeals).toStringAsFixed(2))
            : 0.0;
        tx.update(base, {'total_mess_meals': newMeals, 'meal_rate': rate});
      }
    });
  }

  /// Bazar entries of a PAST month (read once; only months the mess existed).
  Future<List<LiveExpense>> loadPastExpenses(DateTime month) async {
    final s = state;
    if (s == null || !s.monthIsInRange(month)) return const [];
    Query<Map<String, dynamic>> q =
    _monthRef(s.messId, liveMonthKey(month)).collection('expenses');
    if (!s.iAmManager) q = q.where('status', isEqualTo: 'approved');
    final snap = await q.get();
    final out = <LiveExpense>[];
    for (final d in snap.docs) {
      final e = d.data();
      if (e['is_deleted'] == true) continue;
      final dt = DateTime.tryParse(_s(e['date'])) ?? month;
      final lines = <LiveLine>[];
      for (final it in (e['items'] as List? ?? const [])) {
        if (it is! Map) continue;
        final q = _n(it['quantity']);
        lines.add(LiveLine(
          _s(it['display_name']),
          q == 0 ? '' : '${q % 1 == 0 ? q.toInt() : q} ${_s(it['unit'])}'.trim(),
          _r(_n(it['price'])),
        ));
      }
      out.add(LiveExpense(
        id: d.id,
        date: DateTime(dt.year, dt.month, dt.day),
        amount: _r(_n(e['amount'])),
        buyerIds: [for (final b in (e['buyer_ids'] as List? ?? const [])) '$b'],
        buyerNames: [
          for (final b in (e['buyer_names'] as List? ?? const [])) '$b'
        ],
        status: _s(e['status']).isEmpty ? 'approved' : _s(e['status']),
        createdBy: _s(e['created_by']),
        lines: lines,
      ));
    }
    out.sort((a, b) => b.date.compareTo(a.date));
    return out;
  }

  // ───────────── archive ─────────────

  /// Locked months from the month the mess was created up to LAST month.
  /// A mess created this month therefore returns an empty list.
  Future<List<LiveClosedMonth>> loadClosedMonths() async {
    final s = state;
    if (s == null) return const [];
    final snap = await _db
        .collection('messes')
        .doc(s.messId)
        .collection('months')
        .where('status', isEqualTo: 'locked')
        .get();

    final out = <LiveClosedMonth>[];
    for (final d in snap.docs) {
      final parts = d.id.split('_'); // MM_YYYY
      if (parts.length != 2) continue;
      final mo = int.tryParse(parts[0]);
      final yr = int.tryParse(parts[1]);
      if (mo == null || yr == null) continue;
      final month = DateTime(yr, mo);
      if (month.isBefore(s.firstMonth) || !month.isBefore(s.monthStart)) {
        continue; // before the mess existed, or not a past month
      }
      final data = d.data();

      var credit = 0, overdue = 0, dueTotal = 0;
      try {
        final ledger = await d.reference.collection('member_ledger').get();
        for (final l in ledger.docs) {
          final bal = _n(l.data()['closing_balance']);
          if (bal > 0) {
            credit++;
          } else if (bal < 0) {
            overdue++;
            dueTotal += _r(-bal);
          }
        }
      } catch (_) {}

      out.add(LiveClosedMonth(
        monthKey: d.id,
        month: month,
        mealRate: _n(data['meal_rate']),
        meals: _n(data['total_mess_meals']),
        bazar: _r(_n(data['total_bazar_cost'])),
        deposit: _r(_n(data['total_deposit'])),
        dueTotal: dueTotal,
        creditCount: credit,
        overdueCount: overdue,
      ));
    }
    out.sort((a, b) => b.month.compareTo(a.month));
    return out;
  }
}