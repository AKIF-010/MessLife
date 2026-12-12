// File: lib/screens/archive_screen.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../services/live_mess.dart';
import 'dashboard_screen.dart';
import 'monthly_report_screen.dart';
import 'monthly_summary_screen.dart';

class MonthlyReport {
  const MonthlyReport({
    required this.month,
    required this.mealRate,
    required this.meals,
    required this.bazar,
    required this.deposit,
    required this.due,
    required this.credit,
    required this.overdue,
  });

  final String month;
  final String mealRate;
  final String meals;
  final String bazar;
  final String deposit;
  final String due;
  final int credit;
  final int overdue;
}

class _MonthData {
  const _MonthData({
    required this.key,
    required this.start,
    required this.meals,
    required this.mealRate,
    required this.bazar,
    required this.deposit,
    required this.hasDoc,
  });

  final String key; // "MM_YYYY"
  final DateTime start;
  final double meals;
  final double mealRate;
  final int bazar;
  final int deposit;
  final bool hasDoc;

  static String keyOf(DateTime d) =>
      '${d.month.toString().padLeft(2, '0')}_${d.year}';

  static double _n(dynamic v) => (v as num?)?.toDouble() ?? 0;

  /// A month in the mess's life that has no document (nothing recorded).
  factory _MonthData.empty(DateTime start) => _MonthData(
    key: keyOf(start),
    start: start,
    meals: 0,
    mealRate: 0,
    bazar: 0,
    deposit: 0,
    hasDoc: false,
  );

  factory _MonthData.fromDoc(
      DateTime start,
      DocumentSnapshot<Map<String, dynamic>> d,
      ) {
    final data = d.data() ?? const <String, dynamic>{};
    return _MonthData(
      key: d.id,
      start: start,
      meals: _n(data['total_mess_meals']),
      mealRate: _n(data['meal_rate']),
      bazar: _n(data['total_bazar_cost']).round(),
      deposit: _n(data['total_deposit']).round(),
      hasDoc: true,
    );
  }
}

class _LedgerSum {
  const _LedgerSum(this.dueTotal, this.creditCount, this.overdueCount);
  static const zero = _LedgerSum(0, 0, 0);
  final int dueTotal;
  final int creditCount;
  final int overdueCount;
}

