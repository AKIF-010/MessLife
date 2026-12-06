// File: lib/screens/system_guide_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Local colors ─────────

const _amberBg = Color(0xFFFFF3D6);
const _amberBorder = Color(0xFFF3DA9B);
const _amberText = Color(0xFFB56B0A);
const _greenBox = Color(0xFFD9EEE4);
const _greenBoxBorder = Color(0xFFBFE0D0);
const _noteBg = Color(0xFFEFF4F5);
const _tileGreen = Color(0xFFDDF0E7);

// ───────── Content model ─────────

class _Topic {
  const _Topic({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.includes,
    required this.note,
    this.adminOnly = false,
    this.adminPowers = const [],
  });

  final String emoji;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<String> includes;
  final List<String> adminPowers;
  final String note;
  final bool adminOnly;
}

const _topics = <_Topic>[
  _Topic(
    emoji: '🏠',
    title: 'Dashboard',
    subtitle: 'সবাই দেখতে পারে',
    icon: Icons.home_outlined,
    includes: [
      'আজকের meal status (on/off)',
      'এই মাসে আমার মোট খরচ',
      'Meal rate + bazar total',
      'পেন্ডিং dues reminder',
      'Quick action buttons',
    ],
    note: 'হোম স্ক্রিন — login করলেই সবাই এখানে আসবে',
  ),
  _Topic(
    emoji: '🍽️',
    title: 'Daily — Meal & Bazar',
    subtitle: 'দৈনিক কার্যক্রম',
    icon: Icons.restaurant_menu,
    includes: [
      'প্রতিদিনের meal sheet',
      'কে on কে off — সবার তালিকা',
      'Bazar এর daily entry',
      'Total bazar এই মাসে',
      'Cost per meal হিসাব',
    ],
    adminPowers: [
      'Meal on/off edit করতে পারবে',
      'Bazar entry যোগ করতে পারবে',
      'Bazar delete/edit করতে পারবে',
    ],
    note: 'Member শুধু দেখবে। Admin এ যোগ করবে ও edit করবে।',
  ),
  _Topic(
    emoji: '💰',
    title: 'Account — আমার হিসাব',
    subtitle: 'প্রতিটি member এর নিজস্ব view',
    icon: Icons.account_balance_wallet_outlined,
    includes: [
      'Overview: Rent + Utility + Meal = মোট খরচ',
      'আমার জমা vs আমার খরচ = Balance',
      'Statement: formal ledger (সব মাস)',
      'Deposit history',
      'Past months এর breakdown',
    ],
    adminPowers: [
      'যেকোনো member এর account দেখতে পারবে',
      'Deposit যোগ করতে পারবে',
      'Outstanding due add/edit করতে পারবে',
      'Rent ও utility paid/unpaid mark করতে পারবে',
    ],
    note:
    'Member নিজেরটা দেখবে, edit করতে পারবে না। Admin সবারটা দেখবে ও manage করবে।',
  ),
  _Topic(
    emoji: '⚙️',
    title: 'Admin Panel',
    subtitle: 'শুধু Admin দেখতে পারবে',
    icon: Icons.settings_outlined,
    adminOnly: true,
    includes: [
      'Seat Rent: প্রতি member এর rent set করো',
      'Utility: bill যোগ করো, per head বের করো',
      'Deposits: member এর টাকা জমা নাও',
      'Dues: বকেয়া track করো',
      'Requests: join + meal requests approve করো',
    ],
    adminPowers: [
      'Month Close: মাস শেষে snapshot নাও',
      'Report generate করো',
      'Member add/remove করো',
    ],
    note: 'এটা সম্পূর্ণ admin এর জায়গা — member দেখতে পাবে না।',
  ),
  _Topic(
    emoji: '📊',
    title: 'Reports & Archive',
    subtitle: 'সব মাসের ইতিহাস',
    icon: Icons.bar_chart_rounded,
    includes: [
      'গত মাসের summary (read-only)',
      'প্রতি মাসের: meal rate, bazar, rent, utility',
      'Per member breakdown (past months)',
      'Statistics & charts',
    ],
    adminPowers: [
      'Monthly report download/share (PDF)',
      'Month close করে snapshot save করো',
      'পুরানো dues adjust করতে পারবে',
    ],
    note:
    'Member শুধু দেখবে। Admin report বের করতে ও month close করতে পারবে।',
  ),
];

class _Step {
  const _Step({
    required this.tag,
    required this.role,
    required this.title,
    required this.icon,
    required this.tileBg,
    required this.tileFg,
    required this.tagBg,
    required this.tagFg,
  });

