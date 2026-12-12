// File: lib/screens/meal_sheet_screen.dart
//
// Meal Sheet: the month's meals per day and the meal cost (meals x meal rate).
//   * Admin / managers: all members' sheets (tap a member for the daily sheet).
//   * Other members:    only their own sheet.
// Data is LIVE from months/{MM_YYYY}/meals and months/{MM_YYYY}/expenses
// (Final Plan v2.3 section 3.3), so nothing has to be generated or saved.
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
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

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

  _Row? get me {
    for (final r in rows) {
      if (r.isMe) return r;
    }
    return null;
  }
}

// ───────── Screen ─────────

class MealSheetScreen extends StatefulWidget {
  const MealSheetScreen({super.key});

  @override
  State<MealSheetScreen> createState() => _MealSheetScreenState();
}

class _MealSheetScreenState extends State<MealSheetScreen> {
  late DateTime _month;

  String _subKey = '';
  final List<StreamSubscription<dynamic>> _subs = [];
  List<Map<String, dynamic>> _mealDocs = const [];
  List<Map<String, dynamic>> _expDocs = const [];
  bool _gotMeals = false;
  bool _gotExp = false;
  Object? _error;
  bool _exporting = false;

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

  // ───── PDF ─────

  String _tk(num v) => 'Tk ${v.round()}';

