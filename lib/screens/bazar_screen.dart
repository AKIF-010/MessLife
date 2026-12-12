// File: lib/screens/bazar_screen.dart
import 'dart:async';
import 'dart:ui' show PathMetric;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/live_mess.dart';
import '../services/user_service.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

String _bn(Object v) => v
    .toString()
    .split('')
    .map((c) {
  final d = int.tryParse(c);
  return d == null ? c : _bnDigits[d];
})
    .join();

const _monthsBn = [
  'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
  'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
];
const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _monthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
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

String _two(int n) => n.toString().padLeft(2, '0');
String _dayMon(DateTime d) => '${_two(d.day)} ${_monthsShort[d.month - 1]}';
String _longDate(DateTime d) =>
    '${d.day} ${_monthsFull[d.month - 1]} ${d.year}';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _dateStr(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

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

const _solid = <String, Color>{
  'Akif': Color(0xFF7C3AED),
  'Rakib': Color(0xFF0E96A6),
  'Sumon': Color(0xFF14784F),
  'Solikath': Color(0xFF8E24AA),
  'Sourov': Color(0xFFE85D04),
  'Saiful': Color(0xFF1B5E20),
  'Mushfiq': Color(0xFFB4560A),
  'Maruf': Color(0xFF37474F),
};

String _first(String full) {
  final t = full.trim();
  return t.isEmpty ? '' : t.split(RegExp(r'\s+')).first;
}

(Color, Color) _pastelFor(String name) {
  final f = _first(name);
  return _pastel[f] ??
      _pastelFallback[f.codeUnits.fold<int>(0, (a, b) => a + b) %
          _pastelFallback.length];
}

Color _solidFor(String name) {
  final f = _first(name);
  return _solid[f] ?? _pastelFor(f).$2;
}

String _initial(String name) {
  final t = name.trim();
  return t.isEmpty ? '?' : t.characters.first.toUpperCase();
}

// ───────── Model ─────────

class _ShopItem {
  _ShopItem(this.id, this.name, this.addedBy, {this.bought = false});
  final String id;
  final String name;
  final String addedBy;
  bool bought;
}

class _Line {
  const _Line(this.name, this.qty, this.price);
  final String name;
  final String qty;
  final int price;
}

class _Entry {
  _Entry({required this.date, required this.members, required this.lines});
  final DateTime date;
  final List<String> members; // full names
  final List<_Line> lines;
  int get total => lines.fold(0, (s, l) => s + l.price);
}

/// Real, active members of this mess (live) — the admin first.
List<String> get _allMembers =>
    LiveMess.instance.state?.members.map((m) => m.name).toList() ??
        const <String>[];

// ───────── Screen ─────────

class BazarScreen extends StatefulWidget {
  const BazarScreen({super.key});

  @override
  State<BazarScreen> createState() => _BazarScreenState();
}

class _BazarScreenState extends State<BazarScreen> {
  int _tab = 0; // 0 = Bazar, 1 = Routine
  String _me = 'You';

  String? _boundMess;
  String? _boundDay;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _messSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _listSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _dutySub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _pastSub;
  String? _pastKey;

  String _messName = '';
  List<Map<String, dynamic>> _listDocs = const [];
  List<Map<String, dynamic>> _dutyDocs = const [];
  List<_Entry> _pastEntries = const [];

  static const _weekdayNames = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday',
    'Friday', 'Saturday', 'Sunday',
  ];
  // plan: 0 = Sunday .. 6 = Saturday
  static const _weekdayIdx = {
    'Sunday': 0, 'Monday': 1, 'Tuesday': 2, 'Wednesday': 3,
    'Thursday': 4, 'Friday': 5, 'Saturday': 6,
  };

  String get _todayName => _weekdayNames[DateTime.now().weekday - 1];

  late DateTime _viewMonth =
  DateTime(DateTime.now().year, DateTime.now().month);
  final Set<int> _expanded = {};

  LiveMessState? get _live => LiveMess.instance.state;

  DocumentReference<Map<String, dynamic>>? get _messRef {
    final live = _live;
    if (live == null) return null;
    return FirebaseFirestore.instance.collection('messes').doc(live.messId);
  }

  @override
  void initState() {
    super.initState();
    LiveMess.instance.addListener(_onLive);
    LiveMess.instance.start();
    _loadMe();
    _syncBindings();
  }

  void _onLive() {
    _syncBindings();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    LiveMess.instance.removeListener(_onLive);
    _messSub?.cancel();
    _listSub?.cancel();
    _dutySub?.cancel();
    _pastSub?.cancel();
    super.dispose();
  }

  Future<void> _loadMe() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    var name = _first(user.displayName ?? '');
    try {
      final d = await UserService.instance.getUser(user.uid);
      final f = (d?['first_name'] as String?)?.trim() ?? '';
      if (f.isNotEmpty) name = f;
    } catch (_) {}
    if (name.isNotEmpty && mounted) setState(() => _me = name);
  }

  // ── realtime bindings ──

  void _syncBindings() {
    final live = _live;
    final ref = _messRef;
    if (live == null || ref == null) return;
    final day = _dateStr(DateTime.now());
    final messChanged = _boundMess != live.messId;
    if (!messChanged && _boundDay == day) return;
    _boundMess = live.messId;
    _boundDay = day;

    // today's shopping list (day change hole auto rebind => purono bought clear)
    _listSub?.cancel();
    _listSub = ref
        .collection('bazar_checklist')
        .where('target_date', isEqualTo: day)
        .snapshots()
        .listen((s) {
      if (!mounted) return;
      setState(() => _listDocs = [
        for (final d in s.docs) {...d.data(), '_id': d.id},
      ]);
    }, onError: (_) {});

    if (!messChanged) return;

    _messSub?.cancel();
    _messSub = ref.snapshots().listen((s) {
      final n = (s.data()?['mess_name'] as String?)?.trim() ?? '';
      if (mounted && n != _messName) setState(() => _messName = n);
    }, onError: (_) {});

    _dutySub?.cancel();
    _dutySub = ref
        .collection('bazar_duties')
        .where('active', isEqualTo: true)
        .snapshots()
        .listen((s) {
      if (!mounted) return;
      setState(() => _dutyDocs = [for (final d in s.docs) d.data()]);
    }, onError: (_) {});

    _pastSub?.cancel();
    _pastKey = null;
    _pastEntries = const [];
    _loadPast(_viewMonth);
  }

  String _nameOfUid(String uid) {
    final live = _live;
    if (live == null) return '';
    for (final m in live.members) {
      if (m.uid == uid) return m.name;
    }
    return '';
  }

  // ── derived data ──

  List<_ShopItem> get _list {
    final docs = [..._listDocs]..sort((a, b) =>
        ((b['sort_order'] as num?) ?? 0)
            .compareTo((a['sort_order'] as num?) ?? 0));
    return [
      for (final d in docs)
        _ShopItem(
          d['_id'] as String,
          '${d['text'] ?? ''}',
              () {
            final n = _nameOfUid('${d['added_by'] ?? ''}');
            return n.isEmpty ? _me : n;
          }(),
          bought: d['checked'] == true,
        ),
    ];
  }

  int get _left => _list.where((i) => !i.bought).length;

  List<String> _dutyNames(List ids) => [
    for (final id in ids)
      if (_nameOfUid('$id').isNotEmpty) _nameOfUid('$id'),
  ];

  List<String> _dutyFor(DateTime day) {
    final ds = _dateStr(day);
    final wd = day.weekday % 7;
    List? over;
    List? weekly;
    for (final d in _dutyDocs) {
      if (d['active'] == false) continue;
      if (d['schedule_type'] == 'date_override' && d['date'] == ds) {
        over = d['member_ids'] as List?;
      } else if (d['schedule_type'] == 'weekly' &&
          (d['weekday'] as num?)?.toInt() == wd) {
        weekly = d['member_ids'] as List?;
      }
    }
    return _dutyNames(over ?? weekly ?? const []);
  }

  Map<String, List<String>> get _routineMap => {
    for (final e in _weekdayIdx.entries)
      e.key: _dutyNames([
        for (final d in _dutyDocs)
          if (d['active'] != false &&
              d['schedule_type'] == 'weekly' &&
              (d['weekday'] as num?)?.toInt() == e.value)
            ...((d['member_ids'] as List?) ?? const []),
      ]),
  };

  /// Months the pager can show: creation month .. current month.
  List<DateTime> get _months {
    final live = _live;
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    final first = live?.firstMonth ?? current;
    final out = <DateTime>[];
    var m = first;
    while (!m.isAfter(current)) {
      out.add(m);
      m = DateTime(m.year, m.month + 1);
    }
    return out.isEmpty ? [current] : out;
  }

  _Entry _toEntry(LiveExpense e) => _Entry(
    date: e.date,
    members: e.buyerNames,
    lines: e.lines.isEmpty
        ? [_Line('Bazar', '', e.amount)]
        : [for (final l in e.lines) _Line(l.name, l.qty, l.price)],
  );

  static String _qtyOf(Map i) {
    final q = i['qty'];
    if (q != null && '$q'.isNotEmpty) return '$q';
    final n = i['quantity'];
    if (n == null) return '';
    final u = '${i['unit'] ?? ''}';
    final ns = n is num && n % 1 == 0 ? '${n.toInt()}' : '$n';
    return '$ns $u'.trim();
  }

  _Entry? _entryFromDoc(Map<String, dynamic> d) {
    if (d['is_deleted'] == true) return null;
    final date = DateTime.tryParse('${d['date'] ?? ''}');
    if (date == null) return null;
    final amount = (d['amount'] as num?)?.round() ?? 0;
    final lines = [
      for (final i in (d['items'] as List?) ?? const [])
        if (i is Map)
          _Line(
            '${i['display_name'] ?? i['name'] ?? 'Bazar'}',
            _qtyOf(i),
            (i['price'] as num?)?.round() ?? 0,
          ),
    ];
    return _Entry(
      date: DateTime(date.year, date.month, date.day),
      members: [for (final n in (d['buyer_names'] as List?) ?? const []) '$n'],
      lines: lines.isEmpty ? [_Line('Bazar', '', amount)] : lines,
    );
  }

  List<_Entry> get _monthEntries {
    final live = _live;
    if (live == null) return const [];
    final isCurrent = _viewMonth.year == live.monthStart.year &&
        _viewMonth.month == live.monthStart.month;
    final source = isCurrent
        ? [
      for (final e in live.expenses)
        if (e.status == 'approved') _toEntry(e),
    ]
        : [..._pastEntries];
    source.sort((a, b) => b.date.compareTo(a.date));
    return source;
  }

  void _loadPast(DateTime month) {
    final live = _live;
    if (live == null) return;
    final isCurrent = month.year == live.monthStart.year &&
        month.month == live.monthStart.month;
    if (isCurrent) {
      _pastSub?.cancel();
      _pastSub = null;
      _pastKey = null;
      _pastEntries = const [];
      return;
    }
    final key = liveMonthKey(month);
    if (_pastKey == key) return;
    _pastSub?.cancel();
    _pastKey = key;
    _pastEntries = const [];
    _pastSub = FirebaseFirestore.instance
        .collection('messes')
        .doc(live.messId)
        .collection('months')
        .doc(key)
        .collection('expenses')
        .where('status', isEqualTo: 'approved')
        .snapshots()
        .listen((s) {
      if (!mounted || _pastKey != key) return;
      final list = <_Entry>[];
      for (final d in s.docs) {
        final e = _entryFromDoc(d.data());
        if (e != null) list.add(e);
      }
      setState(() => _pastEntries = list);
    }, onError: (_) {});
  }

  // ── actions ──

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _toggle(_ShopItem item) async {
    final ref = _messRef;
    final uid = AuthService.instance.currentUser?.uid;
    if (ref == null || uid == null) return;
    final now = DateTime.now().toUtc().toIso8601String();
    final next = !item.bought;
    try {
      await ref.collection('bazar_checklist').doc(item.id).update({
        'checked': next,
        'checked_at': next ? now : null,
        'checked_by': next ? uid : null,
        'updated_at': now,
      });
    } catch (e) {
      _toast("Couldn't update: $e");
    }
  }

  Future<void> _addListItem() async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddItemSheet(),
    );
    final ref = _messRef;
    final uid = AuthService.instance.currentUser?.uid;
    if (name == null || name.trim().isEmpty || ref == null || uid == null) {
      return;
    }
    final nowDt = DateTime.now();
    final now = nowDt.toUtc().toIso8601String();
    try {
      await ref.collection('bazar_checklist').add({
        'text': name.trim(),
        'added_by': uid,
        'assigned_to': <String>[],
        'checked': false,
        'target_date': _dateStr(nowDt),
        'sort_order': nowDt.millisecondsSinceEpoch.toDouble(),
        'created_at': now,
        'updated_at': now,
      });
    } catch (e) {
      _toast("Couldn't add: $e");
    }
  }

  Future<void> _editDuty(String day) async {
    final live = _live;
    final ref = _messRef;
    if (live == null || ref == null || !live.iAmManager) return;
    final wd = _weekdayIdx[day]!;
    final initial = _routineMap[day] ?? const <String>[];
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DutySheet(day: day, initial: initial),
    );
    if (picked == null) return;
    final uids = <String>[
      for (final n in picked)
        for (final m in live.members)
          if (m.name == n) m.uid,
    ];
    final now = DateTime.now().toUtc().toIso8601String();
    try {
      await ref.collection('bazar_duties').doc('weekly_$wd').set({
        'schedule_type': 'weekly',
        'weekday': wd.toDouble(),
        'member_ids': uids,
        'active': true,
        'created_at': now,
        'updated_at': now,
      }, SetOptions(merge: true));
    } catch (e) {
      _toast("Couldn't save: $e");
    }
  }

  Future<void> _addEntry() async {
    final entry = await showModalBottomSheet<_Entry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => const _AddEntrySheet(),
    );
    if (entry == null || !mounted) return;
    final live = _live;
    if (live == null) return;
    final uids = <String>[
      for (final n in entry.members)
        for (final m in live.members)
          if (m.name == n) m.uid,
    ];
    try {
      await LiveMess.instance.addExpense(
        date: entry.date,
        buyerUids: uids,
        lines: [for (final l in entry.lines) LiveLine(l.name, l.qty, l.price)],
      );
      if (!mounted) return;
      setState(() {
        _viewMonth = DateTime(entry.date.year, entry.date.month);
        _expanded.clear();
      });
      _loadPast(_viewMonth);
      final pending = live.requireApproval && !live.iAmManager;
      _toast(
          pending ? 'অনুমোদনের জন্য পাঠানো হয়েছে' : 'বাজার এন্ট্রি সেভ হয়েছে');
    } catch (e) {
      _toast("Couldn't save: ${e is ArgumentError ? e.message : e}");
    }
  }

  void _shiftMonth(int delta) {
    final months = _months;
    final i = months.indexOf(_viewMonth);
    final next = i + delta;
    if (i < 0 || next < 0 || next >= months.length) return;
    setState(() {
      _viewMonth = months[next];
      _expanded.clear();
    });
    _loadPast(_viewMonth);
  }

  void _onNav(int index) {
    switch (index) {
      case 0:
        Navigator.of(context).pop();
      case 1:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const DailyScreen()),
        );
      case 2:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const RequestsScreen()),
        );
      case 3:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ChatsScreen()),
        );
      default:
        break; // already here
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = _live;
    return Scaffold(
      backgroundColor: MessLifeColors.background,
      body: Column(
        children: [
          _Header(
            tab: _tab,
            onTab: (i) => setState(() => _tab = i),
            messName: _messName,
            isManager: live?.iAmManager ?? false,
          ),
          Expanded(
            child: _tab == 0
                ? _bazarTab()
                : _RoutineTab(
              routine: _routineMap,
              today: _todayName,
              canEdit: live?.iAmManager ?? false,
              onEdit: _editDuty,
            ),
          ),
          DashboardBottomNavigation(selectedIndex: 4, onSelected: _onNav),
        ],
      ),
    );
  }

  Widget _bazarTab() {
    final entries = _monthEntries;
    final monthTotal = entries.fold<int>(0, (s, e) => s + e.total);
    final now = DateTime.now();
    final isThisMonth =
        _viewMonth.year == now.year && _viewMonth.month == now.month;
    final months = _months;
    final mi = months.indexOf(_viewMonth);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        _ShoppingListCard(
          items: _list,
          left: _left,
          duty: _dutyFor(now),
          onToggle: _toggle,
          onAdd: _addListItem,
        ),
        const SizedBox(height: 14),
        _BigAddButton(onTap: _addEntry),
        const SizedBox(height: 18),

        // ── member summary ──
        Row(
          children: [
            const Expanded(
              child: Text(
                'সদস্য বাজার সারসংক্ষেপ',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: MessLifeColors.textSecondary,
                ),
              ),
            ),
            _MonthPager(
              label: isThisMonth
                  ? 'এই মাস'
                  : '${_monthsBn[_viewMonth.month - 1]} ${_bn(_viewMonth.year)}',
              canPrev: mi > 0,
              canNext: mi >= 0 && mi < months.length - 1,
              onPrev: () => _shiftMonth(-1),
              onNext: () => _shiftMonth(1),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _SummaryCard(entries: entries),
        const SizedBox(height: 18),

        // ── log ──
        Row(
          children: [
            const Expanded(
              child: Text(
                'বাজার লগ',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: MessLifeColors.textSecondary,
                ),
              ),
            ),
            Text(
              'মোট ${_taka(monthTotal)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _LogCard(
          month: _viewMonth,
          entries: entries,
          expanded: _expanded,
          onToggle: (i) => setState(
                () => _expanded.contains(i)
                ? _expanded.remove(i)
                : _expanded.add(i),
          ),
        ),
        const SizedBox(height: 14),
        _BottomStats(days: entries.length, total: monthTotal),
      ],
    );
  }
}

