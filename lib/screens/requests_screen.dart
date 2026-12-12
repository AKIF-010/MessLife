// File: lib/screens/requests_screen.dart
import 'package:flutter/material.dart';

import '../services/live_mess.dart';
import 'daily_screen.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'dashboard_screen.dart';

// ───────── Model ─────────

enum _Kind { join, meal }

enum _Status { pending, approved, rejected }

class _Request {
  _Request({
    required this.id,
    required this.kind,
    required this.name,
    required this.detail,
    this.ago = '',
    this.phone = '',
    this.mealOn = false,
    this.status = _Status.pending,
    this.when = '',
  });

  final String id;
  final _Kind kind;
  final String name;

  /// Meal: "Lunch & Dinner · Aug 8–10". Join: "Student".
  final String detail;
  final String ago; // "1 hour ago"
  final String phone; // join requests: "01799–112233"
  final bool mealOn; // meal request: true = turn ON, false = turn OFF
  _Status status;
  String when; // history date: "Jul 21", "Just now"

  /// One line shown in History.
  String get historyLine => kind == _Kind.join
      ? 'Join · $detail'
      : 'Meal ${mealOn ? 'ON' : 'OFF'} · $detail';
}

// ───────── Screen ─────────

class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key});

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  int _tab = 0; // 0 = pending, 1 = history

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

  static const _mon = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _ago(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) {
      return '${d.inHours} hour${d.inHours == 1 ? '' : 's'} ago';
    }
    return '${d.inDays} day${d.inDays == 1 ? '' : 's'} ago';
  }

  static String _when(DateTime? t) {
    if (t == null) return '';
    final n = DateTime.now();
    if (t.year == n.year && t.month == n.month && t.day == n.day) {
      return 'Today';
    }
    return '${_mon[t.month - 1]} ${t.day}';
  }

  /// Live requests from Firestore (the admin / managers see them).
  List<_Request> get _items => [
    for (final r in LiveMess.instance.requests)
      _Request(
        id: r.id,
        kind: r.isJoin ? _Kind.join : _Kind.meal,
        name: r.name,
        detail: r.detail,
        phone: r.phone,
        mealOn: r.mealOn,
        ago: _ago(r.when),
        when: _when(r.when),
        status: switch (r.status) {
          'pending' => _Status.pending,
          'rejected' => _Status.rejected,
          _ => _Status.approved,
        },
      ),
  ];

  List<_Request> get _pending =>
      _items.where((r) => r.status == _Status.pending).toList();
  List<_Request> get _history =>
      _items.where((r) => r.status != _Status.pending).toList();

  Future<void> _decide(_Request r, {required bool approve}) async {
    LiveRequest? live;
    for (final x in LiveMess.instance.requests) {
      if (x.id == r.id) live = x;
    }
    if (live == null) return;
    try {
      await LiveMess.instance.decideRequest(live, approve: approve);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              approve
                  ? '${r.name}: request approved'
                  : '${r.name}: request rejected',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text("Couldn't save: $e")));
    }
  }

  void _onNav(int index) {
    switch (index) {
      case 0:
        Navigator.of(context).pop(); // back to the dashboard
      case 1:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const DailyScreen()),
        );
      case 2:
        break; // already here
      case 3:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ChatsScreen()),
        );
      case 4:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const BazarScreen()),
        );
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Coming soon')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = LiveMess.instance.state;
    final pending = _pending;
    return Scaffold(
      backgroundColor: MessLifeColors.background,
      body: Column(
        children: [
          _Header(
            pendingCount: pending.length,
            tab: _tab,
            onTab: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: live != null && !live.iAmManager
                ? const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Join and meal requests are handled by the mess admin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: MessLifeColors.textSecondary),
                ),
              ),
            )
                : _tab == 0
                ? _PendingTab(items: pending, onDecide: _decide)
                : _HistoryTab(items: _history),
          ),
          DashboardBottomNavigation(selectedIndex: 2, onSelected: _onNav),
        ],
      ),
    );
  }
}

// ───────── Header ─────────

class _Header extends StatelessWidget {
  const _Header({
    required this.pendingCount,
    required this.tab,
    required this.onTab,
  });