  Future<void> _downloadPdf(LiveMessState s, _SheetData data) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await _pdfBytes(s, data);
      final tag = liveMonthLabel(_month).replaceAll(' ', '_');
      await Printing.sharePdf(bytes: bytes, filename: 'Meal_Sheet_$tag.pdf');
    } catch (e) {
      _toast('Could not create PDF: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  List<String> _dailyHeaders(List<String> slots, bool guests) => [
    'Date',
    for (final k in slots) _slotShort[k]!,
    if (guests) 'Guest',
    'Total',
  ];

  List<List<String>> _dailyData(
      List<_Day> days,
      List<String> slots,
      bool guests,
      ) =>
      [
        for (final d in days)
          [
            '${_weekdays[d.date.weekday - 1]} ${d.date.day}',
            for (final k in slots) _fmt(d.slots[k] ?? 0),
            if (guests) _fmt(d.guest),
            _fmt(d.total),
          ],
      ];

  Future<Uint8List> _pdfBytes(LiveMessState s, _SheetData data) async {
    final doc = pw.Document();
    final label = liveMonthLabel(_month);
    final me = data.me;
    final days = me?.days ?? const <_Day>[];
    final guests = days.any((d) => d.guest > 0);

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
          pw.Text('MESS STATS',
              style:
              pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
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
          pw.SizedBox(height: 18),
          if (s.iAmManager) ...[
            pw.Text('ALL MEMBERS',
                style: pw.TextStyle(
                    fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration:
              const pw.BoxDecoration(color: PdfColors.blue900),
              cellAlignment: pw.Alignment.centerLeft,
              headers: const ['Name', 'Meals', 'Meal Cost'],
              data: [
                for (final r in data.rows)
                  [r.name, _fmt(r.meals), _tk(r.cost)],
              ],
            ),
            pw.SizedBox(height: 18),
          ],
          pw.Text('MY MEAL SHEET - ${label.toUpperCase()}',
              style:
              pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          if (days.isEmpty)
            pw.Text('No meals recorded this month.',
                style: const pw.TextStyle(fontSize: 11))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              headers: _dailyHeaders(data.slots, guests),
              data: _dailyData(days, data.slots, guests),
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

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ───── member detail ─────

  void _showMember(_Row r, _SheetData data) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Theme(
        data: buildMessLifeTheme(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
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
                const SizedBox(height: 14),
                Text(
                  r.name,
                  style: const TextStyle(
                    color: MessLifeColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                _summaryPair(r),
                const SizedBox(height: 12),
                _dailyTable(r.days, data.slots),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ───── build ─────

  @override
  Widget build(BuildContext context) {
    final s = LiveMess.instance.state;
    final inRange = s != null;
    final canPrev =
        inRange && s.monthIsInRange(DateTime(_month.year, _month.month - 1));
    final canNext =
        inRange && s.monthIsInRange(DateTime(_month.year, _month.month + 1));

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
    final me = data.me;

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: ListView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 22),
        children: [
          _statsCard(data),
          const SizedBox(height: 12),
          _pdfButton(s, data),
          const SizedBox(height: 14),
          if (me != null) _myCard(me, data),
          if (s.iAmManager) ...[
            const SizedBox(height: 14),
            _allMembersCard(data),
          ],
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

  Widget _pdfButton(LiveMessState s, _SheetData d) {
    if (_exporting) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Center(
          child: CircularProgressIndicator(color: MessLifeColors.primary),
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => _downloadPdf(s, d),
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

  Widget _summaryPair(_Row r) {
    return Row(
      children: [
        Expanded(
          child: FinanceCell(
            label: 'MEALS',
            amount: _fmt(r.meals),
            caption: 'This month',
            background: MessLifeColors.alternateSurface,
            amountColor: MessLifeColors.navy,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FinanceCell(
            label: 'MEAL COST',
            amount: _taka(r.cost),
            caption: 'Meals × meal rate',
            background: MessLifeColors.mintTint,
            amountColor: MessLifeColors.primary,
            borderColor: MessLifeColors.mint,
          ),
        ),
      ],
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: child,
    );
  }

  Widget _myCard(_Row me, _SheetData d) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: MessLifeColors.primary,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                child: SizedBox(width: 4, height: 16),
              ),
              const SizedBox(width: 8),
              Text(
                'MY MEAL SHEET — ${liveMonthLabel(_month).toUpperCase()}',
                style: const TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _summaryPair(me),
          const SizedBox(height: 12),
          _dailyTable(me.days, d.slots),
        ],
      ),
    );
  }

  Widget _allMembersCard(_SheetData d) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MessLifeColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            decoration:
            const BoxDecoration(gradient: MessLifeColors.headerGradient),
            child: RingsOverlay(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'THIS MONTH',
                            style: TextStyle(
                              color: Color(0x8CFFFFFF),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'All Members',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x1FFFFFFF),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: const Color(0x24FFFFFF)),
                      ),
                      child: Text(
                        '${d.rows.length} ${d.rows.length == 1 ? 'member' : 'members'}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const ColoredBox(
            color: MessLifeColors.paleGreen,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(flex: 3, child: TableHeading('NAME')),
                  Expanded(child: TableHeading('MEALS', right: true)),
                  Expanded(child: TableHeading('COST', right: true)),
                ],
              ),
            ),
          ),
          for (var i = 0; i < d.rows.length; i++) _memberRow(d.rows[i], i, d),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Text(
              'Tap a member to see the day-by-day sheet.',
              style: TextStyle(
                color: MessLifeColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberRow(_Row r, int i, _SheetData d) {
    return InkWell(
      onTap: () => _showMember(r, d),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        color: r.isMe
            ? MessLifeColors.mintTint
            : i.isOdd
            ? MessLifeColors.alternateSurface
            : Colors.white,
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: r.isMe
                          ? MessLifeColors.primary
                          : MessLifeColors.mintTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      r.name.characters.first.toUpperCase(),
                      style: TextStyle(
                        color: r.isMe ? Colors.white : MessLifeColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: r.name,
                        style: TextStyle(
                          color: MessLifeColors.textPrimary,
                          fontSize: 13,
                          fontWeight:
                          r.isMe ? FontWeight.w800 : FontWeight.w600,
                        ),
                        children: [
                          if (r.isMe)
                            const TextSpan(
                              text: ' · YOU',
                              style: TextStyle(
                                color: MessLifeColors.textSecondary,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: RightCell(_fmt(r.meals), weight: FontWeight.w500)),
            Expanded(child: RightCell(_taka(r.cost))),
          ],
        ),
      ),
    );
  }

  /// Day-by-day table: breakfast / lunch / dinner (+ guests) and the day total.
  Widget _dailyTable(List<_Day> days, List<String> slots) {
    if (days.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: Text(
            'No meals recorded this month',
            style: TextStyle(
              color: MessLifeColors.textSecondary,
              fontSize: 12.5,
            ),
          ),
        ),
      );
    }

    final guests = days.any((d) => d.guest > 0);
    final total = days.fold<double>(0, (a, d) => a + d.total);

    Widget cell(
        String t, {
          int flex = 1,
          bool head = false,
          bool bold = false,
          TextAlign align = TextAlign.center,
          Color? color,
        }) =>
        Expanded(
          flex: flex,
          child: Text(
            t,
            textAlign: align,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color ??
                  (head
                      ? MessLifeColors.textSecondary
                      : MessLifeColors.textPrimary),
              fontSize: head ? 10 : 12,
              letterSpacing: head ? 0.6 : 0,
              fontWeight: head || bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Column(
        children: [
          ColoredBox(
            color: MessLifeColors.paleGreen,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  cell('DATE', flex: 2, head: true, align: TextAlign.left),
                  for (final k in slots) cell(_slotShort[k]!, head: true),
                  if (guests) cell('GUEST', head: true),
                  cell('TOTAL', head: true),
                ],
              ),
            ),
          ),
          for (var i = 0; i < days.length; i++)
            Container(
              color: i.isOdd ? MessLifeColors.alternateSurface : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  cell(
                    '${_weekdays[days[i].date.weekday - 1]} ${days[i].date.day}',
                    flex: 2,
                    align: TextAlign.left,
                  ),
                  for (final k in slots) cell(_fmt(days[i].slots[k] ?? 0)),
                  if (guests) cell(_fmt(days[i].guest)),
                  cell(
                    _fmt(days[i].total),
                    bold: true,
                    color: MessLifeColors.primary,
                  ),
                ],
              ),
            ),
          Container(
            color: MessLifeColors.mintTint,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'TOTAL MEALS',
                    style: TextStyle(
                      color: MessLifeColors.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Text(
                  _fmt(total),
                  style: const TextStyle(
                    color: MessLifeColors.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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