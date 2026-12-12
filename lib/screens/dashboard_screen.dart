// File: lib/screens/monthly_summary_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/live_mess.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _monthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];
const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _taka(num n) {
  final s = n.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '৳$b';
}

String _signedTaka(num n) {
  final r = n.round();
  if (r == 0) return _taka(0);
  return r < 0 ? '−${_taka(r)}' : '+${_taka(r)}';
}

String _meals(double v) => v % 1 == 0
    ? v.toInt().toString()
    : double.parse(v.toStringAsFixed(2)).toString();

String _firstWord(String full) {
  final t = full.trim();
  return t.isEmpty ? '' : t.split(RegExp(r'\s+')).first;
}

// ───────── Screen ─────────

class MonthlySummaryScreen extends StatefulWidget {
  const MonthlySummaryScreen({super.key});

  @override
  State<MonthlySummaryScreen> createState() => _MonthlySummaryScreenState();
}

class _MonthlySummaryScreenState extends State<MonthlySummaryScreen> {
  @override
  void initState() {
    super.initState();
    LiveMess.instance.start();
  }

  Future<void> _reload() async {
    if (LiveMess.instance.error != null || LiveMess.instance.state == null) {
      LiveMess.instance.restart();
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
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
              _Header(monthLabel: '${_monthsShort[now.month - 1]} ${now.year}'),
              Expanded(
                child: ListenableBuilder(
                  listenable: LiveMess.instance,
                  builder: (context, _) => _body(now),
                ),
              ),
              DashboardBottomNavigation(selectedIndex: 0, onSelected: _onNav),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(DateTime now) {
    final live = LiveMess.instance;
    final d = live.state;

    if (d == null) {
      if (live.loading) {
        return const Center(
          child: CircularProgressIndicator(color: MessLifeColors.primary),
        );
      }
      final failed = live.error != null;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                failed ? Icons.cloud_off_rounded : Icons.home_work_outlined,
                size: 34,
                color: MessLifeColors.primary,
              ),
              const SizedBox(height: 12),
              Text(
                failed ? "Couldn't load your mess" : "You're not in a mess yet",
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: MessLifeColors.primary,
                  side: const BorderSide(color: MessLifeColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final me = d.me;

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: RefreshIndicator(
        color: MessLifeColors.primary,
        onRefresh: _reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          children: [
            _MessStatsCard(
              totalMeals: d.totalMeals.toDouble(),
              mealRate: d.mealRate.toDouble(),
              totalBazar: d.bazarTotal.round(),
            ),
            const SizedBox(height: 14),
            if (me != null) ...[
              _MyCostCard(
                monthName: _monthsFull[now.month - 1].toUpperCase(),
                year: now.year,
                seatRent: me.rent.round(),
                utility: me.utility.round(),
                meals: me.meals.toDouble(),
                mealRate: d.mealRate.toDouble(),
                mealCost: me.mealCost.round(),
                total: me.cost.round(),
              ),
              const SizedBox(height: 20),
            ],
            const Padding(
              padding: EdgeInsets.only(left: 2, bottom: 10),
              child: Text(
                'Member Summary',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
            ),
            _MemberTable(members: d.members),
          ],
        ),
      ),
    );
  }
}

// ───────── Header ─────────

class _Header extends StatelessWidget {
  const _Header({required this.monthLabel});
  final String monthLabel;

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
                  'Monthly Summary',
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
              Container(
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
                child: Text(
                  monthLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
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

// ───────── Mess-wide stats ─────────

class _MessStatsCard extends StatelessWidget {
  const _MessStatsCard({
    required this.totalMeals,
    required this.mealRate,
    required this.totalBazar,
  });

  final double totalMeals;
  final double mealRate;
  final int totalBazar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
          const Text(
            'MESS-WIDE STATS',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: MessLifeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              children: [
                _Stat(value: _meals(totalMeals), label: 'TOTAL MEALS'),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: MessLifeColors.border,
                ),
                _Stat(
                  value: '৳${mealRate.toStringAsFixed(2)}',
                  label: 'MEAL RATE',
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: MessLifeColors.border,
                ),
                _Stat(value: _taka(totalBazar), label: 'TOTAL BAZAR'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.navy,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: MessLifeColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── My cost ─────────

class _MyCostCard extends StatelessWidget {
  const _MyCostCard({
    required this.monthName,
    required this.year,
    required this.seatRent,
    required this.utility,
    required this.meals,
    required this.mealRate,
    required this.mealCost,
    required this.total,
  });

  final String monthName;
  final int year;
  final int seatRent;
  final int utility;
  final double meals;
  final double mealRate;
  final int mealCost;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: MessLifeColors.mint, width: 1.6),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14073847),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MY COST — $monthName $year',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: MessLifeColors.primary,
            ),
          ),
          const SizedBox(height: 10),
          _CostRow(title: 'Seat Rent', amount: _taka(seatRent)),
          const _DashedLine(),
          _CostRow(title: 'Utility (per head)', amount: _taka(utility)),
          const _DashedLine(),
          _CostRow(
            title:
            'Meal Cost (${_meals(meals)} meals × ৳${mealRate.toStringAsFixed(2)})',
            amount: _taka(mealCost),
          ),
          const _DashedLine(),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              gradient: MessLifeColors.headerGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x38073847),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: RingsOverlay(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 20,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'TOTAL THIS MONTH',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: Color(0xB3FFFFFF),
                        ),
                      ),
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _taka(total),
                          style: const TextStyle(
                            fontSize: 30,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CostRow extends StatelessWidget {
  const _CostRow({required this.title, required this.amount});
  final String title;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ),
          const Spacer(),
          Text(
            amount,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final count = (c.maxWidth / 6).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
                (_) => const SizedBox(
              width: 3,
              height: 1,
              child: ColoredBox(color: MessLifeColors.border),
            ),
          ),
        );
      },
    );
  }
}

