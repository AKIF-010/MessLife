// File: lib/screens/meal_sheet_screen.dart
//
// Meal Sheet: an Excel-style grid for one month.
//   rows    = the days of the month
//   columns = the meal slots this mess has switched on (1, 2 or 3 columns),
//             then Guest (only if there are guests) and the day TOTAL
//   bottom  = the month total
// Admin / managers can tap a cell to change the number (current month only) and
// can switch between members or look at "All" (read only). Every other member
// sees only their own sheet, read only.
// Data is LIVE from months/{MM_YYYY}/meals and months/{MM_YYYY}/expenses.
import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../services/live_mess.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _slotNames = ['breakfast', 'lunch', 'dinner'];
const _slotShort = {'breakfast': 'BRE', 'lunch': 'LUN', 'dinner': 'DIN'};
const _slotLong = {
  'breakfast': 'Breakfast',
  'lunch': 'Lunch',
  'dinner': 'Dinner',
};
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _allKey = '__all__';

double _num(dynamic v) => v is num ? v.toDouble() : 0.0;

String _taka(num n) {
  final s = n.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '৳$b';
}

String _fmt(double v) => v % 1 == 0
    ? v.toInt().toString()
    : double.parse(v.toStringAsFixed(2)).toString();

/// Bottom-nav taps: back to the dashboard (root), then open the chosen tab.
void _goNav(BuildContext context, int index) {
  final nav = Navigator.of(context);
  nav.popUntil((r) => r.isFirst);
  if (index == 0) return;
  final Widget page = switch (index) {
    1 => const DailyScreen(),
    2 => const RequestsScreen(),
    3 => const ChatsScreen(),
    _ => const BazarScreen(),
  };
  nav.push(MaterialPageRoute(builder: (_) => page));
}

// ───────── Model ─────────

class _Day {
  _Day(this.date, this.slots, this.guest, this.total);

  final DateTime date;
  final Map<String, double> slots;
  final double guest;
  final double total;
}

class _Row {
  _Row({
    required this.uid,
    required this.name,
    required this.isMe,
    required this.days,
    required this.meals,
    required this.cost,
  });

  final String uid;
  final String name;
  final bool isMe;
  final List<_Day> days;
  final double meals;
  final int cost;

  late final Map<int, _Day> byDay = {for (final d in days) d.date.day: d};

  String get firstName {
    final p = name.trim().split(RegExp(r'\s+'));
    return p.isEmpty || p.first.isEmpty ? name : p.first;
  }
}

class _SheetData {
  _SheetData({
    required this.totalMeals,
    required this.bazar,
    required this.rate,
    required this.rows,
    required this.slots,
  });

  final double totalMeals;
  final int bazar;
  final double rate;
  final List<_Row> rows;
  final List<String> slots; // slot columns to show

  _Row? rowOf(String uid) {
    for (final r in rows) {
      if (r.uid == uid) return r;
    }
    return null;
  }
}

/// The grid for one member (or for everybody added together).
class _Grid {
  _Grid({
    required this.days,
    required this.slotTotals,
    required this.guestTotal,
    required this.total,
  });

  final List<_Day?> days; // index 0 = day 1; null = nothing recorded
  final Map<String, double> slotTotals;
  final double guestTotal;
  final double total;

  bool get hasGuest => guestTotal > 0;
}

class _View {
  _View({
    required this.sel,
    required this.row,
    required this.rows,
    required this.grid,
    required this.title,
  });

  final String sel; // uid or _allKey
  final _Row? row; // null when "All"
  final List<_Row> rows;
  final _Grid grid;
  final String title;
}

// ───────── Screen ─────────

class MealSheetScreen extends StatefulWidget {
  const MealSheetScreen({super.key});

  @override
  State<MealSheetScreen> createState() => _MealSheetScreenState();
}

class _MealSheetScreenState extends State<MealSheetScreen> {
  late DateTime _month;
  String? _sel; // selected member uid, or _allKey