// ───────── Header ─────────

class _Header extends StatelessWidget {
  const _Header({
    required this.tab,
    required this.onTab,
    required this.messName,
    required this.isManager,
  });
  final int tab;
  final ValueChanged<int> onTab;
  final String messName;
  final bool isManager;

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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          messName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9DB8BD),
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'বাজার / Shopping',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isManager)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5C542).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFF5C542).withValues(alpha: 0.6),
                        ),
                      ),
                      child: const Text(
                        'Manager',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFF5C542),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Row(
                  children: [
                    _SegTab(
                      label: '🛒 Bazar',
                      selected: tab == 0,
                      onTap: () => onTab(0),
                    ),
                    _SegTab(
                      label: '📋 Routine',
                      selected: tab == 1,
                      onTap: () => onTab(1),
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
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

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
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: selected
                  ? MessLifeColors.textPrimary
                  : const Color(0xFFC3D6D8),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────── Routine tab ─────────

class _RoutineTab extends StatelessWidget {
  const _RoutineTab({
    required this.routine,
    required this.today,
    required this.canEdit,
    required this.onEdit,
  });

  final Map<String, List<String>> routine;
  final String today;
  final bool canEdit;
  final ValueChanged<String> onEdit;

  static const _days = [
    'Saturday', 'Sunday', 'Monday', 'Tuesday',
    'Wednesday', 'Thursday', 'Friday',
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: MessLifeColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x140A2B35),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: MessLifeColors.headerGradient,
                ),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'সাপ্তাহিক বাজার রুটিন',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (canEdit)
                      const Text(
                        'tap to edit',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFB7D3D6),
                        ),
                      ),
                  ],
                ),
              ),
              for (var i = 0; i < _days.length; i++)
                InkWell(
                  onTap: canEdit ? () => onEdit(_days[i]) : null,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      color: _days[i] == today
                          ? MessLifeColors.mintTint
                          : Colors.white,
                      border: i == 0
                          ? null
                          : const Border(
                        top: BorderSide(color: MessLifeColors.paleGreen),
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 96,
                          child: Text(
                            _days[i],
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: _days[i] == today
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: MessLifeColors.textSecondary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final n
                              in routine[_days[i]] ?? const <String>[])
                                _NameChip(name: n),
                              if ((routine[_days[i]] ?? const <String>[])
                                  .isEmpty)
                                const Text(
                                  '—',
                                  style: TextStyle(
                                    color: MessLifeColors.textSecondary,
                                  ),
                                ),
                            ],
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
    );
  }
}

