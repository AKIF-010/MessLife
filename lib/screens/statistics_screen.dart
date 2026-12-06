// File: lib/screens/statistics_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../services/user_service.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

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

String _meals(double m) => m % 1 == 0 ? m.toInt().toString() : m.toString();

// ───────── Model ─────────

class _MonthStat {
  const _MonthStat(this.bazar, this.deposit, this.meals, this.rate);
  final int bazar;
  final int deposit;
  final double meals;
  final double rate;
}

class _MemberMeals {
  const _MemberMeals(this.name, this.meals, {this.isMe = false});
  final String name;
  final double meals;
  final bool isMe;
}

class _Buyer {
  const _Buyer(this.name, this.total);
  final String name;
  final int total;
}

// ───────── Screen ─────────

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  // Sample data, oldest -> newest, newest = current month. Replace with a
  // Firestore query later.
  static const _series = <_MonthStat>[
    _MonthStat(2400, 2600, 40, 41.0),
    _MonthStat(3100, 3300, 44, 42.5),
    _MonthStat(3900, 4000, 48, 43.2),
    _MonthStat(4800, 5000, 51, 44.0),
    _MonthStat(5600, 5900, 50, 43.8),
    _MonthStat(6900, 7100, 53, 44.6),
    _MonthStat(3000, 3100, 55, 44.6),
    _MonthStat(6200, 6000, 62, 46.2),
    _MonthStat(9400, 9000, 58, 48.0),
    _MonthStat(11200, 10800, 54, 49.4),
    _MonthStat(10900, 11000, 60, 49.4),
    _MonthStat(10740, 11100, 33.5, 53.47),
  ];

  static const _buyers = <_Buyer>[
    _Buyer('Akif', 1550),
    _Buyer('Rakib', 1280),
    _Buyer('Saiful', 1140),
    _Buyer('Mushfiq', 980),
  ];

  int _range = 6; // 3, 6 or 12 months
  String _me = 'You';

  @override
  void initState() {
    super.initState();
    _loadMe();
  }

  Future<void> _loadMe() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    final dn = (user.displayName ?? '').trim();
    var name = dn.isEmpty ? '' : dn.split(RegExp(r'\s+')).first;
    try {
      final d = await UserService.instance.getUser(user.uid);
      final f = (d?['first_name'] as String?)?.trim() ?? '';
      if (f.isNotEmpty) name = f;
    } catch (_) {}
    if (name.isNotEmpty && mounted) setState(() => _me = name);
  }

  List<_MemberMeals> get _memberMeals => [
    _MemberMeals(_me, 33.5, isMe: true),
    const _MemberMeals('Sumon', 28),
    const _MemberMeals('Akif', 35),
    const _MemberMeals('Saiful', 22.5),
    const _MemberMeals('Mushfiq', 30),
    const _MemberMeals('Maruf', 25),
    const _MemberMeals('Karim', 17.5),
  ];

  /// Month at position [i] of the visible window (0 = oldest shown).
  DateTime _monthAt(int i, int count) {
    final n = DateTime.now();
    return DateTime(n.year, n.month - (count - 1 - i));
  }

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

  @override
  Widget build(BuildContext context) {
    final data = _series.sublist(_series.length - _range);
    final months = [for (var i = 0; i < data.length; i++) _monthAt(i, data.length)];

    // ── derived stats ──
    var maxMealIdx = 0;
    var maxBazarIdx = 0;
    for (var i = 1; i < data.length; i++) {
      if (data[i].meals > data[maxMealIdx].meals) maxMealIdx = i;
      if (data[i].bazar > data[maxBazarIdx].bazar) maxBazarIdx = i;
    }
    final avgRate =
        data.fold<double>(0, (s, d) => s + d.rate) / data.length;
    final topBuyer = _buyers.reduce((a, b) => a.total >= b.total ? a : b);
    final now = DateTime.now();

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
                range: _range,
                onRange: (v) => setState(() => _range = v),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                  children: [
                    _TrendCard(
                      labels: [for (final m in months) _monthsShort[m.month - 1]],
                      bazar: [for (final d in data) d.bazar.toDouble()],
                      deposit: [for (final d in data) d.deposit.toDouble()],
                    ),
                    const SizedBox(height: 14),
                    _MealBarsCard(
                      title:
                      'Member Meal Comparison — ${_monthsFull[now.month - 1]}',
                      members: _memberMeals,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _StatCard(
                            emoji: '🗓️',
                            label: 'HIGHEST MEAL MONTH',
                            value:
                            '${_monthsFull[months[maxMealIdx].month - 1]} (${_meals(data[maxMealIdx].meals)} meals)',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _StatCard(
                            emoji: '🛒',
                            label: 'HIGHEST BAZAR MONTH',
                            value:
                            '${_monthsFull[months[maxBazarIdx].month - 1]} (${_taka(data[maxBazarIdx].bazar)})',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _StatCard(
                            emoji: '💰',
                            label: 'AVERAGE MEAL RATE',
                            value: '৳${avgRate.toStringAsFixed(1)}/meal',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _StatCard(
                            emoji: '🏆',
                            label: 'TOP BAZAR BUYER',
                            value: '${topBuyer.name} (${_taka(topBuyer.total)})',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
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
  const _Header({required this.range, required this.onRange});
  final int range;
  final ValueChanged<int> onRange;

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
                  'Statistics',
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
              PopupMenuButton<int>(
                initialValue: range,
                onSelected: onRange,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 3, child: Text('Last 3 Months')),
                  PopupMenuItem(value: 6, child: Text('Last 6 Months')),
                  PopupMenuItem(value: 12, child: Text('Last 12 Months')),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Last $range Months',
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
            ],
          ),
        ),
      ),
    );
  }
}

