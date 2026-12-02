// File: lib/screens/bazar_screen.dart
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../services/user_service.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

/// 7 -> "৭"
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

/// Week starts on Saturday (Bangladesh).
const _weekdays = [
  'Saturday',
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
];

/// DateTime.weekday (Mon=1..Sun=7) -> index in [_weekdays].
int _routineIndex(DateTime d) => (d.weekday + 1) % 7;

/// Date without the time part.
DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Sample-data helper: a date [n] days before today.
DateTime _daysAgo(int n) {
  final t = DateTime.now();
  return DateTime(t.year, t.month, t.day - n);
}

/// "12", "12.5", " 12 " -> 12 (rounded). Invalid -> 0.
int _parsePrice(String s) => (double.tryParse(s.trim()) ?? 0).round();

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

// Pastel avatar colors for members (bg, fg).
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

// Solid avatar colors used in the shopping list.
const _solid = <String, Color>{
  'Akif': Color(0xFF7C3AED),
  'Rakib': Color(0xFF0E96A6),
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
  _ShopItem(this.name, this.addedBy, {this.bought = false});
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

  /// Each member's share when several members shopped together.
  int get share => members.isEmpty ? total : (total / members.length).round();
}

const _allMembers = [
  'Akif Hossain',
  'Rakib Hasan',
  'Solikath Islam',
  'Sourov Ahmed',
  'Saiful Alam',
  'Mushfiq Ullah',
  'Maruf Hossain',
];

// ───────── Screen ─────────

class BazarScreen extends StatefulWidget {
  const BazarScreen({super.key});

  @override
  State<BazarScreen> createState() => _BazarScreenState();
}

class _BazarScreenState extends State<BazarScreen> {
  int _tab = 0; // 0 = Bazar, 1 = Routine
  String _me = 'You';

  // TODO: take this from the user's role (UserService) once it exists.
  final bool _isManager = true;

  // Weekly bazar duty, Saturday first. Sample data until it is stored in
  // Firestore.
  final List<List<String>> _routine = [
    ['Rakib Hasan', 'Sourov Ahmed'], // Saturday
    ['Akif Hossain'], // Sunday
    ['Saiful Alam', 'Mushfiq Ullah'], // Monday
    ['Maruf Hossain'], // Tuesday
    ['Solikath Islam', 'Sourov Ahmed'], // Wednesday
    ['Rakib Hasan'], // Thursday
    ['Akif Hossain'], // Friday
  ];

  // Sample data until bazar is stored in Firestore.
  final List<_ShopItem> _list = [
    _ShopItem('চাল (Rice)', 'Rakib'),
    _ShopItem('ডাল (Lentils)', 'Saiful'),
    _ShopItem('সয়াবিন তেল', 'Rakib'),
    _ShopItem('পেঁয়াজ (Onion)', 'Akif'),
    _ShopItem('মুরগি (Chicken)', 'Saiful'),
  ];

  // Sample data (dates are relative to today so "this month" works).
  final List<_Entry> _entries = [
    _Entry(date: _daysAgo(0), members: ['Maruf Hossain'], lines: const [
      _Line('Rice', '5 kg', 350),
      _Line('Lentils', '1 kg', 140),
      _Line('Oil', '2 L', 330),
      _Line('Onion', '2 kg', 100),
    ]),
    _Entry(date: _daysAgo(3), members: ['Rakib Hasan'], lines: const [
      _Line('Chicken', '2 kg', 560),
      _Line('Potato', '3 kg', 90),
      _Line('Egg', '1 dozen', 140),
      _Line('Tomato', '1 kg', 80),
      _Line('Fish', '1 kg', 230),
    ]),
    _Entry(date: _daysAgo(6), members: ['Mushfiq Ullah'], lines: const [
      _Line('Beef', '1 kg', 800),
      _Line('Rice', '5 kg', 350),
      _Line('Onion', '2 kg', 110),
      _Line('Garlic', '0.5 kg', 60),
      _Line('Spices', '1 pack', 60),
    ]),
    _Entry(date: _daysAgo(9), members: ['Saiful Alam'], lines: const [
      _Line('Lentils', '1 kg', 140),
      _Line('Onion', '2 kg', 100),
      _Line('Potato', '2 kg', 60),
      _Line('Egg', '1 dozen', 140),
      _Line('Rice', '5 kg', 350),
      _Line('Fish', '1 kg', 170),
    ]),
    _Entry(date: _daysAgo(12), members: ['Akif Hossain'], lines: const [
      _Line('Chicken', '2 kg', 560),
      _Line('Oil', '2 L', 330),
      _Line('Rice', '10 kg', 560),
      _Line('Onion', '1 kg', 55),
      _Line('Salt', '1 kg', 45),
    ]),
    _Entry(
      date: _daysAgo(15),
      members: ['Sourov Ahmed', 'Mushfiq Ullah'],
      lines: const [
        _Line('Lentils', '1 kg', 140),
        _Line('Onion', '2 kg', 100),
        _Line('Egg', '2 dozen', 280),
        _Line('Potato', '5 kg', 350),
      ],
    ),
    _Entry(date: _daysAgo(18), members: ['Rakib Hasan'], lines: const [
      _Line('Rice', '10 kg', 560),
      _Line('Chicken', '1 kg', 280),
      _Line('Oil', '1 L', 170),
      _Line('Lentils', '2 kg', 230),
    ]),
  ];