class _NameChip extends StatelessWidget {
  const _NameChip({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final p = _pastelFor(name);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: p.$1,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _first(name),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: p.$2,
        ),
      ),
    );
  }
}

class _DutySheet extends StatefulWidget {
  const _DutySheet({required this.day, required this.initial});
  final String day;
  final List<String> initial;

  @override
  State<_DutySheet> createState() => _DutySheetState();
}

class _DutySheetState extends State<_DutySheet> {
  late final Set<String> _picked = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: '${widget.day} duty',
      child: Column(
        children: [
          for (final m in _allMembers)
            InkWell(
              onTap: () => setState(() {
                _picked.contains(m) ? _picked.remove(m) : _picked.add(m);
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    _SquareAvatar(name: m, size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        m,
                        style: const TextStyle(
                          fontSize: 14.5,
                          color: MessLifeColors.textPrimary,
                        ),
                      ),
                    ),
                    if (_picked.contains(m))
                      const Icon(Icons.check_circle_rounded,
                          color: MessLifeColors.primary, size: 22),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context)
                  .pop(_allMembers.where(_picked.contains).toList()),
              style: ElevatedButton.styleFrom(
                backgroundColor: MessLifeColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Save',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Today's shopping list ─────────

class _ShoppingListCard extends StatelessWidget {
  const _ShoppingListCard({
    required this.items,
    required this.left,
    required this.duty,
    required this.onToggle,
    required this.onAdd,
  });

  final List<_ShopItem> items;
  final int left;
  final List<String> duty;
  final ValueChanged<_ShopItem> onToggle;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final todo = items.where((i) => !i.bought).toList();
    final done = items.where((i) => i.bought).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A2B35),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            decoration: const BoxDecoration(
              gradient: MessLifeColors.headerGradient,
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "TODAY'S",
                        style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF9DB8BD),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '🛒 Bazar List',
                        style: TextStyle(
                          fontSize: 19,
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
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    '$left left',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onAdd,
                    child: const SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(Icons.add_rounded,
                          color: Colors.white, size: 22),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            color: MessLifeColors.paleGreen,
            padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
            child: Row(
              children: [
                const Icon(Icons.shopping_basket_outlined,
                    size: 17, color: MessLifeColors.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Bazar duty today',
                    style: TextStyle(
                      fontSize: 13,
                      color: MessLifeColors.textSecondary,
                    ),
                  ),
                ),
                if (duty.isEmpty)
                  const Text(
                    '—',
                    style: TextStyle(color: MessLifeColors.textSecondary),
                  )
                else
                  Flexible(
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final n in duty)
                          Container(
                            padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: MessLifeColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _CircleAvatar(name: n, size: 24),
                                const SizedBox(width: 6),
                                Text(
                                  _first(n),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: MessLifeColors.textPrimary,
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
          const Divider(height: 1, color: MessLifeColors.border),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No items yet. Tap + to add one.',
                style: TextStyle(color: MessLifeColors.textSecondary),
              ),
            ),
          for (var i = 0; i < todo.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, color: MessLifeColors.paleGreen),
            _ItemRow(item: todo[i], onTap: () => onToggle(todo[i])),
          ],
          if (done.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Expanded(child: Divider(color: MessLifeColors.border)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'BOUGHT · clears tomorrow',
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 0.4,
                        fontWeight: FontWeight.w700,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: MessLifeColors.border)),
                ],
              ),
            ),
            for (final d in done) _ItemRow(item: d, onTap: () => onToggle(d)),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.onTap});
  final _ShopItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = item.bought;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: done ? const Color(0xFF7FC4A5) : Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: done
                      ? const Color(0xFF7FC4A5)
                      : const Color(0xFFB7DCCB),
                  width: 1.6,
                ),
              ),
              child: done
                  ? const Icon(Icons.check_rounded,
                  size: 18, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Opacity(
                opacity: done ? 0.45 : 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: MessLifeColors.textPrimary,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'added by ${item.addedBy}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Opacity(
              opacity: done ? 0.5 : 1,
              child: _CircleAvatar(name: item.addedBy, size: 32),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleAvatar extends StatelessWidget {
  const _CircleAvatar({required this.name, required this.size});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _solidFor(name),
        shape: BoxShape.circle,
      ),
      child: Text(
        _initial(name),
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _SquareAvatar extends StatelessWidget {
  const _SquareAvatar({required this.name, this.size = 26});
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
        borderRadius: BorderRadius.circular(size * 0.32),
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

class _BigAddButton extends StatelessWidget {
  const _BigAddButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(18),
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: MessLifeColors.headerGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x330A2B35),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: const SizedBox(
            height: 54,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, color: Colors.white, size: 22),
                SizedBox(width: 8),
                Text(
                  'বাজার এন্ট্রি যোগ করো',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────── Summary ─────────

class _MonthPager extends StatelessWidget {
  const _MonthPager({
    required this.label,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
  });

  final String label;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData i, bool on, VoidCallback f) => GestureDetector(
      onTap: on ? f : null,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(
          i,
          size: 18,
          color: on ? MessLifeColors.textSecondary : MessLifeColors.border,
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        arrow(Icons.chevron_left_rounded, canPrev, onPrev),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: MessLifeColors.textSecondary,
          ),
        ),
        arrow(Icons.chevron_right_rounded, canNext, onNext),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.entries});
  final List<_Entry> entries;

  @override
  Widget build(BuildContext context) {
    final totalAll = entries.fold<int>(0, (s, e) => s + e.total);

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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: const Row(
              children: [
                Expanded(flex: 34, child: _TH('নাম')),
                Expanded(flex: 26, child: _TH('শেষ বাজার', right: true)),
                Expanded(flex: 14, child: _TH('দিন', center: true)),
                Expanded(flex: 26, child: _TH('মোট টাকা', right: true)),
              ],
            ),
          ),
          for (final m in _allMembers) _summaryRow(m),
          Container(
            color: MessLifeColors.navy,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                const Expanded(
                  flex: 60,
                  child: Text(
                    'মোট',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF9DB8BD),
                    ),
                  ),
                ),
                Expanded(
                  flex: 14,
                  child: Text(
                    '${entries.length}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                Expanded(
                  flex: 26,
                  child: Text(
                    _taka(totalAll),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String member) {
    final mine = entries.where((e) => e.members.contains(member)).toList();
    final days = mine.length;
    DateTime? last;
    for (final e in mine) {
      if (last == null || e.date.isAfter(last)) last = e.date;
    }
    final total = mine.fold<int>(0, (s, e) => s + e.total);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: MessLifeColors.paleGreen)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 34,
            child: Row(
              children: [
                _SquareAvatar(name: member),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _first(member),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: MessLifeColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 26,
            child: Text(
              last == null ? '—' : _dayMon(last),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 12.5,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            flex: 14,
            child: Center(
              child: days == 0
                  ? const Text('0',
                  style: TextStyle(color: MessLifeColors.textSecondary))
                  : Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MessLifeColors.successBackground,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$days',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: MessLifeColors.success,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 26,
            child: Text(
              days == 0 ? '—' : _taka(total),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TH extends StatelessWidget {
  const _TH(this.text, {this.right = false, this.center = false});
  final String text;
  final bool right;
  final bool center;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: right
        ? TextAlign.right
        : center
        ? TextAlign.center
        : TextAlign.left,
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: Color(0xFF5E7B80),
    ),
  );
}

// ───────── Log ─────────

class _LogCard extends StatelessWidget {
  const _LogCard({
    required this.month,
    required this.entries,
    required this.expanded,
    required this.onToggle,
  });

  final DateTime month;
  final List<_Entry> entries;
  final Set<int> expanded;
  final ValueChanged<int> onToggle;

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
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: MessLifeColors.headerGradient,
            ),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'BAZAR LOG — ${_monthsBn[month.month - 1]} ${_bn(month.year)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      letterSpacing: 0.3,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                Text(
                  '${_bn(entries.length)} এন্ট্রি',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB7D3D6),
                  ),
                ),
              ],
            ),
          ),
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'এই মাসে কোনো এন্ট্রি নেই',
                style: TextStyle(color: MessLifeColors.textSecondary),
              ),
            ),
          for (var i = 0; i < entries.length; i++)
            _LogRow(
              entry: entries[i],
              open: expanded.contains(i),
              onTap: () => onToggle(i),
            ),
        ],
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.entry,
    required this.open,
    required this.onTap,
  });

  final _Entry entry;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final names = e.members.map(_first).join(', ');
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: MessLifeColors.paleGreen)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: Column(
                      children: [
                        Text(
                          _two(e.date.day),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: MessLifeColors.textPrimary,
                          ),
                        ),
                        Text(
                          _monthsShort[e.date.month - 1],
                          style: const TextStyle(
                            fontSize: 11,
                            color: MessLifeColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _Overlapped(names: e.members),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          names,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: MessLifeColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${_bn(e.lines.length)}টি পণ্য',
                          style: const TextStyle(
                            fontSize: 12,
                            color: MessLifeColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _taka(e.total),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: MessLifeColors.primary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: MessLifeColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 180),
            crossFadeState:
            open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Container(
              width: double.infinity,
              color: MessLifeColors.paleGreen,
              padding: const EdgeInsets.fromLTRB(60, 8, 16, 10),
              child: Column(
                children: [
                  for (final l in e.lines)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l.name,
                              style: const TextStyle(
                                fontSize: 13,
                                color: MessLifeColors.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            l.qty,
                            style: const TextStyle(
                              fontSize: 12,
                              color: MessLifeColors.textSecondary,
                            ),
                          ),
                          SizedBox(
                            width: 70,
                            child: Text(
                              _taka(l.price),
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: MessLifeColors.textPrimary,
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
        ],
      ),
    );
  }
}

class _Overlapped extends StatelessWidget {
  const _Overlapped({required this.names});
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final shown = names.take(3).toList();
    const size = 30.0;
    const step = 20.0;
    return SizedBox(
      width: shown.isEmpty ? size : size + step * (shown.length - 1),
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * step,
              child: _SquareAvatar(name: shown[i], size: size),
            ),
        ],
      ),
    );
  }
}

