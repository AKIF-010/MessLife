// File: lib/screens/archive_screen.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../services/live_mess.dart';
import 'dashboard_screen.dart';
import 'monthly_report_screen.dart';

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

class _ClosedMonthData {
  const _ClosedMonthData({
    required this.key,
    required this.start,
    required this.meals,
    required this.mealRate,
    required this.bazar,
    required this.deposit,
  });

  final String key; // "MM_YYYY"
  final DateTime start;
  final double meals;
  final double mealRate;
  final int bazar;
  final int deposit;

  static double _n(dynamic v) => (v as num?)?.toDouble() ?? 0;

  static _ClosedMonthData? fromDoc(
      QueryDocumentSnapshot<Map<String, dynamic>> d,
      ) {
    final parts = d.id.split('_');
    if (parts.length != 2) return null;
    final m = int.tryParse(parts[0]);
    final y = int.tryParse(parts[1]);
    if (m == null || y == null) return null;
    final data = d.data();
    return _ClosedMonthData(
      key: d.id,
      start: DateTime(y, m),
      meals: _n(data['total_mess_meals']),
      mealRate: _n(data['meal_rate']),
      bazar: _n(data['total_bazar_cost']).round(),
      deposit: _n(data['total_deposit']).round(),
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

/// "Past Reports" – opened from "View complete monthly report" on the dashboard.
///
/// Realtime: closed (locked) months of THIS mess stream live from Firestore.
/// Tapping a month loads that month's member_ledger + members and opens
/// [MonthlyReportScreen] with real data.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  String? _messId;
  bool _loading = true;
  List<_ClosedMonthData> _months = const [];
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
    _months = const [];
    _ledgers.clear();
    _loading = true;

    _sub = FirebaseFirestore.instance
        .collection('messes')
        .doc(messId)
        .collection('months')
        .where('status', isEqualTo: 'locked')
        .snapshots()
        .listen(
          (snap) {
        if (_messId != messId) return;
        final currentKey = LiveMess.instance.state?.monthKey;
        final list = <_ClosedMonthData>[];
        for (final d in snap.docs) {
          if (d.id == currentKey) continue;
          final m = _ClosedMonthData.fromDoc(d);
          if (m != null) list.add(m);
        }
        list.sort((a, b) => b.start.compareTo(a.start));
        if (!mounted) return;
        setState(() {
          _months = list;
          _loading = false;
        });
        for (final m in list) {
          if (!_ledgers.containsKey(m.key)) _loadLedger(messId, m.key);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _loading = false);
      },
    );
  }

  // A locked month's ledger is immutable, so fetch once and cache.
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

  MonthlyReport _toReport(_ClosedMonthData m) {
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

  /// First numeric value found under any of [keys].
  static num? _pick(Map<String, dynamic> d, List<String> keys) {
    for (final k in keys) {
      final v = d[k];
      if (v is num) return v;
    }
    return null;
  }

  /// Loads the member ledger + member names of [m] and opens the report.
  Future<void> _openMonth(_ClosedMonthData m) async {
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
    final entries = [for (final m in _months) (m, _toReport(m))];
    final loadingList = live != null && _loading;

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
              _ArchiveHeader(monthCount: entries.length),
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(overscroll: false),
                  child: ListView(
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 22),
                    children: [
                      if (live != null)
                        _LiveReportCard(
                          title: liveMonthLabel(live.monthStart),
                          onOpen: () => Navigator.of(context).pop(),
                        ),
                      const SizedBox(height: 16),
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
                      else if (entries.isEmpty)
                        _EmptyArchive(
                          started: live == null
                              ? null
                              : liveMonthLabel(live.firstMonth),
                        ),
                      for (final e in entries) ...[
                        MonthlyReportCard(
                          report: e.$2,
                          onTap: () => _openMonth(e.$1),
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
                ? 'Reports appear here after a month is closed.'
                : 'Your mess started in $started. The first report appears '
                'here after that month is closed.',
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

/// Link back to the current month's live report (the dashboard).
class _LiveReportCard extends StatelessWidget {
  const _LiveReportCard({required this.title, required this.onOpen});

  final String title;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MessLifeColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: MessLifeColors.mintTint,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.insights_rounded,
                    size: 18,
                    color: MessLifeColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: MessLifeColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        'Current month · still open',
                        style: TextStyle(
                          color: MessLifeColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          InkWell(
            onTap: onOpen,
            child: const SizedBox(
              width: double.infinity,
              height: 40,
              child: Center(
                child: Text(
                  'See live figures on Home ›',
                  style: TextStyle(
                    color: MessLifeColors.primary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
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

class MonthlyReportCard extends StatelessWidget {
  const MonthlyReportCard({
    required this.report,
    required this.onTap,
    super.key,
  });

  final MonthlyReport report;
  final VoidCallback onTap;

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
                      child: const Icon(
                        Icons.description_outlined,
                        size: 21,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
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
                    const _ClosedPill(),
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
                    '${report.credit} credit · ${report.overdue} overdue',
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

class _ClosedPill extends StatelessWidget {
  const _ClosedPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0x3311CE7E),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0x4D9FE6C5)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_outline_rounded,
              size: 12, color: MessLifeColors.mint),
          SizedBox(width: 4),
          Text(
            'Closed',
            style: TextStyle(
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