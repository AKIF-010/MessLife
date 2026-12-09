import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dashboard_screen.dart';
import '../services/live_mess.dart';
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

/// "Past Reports" – opened from "View complete monthly report" on the dashboard.
///
/// Only months that really belong to THIS mess are listed: from the month the
/// mess was created up to last month, and only once they were closed. A mess
/// created this month therefore has no past reports yet.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  Future<List<LiveClosedMonth>>? _closed;
  String? _loadedFor; // messId + current month the list was loaded for

  @override
  void initState() {
    super.initState();
    LiveMess.instance.addListener(_onLive);
    LiveMess.instance.start();
  }

  @override
  void dispose() {
    LiveMess.instance.removeListener(_onLive);
    super.dispose();
  }

  void _onLive() {
    if (mounted) setState(() {});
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

  MonthlyReport _toReport(LiveClosedMonth m) => MonthlyReport(
    month: liveMonthLabel(m.month),
    mealRate: m.mealRate.toStringAsFixed(2),
    meals: _fmtMeals(m.meals),
    bazar: _fmtMoney(m.bazar),
    deposit: _fmtMoney(m.deposit),
    due: '৳${m.dueTotal}',
    credit: m.creditCount,
    overdue: m.overdueCount,
  );

  void _openMonth(BuildContext context, MonthlyReport report) {
    final detail = reportDetailFor(report.month);
    if (detail == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${report.month}: report data not available yet')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MonthlyReportScreen(report: detail)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final live = LiveMess.instance.state;
    // (Re)load the closed months when the mess or the calendar month changes.
    if (live != null) {
      final token = '${live.messId}|${live.monthKey}';
      if (_loadedFor != token) {
        _loadedFor = token;
        _closed = LiveMess.instance.loadClosedMonths();
      }
    }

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
          body: FutureBuilder<List<LiveClosedMonth>>(
            future: _closed,
            builder: (context, snap) {
              final reports = [
                for (final m in snap.data ?? const <LiveClosedMonth>[])
                  _toReport(m),
              ];
              final loadingList =
                  live != null && snap.connectionState != ConnectionState.done;
              return Column(
                children: [
                  _ArchiveHeader(monthCount: reports.length),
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
                              // Home already shows the live figures.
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
                          else if (reports.isEmpty)
                            _EmptyArchive(
                              started: live == null
                                  ? null
                                  : liveMonthLabel(live.firstMonth),
                            ),
                          for (final report in reports) ...[
                            MonthlyReportCard(
                              report: report,
                              onTap: () => _openMonth(context, report),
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
              );
            },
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
                  '$monthCount months',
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
                      Text(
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
          Icon(Icons.lock_outline_rounded, size: 12, color: MessLifeColors.mint),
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