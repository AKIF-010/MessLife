// File: lib/screens/dashboard_screen/dashboard_page.dart
import 'dart:async' show StreamSubscription;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/mess_info.dart';
import '../../services/auth_service.dart';
import '../../services/feed_service.dart';
import '../../services/live_mess.dart';
import '../../services/user_service.dart';
import '../activity_notices_screen.dart';
import '../archive_screen.dart';
import '../bazar_screen.dart';
import '../chats_screen.dart';
import '../daily_screen.dart';
import '../mess_setup_card.dart';
import '../monthly_summary_screen.dart';
import '../requests_screen.dart';
import '../side_menu.dart';
import 'bottom_navigation.dart';
import 'cells.dart';
import 'formatters.dart';
import 'header.dart';
import 'member_stats.dart';
import 'models.dart';
import 'my_cost_card.dart';
import 'theme.dart';

class DashboardScreen extends StatefulWidget {
  /// [mess] is the user's mess as already known by the caller (for example
  /// HomeScreen). It is only used for the header name / member count while the
  /// real figures load; every number on the screen comes from the live
  /// [LiveMess] service.
  const DashboardScreen({this.mess, super.key});

  final MessInfo? mess;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int selectedNavigationIndex = 0;
  final _scroll = ScrollController();

  /// First name of the signed-in user (from Firestore users/{uid}).
  String _firstName = '';

  /// Activity + notices that arrived since the user last opened the bell.
  /// Live (FeedService.unreadCount); the red dot on the bell shows while > 0.
  int _unread = 0;
  StreamSubscription<int>? _unreadSub;

  MessInfo? get _m => widget.mess;

  /// Everything below is LIVE: LiveMess listens to Firestore and calls
  /// [_onLive] on every change (new member, new payment, new bazar entry...).
  LiveMessState? get _data => LiveMess.instance.state;
  bool get _loading => LiveMess.instance.loading;
  Object? get _error => LiveMess.instance.error;

  @override
  void initState() {
    super.initState();
    LiveMess.instance.addListener(_onLive);
    LiveMess.instance.start();
    _loadProfile();
    _watchUnread();
  }

  void _onLive() {
    if (mounted) setState(() {});
  }