  /// Starts on the month of the newest entry (normally the current month).
  late DateTime _viewMonth = () {
    final latest = _entries
        .map((e) => e.date)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    return DateTime(latest.year, latest.month);
  }();

  final Set<int> _expanded = {};

  @override
  void initState() {
    super.initState();
    _loadMe();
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

  // ── derived data ──

  int get _left => _list.where((i) => !i.bought).length;

  /// Members on bazar duty today, taken from the weekly routine.
  List<String> get _dutyToday => _routine[_routineIndex(DateTime.now())];

  List<DateTime> get _months {
    final set = <DateTime>{
      for (final e in _entries) DateTime(e.date.year, e.date.month),
    };
    return set.toList()..sort();
  }

  List<_Entry> get _monthEntries => _entries
      .where((e) =>
  e.date.year == _viewMonth.year && e.date.month == _viewMonth.month)
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));

  // ── actions ──

  void _toggle(_ShopItem item) => setState(() => item.bought = !item.bought);

  Future<void> _addListItem() async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddItemSheet(),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    setState(() => _list.insert(0, _ShopItem(name.trim(), _me)));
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
    setState(() {
      _entries.add(entry);
      _viewMonth = DateTime(entry.date.year, entry.date.month);
      _expanded.clear();
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('বাজার এন্ট্রি সেভ হয়েছে')),
      );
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
  }

  /// Replaces everything above the first route (Dashboard) so the
  /// navigation stack never grows when switching tabs.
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
      default:
        break; // already here
    }
  }

  @override
  Widget build(BuildContext context) {
    // Pushed routes do not inherit the Dashboard's Theme, so apply it here.
    return Theme(
      data: buildMessLifeTheme(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light, // Android
          statusBarBrightness: Brightness.dark, // iOS
        ),
        child: Scaffold(
          backgroundColor: MessLifeColors.background,
          body: Column(
            children: [
              _Header(
                tab: _tab,
                showManager: _isManager,
                onTab: (i) => setState(() => _tab = i),
              ),
              Expanded(
                child: _tab == 0
                    ? _bazarTab()
                    : _RoutineTab(
                  routine: _routine,
                  todayIndex: _routineIndex(DateTime.now()),
                ),
              ),
              DashboardBottomNavigation(selectedIndex: 4, onSelected: _onNav),
            ],
          ),
        ),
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
          dutyNames: _dutyToday,
          onToggle: _toggle,
          onAdd: _addListItem,
        ),
        if (_isManager) ...[
          const SizedBox(height: 14),
          _BigAddButton(onTap: _addEntry),
        ],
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
                () => _expanded.contains(i) ? _expanded.remove(i) : _expanded.add(i),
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
    required this.showManager,
  });
  final int tab;
  final ValueChanged<int> onTab;
  final bool showManager;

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
                          'AL-AMIN MESS',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9DB8BD),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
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
                  if (showManager)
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
  const _RoutineTab({required this.routine, required this.todayIndex});

  final List<List<String>> routine;
  final int todayIndex;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
      children: [
        Container(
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
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: const BoxDecoration(
                  gradient: MessLifeColors.headerGradient,
                ),
                child: const Text(
                  'সাপ্তাহিক বাজার রুটিন',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFDCE9EA),
                  ),
                ),
              ),
              for (var i = 0; i < _weekdays.length; i++)
                _RoutineRow(
                  day: _weekdays[i],
                  names: routine[i],
                  tinted: i.isOdd,
                  isToday: i == todayIndex,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoutineRow extends StatelessWidget {
  const _RoutineRow({
    required this.day,
    required this.names,
    required this.tinted,
    required this.isToday,
  });

  final String day;
  final List<String> names;
  final bool tinted;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tinted ? const Color(0xFFF4FAF7) : Colors.white,
        border: const Border(
          top: BorderSide(color: MessLifeColors.paleGreen),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    day,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                      color: MessLifeColors.textPrimary,
                    ),
                  ),
                ),
                if (isToday) ...[
                  const SizedBox(width: 4),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: MessLifeColors.brandGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [for (final n in names) _NameChip(name: n)],
            ),
          ),
        ],
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: p.$1,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        _first(name),
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: p.$2,
        ),
      ),
    );
  }
}

// ───────── Today's shopping list ─────────