  final String tag;
  final String role; // Admin | Member
  final String title;
  final IconData icon;
  final Color tileBg;
  final Color tileFg;
  final Color tagBg;
  final Color tagFg;
}

const _steps = <_Step>[
  _Step(
    tag: 'মাসের শুরু',
    role: 'Admin',
    title: 'Rent ও Utility set করো',
    icon: Icons.settings_outlined,
    tileBg: Color(0xFFFFF0CC),
    tileFg: _amberText,
    tagBg: Color(0xFFFFEBC2),
    tagFg: _amberText,
  ),
  _Step(
    tag: 'প্রতিদিন',
    role: 'Admin',
    title: 'Meal on/off + Bazar entry',
    icon: Icons.restaurant_menu,
    tileBg: _tileGreen,
    tileFg: MessLifeColors.primary,
    tagBg: Color(0xFFDDF0E7),
    tagFg: MessLifeColors.primary,
  ),
  _Step(
    tag: 'যেকোনো দিন',
    role: 'Admin',
    title: 'Member deposit নাও',
    icon: Icons.attach_money_rounded,
    tileBg: _tileGreen,
    tileFg: MessLifeColors.primary,
    tagBg: Color(0xFFDDF0E7),
    tagFg: MessLifeColors.primary,
  ),
  _Step(
    tag: 'মাসের শেষ',
    role: 'Admin',
    title: 'Utility publish করো',
    icon: Icons.bolt_rounded,
    tileBg: Color(0xFFDDF8EC),
    tileFg: Color(0xFF0FA670),
    tagBg: Color(0xFFD5F6E7),
    tagFg: Color(0xFF0B8A5D),
  ),
  _Step(
    tag: 'মাসের শেষ',
    role: 'Admin',
    title: 'Report বের করো + Month close',
    icon: Icons.description_outlined,
    tileBg: Color(0xFFFBE3E5),
    tileFg: MessLifeColors.danger,
    tagBg: Color(0xFFFADADD),
    tagFg: MessLifeColors.danger,
  ),
  _Step(
    tag: 'সারামাস',
    role: 'Member',
    title: 'Member নিজের হিসাব দেখে',
    icon: Icons.visibility_outlined,
    tileBg: _tileGreen,
    tileFg: MessLifeColors.primary,
    tagBg: Color(0xFFDDF0E7),
    tagFg: MessLifeColors.primary,
  ),
];

// ───────── Screen ─────────

class SystemGuideScreen extends StatefulWidget {
  const SystemGuideScreen({super.key});

  @override
  State<SystemGuideScreen> createState() => _SystemGuideScreenState();
}

class _SystemGuideScreenState extends State<SystemGuideScreen> {
  int? _open; // only one topic is expanded at a time