class _BottomStats extends StatelessWidget {
  const _BottomStats({required this.days, required this.total});
  final int days;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 2,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: MessLifeColors.paleGreen,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: MessLifeColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'মোট দিন',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '$days',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: MessLifeColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: MessLifeColors.headerGradient,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'মোট বাজার খরচ',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF9DB8BD)),
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _taka(total),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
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
        constraints: BoxConstraints(maxHeight: media.size.height * 0.92),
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
                          fontSize: 20,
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

InputDecoration _fieldDecoration(String hint, {bool compact = false}) {
  OutlineInputBorder b(Color c, [double w = 1.2]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(compact ? 10 : 16),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
      color: MessLifeColors.textSecondary,
      fontWeight: FontWeight.w400,
    ),
    isDense: true,
    filled: true,
    fillColor: const Color(0xFFF7FBFA),
    contentPadding: EdgeInsets.symmetric(
      horizontal: compact ? 10 : 16,
      vertical: compact ? 12 : 15,
    ),
    border: b(MessLifeColors.border),
    enabledBorder: b(MessLifeColors.border),
    focusedBorder: b(MessLifeColors.primary, 1.6),
  );
}

class _AddItemSheet extends StatefulWidget {
  const _AddItemSheet();

  @override
  State<_AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<_AddItemSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'তালিকায় পণ্য যোগ করো',
      child: Column(
        children: [
          TextField(
            controller: _ctrl,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (v) => Navigator.of(context).pop(v),
            decoration: _fieldDecoration('যেমন: চাল (Rice)'),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.of(context).pop(_ctrl.text),
              icon: const Icon(Icons.add_rounded),
              label: const Text('যোগ করো'),
              style: ElevatedButton.styleFrom(
                backgroundColor: MessLifeColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Add bazar entry sheet ─────────

class _ItemFields {
  final name = TextEditingController();
  final qty = TextEditingController();
  final price = TextEditingController();
  void dispose() {
    name.dispose();
    qty.dispose();
    price.dispose();
  }
}

class _AddEntrySheet extends StatefulWidget {
  const _AddEntrySheet();

  @override
  State<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<_AddEntrySheet> {
  DateTime _date = DateTime.now();
  final Set<String> _picked = {};
  bool _memberOpen = false;
  final List<_ItemFields> _rows = [_ItemFields()];

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  int get _total => _rows.fold(
    0,
        (s, r) => s + (int.tryParse(r.price.text.trim()) ?? 0),
  );

  bool get _valid =>
      _picked.isNotEmpty &&
          _rows.any((r) =>
          r.name.text.trim().isNotEmpty &&
              (int.tryParse(r.price.text.trim()) ?? 0) > 0);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate:
      LiveMess.instance.state?.firstMonth ?? DateTime(now.year, now.month),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (d != null) setState(() => _date = d);
  }

  void _addRow() => setState(() => _rows.add(_ItemFields()));

  void _removeRow(int i) {
    setState(() => _rows.removeAt(i).dispose());
  }

  void _save() {
    final lines = [
      for (final r in _rows)
        if (r.name.text.trim().isNotEmpty &&
            (int.tryParse(r.price.text.trim()) ?? 0) > 0)
          _Line(
            r.name.text.trim(),
            r.qty.text.trim(),
            int.parse(r.price.text.trim()),
          ),
    ];
    final members = _allMembers.where(_picked.contains).toList();
    Navigator.of(context).pop(
      _Entry(date: _date, members: members, lines: lines),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isToday = _sameDay(_date, DateTime.now());
    final pickedText =
    _allMembers.where(_picked.contains).map(_first).join(', ');

    return _SheetFrame(
      title: 'বাজার এন্ট্রি',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Label('তারিখ'),
          GestureDetector(
            onTap: _pickDate,
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              decoration: BoxDecoration(
                color: const Color(0xFFF7FBFA),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: MessLifeColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_outlined,
                      size: 17, color: MessLifeColors.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _longDate(_date),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: MessLifeColors.textPrimary,
                      ),
                    ),
                  ),
                  if (isToday)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: MessLifeColors.successBackground,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'আজকের',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: MessLifeColors.success,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _Label('সদস্য'),
          GestureDetector(
            onTap: () => setState(() => _memberOpen = !_memberOpen),
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              decoration: BoxDecoration(
                color: const Color(0xFFF7FBFA),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _memberOpen || _picked.isNotEmpty
                      ? MessLifeColors.primary
                      : MessLifeColors.border,
                  width: _memberOpen ? 1.6 : 1.2,
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.person_outline_rounded,
                      size: 18, color: MessLifeColors.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      pickedText.isEmpty ? 'সদস্য বেছে নাও...' : pickedText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: pickedText.isEmpty
                            ? FontWeight.w400
                            : FontWeight.w700,
                        color: pickedText.isEmpty
                            ? MessLifeColors.textSecondary
                            : MessLifeColors.textPrimary,
                      ),
                    ),
                  ),
                  Icon(
                    _memberOpen
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: MessLifeColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_memberOpen)
            Container(
              margin: const EdgeInsets.only(top: 8),
              constraints: const BoxConstraints(maxHeight: 250),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: MessLifeColors.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A0A2B35),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (var i = 0; i < _allMembers.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 1, color: MessLifeColors.paleGreen),
                    InkWell(
                      onTap: () => setState(() {
                        final m = _allMembers[i];
                        _picked.contains(m)
                            ? _picked.remove(m)
                            : _picked.add(m);
                      }),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            _SquareAvatar(name: _allMembers[i], size: 32),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _allMembers[i],
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  color: MessLifeColors.textPrimary,
                                ),
                              ),
                            ),
                            if (_picked.contains(_allMembers[i]))
                              const Icon(Icons.check_circle_rounded,
                                  color: MessLifeColors.primary, size: 22),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 16),
          const _Label('পণ্য তালিকা'),
          const Row(
            children: [
              Expanded(flex: 5, child: _MiniLabel('পণ্যের নাম')),
              SizedBox(width: 8),
              Expanded(flex: 3, child: _MiniLabel('পরিমাণ')),
              SizedBox(width: 8),
              Expanded(flex: 3, child: _MiniLabel('দাম (৳)')),
              SizedBox(width: 28),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < _rows.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: TextField(
                      controller: _rows[i].name,
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.next,
                      decoration:
                      _fieldDecoration('পণ্য ${i + 1}', compact: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _rows[i].qty,
                      textInputAction: TextInputAction.next,
                      decoration: _fieldDecoration('2 kg', compact: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _rows[i].price,
                      onChanged: (_) => setState(() {}),
                      keyboardType: TextInputType.number,
                      decoration: _fieldDecoration('0', compact: true),
                    ),
                  ),
                  SizedBox(
                    width: 28,
                    child: _rows.length > 1
                        ? IconButton(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded,
                          size: 18,
                          color: MessLifeColors.textSecondary),
                      onPressed: () => _removeRow(i),
                    )
                        : null,
                  ),
                ],
              ),
            ),
          GestureDetector(
            onTap: _addRow,
            child: CustomPaint(
              painter: _DashedRRectPainter(
                color: MessLifeColors.primary.withValues(alpha: 0.5),
              ),
              child: Container(
                height: 44,
                alignment: Alignment.center,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded,
                        size: 18, color: MessLifeColors.primary),
                    SizedBox(width: 6),
                    Text(
                      'আরো পণ্য যোগ করো',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: MessLifeColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_total > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'মোট',
                      style: TextStyle(
                        fontSize: 13,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    _taka(_total),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: MessLifeColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              onPressed: _valid ? _save : null,
              icon: const Icon(Icons.check_rounded),
              label: const Text('এন্ট্রি সেভ করো'),
              style: ElevatedButton.styleFrom(
                backgroundColor: MessLifeColors.primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFB9DCCF),
                disabledForegroundColor: const Color(0xFF3F7F68),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: MessLifeColors.textPrimary,
      ),
    ),
  );
}

class _MiniLabel extends StatelessWidget {
  const _MiniLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      color: MessLifeColors.textSecondary,
    ),
  );
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(14),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final PathMetric m in path.computeMetrics()) {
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