  void _watchUnread() {
    final uid = AuthService.instance.currentUser?.uid;
    if (uid == null) return;
    _unreadSub = FeedService.instance.unreadCount(uid).listen((n) {
      if (mounted) setState(() => _unread = n);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    LiveMess.instance.removeListener(_onLive);
    _unreadSub?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  String _fallbackName() {
    final dn = (AuthService.instance.currentUser?.displayName ?? '').trim();
    return firstWord(dn);
  }

  Future<void> _loadProfile() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    var name = _fallbackName();
    try {
      final data = await UserService.instance.getUser(user.uid);
      final first = (data?['first_name'] as String?)?.trim() ?? '';
      if (first.isNotEmpty) name = firstWord(first);
    } catch (_) {
      // Offline or rules issue: keep the Google/Auth display name fallback.
    }
    if (mounted) setState(() => _firstName = name);
  }

  /// Pull-to-refresh / Retry. Data is already live, so this only re-attaches
  /// the listeners when something went wrong.
  Future<void> _load() async {
    if (LiveMess.instance.error != null || LiveMess.instance.state == null) {
      LiveMess.instance.restart();
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  /// Opens a screen on top of the dashboard and refreshes when it closes.
  void _push(Widget page) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => page))
        .then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openBazar() => _push(const BazarScreen());
  void _openSummary() => _push(const MonthlySummaryScreen());

  /// "View complete monthly report": live current month + locked past months.
  void _openArchive() => _push(const ArchiveScreen());

  /// The bell in the header (and "Recent activity"): activity log + notices of
  /// the mess, live from Firestore.
  void _openNotices() => _push(const ActivityNoticesScreen());

  static String _todayText() {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final n = DateTime.now();
    return '${days[n.weekday - 1]}, ${n.day} ${kMonthsFull[n.month - 1]} ${n.year}';
  }

  List<MemberStat> _memberStats(LiveMessState d) => [
    for (final m in d.members)
      MemberStat(
        firstWord(m.name),
        m.meals,
        m.cost,
        m.paid,
        m.balance,
        isCurrentUser: m.isMe,
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final d = _data;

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
              Expanded(
                child: Stack(
                  children: [
                    ScrollConfiguration(
                      // No bounce / stretch at the top and bottom.
                      behavior: ScrollConfiguration.of(context)
                          .copyWith(overscroll: false),
                      child: RefreshIndicator(
                        color: MessLifeColors.primary,
                        edgeOffset: MediaQuery.paddingOf(context).top + 24,
                        onRefresh: _load,
                        child: SingleChildScrollView(
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: ClampingScrollPhysics(),
                          ),
                          child: Column(
                            children: [
                              DashboardHeader(
                                firstName: _firstName,
                                dateText: _todayText(),
                                messName: d?.messName ??
                                    _m?.name ??
                                    (_loading ? 'Loading…' : 'No mess'),
                                memberCount:
                                d?.members.length ?? _m?.memberCount,
                                messCode: d?.code ?? _m?.code,
                                costCard: d == null
                                    ? null
                                    : MessCostCard(
                                  bazar: d.bazarTotal.toDouble(),
                                  meals: d.totalMeals.toDouble(),
                                  mealRate: d.mealRate.toDouble(),
                                  deposit: d.totalDeposit,
                                  net: d.net,
                                ),
                                onMenu: () => showSideMenu(
                                  context,
                                  messName: d?.messName ?? _m?.name,
                                ),
                                // Bell -> Activity & Notices. The red dot is
                                // real: it shows only while something new waits.
                                onNotifications: _openNotices,
                                notificationDot: _unread > 0,
                              ),
                              const SizedBox(height: 18),
                              if (d == null) _stateCard() else ..._content(d),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Status bar area: transparent at the top (header shows
                    // through), solid once scrolled, so content never mixes
                    // with the clock.
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _scroll,
                          builder: (context, _) {
                            final offset =
                            _scroll.hasClients ? _scroll.offset : 0.0;
                            final t = (offset / 24).clamp(0.0, 1.0);
                            return Container(
                              height: MediaQuery.paddingOf(context).top,
                              color: MessLifeColors.navy.withValues(alpha: t),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              DashboardBottomNavigation(
                selectedIndex: selectedNavigationIndex,
                onSelected: (index) {
                  switch (index) {
                    case 0:
                      return; // already on Home
                    case 1:
                      _push(const DailyScreen());
                    case 2:
                      _push(const RequestsScreen());
                    case 3:
                      _push(const ChatsScreen());
                    case 4:
                      _openBazar();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Loading / error / "not in a mess" placeholder under the header.
  Widget _stateCard() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: CircularProgressIndicator(color: MessLifeColors.primary),
      );
    }

    final failed = _error != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 22),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: MessLifeColors.border),
        ),
        child: Column(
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
            const SizedBox(height: 6),
            Text(
              failed
                  ? 'Check your connection and try again.'
                  : 'Create a mess or join one with a mess code to see your '
                  'dashboard.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: MessLifeColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _load,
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

  List<Widget> _content(LiveMessState d) {
    final credit = d.members.where((m) => m.balance > 0).toList();
    final due = d.members.where((m) => m.balance < 0).toList();
    final creditSum = credit.fold<int>(0, (s, m) => s + m.balance);
    final dueSum = due.fold<int>(0, (s, m) => s - m.balance);

    String count(int n) => '$n ${n == 1 ? 'member' : 'members'}';

    return [
      _sectionHeader(
        title: 'QUICK ACTIONS',
        action: 'Recent activity',
        onAction: _openNotices,
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Expanded(
              child: QuickActionCell(
                icon: Icons.shopping_basket_outlined,
                title: 'Bazar',
                subtitle: 'Add expense',
                iconColor: const Color(0xFFB56B0A),
                iconBackground: MessLifeColors.warningBackground,
                onTap: _openBazar,
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: QuickActionCell(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Payment',
                subtitle: 'Record money',
                iconColor: MessLifeColors.information,
                iconBackground: MessLifeColors.informationBackground,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: QuickActionCell(
                icon: Icons.bar_chart_rounded,
                title: 'Summary',
                subtitle: 'View month',
                iconColor: MessLifeColors.primary,
                iconBackground: MessLifeColors.mintTint,
                onTap: _openSummary,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Expanded(
              child: BalanceSummaryCell(
                label: 'EXTRA CREDIT',
                amount:
                creditSum > 0 ? '+${formatTaka(creditSum)}' : formatTaka(0),
                memberText: count(credit.length),
                icon: Icons.trending_up_rounded,
                foreground: MessLifeColors.success,
                background: MessLifeColors.successBackground,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: BalanceSummaryCell(
                label: 'OVERDUE',
                amount: formatTaka(dueSum),
                memberText: count(due.length),
                icon: Icons.error_outline_rounded,
                foreground: MessLifeColors.danger,
                background: MessLifeColors.dangerBackground,
              ),
            ),
          ],
        ),
      ),
      // Live "Create a mess" info: rooms, seats, rent, utility, meals, cutoff.
      const SizedBox(height: 14),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: MessSetupCard(),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: MemberStatsCard(
          members: _memberStats(d),
          onViewReport: _openArchive,
        ),
      ),
      if (d.me != null) ...[
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 22),
          child: MyCostCard(data: d, me: d.me!),
        ),
      ] else
        const SizedBox(height: 22),
    ];
  }

  Widget _sectionHeader({
    required String title,
    required String action,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              color: MessLifeColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const Spacer(),
          // A bigger tap area than the text itself.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                action,
                style: const TextStyle(
                  color: MessLifeColors.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}