class _ShoppingListCard extends StatelessWidget {
  const _ShoppingListCard({
    required this.items,
    required this.left,
    required this.dutyNames,
    required this.onToggle,
    required this.onAdd,
  });

  final List<_ShopItem> items;
  final int left;
  final List<String> dutyNames;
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
          // dark header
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

          // duty row (from the weekly routine)
          Container(
            width: double.infinity,
            color: MessLifeColors.paleGreen,
            padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
            child: Row(
              children: [
                const Icon(Icons.shopping_basket_outlined,
                    size: 17, color: MessLifeColors.primary),
                const SizedBox(width: 8),
                const Text(
                  'Bazar duty today',
                  style: TextStyle(
                    fontSize: 13,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final n in dutyNames)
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
            if (i > 0) const Divider(height: 1, color: MessLifeColors.paleGreen),
            _ItemRow(item: todo[i], onTap: () => onToggle(todo[i])),
          ],
          if (done.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Divider(color: MessLifeColors.border),
                  ),
                  const Padding(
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
                  const Expanded(
                    child: Divider(color: MessLifeColors.border),
                  ),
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

/// Rounded-square pastel avatar used in tables and logs.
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
    // Shared entries are split between members so rows add up to the total.
    final total = mine.fold<int>(0, (s, e) => s + e.share);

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
      width: size + step * (shown.length - 1),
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

// ───────── Add shopping-list item sheet ─────────

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Bottom sheets live in their own route, so re-apply the app theme.
    return Theme(
      data: buildMessLifeTheme(),
      child: Padding(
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
  DateTime _date = _dateOnly(DateTime.now());
  final Set<String> _picked = {};
  bool _memberOpen = false;
  String? _error;
  final List<_ItemFields> _rows = [_ItemFields()];

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  int get _total => _rows.fold(0, (s, r) => s + _parsePrice(r.price.text));

  bool get _hasItem => _rows.any(
          (r) => r.name.text.trim().isNotEmpty && _parsePrice(r.price.text) > 0);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (d != null) setState(() => _date = _dateOnly(d));
  }

  void _addRow() => setState(() => _rows.add(_ItemFields()));

  void _removeRow(int i) {
    setState(() => _rows.removeAt(i).dispose());
  }

  void _toggleMember(String m) {
    setState(() {
      _picked.contains(m) ? _picked.remove(m) : _picked.add(m);
      _error = null;
    });
  }

  void _save() {
    if (_picked.isEmpty) {
      setState(() => _error = 'কমপক্ষে একজন সদস্য বেছে নাও');
      return;
    }
    if (!_hasItem) {
      setState(() => _error = 'কমপক্ষে একটি পণ্যের নাম ও দাম দাও');
      return;
    }
    final lines = [
      for (final r in _rows)
        if (r.name.text.trim().isNotEmpty && _parsePrice(r.price.text) > 0)
          _Line(
            r.name.text.trim(),
            r.qty.text.trim(),
            _parsePrice(r.price.text),
          ),
    ];
    final members = _allMembers.where(_picked.contains).toList();
    Navigator.of(context).pop(
      _Entry(date: _date, members: members, lines: lines),
    );
  }

  /// Selected member shown under the field: avatar, first name and a ×.
  Widget _memberChip(String m) {
    final p = _pastelFor(m);
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
      decoration: BoxDecoration(
        color: p.$1,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: p.$2.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SquareAvatar(name: m, size: 22),
          const SizedBox(width: 7),
          Text(
            _first(m),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: p.$2,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _toggleMember(m),
            child: Icon(Icons.close_rounded, size: 15, color: p.$2),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isToday = _sameDay(_date, DateTime.now());
    final pickedList = _allMembers.where(_picked.contains).toList();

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

          // ── members: dropdown field + selected chips ──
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
                  color: _memberOpen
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
                      pickedList.isEmpty
                          ? 'সদস্য বেছে নাও...'
                          : 'আরো সদস্য যোগ করো...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w400,
                        color: MessLifeColors.textSecondary,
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
                      const Divider(
                          height: 1, color: MessLifeColors.paleGreen),
                    InkWell(
                      onTap: () => _toggleMember(_allMembers[i]),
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
          if (pickedList.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final m in pickedList) _memberChip(m)],
              ),
            ),
          const SizedBox(height: 16),

          // ── items ──
          const _Label('পণ্য তালিকা'),
          Row(
            children: const [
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
                      onChanged: (_) => setState(() => _error = null),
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
                      onChanged: (_) => setState(() => _error = null),
                      keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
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
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10, left: 2),
              child: Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: MessLifeColors.error,
                ),
              ),
            ),
          // Dark gradient save button.
          Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                gradient: MessLifeColors.headerGradient,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x330A2B35),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _save,
                child: const SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_rounded, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'এন্ট্রি সেভ করো',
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