/// "Past Reports" – opened from "View complete monthly report" on the
/// dashboard.
///
/// * The top card is the CURRENT month (live). Tapping it opens the live
///   Monthly Summary screen.
/// * Below it, every month from the month the mess was created up to last
///   month is listed (newest first) with a lock: those months are closed.
///   Tapping one opens that month's report with real Firestore data.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  String? _messId;
  bool _loading = true;
  final Map<String, DocumentSnapshot<Map<String, dynamic>>> _docs = {};
  final Map<String, _LedgerSum> _ledgers = {};

  @override
  void initState() {
    super.initState();
    LiveMess.instance.addListener(_onLive);
    LiveMess.instance.start();
    _syncMess();
  }

  @override
  void dispose() {
    LiveMess.instance.removeListener(_onLive);
    _sub?.cancel();
    super.dispose();
  }

  void _onLive() {
    _syncMess();
    if (mounted) setState(() {});
  }

  void _syncMess() {
    final live = LiveMess.instance.state;
    if (live == null || live.messId == _messId) return;
    _bind(live.messId);
  }

  void _bind(String messId) {
    _sub?.cancel();
    _messId = messId;
    _docs.clear();
    _ledgers.clear();
    _loading = true;

    _sub = FirebaseFirestore.instance
        .collection('messes')
        .doc(messId)
        .collection('months')
        .snapshots()
        .listen(
          (snap) {
        if (_messId != messId) return;
        _docs
          ..clear()
          ..addEntries(snap.docs.map((d) => MapEntry(d.id, d)));
        if (!mounted) return;
        setState(() => _loading = false);
        for (final d in snap.docs) {
          if (!_ledgers.containsKey(d.id)) _loadLedger(messId, d.id);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _loading = false);
      },
    );
  }

  // A closed month's ledger does not change, so fetch once and cache.
  Future<void> _loadLedger(String messId, String monthKey) async {
    _ledgers[monthKey] = _LedgerSum.zero; // prevents duplicate fetches
    try {
      final snap = await FirebaseFirestore.instance
          .collection('messes')
          .doc(messId)
          .collection('months')
          .doc(monthKey)
          .collection('member_ledger')
          .get();
      var due = 0.0;
      var credit = 0;
      var overdue = 0;
      for (final d in snap.docs) {
        final b = (d.data()['closing_balance'] as num?)?.toDouble() ?? 0;
        if (b <= -0.01) {
          due += -b;
          overdue++;
        } else if (b >= 0.01) {
          credit++;
        }
      }
      _ledgers[monthKey] = _LedgerSum(due.round(), credit, overdue);
    } catch (_) {
      _ledgers[monthKey] = _LedgerSum.zero;
    }
    if (mounted && _messId == messId) setState(() {});
  }

  /// Months from the month the mess was created up to LAST month, newest first.
  List<_MonthData> _pastMonths(LiveMessState live) {
    final first = DateTime(live.firstMonth.year, live.firstMonth.month);
    final current = DateTime(live.monthStart.year, live.monthStart.month);
    final out = <_MonthData>[];
    var m = first;
    var guard = 0;
    while (m.isBefore(current) && guard++ < 240) {
      final key = _MonthData.keyOf(m);
      final doc = _docs[key];
      out.add(doc != null && doc.exists
          ? _MonthData.fromDoc(m, doc)
          : _MonthData.empty(m));
      m = DateTime(m.year, m.month + 1);
    }
    return out.reversed.toList();
  }

  static String _fmtMoney(int n) {
    if (n >= 100000) return '৳${(n / 1000).toStringAsFixed(0)}k';
    if (n >= 10000) return '৳${(n / 1000).toStringAsFixed(1)}k';
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return '৳$b';
  }

  static String _fmtMeals(double v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);

  MonthlyReport _toReport(_MonthData m) {
    final l = _ledgers[m.key] ?? _LedgerSum.zero;
    return MonthlyReport(
      month: liveMonthLabel(m.start),
      mealRate: m.mealRate.toStringAsFixed(2),
      meals: _fmtMeals(m.meals),
      bazar: _fmtMoney(m.bazar),
      deposit: _fmtMoney(m.deposit),
      due: '৳${l.dueTotal}',
      credit: l.creditCount,
      overdue: l.overdueCount,
    );
  }

  MonthlyReport _liveReport(LiveMessState d) {
    final credit = d.members.where((m) => m.balance > 0).length;
    final overdueMembers = d.members.where((m) => m.balance < 0).toList();
    final due = overdueMembers.fold<int>(0, (s, m) => s - m.balance);
    return MonthlyReport(
      month: liveMonthLabel(d.monthStart),
      mealRate: d.mealRate.toDouble().toStringAsFixed(2),
      meals: _fmtMeals(d.totalMeals.toDouble()),
      bazar: _fmtMoney(d.bazarTotal.round()),
      deposit: _fmtMoney(d.totalDeposit),
      due: '৳$due',
      credit: credit,
      overdue: overdueMembers.length,
    );
  }

  /// First numeric value found under any of [keys].
  static num? _pick(Map<String, dynamic> d, List<String> keys) {
    for (final k in keys) {
      final v = d[k];
      if (v is num) return v;
    }
    return null;
  }

  void _openLive() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const MonthlySummaryScreen()),
    );
  }

  /// Loads the member ledger + member names of [m] and opens its report.
  Future<void> _openMonth(_MonthData m) async {
    final messId = _messId;
    if (messId == null) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: MessLifeColors.primary),
      ),
    );

    try {
      final mess = FirebaseFirestore.instance.collection('messes').doc(messId);
      final res = await Future.wait([
        mess.collection('months').doc(m.key).collection('member_ledger').get(),
        mess.collection('members').get(),
      ]);
      final ledger = res[0];
      final members = res[1];

      final names = <String, String>{
        for (final d in members.docs)
          d.id: ((d.data()['name'] as String?) ?? '').trim(),
      };
      final myUid = AuthService.instance.currentUser?.uid;

      final list = <ReportMember>[];
      for (final d in ledger.docs) {
        final x = d.data();
        final meals =
        (_pick(x, ['meals', 'total_meals', 'meal_count']) ?? 0).toDouble();
        final paid = (_pick(x, [
          'paid',
          'total_paid',
          'deposit',
          'total_deposit',
        ]) ??
            0)
            .round();
        final closing = _pick(x, ['closing_balance']);
        final explicitCost = _pick(x, ['total_cost', 'cost']);
        final balance =
        (closing ?? (paid - (explicitCost ?? meals * m.mealRate))).round();
        final cost = (explicitCost ?? (paid - balance)).round();
        final name = (names[d.id] ?? '').isNotEmpty
            ? names[d.id]!
            : ((x['name'] as String?) ?? '').trim();
        list.add(ReportMember(
          fullName: name.isEmpty ? 'Member' : name,
          meals: meals,
          paid: paid,
          cost: cost,
          balance: balance,
          isYou: d.id == myUid,
        ));
      }
      list.sort((a, b) {
        if (a.isYou != b.isYou) return a.isYou ? -1 : 1;
        return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
      });

      final data = MonthReportData(
        year: m.start.year,
        month: m.start.month,
        bazar: m.bazar,
        totalMeals: m.meals,
        mealRate: m.mealRate,
        isLive: false,
        members: list,
      );

      if (!mounted) return;
      nav.pop(); // close loader
      nav.push(MaterialPageRoute(
        builder: (_) => MonthlyReportScreen(report: data),
      ));
    } catch (_) {
      if (mounted) nav.pop(); // close loader
      messenger.showSnackBar(
        SnackBar(content: Text("Couldn't load ${liveMonthLabel(m.start)}")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = LiveMess.instance.state;
    final past = live == null ? const <_MonthData>[] : _pastMonths(live);
    final loadingList = live != null && _loading;
    final total = live == null ? 0 : past.length + 1;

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
              _ArchiveHeader(monthCount: total),
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(overscroll: false),
                  child: ListView(
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 22),
                    children: [
                      if (live != null) ...[
                        MonthlyReportCard(
                          report: _liveReport(live),
                          live: true,
                          onTap: _openLive,
                        ),
                        const SizedBox(height: 16),
                      ],
                      const Padding(
                        padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                        child: Text(
                          'মাসওয়ারি রিপোর্ট',
                          style: TextStyle(
                            color: MessLifeColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (loadingList)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 30),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: MessLifeColors.primary,
                            ),
                          ),
                        )
                      else if (past.isEmpty)
                        _EmptyArchive(
                          started: live == null
                              ? null
                              : liveMonthLabel(live.firstMonth),
                        ),
                      if (!loadingList)
                        for (final m in past) ...[
                          MonthlyReportCard(
                            report: _toReport(m),
                            onTap: () => _openMonth(m),
                          ),
                          const SizedBox(height: 12),
                        ],
                    ],
                  ),
                ),
              ),
              DashboardBottomNavigation(
                selectedIndex: 0,
                onSelected: (index) {
                  if (index == 0) Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyArchive extends StatelessWidget {
  const _EmptyArchive({required this.started});

  final String? started;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MessLifeColors.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.inventory_2_outlined,
              size: 32, color: MessLifeColors.primary),
          const SizedBox(height: 10),
          const Text(
            'No past reports yet',
            style: TextStyle(
              color: MessLifeColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            started == null
                ? 'Reports appear here after a month ends.'
                : 'Your mess started in $started. The first report appears '
                'here when that month ends.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: MessLifeColors.textSecondary,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ArchiveHeader extends StatelessWidget {
  const _ArchiveHeader({required this.monthCount});

  final int monthCount;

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
          padding: EdgeInsets.fromLTRB(16, top + 16, 16, 20),
          child: Row(
            children: [
              Material(
                color: const Color(0x1FFFFFFF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                  side: const BorderSide(color: Color(0x24FFFFFF)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(13),
                  onTap: () => Navigator.of(context).pop(),
                  child: const SizedBox(
                    width: 42,
                    height: 42,
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 22,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ARCHIVE',
                      style: TextStyle(
                        color: Color(0x8CFFFFFF),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      'Past Reports',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0x1FFFFFFF),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: const Color(0x24FFFFFF)),
                ),
                child: Text(
                  '$monthCount ${monthCount == 1 ? 'month' : 'months'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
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

/// One month card. [live] = the current, still-open month (shows a "Live"
/// pill); otherwise the month is over and shows a lock ("Closed").
class MonthlyReportCard extends StatelessWidget {
  const MonthlyReportCard({
    required this.report,
    required this.onTap,
    this.live = false,
    super.key,
  });

  final MonthlyReport report;
  final VoidCallback onTap;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: _card(),
    );
  }

  Widget _card() {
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
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: MessLifeColors.headerGradient,
            ),
            child: RingsOverlay(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0x1FFFFFFF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0x24FFFFFF)),
                      ),
                      child: Icon(
                        live
                            ? Icons.calendar_today_outlined
                            : Icons.description_outlined,
                        size: 21,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (live)
                            const Text(
                              'CURRENT MONTH',
                              style: TextStyle(
                                color: Color(0x8CFFFFFF),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          Text(
                            report.month,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Meal rate ৳${report.mealRate} · ${report.meals} meals',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xB3FFFFFF),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusPill(live: live),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              _ReportMetric(
                label: 'Bazar',
                value: report.bazar,
                color: MessLifeColors.success,
              ),
              const _MetricDivider(),
              _ReportMetric(
                label: 'Deposit',
                value: report.deposit,
                color: MessLifeColors.success,
              ),
              const _MetricDivider(),
              _ReportMetric(
                label: 'বকেয়া',
                value: report.due,
                color: MessLifeColors.danger,
              ),
            ],
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    live
                        ? '${report.credit} credit · ${report.overdue} overdue · still open'
                        : '${report.credit} credit · ${report.overdue} overdue',
                    style: const TextStyle(
                      color: MessLifeColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: MessLifeColors.textSecondary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.live});

  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0x3311CE7E),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0x4D9FE6C5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            live ? Icons.trending_up_rounded : Icons.lock_outline_rounded,
            size: 12,
            color: MessLifeColors.mint,
          ),
          const SizedBox(width: 4),
          Text(
            live ? 'Live' : 'Closed',
            style: const TextStyle(
              color: MessLifeColors.mint,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                color: MessLifeColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 1,
      height: 46,
      child: ColoredBox(color: MessLifeColors.border),
    );
  }
}