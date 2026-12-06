// File: lib/screens/monthly_summary_screen.dart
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

const _monthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];
const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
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

String _signedTaka(int n) => n < 0 ? '−${_taka(n)}' : '+${_taka(n)}';

String _meals(double m) => m % 1 == 0 ? m.toInt().toString() : m.toString();

// ───────── Model ─────────

class _Member {
  const _Member(this.name, this.meals, this.paid, {this.isMe = false});
  final String name;
  final double meals;
  final int paid;
  final bool isMe;
}

// ───────── Screen ─────────

class MonthlySummaryScreen extends StatefulWidget {
  const MonthlySummaryScreen({super.key});

  @override
  State<MonthlySummaryScreen> createState() => _MonthlySummaryScreenState();
}

class _MonthlySummaryScreenState extends State<MonthlySummaryScreen> {
  // Sample data until it is stored in Firestore. The same numbers are shown
  // for every month; only the labels change.
  static const int _seatRent = 2500;
  static const int _utility = 480;
  static const double _mealRate = 53.47;
  static const double _messTotalMeals = 191.5;
  static const int _messTotalBazar = 10740;

  late DateTime _month = DateTime(
    DateTime.now().year,
    DateTime.now().month,
  );
  bool _utilityOpen = false;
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

  List<_Member> get _members => [
    _Member(_me, 33.5, 3500, isMe: true),
    const _Member('Sumon', 28, 4000),
    const _Member('Akif', 35, 4200),
    const _Member('Saiful', 22.5, 3000),
    const _Member('Mushfiq', 30, 3800),
  ];

  int _mealCost(double meals) => (meals * _mealRate).round();
  int _total(_Member m) => _seatRent + _utility + _mealCost(m.meals);

  /// Last 12 months, newest first.
  List<DateTime> get _monthOptions {
    final n = DateTime.now();
    return [for (var i = 0; i < 12; i++) DateTime(n.year, n.month - i)];
  }

  String _short(DateTime d) => '${_monthsShort[d.month - 1]} ${d.year}';

  Future<void> _pickMonth() async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Theme(
        data: buildMessLifeTheme(),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: MessLifeColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Select month',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: MessLifeColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final m in _monthOptions)
                        ListTile(
                          title: Text(
                            '${_monthsFull[m.month - 1]} ${m.year}',
                            style: TextStyle(
                              fontWeight: m == _month
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: MessLifeColors.textPrimary,
                            ),
                          ),
                          trailing: m == _month
                              ? const Icon(Icons.check_circle_rounded,
                              color: MessLifeColors.primary)
                              : null,
                          onTap: () => Navigator.of(ctx).pop(m),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _month = picked;
        _utilityOpen = false;
      });
    }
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
    final members = _members;
    final me = members.firstWhere((m) => m.isMe);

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
              _Header(monthLabel: _short(_month), onMonth: _pickMonth),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                  children: [
                    _MessStatsCard(
                      totalMeals: _messTotalMeals,
                      mealRate: _mealRate,
                      totalBazar: _messTotalBazar,
                    ),
                    const SizedBox(height: 14),
                    _MyCostCard(
                      monthName: _monthsFull[_month.month - 1].toUpperCase(),
                      year: _month.year,
                      seatRent: _seatRent,
                      utility: _utility,
                      meals: me.meals,
                      mealRate: _mealRate,
                      mealCost: _mealCost(me.meals),
                      total: _total(me),
                      utilityOpen: _utilityOpen,
                      onUtility: () =>
                          setState(() => _utilityOpen = !_utilityOpen),
                    ),
                    const SizedBox(height: 20),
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
                    _MemberTable(
                      members: members,
                      total: _total,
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
  const _Header({required this.monthLabel, required this.onMonth});
  final String monthLabel;
  final VoidCallback onMonth;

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
              Material(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(99),
                child: InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: onMonth,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          monthLabel,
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
    required this.utilityOpen,
    required this.onUtility,
  });

  final String monthName;
  final int year;
  final int seatRent;
  final int utility;
  final double meals;
  final double mealRate;
  final int mealCost;
  final int total;
  final bool utilityOpen;
  final VoidCallback onUtility;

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
          InkWell(
            onTap: onUtility,
            child: _CostRow(
              title: 'Utility (per head)',
              amount: _taka(utility),
              trailing: AnimatedRotation(
                turns: utilityOpen ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: MessLifeColors.textSecondary,
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: utilityOpen
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: const Padding(
              padding: EdgeInsets.only(top: 2),
              child: UtilityBreakdown(),
            ),
          ),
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
                    Text(
                      _taka(total),
                      style: const TextStyle(
                        fontSize: 30,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        color: Colors.white,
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
  const _CostRow({required this.title, required this.amount, this.trailing});
  final String title;
  final String amount;
  final Widget? trailing;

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
          if (trailing != null) ...[
            const SizedBox(width: 4),
            trailing!,
          ],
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
  const _MemberTable({required this.members, required this.total});
  final List<_Member> members;
  final int Function(_Member) total;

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

  Widget _row(_Member m) {
    final t = total(m);
    final bal = m.paid - t;
    final negative = bal < 0;

    Widget cell(int flex, String text,
        {Color? color, FontWeight? weight}) {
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
                    m.name.isEmpty ? '?' : m.name.characters.first.toUpperCase(),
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
                    m.isMe ? '${m.name} (me)' : m.name,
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
          cell(14, _meals(m.meals), weight: FontWeight.w500),
          cell(19, _taka(t)),
          cell(19, _taka(m.paid), color: MessLifeColors.success),
          cell(
            20,
            negative ? '−${_taka(bal)}' : '+${_taka(bal)}',
            color: negative ? MessLifeColors.danger : MessLifeColors.success,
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