// ───────── Member table ─────────

class _MemberTable extends StatelessWidget {
  const _MemberTable({required this.members});
  final List<LiveMember> members;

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
            color: MessLifeColors.paleGreen,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: const Row(
              children: [
                Expanded(flex: 34, child: _TH('MEMBER')),
                Expanded(flex: 14, child: _TH('MEALS', right: true)),
                Expanded(flex: 19, child: _TH('TOTAL', right: true)),
                Expanded(flex: 19, child: _TH('PAID', right: true)),
                Expanded(flex: 20, child: _TH('BAL', right: true)),
              ],
            ),
          ),
          for (final m in members) _row(m),
        ],
      ),
    );
  }

  Widget _row(LiveMember m) {
    final name = _firstWord(m.name);
    final bal = m.balance;
    final negative = bal < 0;

    Widget cell(int flex, String text, {Color? color, FontWeight? weight}) {
      return Expanded(
        flex: flex,
        child: Align(
          alignment: Alignment.centerRight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: weight ?? FontWeight.w600,
                color: color ?? MessLifeColors.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: m.isMe ? MessLifeColors.mintTint : Colors.white,
        border: const Border(
          top: BorderSide(color: MessLifeColors.paleGreen),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 34,
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: MessLifeColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    m.isMe ? '$name (me)' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: m.isMe ? FontWeight.w800 : FontWeight.w500,
                      color: MessLifeColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          cell(14, _meals(m.meals.toDouble()), weight: FontWeight.w500),
          cell(19, _taka(m.cost)),
          cell(19, _taka(m.paid), color: MessLifeColors.success),
          cell(
            20,
            _signedTaka(bal),
            color: bal == 0
                ? MessLifeColors.textSecondary
                : (negative ? MessLifeColors.danger : MessLifeColors.success),
            weight: FontWeight.w800,
          ),
        ],
      ),
    );
  }
}

class _TH extends StatelessWidget {
  const _TH(this.text, {this.right = false});
  final String text;
  final bool right;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: right ? TextAlign.right : TextAlign.left,
    style: const TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.4,
      color: MessLifeColors.textSecondary,
    ),
  );
}