// ───────── Bazar vs deposit chart ─────────

const _bazarColor = Color(0xFFCFEFE0);
const _depositColor = Color(0xFF11CE7E);

class _TrendCard extends StatelessWidget {
  const _TrendCard({
    required this.labels,
    required this.bazar,
    required this.deposit,
  });

  final List<String> labels;
  final List<double> bazar;
  final List<double> deposit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: MessLifeColors.navy,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E073847),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: RingsOverlay(
        alignment: const Alignment(1, 0.2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Monthly Bazar vs Deposit',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 150,
              width: double.infinity,
              child: CustomPaint(
                painter: _LineChartPainter(
                  labels: labels,
                  a: bazar,
                  b: deposit,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                _LegendDot(color: _bazarColor, label: 'Bazar'),
                SizedBox(width: 18),
                _LegendDot(color: _depositColor, label: 'Deposit'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: Color(0xCCFFFFFF),
          ),
        ),
      ],
    );
  }
}

class _LineChartPainter extends CustomPainter {
  const _LineChartPainter({
    required this.labels,
    required this.a,
    required this.b,
  });

  final List<String> labels;
  final List<double> a;
  final List<double> b;

  @override
  void paint(Canvas canvas, Size size) {
    const sidePad = 14.0;
    const topPad = 8.0;
    const labelH = 22.0;

    final n = labels.length;
    if (n < 2) return;

    final all = [...a, ...b];
    var lo = all.reduce((x, y) => x < y ? x : y);
    var hi = all.reduce((x, y) => x > y ? x : y);
    if (hi == lo) hi = lo + 1;

    final chartH = size.height - labelH - topPad - 6;
    final stepX = (size.width - sidePad * 2) / (n - 1);

    Offset pt(int i, double v) => Offset(
      sidePad + stepX * i,
      topPad + (1 - (v - lo) / (hi - lo)) * chartH,
    );

    // faint grid
    final grid = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1;
    for (var g = 0; g < 4; g++) {
      final y = topPad + chartH * g / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    void drawSeries(List<double> s, Color c) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = pt(i, s[i]);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      for (var i = 0; i < n; i++) {
        final p = pt(i, s[i]);
        canvas.drawCircle(p, 4.5, Paint()..color = MessLifeColors.navy);
        canvas.drawCircle(p, 3.4, Paint()..color = c);
      }
    }

    drawSeries(a, _bazarColor);
    drawSeries(b, _depositColor);

    // x labels
    for (var i = 0; i < n; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: const TextStyle(fontSize: 10, color: Color(0x99FFFFFF)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (sidePad + stepX * i - tp.width / 2)
          .clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(x, size.height - labelH + 6));
    }
  }

  @override
  bool shouldRepaint(_LineChartPainter old) =>
      old.labels != labels || old.a != a || old.b != b;
}

// ───────── Meal comparison bars ─────────

class _MealBarsCard extends StatelessWidget {
  const _MealBarsCard({required this.title, required this.members});
  final String title;
  final List<_MemberMeals> members;

  @override
  Widget build(BuildContext context) {
    final max = members.fold<double>(0, (m, e) => e.meals > m ? e.meals : m);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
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
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          for (final m in members)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.5),
              child: Row(
                children: [
                  SizedBox(
                    width: 58,
                    child: Text(
                      m.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: m.isMe ? FontWeight.w700 : FontWeight.w500,
                        color: m.isMe
                            ? MessLifeColors.primary
                            : MessLifeColors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) => Stack(
                        children: [
                          Container(
                            height: 16,
                            decoration: BoxDecoration(
                              color: MessLifeColors.paleGreen,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            height: 16,
                            width: max == 0 ? 0 : c.maxWidth * m.meals / max,
                            decoration: BoxDecoration(
                              gradient: MessLifeColors.headerGradient,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 42,
                    child: Text(
                      _meals(m.meals),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: MessLifeColors.textPrimary,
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
}

// ───────── Stat cards ─────────

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.emoji,
    required this.label,
    required this.value,
  });

  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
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
          Text(emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(height: 14),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: MessLifeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}