  void _onNav(int index) {
    final nav = Navigator.of(context);
    switch (index) {
      case 0:
        nav.popUntil((r) => r.isFirst);
      case 1:
        nav.pushReplacement(
          MaterialPageRoute(builder: (_) => const DailyScreen()),
        );
      case 2:
        nav.pushReplacement(
          MaterialPageRoute(builder: (_) => const RequestsScreen()),
        );
      case 3:
        nav.pushReplacement(
          MaterialPageRoute(builder: (_) => const ChatsScreen()),
        );
      case 4:
        nav.pushReplacement(
          MaterialPageRoute(builder: (_) => const BazarScreen()),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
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
              const _GuideHeader(),
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(overscroll: false),
                  child: ListView(
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
                    children: [
                      const _SectionLabel('৫টি মূল বিভাগ'),
                      for (var i = 0; i < _topics.length; i++) ...[
                        _TopicCard(
                          topic: _topics[i],
                          open: _open == i,
                          onTap: () =>
                              setState(() => _open = _open == i ? null : i),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const SizedBox(height: 6),
                      const _SectionLabel('মাসিক কর্মপ্রবাহ (Admin কী কখন করবে)'),
                      const _WorkflowCard(),
                      const SizedBox(height: 20),
                      const _SectionLabel('টাকার হিসাব কীভাবে হয়'),
                      const _FormulaCard(),
                      const SizedBox(height: 20),
                      const _SectionLabel('গুরুত্বপূর্ণ নিয়মকানুন'),
                      const _RulesList(),
                      const SizedBox(height: 14),
                      const _SectionLabel('Side Panel এ কী কোথায় থাকবে'),
                      const _SidePanelCard(),
                      const SizedBox(height: 16),
                      const _RecapCard(),
                    ],
                  ),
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

class _GuideHeader extends StatelessWidget {
  const _GuideHeader();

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Material(
                    color: const Color(0x24FFFFFF),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0x33FFFFFF)),
                        ),
                        child: const Icon(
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
                          'MESSLIFE — সিস্টেম পরিকল্পনা',
                          style: TextStyle(
                            color: Color(0xFFA9C3C6),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'কী কোথায় রাখবে?',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'সব confusion এক জায়গায় দূর করো',
                          style: TextStyle(
                            color: Color(0xFFB7D3D6),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _RolePill(
                    icon: Icons.shield_outlined,
                    iconColor: Color(0xFFF5C542),
                    label: 'Admin — সব করতে পারবে',
                  ),
                  _RolePill(
                    icon: Icons.visibility_outlined,
                    iconColor: MessLifeColors.mint,
                    label: 'Member — শুধু দেখতে পারবে',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  const _RolePill({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0x2EFFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
      child: Text(
        text,
        style: const TextStyle(
          color: MessLifeColors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ───────── Expandable topic card ─────────

class _TopicCard extends StatelessWidget {
  const _TopicCard({
    required this.topic,
    required this.open,
    required this.onTap,
  });

  final _Topic topic;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = topic;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: open
              ? (t.adminOnly ? _amberBorder : MessLifeColors.border)
              : MessLifeColors.border,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14073847),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: t.adminOnly ? const Color(0xFFFFEFC7) : _tileGreen,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      t.icon,
                      size: 22,
                      color: t.adminOnly
                          ? const Color(0xFFD98A0B)
                          : MessLifeColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${t.emoji} ${t.title}',
                              style: const TextStyle(
                                color: MessLifeColors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            _Badge(adminOnly: t.adminOnly),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.subtitle,
                          style: const TextStyle(
                            color: MessLifeColors.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    open
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.chevron_right_rounded,
                    color: MessLifeColors.textPrimary,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: open
                ? _TopicBody(topic: t)
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.adminOnly});
  final bool adminOnly;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: adminOnly ? const Color(0xFFFFEBC2) : const Color(0xFFDDF3E8),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: adminOnly ? _amberBorder : const Color(0xFFBDE5D0),
        ),
      ),
      child: Text(
        adminOnly ? 'ADMIN ONLY' : 'সবাই',
        style: TextStyle(
          color: adminOnly ? _amberText : MessLifeColors.success,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: adminOnly ? 0.5 : 0,
        ),
      ),
    );
  }
}

class _TopicBody extends StatelessWidget {
  const _TopicBody({required this.topic});
  final _Topic topic;

  @override
  Widget build(BuildContext context) {
    final t = topic;
    final amberFill = t.adminOnly ? _amberBg : _amberBg;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(
        children: [
          // What it contains
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            decoration: BoxDecoration(
              color: t.adminOnly ? _amberBg : _greenBox,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: t.adminOnly ? _amberBorder : _greenBoxBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'এতে যা থাকবে',
                  style: TextStyle(
                    color:
                    t.adminOnly ? _amberText : MessLifeColors.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (final line in t.includes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: t.adminOnly
                                ? _amberText
                                : MessLifeColors.success,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            line,
                            style: const TextStyle(
                              color: MessLifeColors.textPrimary,
                              fontSize: 13.5,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          // Admin extra powers
          if (t.adminPowers.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              decoration: BoxDecoration(
                color: amberFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _amberBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 14, color: _amberText),
                      SizedBox(width: 6),
                      Text(
                        'ADMIN এর বাড়তি ক্ষমতা',
                        style: TextStyle(
                          color: _amberText,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final line in t.adminPowers)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(left: 2, top: 1),
                            child: Text(
                              '•',
                              style: TextStyle(
                                color: Color(0xFFD98A0B),
                                fontSize: 15,
                                height: 1,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              line,
                              style: const TextStyle(
                                color: MessLifeColors.textPrimary,
                                fontSize: 13.5,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          // Note
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: _noteBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.note,
                    style: const TextStyle(
                      color: MessLifeColors.textSecondary,
                      fontSize: 12,
                      height: 1.35,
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

// ───────── Monthly workflow ─────────

class _WorkflowCard extends StatelessWidget {
  const _WorkflowCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          for (var i = 0; i < _steps.length; i++)
            _StepRow(step: _steps[i], last: i == _steps.length - 1),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.last});

  final _Step step;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final s = step;
    final isAdmin = s.role == 'Admin';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: s.tileBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: s.tileFg.withValues(alpha: 0.25)),
                  ),
                  child: Icon(s.icon, size: 19, color: s.tileFg),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: MessLifeColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 12 : 16, top: 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _MiniChip(text: s.tag, bg: s.tagBg, fg: s.tagFg),
                      _MiniChip(
                        text: s.role,
                        bg: isAdmin
                            ? const Color(0xFFFFEBC2)
                            : const Color(0xFFDDF0E7),
                        fg: isAdmin ? _amberText : MessLifeColors.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    s.title,
                    style: const TextStyle(
                      color: MessLifeColors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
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

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.text, required this.bg, required this.fg});

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

// ───────── Money formula ─────────

class _FormulaCard extends StatelessWidget {
  const _FormulaCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              gradient: MessLifeColors.headerGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            clipBehavior: Clip.antiAlias,
            child: const RingsOverlay(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'প্রতি MEMBER এর মাসিক খরচ',
                    style: TextStyle(
                      color: Color(0xFFD5E6E8),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _FormulaChip('Seat Rent'),
                      _FormulaOp('+'),
                      _FormulaChip('Utility ÷ N'),
                      _FormulaOp('+'),
                      _FormulaChip('Meal × Rate'),
                      _FormulaOp('='),
                      _FormulaChip(
                        'মোট খরচ',
                        color: Color(0xFFF59E0B),
                        plain: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          const _FlowRow(
            icon: Icons.shopping_basket_outlined,
            left: 'Bazar entries',
            right: 'Cost per meal',
          ),
          const _FlowRow(
            icon: Icons.restaurant_menu,
            left: 'Meal count × rate',
            right: 'মেলের খরচ',
          ),
          const _FlowRow(
            icon: Icons.home_outlined,
            left: 'Seat Rent (set by admin)',
            right: 'প্রতি member এর rent',
            amber: true,
          ),
          const _FlowRow(
            icon: Icons.bolt_rounded,
            left: 'Utility ÷ member count',
            right: 'Utility per head',
          ),
        ],
      ),
    );
  }
}

class _FormulaChip extends StatelessWidget {
  const _FormulaChip(this.text, {this.color, this.plain = false});

  final String text;
  final Color? color;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: plain ? Colors.transparent : const Color(0x339FE6C5),
        borderRadius: BorderRadius.circular(10),
        border: plain ? null : Border.all(color: const Color(0x3D9FE6C5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color ?? MessLifeColors.mint,
          fontSize: plain ? 15 : 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _FormulaOp extends StatelessWidget {
  const _FormulaOp(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Color(0xB3FFFFFF),
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _FlowRow extends StatelessWidget {
  const _FlowRow({
    required this.icon,
    required this.left,
    required this.right,
    this.amber = false,
  });

  final IconData icon;
  final String left;
  final String right;
  final bool amber;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: amber ? const Color(0xFFFFF0CC) : _tileGreen,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon,
              size: 18,
              color: amber ? _amberText : MessLifeColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: Text(
              left,
              style: const TextStyle(
                color: MessLifeColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 14,
              color: MessLifeColors.textSecondary,
            ),
          ),
          Expanded(
            flex: 5,
            child: Text(
              right,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: MessLifeColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Rules ─────────

class _RulesList extends StatelessWidget {
  const _RulesList();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _RuleCard(
          icon: Icons.visibility_outlined,
          bg: _tileGreen,
          fg: MessLifeColors.primary,
          title: 'Member সব দেখতে পারবে',
          body:
          'Meal sheet, bazar, account, utility, rent — সব কিছু দেখতে পারবে। কিন্তু কিছু edit করতে পারবে না।',
        ),
        SizedBox(height: 10),
        _RuleCard(
          icon: Icons.shield_outlined,
          bg: Color(0xFFFFEFC7),
          fg: Color(0xFFD98A0B),
          title: 'Admin সব করতে পারবে',
          body:
          'Data যোগ করা, edit করা, delete করা, report বের করা — সব Admin এর কাজ।',
        ),
        SizedBox(height: 10),
        _RuleCard(
          icon: Icons.lock_outline_rounded,
          bg: _tileGreen,
          fg: MessLifeColors.primary,
          title: 'Month close = read-only',
          body:
          'মাস close করলে ওই মাসের data আর edit করা যাবে না। শুধু দেখা যাবে। Dues adjust করা ছাড়া।',
        ),
        SizedBox(height: 10),
        _RuleCard(
          icon: Icons.error_outline_rounded,
          bg: Color(0xFFFBE3E5),
          fg: MessLifeColors.danger,
          title: 'Due = পরের মাসে carry forward',
          body:
          'কারো বকেয়া থাকলে সেটা পরের মাসের হিসাবে যোগ হবে। Admin আলাদা Due হিসাবে track করবে।',
        ),
        SizedBox(height: 10),
        _RuleCard(
          icon: Icons.file_download_outlined,
          bg: Color(0xFFDDF8EC),
          fg: Color(0xFF0FA670),
          title: 'Month end = Report',
          body:
          'প্রতি মাস শেষে Admin PDF/image report বের করবে। সবাইকে share করা যাবে।',
        ),
      ],
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(radius: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: MessLifeColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: const TextStyle(
                    color: MessLifeColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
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

// ───────── Side panel map ─────────

class _SideItem {
  const _SideItem(this.emoji, this.name, this.desc, {this.admin = false});
  final String emoji;
  final String name;
  final String desc;
  final bool admin;
}

class _SideGroup {
  const _SideGroup(this.title, this.items);
  final String title;
  final List<_SideItem> items;
}

const _sideGroups = <_SideGroup>[
  _SideGroup('সবসময়', [
    _SideItem('🏠', 'Dashboard', 'হোম স্ক্রিন'),
    _SideItem('🔍', 'Find a Mess', 'নতুন mess খোঁজা'),
  ]),
  _SideGroup('MY MESS — সবাই দেখতে পারে', [
    _SideItem('👥', 'Members', 'সদস্য তালিকা'),
    _SideItem('🍽️', 'Meal Sheet', 'প্রতিদিনের meal'),
    _SideItem('🛒', 'Bazar', 'বাজার হিসাব'),
    _SideItem('💰', 'Account', 'আমার মাসিক হিসাব'),
    _SideItem('🏠', 'Rooms & Seats', 'ঘর ও সিট ব্যবস্থাপনা'),
    _SideItem('🏷️', 'To-Let Posts', 'খালি সিটের বিজ্ঞাপন'),
  ]),
  _SideGroup('ADMIN — শুধু Admin দেখবে', [
    _SideItem('📨', 'Requests', 'Join + Meal requests', admin: true),
    _SideItem('📊', 'Reports', 'Monthly report + close', admin: true),
  ]),
  _SideGroup('COMMUNICATION', [
    _SideItem('💬', 'Chat', 'Mess chat'),
    _SideItem('📢', 'Notice Board', 'Notice দেওয়া'),
  ]),
];

class _SidePanelCard extends StatelessWidget {
  const _SidePanelCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          for (var g = 0; g < _sideGroups.length; g++) ...[
            if (g > 0) ...[
              const SizedBox(height: 4),
              const Divider(height: 1, color: MessLifeColors.border),
              const SizedBox(height: 12),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  _sideGroups[g].title,
                  style: const TextStyle(
                    color: MessLifeColors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
            for (var i = 0; i < _sideGroups[g].items.length; i++)
              _SideRow(
                item: _sideGroups[g].items[i],
                showLine: i < _sideGroups[g].items.length - 1,
              ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _SideRow extends StatelessWidget {
  const _SideRow({required this.item, required this.showLine});

  final _SideItem item;
  final bool showLine;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: showLine
            ? const Border(
          bottom: BorderSide(color: MessLifeColors.paleGreen),
        )
            : null,
      ),
      child: Row(
        children: [
          Text(item.emoji, style: const TextStyle(fontSize: 17)),
          const SizedBox(width: 12),
          Text(
            item.name,
            style: const TextStyle(
              color: MessLifeColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              item.desc,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: MessLifeColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: item.admin
                  ? const Color(0xFFFFEBC2)
                  : const Color(0xFFDDF3E8),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              item.admin ? 'Admin' : 'All',
              style: TextStyle(
                color: item.admin ? _amberText : MessLifeColors.success,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Recap ─────────

class _RecapCard extends StatelessWidget {
  const _RecapCard();

  static const _lines = [
    'Admin = সব করে, সব দেখে',
    'Member = শুধু দেখে, edit করে না',
    'Account page = প্রতি member এর নিজস্ব হিসাব',
    'Admin Panel = শুধু admin এর কাজের জায়গা',
    'Month close করলে = report ready + data locked',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: MessLifeColors.headerGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: RingsOverlay(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '🎯 সংক্ষেপে মনে রাখো',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              for (final l in _lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.check_circle_outline_rounded,
                          size: 16,
                          color: MessLifeColors.mint,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            height: 1.3,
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
    );
  }
}

// ───────── Shared ─────────

BoxDecoration _cardDecoration({double radius = 20}) {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: MessLifeColors.border),
    boxShadow: const [
      BoxShadow(
        color: Color(0x14073847),
        blurRadius: 18,
        offset: Offset(0, 8),
      ),
    ],
  );
}