  String _subKey = '';
  final List<StreamSubscription<dynamic>> _subs = [];
  List<Map<String, dynamic>> _mealDocs = const [];
  List<Map<String, dynamic>> _expDocs = const [];
  bool _gotMeals = false;
  bool _gotExp = false;
  Object? _error;
  bool _exporting = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    LiveMess.instance.addListener(_onLive);
    LiveMess.instance.start();
    _sync();
  }

  @override
  void dispose() {
    LiveMess.instance.removeListener(_onLive);
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _onLive() {
    _sync();
    if (mounted) setState(() {});
  }

  void _fail(Object e) {
    if (!mounted) return;
    setState(() => _error = e);
  }

  /// (Re)attaches the month listeners when the mess, the month or my role
  /// changes. A plain member only reads approved bazar entries (Security Rules).
  void _sync() {
    final s = LiveMess.instance.state;
    final monthKey = liveMonthKey(_month);
    final key = s == null ? '' : '${s.messId}|$monthKey|${s.iAmManager}';
    if (key == _subKey) return;
    _subKey = key;

    for (final x in _subs) {
      x.cancel();
    }
    _subs.clear();
    _mealDocs = const [];
    _expDocs = const [];
    _gotMeals = false;
    _gotExp = false;
    _error = null;
    if (s == null) return;

    final base = FirebaseFirestore.instance
        .collection('messes')
        .doc(s.messId)
        .collection('months')
        .doc(monthKey);

    _subs.add(base.collection('meals').snapshots().listen((snap) {
      if (!mounted) return;
      setState(() {
        _mealDocs = [
          for (final d in snap.docs) {...d.data(), '_id': d.id},
        ];
        _gotMeals = true;
      });
    }, onError: _fail));

    Query<Map<String, dynamic>> exp = base.collection('expenses');
    if (!s.iAmManager) exp = exp.where('status', isEqualTo: 'approved');
    _subs.add(exp.snapshots().listen((snap) {
      if (!mounted) return;
      setState(() {
        _expDocs = [for (final d in snap.docs) d.data()];
        _gotExp = true;
      });
    }, onError: _fail));
  }

  void _changeMonth(int delta) {
    final s = LiveMess.instance.state;
    if (s == null) return;
    final next = DateTime(_month.year, _month.month + delta);
    if (!s.monthIsInRange(next)) return;
    setState(() => _month = next);
    _sync();
  }

  // ───── calculation ─────

  _SheetData _compute(LiveMessState s) {
    final byUid = <String, List<_Day>>{};
    var totalMeals = 0.0;
    final used = <String>{};

    for (final doc in _mealDocs) {
      final date = DateTime.tryParse('${doc['date'] ?? doc['_id']}');
      final mm = doc['member_meals'];
      if (date == null || mm is! Map) continue;
      mm.forEach((k, v) {
        if (v is! Map) return;
        final slots = {for (final x in _slotNames) x: _num(v[x])};
        final guest = _num(v['guest']);
        final total = v['total'] is num
            ? _num(v['total'])
            : slots.values.fold<double>(0, (a, b) => a + b) + guest;
        if (total <= 0) return;
        for (final e in slots.entries) {
          if (e.value > 0) used.add(e.key);
        }
        byUid.putIfAbsent('$k', () => []).add(
          _Day(DateTime(date.year, date.month, date.day), slots, guest, total),
        );
        totalMeals += total;
      });
    }

    var bazar = 0.0;
    for (final e in _expDocs) {
      if (e['is_deleted'] == true) continue;
      final st = e['status'];
      if (st is String && st.isNotEmpty && st != 'approved') continue;
      bazar += _num(e['amount']);
    }
    final rate = totalMeals > 0 ? bazar / totalMeals : 0.0;

    // admin / managers: everybody; a plain member: only themself
    final uids = <String>[];
    if (s.iAmManager) {
      for (final m in s.members) {
        uids.add(m.uid);
      }
      for (final k in byUid.keys) {
        if (!uids.contains(k)) uids.add(k);
      }
    } else {
      uids.add(s.myUid);
    }

    final rows = <_Row>[];
    for (final uid in uids) {
      final days = [...?byUid[uid]]..sort((a, b) => a.date.compareTo(b.date));
      final meals = days.fold<double>(0, (a, d) => a + d.total);
      final name = s.nameOf(uid);
      rows.add(_Row(
        uid: uid,
        name: name.isEmpty ? 'Former member' : name,
        isMe: uid == s.myUid,
        days: days,
        meals: meals,
        cost: (meals * rate).round(),
      ));
    }

    // one column per meal slot the mess has on (plus any slot with old data)
    return _SheetData(
      totalMeals: totalMeals,
      bazar: bazar.round(),
      rate: rate,
      rows: rows,
      slots: [
        for (final k in _slotNames)
          if ((s.slots[k] ?? false) || used.contains(k)) k,
      ],
    );
  }

  int get _daysInMonth => DateTime(_month.year, _month.month + 1, 0).day;

  _Grid _gridFor(List<_Row> rows, List<String> slots) {
    final n = _daysInMonth;
    final days = <_Day?>[];
    final slotTotals = {for (final k in slots) k: 0.0};
    var guestTotal = 0.0;
    var total = 0.0;

    for (var d = 1; d <= n; d++) {
      var has = false;
      final sum = {for (final k in _slotNames) k: 0.0};
      var guest = 0.0;
      var t = 0.0;
      for (final r in rows) {
        final day = r.byDay[d];
        if (day == null) continue;
        has = true;
        for (final k in _slotNames) {
          sum[k] = sum[k]! + (day.slots[k] ?? 0);
        }
        guest += day.guest;
        t += day.total;
      }
      if (has) {
        days.add(_Day(DateTime(_month.year, _month.month, d), sum, guest, t));
        for (final k in slots) {
          slotTotals[k] = slotTotals[k]! + sum[k]!;
        }
        guestTotal += guest;
        total += t;
      } else {
        days.add(null);
      }
    }
    return _Grid(
      days: days,
      slotTotals: slotTotals,
      guestTotal: guestTotal,
      total: total,
    );
  }

  _View _viewOf(LiveMessState s, _SheetData data) {
    var sel = _sel ?? s.myUid;
    if (!s.iAmManager) sel = s.myUid;
    if (sel != _allKey && data.rowOf(sel) == null) sel = s.myUid;

    if (sel == _allKey) {
      return _View(
        sel: sel,
        row: null,
        rows: data.rows,
        grid: _gridFor(data.rows, data.slots),
        title: 'ALL MEMBERS',
      );
    }
    final row = data.rowOf(sel);
    final rows = row == null ? <_Row>[] : [row];
    return _View(
      sel: sel,
      row: row,
      rows: rows,
      grid: _gridFor(rows, data.slots),
      title: (row?.name ?? '').toUpperCase(),
    );
  }

  bool _isCurrentMonth(LiveMessState s) =>
      _month.year == s.monthStart.year && _month.month == s.monthStart.month;

  // ───── editing (admin / managers only) ─────

  Future<void> _onCell(
      LiveMessState s,
      _Row row,
      int day,
      String slot,
      double current,
      ) async {
    final date = DateTime(_month.year, _month.month, day);
    final value = await showDialog<double>(
      context: context,
      builder: (_) => Theme(
        data: buildMessLifeTheme(),
        child: _CellDialog(
          title: '${row.name} · ${_slotLong[slot]}',
          subtitle: '${_weekdays[date.weekday - 1]} $day · '
              '${liveMonthLabel(_month)}',
          initial: current,
        ),
      ),
    );
    if (value == null || value == current || !mounted) return;
    await _saveCell(s, row, day, slot, value);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Writes one cell: the member's entry for that day, and the month's cached
  /// total_mess_meals / meal_rate in the SAME transaction (Security Rules).
  /// The member's guests of that day are kept.
  Future<void> _saveCell(
      LiveMessState s,
      _Row row,
      int day,
      String slot,
      double value,
      ) async {
    if (!s.monthDocExists) {
      _toast('This month is still being set up. Try again in a moment.');
      return;
    }
    final db = FirebaseFirestore.instance;
    final messRef = db.collection('messes').doc(s.messId);
    final base = messRef.collection('months').doc(s.monthKey);
    final id = liveDateId(DateTime(_month.year, _month.month, day));
    final mealsRef = base.collection('meals').doc(id);

    setState(() => _saving = true);
    try {
      await db.runTransaction((tx) async {
        final mess = (await tx.get(messRef)).data();
        final monthSnap = await tx.get(base);
        final daySnap = await tx.get(mealsRef);
        if (!monthSnap.exists) {
          throw StateError('This month is still being set up.');
        }

        final mm = daySnap.data()?['member_meals'];
        final old = (mm is Map && mm[row.uid] is Map)
            ? mm[row.uid] as Map
            : null;

        final slots = {
          for (final k in _slotNames)
            k: k == slot ? value : _num(old?[k]),
        };
        final guest = _num(old?['guest']);
        final total = slots.values.fold<double>(0, (a, b) => a + b) + guest;
        final oldTotal = old == null
            ? 0.0
            : (old['total'] is num
            ? _num(old['total'])
            : _slotNames.fold<double>(0, (a, k) => a + _num(old[k])) +
            guest);

        final entry = {
          'breakfast': slots['breakfast'],
          'lunch': slots['lunch'],
          'dinner': slots['dinner'],
          'guest': guest,
          'total': total,
          'source': row.isMe ? 'manual' : 'admin_override',
        };

        if (daySnap.exists) {
          tx.update(mealsRef, {'member_meals.${row.uid}': entry});
        } else {
          tx.set(mealsRef, {
            'date': id,
            'is_locked': false,
            'status': 'open',
            'slots_snapshot': mess?['meal_slots'],
            'member_meals': {row.uid: entry},
          });
        }

        final delta = total - oldTotal;
        if (delta != 0) {
          final month = monthSnap.data() ?? const {};
          final bazar = _num(month['total_bazar_cost']);
          final newMeals =
          (_num(month['total_mess_meals']) + delta).clamp(0.0, 1e9).toDouble();
          final rate = newMeals > 0
              ? double.parse((bazar / newMeals).toStringAsFixed(2))
              : 0.0;
          tx.update(base, {'total_mess_meals': newMeals, 'meal_rate': rate});
        }
      });
    } on FirebaseException catch (e) {
      _toast(e.code == 'permission-denied'
          ? 'This month is closed or you cannot edit meals.'
          : (e.message ?? "Couldn't save the meal"));
    } catch (e) {
      _toast("Couldn't save: $e");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ───── PDF ─────

  String _tk(num v) => 'Tk ${v.round()}';

  Future<void> _downloadPdf(
      LiveMessState s,
      _SheetData data,
      _View view,
      ) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await _pdfBytes(s, data, view);
      final tag = liveMonthLabel(_month).replaceAll(' ', '_');
      await Printing.sharePdf(bytes: bytes, filename: 'Meal_Sheet_$tag.pdf');
    } catch (e) {
      _toast('Could not create PDF: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  List<List<String>> _gridText(_Grid g, List<String> slots, bool guests) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final out = <List<String>>[];
    for (var d = 1; d <= g.days.length; d++) {
      final day = g.days[d - 1];
      final date = DateTime(_month.year, _month.month, d);
      final blank = day == null && date.isAfter(today);
      out.add([
        '${_weekdays[date.weekday - 1]} $d',
        for (final k in slots) blank ? '' : _fmt(day?.slots[k] ?? 0),
        if (guests) blank ? '' : _fmt(day?.guest ?? 0),
        blank ? '' : _fmt(day?.total ?? 0),
      ]);
    }
    out.add([
      'TOTAL',
      for (final k in slots) _fmt(g.slotTotals[k] ?? 0),
      if (guests) _fmt(g.guestTotal),
      _fmt(g.total),
    ]);
    return out;
  }

  Future<Uint8List> _pdfBytes(
      LiveMessState s,
      _SheetData data,
      _View view,
      ) async {
    final doc = pw.Document();
    final label = liveMonthLabel(_month);
    final g = view.grid;
    final guests = g.hasGuest;
    final headers = [
      'Date',
      for (final k in data.slots) _slotShort[k]!,
      if (guests) 'Guest',
      'Total',
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (c) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Meal Sheet',
                style: pw.TextStyle(
                    fontSize: 20, fontWeight: pw.FontWeight.bold)),
            pw.Text('${s.messName} - $label',
                style: const pw.TextStyle(
                    fontSize: 13, color: PdfColors.grey700)),
            pw.SizedBox(height: 12),
          ],
        ),
        footer: (c) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Page ${c.pageNumber} of ${c.pagesCount}',
              style:
              const pw.TextStyle(fontSize: 9, color: PdfColors.grey500)),
        ),
        build: (c) => [
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headers: const ['Total Meals', 'Meal Rate', 'Total Bazar'],
            data: [
              [
                _fmt(data.totalMeals),
                'Tk ${data.rate.toStringAsFixed(2)}',
                _tk(data.bazar),
              ],
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text(view.title,
              style:
              pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration:
            const pw.BoxDecoration(color: PdfColors.blue900),
            cellAlignment: pw.Alignment.center,
            headers: headers,
            data: _gridText(g, data.slots, guests),
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            'Generated on ${DateTime.now().toString().split('.').first}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey500),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // ───── build ─────

  @override
  Widget build(BuildContext context) {
    final s = LiveMess.instance.state;
    final canPrev =
        s != null && s.monthIsInRange(DateTime(_month.year, _month.month - 1));
    final canNext =
        s != null && s.monthIsInRange(DateTime(_month.year, _month.month + 1));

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
              _SheetHeader(
                messName: s?.messName ?? '',
                monthLabel: liveMonthLabel(_month),
                canPrev: canPrev,
                canNext: canNext,
                onBack: () => Navigator.of(context).pop(),
                onPrev: () => _changeMonth(-1),
                onNext: () => _changeMonth(1),
              ),
              Expanded(child: _body(s)),
              DashboardBottomNavigation(
                selectedIndex: 0,
                onSelected: (i) => _goNav(context, i),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(LiveMessState? s) {
    if (s == null) {
      return LiveMess.instance.loading
          ? const _Spinner()
          : const _Notice(
        icon: Icons.home_work_outlined,
        text: "You're not in a mess yet.",
      );
    }
    if (_error != null) {
      return const _Notice(
        icon: Icons.cloud_off_rounded,
        text: "Couldn't load the meal sheet.",
      );
    }
    if (!_gotMeals || !_gotExp) return const _Spinner();

    final data = _compute(s);
    if (data.slots.isEmpty) {
      return const _Notice(
        icon: Icons.no_meals_outlined,
        text: 'No meal slots are on. The admin can turn on breakfast, lunch '
            'or dinner in the mess settings.',
      );
    }
    final view = _viewOf(s, data);
    final editable = s.iAmManager && view.row != null && _isCurrentMonth(s);

    final meals = view.rows.fold<double>(0, (a, r) => a + r.meals);
    final cost = view.rows.fold<int>(0, (a, r) => a + r.cost);

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: ListView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 22),
        children: [
          _statsCard(data),
          const SizedBox(height: 12),
          _pdfButton(s, data, view),
          if (s.iAmManager) ...[
            const SizedBox(height: 14),
            _memberChips(data, view),
          ],
          const SizedBox(height: 14),
          _summaryPair(meals, cost),
          const SizedBox(height: 14),
          _gridCard(s, data, view, editable: editable),
        ],
      ),
    );
  }

  // ───── sections ─────

  Widget _statsCard(_SheetData d) {
    return Container(
      decoration: BoxDecoration(
        gradient: MessLifeColors.metricsGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x24FFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33051928),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: RingsOverlay(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  const Text(
                    'MESS MEALS',
                    style: TextStyle(
                      color: MessLifeColors.mint,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    liveMonthLabel(_month).toUpperCase(),
                    style: const TextStyle(
                      color: Color(0x6BFFFFFF),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0x1AFFFFFF)),
            Row(
              children: [
                MetricCell(label: 'TOTAL MEALS', value: _fmt(d.totalMeals)),
                const VerticalDividerCell(),
                MetricCell(
                  label: 'MEAL RATE',
                  value: '৳${d.rate.toStringAsFixed(2)}',
                ),
                const VerticalDividerCell(),
                MetricCell(
                  label: 'BAZAR',
                  value: _taka(d.bazar),
                  valueColor: const Color(0xFFFF6B6B),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _pdfButton(LiveMessState s, _SheetData d, _View v) {
    if (_exporting) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Center(
          child: CircularProgressIndicator(color: MessLifeColors.primary),
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => _downloadPdf(s, d, v),
      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
      label: const Text('Download PDF'),
      style: OutlinedButton.styleFrom(
        foregroundColor: MessLifeColors.primary,
        backgroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: MessLifeColors.border),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  /// Admin / managers: pick whose sheet to see ("All" = everybody added up).
  Widget _memberChips(_SheetData d, _View v) {
    final items = <(String, String)>[
      (_allKey, 'All'),
      for (final r in d.rows) (r.uid, r.isMe ? 'You' : r.firstName),
    ];
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final it = items[i];
          final on = v.sel == it.$1;
          return GestureDetector(
            onTap: () => setState(() => _sel = it.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: on ? MessLifeColors.primary : Colors.white,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: on ? MessLifeColors.primary : MessLifeColors.border,
                ),
              ),
              child: Text(
                it.$2,
                style: TextStyle(
                  color: on ? Colors.white : MessLifeColors.textPrimary,
                  fontSize: 13,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _summaryPair(double meals, int cost) {
    return Row(
      children: [
        Expanded(
          child: FinanceCell(
            label: 'MEALS',
            amount: _fmt(meals),
            caption: 'This month',
            background: Colors.white,
            amountColor: MessLifeColors.navy,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FinanceCell(
            label: 'MEAL COST',
            amount: _taka(cost),
            caption: 'Meals × meal rate',
            background: MessLifeColors.mintTint,
            amountColor: MessLifeColors.primary,
            borderColor: MessLifeColors.mint,
          ),
        ),
      ],
    );
  }

  // ───── the Excel-style grid ─────

  Widget _gridCard(
      LiveMessState s,
      _SheetData data,
      _View view, {
        required bool editable,
      }) {
    final g = view.grid;
    final slots = data.slots;
    final guests = g.hasGuest;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    Widget cell(
        Widget child, {
          double height = 40,
          Color? bg,
          VoidCallback? onTap,
        }) =>
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: height,
            color: bg,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: child,
          ),
        );

    Widget text(
        String t, {
          bool head = false,
          bool bold = false,
          Color? color,
        }) =>
        Text(
          t,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color ??
                (head
                    ? MessLifeColors.textSecondary
                    : MessLifeColors.textPrimary),
            fontSize: head ? 10 : 13.5,
            letterSpacing: head ? 0.6 : 0,
            fontWeight: head || bold ? FontWeight.w800 : FontWeight.w600,
          ),
        );

    final muted = MessLifeColors.textSecondary.withValues(alpha: 0.55);

    final headRow = TableRow(
      decoration: const BoxDecoration(color: MessLifeColors.paleGreen),
      children: [
        cell(text('DATE', head: true), height: 36),
        for (final k in slots)
          cell(text(_slotShort[k]!, head: true), height: 36),
        if (guests) cell(text('GUEST', head: true), height: 36),
        cell(text('TOTAL', head: true), height: 36),
      ],
    );

    final bodyRows = <TableRow>[];
    for (var d = 1; d <= g.days.length; d++) {
      final day = g.days[d - 1];
      final date = DateTime(_month.year, _month.month, d);
      final isToday = date == today;
      final future = date.isAfter(today);

      bodyRows.add(TableRow(
        decoration: BoxDecoration(
          color: isToday ? MessLifeColors.mintTint : Colors.white,
        ),
        children: [
          cell(
            Text.rich(
              TextSpan(
                text: '$d',
                style: TextStyle(
                  color: isToday
                      ? MessLifeColors.primary
                      : MessLifeColors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
                children: [
                  TextSpan(
                    text: '  ${_weekdays[date.weekday - 1]}',
                    style: const TextStyle(
                      color: MessLifeColors.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final k in slots)
            _valueCell(
              cell: cell,
              text: text,
              value: day?.slots[k] ?? 0,
              blank: day == null && future,
              muted: muted,
              onTap: editable && (s.slots[k] ?? false)
                  ? () => _onCell(s, view.row!, d, k, day?.slots[k] ?? 0)
                  : null,
            ),
          if (guests)
            cell(
              text(
                _fmt(day?.guest ?? 0),
                color: (day?.guest ?? 0) > 0
                    ? MessLifeColors.primary
                    : muted,
              ),
            ),
          cell(
            text(
              day == null && future ? '' : _fmt(day?.total ?? 0),
              bold: true,
              color: (day?.total ?? 0) > 0 ? MessLifeColors.navy : muted,
            ),
            bg: isToday
                ? const Color(0xFFD9F1E5)
                : MessLifeColors.alternateSurface,
          ),
        ],
      ));
    }

    final footRow = TableRow(
      decoration: const BoxDecoration(color: MessLifeColors.mintTint),
      children: [
        cell(
          text('TOTAL', bold: true, color: MessLifeColors.textPrimary),
          height: 44,
        ),
        for (final k in slots)
          cell(
            text(_fmt(g.slotTotals[k] ?? 0),
                bold: true, color: MessLifeColors.primary),
            height: 44,
          ),
        if (guests)
          cell(
            text(_fmt(g.guestTotal), bold: true, color: MessLifeColors.primary),
            height: 44,
          ),
        cell(
          text(_fmt(g.total), bold: true, color: MessLifeColors.primary),
          height: 44,
        ),
      ],
    );

    final hint = editable
        ? 'Tap a cell to change the number.'
        : s.iAmManager && view.sel == _allKey
        ? 'All members added together. Pick a member to edit.'
        : s.iAmManager && !_isCurrentMonth(s)
        ? 'Past months are read only.'
        : 'Only the admin or a manager can change meals.';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x17073847),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Row(
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    color: MessLifeColors.primary,
                    borderRadius: BorderRadius.all(Radius.circular(4)),
                  ),
                  child: SizedBox(width: 4, height: 16),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${view.title} — ${liveMonthLabel(_month).toUpperCase()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MessLifeColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(
              hint,
              style: const TextStyle(
                color: MessLifeColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ),
          if (_saving)
            const LinearProgressIndicator(
              minHeight: 2,
              color: MessLifeColors.primary,
              backgroundColor: MessLifeColors.paleGreen,
            )
          else
            const SizedBox(height: 2),
          Table(
            border: TableBorder.all(
              color: MessLifeColors.border,
              width: 0.8,
            ),
            columnWidths: const {0: FixedColumnWidth(78)},
            defaultColumnWidth: const FlexColumnWidth(),
            children: [headRow, ...bodyRows, footRow],
          ),
        ],
      ),
    );
  }

  Widget _valueCell({
    required Widget Function(Widget, {double height, Color? bg, VoidCallback? onTap})
    cell,
    required Widget Function(String, {bool head, bool bold, Color? color}) text,
    required double value,
    required bool blank,
    required Color muted,
    required VoidCallback? onTap,
  }) {
    return cell(
      text(
        blank ? '' : _fmt(value),
        bold: value > 0,
        color: value > 0 ? MessLifeColors.primary : muted,
      ),
      onTap: onTap,
    );
  }
}

// ───────── Cell editor ─────────

class _CellDialog extends StatefulWidget {
  const _CellDialog({
    required this.title,
    required this.subtitle,
    required this.initial,
  });

  final String title;
  final String subtitle;
  final double initial;

  @override
  State<_CellDialog> createState() => _CellDialogState();
}

class _CellDialogState extends State<_CellDialog> {
  late double _v = widget.initial;

  void _set(double v) => setState(() => _v = v.clamp(0.0, 10.0).toDouble());

  Widget _step(IconData icon, VoidCallback onTap, {bool filled = false}) {
    return Material(
      color: filled ? MessLifeColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: filled ? MessLifeColors.primary : MessLifeColors.border,
            ),
          ),
          child: Icon(
            icon,
            size: 22,
            color: filled ? Colors.white : MessLifeColors.textPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            widget.subtitle,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: MessLifeColors.textSecondary,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _step(Icons.remove_rounded, () => _set(_v - 1)),
              SizedBox(
                width: 72,
                child: Text(
                  _fmt(_v),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: MessLifeColors.textPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _step(Icons.add_rounded, () => _set(_v + 1), filled: true),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              for (final n in const [0, 1, 2, 3])
                GestureDetector(
                  onTap: () => _set(n.toDouble()),
                  child: Container(
                    width: 44,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color:
                      _v == n ? const Color(0xFFDDF0E6) : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _v == n
                            ? MessLifeColors.primary
                            : MessLifeColors.border,
                      ),
                    ),
                    child: Text(
                      '$n',
                      style: TextStyle(
                        color: _v == n
                            ? MessLifeColors.primary
                            : MessLifeColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_v),
          child: const Text(
            'Save',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

// ───────── Header ─────────

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.messName,
    required this.monthLabel,
    required this.canPrev,
    required this.canNext,
    required this.onBack,
    required this.onPrev,
    required this.onNext,
  });

  final String messName;
  final String monthLabel;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onBack;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  Widget _square(IconData icon, VoidCallback onTap, {bool enabled = true}) {
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0x1FFFFFFF),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0x24FFFFFF)),
          ),
          child: Icon(icon, size: 22, color: Colors.white),
        ),
      ),
    );
  }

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
          padding: EdgeInsets.fromLTRB(16, top + 16, 16, 16),
          child: Column(
            children: [
              Row(
                children: [
                  _square(Icons.arrow_back_rounded, onBack),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          messName.isEmpty
                              ? 'MESSLIFE BD'
                              : messName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0x8CFFFFFF),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(height: 1),
                        const Text(
                          'Meal Sheet',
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
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _square(Icons.chevron_left_rounded, onPrev, enabled: canPrev),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0x1FFFFFFF),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: const Color(0x24FFFFFF)),
                      ),
                      child: Text(
                        monthLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _square(Icons.chevron_right_rounded, onNext,
                      enabled: canNext),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const Center(
    child: CircularProgressIndicator(color: MessLifeColors.primary),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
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
}