  final int pendingCount;
  final int tab;
  final ValueChanged<int> onTab;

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
            16,
          ),
          child: Column(
            children: [
              Row(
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ADMIN',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9DB8BD),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Requests',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (pendingCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: MessLifeColors.danger,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$pendingCount pending',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Row(
                  children: [
                    _SegTab(
                      label: pendingCount > 0
                          ? 'Pending ($pendingCount)'
                          : 'Pending',
                      selected: tab == 0,
                      onTap: () => onTab(0),
                    ),
                    _SegTab(
                      label: 'History',
                      selected: tab == 1,
                      onTap: () => onTab(1),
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

class _SegTab extends StatelessWidget {
  const _SegTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEEF2F4) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: selected
                  ? MessLifeColors.textPrimary
                  : const Color(0xFFC3D6D8),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────── Pending ─────────

class _PendingTab extends StatelessWidget {
  const _PendingTab({required this.items, required this.onDecide});

  final List<_Request> items;
  final void Function(_Request r, {required bool approve}) onDecide;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const _AllCaughtUp();

    final meals = items.where((r) => r.kind == _Kind.meal).toList();
    final joins = items.where((r) => r.kind == _Kind.join).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      children: [
        if (joins.isNotEmpty) ...[
          _SectionTitle(
            icon: Icons.person_add_alt_1_outlined,
            title: 'JOIN REQUESTS',
            count: joins.length,
          ),
          for (final r in joins) _PendingCard(request: r, onDecide: onDecide),
        ],
        if (meals.isNotEmpty) ...[
          _SectionTitle(
            icon: Icons.restaurant_menu,
            title: 'MEAL ON/OFF REQUESTS',
            count: meals.length,
          ),
          for (final r in meals) _PendingCard(request: r, onDecide: onDecide),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title, this.count});

  final IconData icon;
  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 10),
      child: Row(
        children: [
          Icon(icon, size: 16, color: MessLifeColors.primary),
          const SizedBox(width: 6),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.primary,
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 8),
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: MessLifeColors.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.request, required this.onDecide});

  final _Request request;
  final void Function(_Request r, {required bool approve}) onDecide;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final isMeal = r.kind == _Kind.meal;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2B35),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(name: r.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: MessLifeColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      // Join: "Student · 01799–112233". Meal: "1 hour ago".
                      isMeal ? r.ago : '${r.detail} · ${r.phone}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isMeal)
                _Pill(
                  text: r.mealOn ? 'Meal ON' : 'Meal OFF',
                  bg: r.mealOn
                      ? MessLifeColors.successBackground
                      : const Color(0xFFFFEFC2),
                  fg: r.mealOn
                      ? MessLifeColors.success
                      : MessLifeColors.warning,
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 13,
                      color: MessLifeColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      r.ago,
                      style: const TextStyle(
                        fontSize: 12,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: MessLifeColors.paleGreen,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  isMeal ? Icons.restaurant_menu : Icons.person_add_alt_1_outlined,
                  size: 14,
                  color: MessLifeColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isMeal
                        ? r.detail
                        : 'Requesting to join ${LiveMess.instance.state?.messName ?? 'your mess'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: MessLifeColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.check_circle_outline_rounded,
                  label: 'Approve',
                  fg: MessLifeColors.primary,
                  bg: MessLifeColors.paleGreen,
                  onTap: () => onDecide(r, approve: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.highlight_off_rounded,
                  label: 'Reject',
                  fg: MessLifeColors.danger,
                  bg: MessLifeColors.dangerBackground,
                  onTap: () => onDecide(r, approve: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.fg,
    required this.bg,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color fg;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 42,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllCaughtUp extends StatelessWidget {
  const _AllCaughtUp();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: MessLifeColors.brandGreen,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x3311CE7E),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'All caught up!',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'No pending requests right now',
            style: TextStyle(
              fontSize: 13,
              color: MessLifeColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── History ─────────

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({required this.items});
  final List<_Request> items;

  @override
  Widget build(BuildContext context) {
    final joins = items.where((r) => r.kind == _Kind.join).toList();
    final meals = items.where((r) => r.kind == _Kind.meal).toList();

    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No history yet',
          style: TextStyle(color: MessLifeColors.textSecondary),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      children: [
        if (joins.isNotEmpty) ...[
          const _SectionTitle(
            icon: Icons.person_add_alt_1_outlined,
            title: 'JOIN REQUESTS',
          ),
          for (final r in joins) _HistoryRow(request: r),
        ],
        if (meals.isNotEmpty) ...[
          const SizedBox(height: 4),
          const _SectionTitle(
            icon: Icons.restaurant_menu,
            title: 'MEAL REQUESTS',
          ),
          for (final r in meals) _HistoryRow(request: r),
        ],
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.request});
  final _Request request;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final approved = r.status == _Status.approved;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MessLifeColors.border),
      ),
      child: Row(
        children: [
          _Avatar(name: r.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: MessLifeColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  r.historyLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Pill(
                text: approved ? '✓ Approved' : '✕ Rejected',
                bg: approved
                    ? MessLifeColors.successBackground
                    : MessLifeColors.dangerBackground,
                fg: approved ? MessLifeColors.success : MessLifeColors.danger,
                small: true,
              ),
              const SizedBox(height: 6),
              Text(
                r.when,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: MessLifeColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────── Shared bits ─────────

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.bg,
    required this.fg,
    this.small = false,
  });

  final String text;
  final Color bg;
  final Color fg;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 10,
        vertical: small ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(small ? 8 : 10),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: small ? 11 : 12,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

const _avatarPalette = <(Color, Color)>[
  (Color(0xFFD6EEF2), Color(0xFF127A8A)),
  (Color(0xFFFDE6D2), Color(0xFFD2622A)),
  (Color(0xFFEBDDF7), Color(0xFF7B3FB0)),
  (Color(0xFFDDE9E1), Color(0xFF3E6B52)),
  (Color(0xFFF7DDEA), Color(0xFFC0306E)),
  (Color(0xFFE4E8EC), Color(0xFF475569)),
];

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final letter = trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
    final p = _avatarPalette[trimmed.codeUnits.fold<int>(0, (a, b) => a + b) %
        _avatarPalette.length];
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.$1,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.$2.withValues(alpha: 0.3)),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: p.$2,
        ),
      ),
    );
  }
}