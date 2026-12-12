// File: lib/screens/activity_notices_screen.dart
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseException;
import 'package:flutter/material.dart';

import '../core/firestore_paths.dart' show dhakaNow;
import '../services/auth_service.dart';
import '../services/feed_service.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart'; // MessLifeColors, RingsOverlay, DashboardBottomNavigation
import 'requests_screen.dart';

/// Opened from the bell on the Home screen. Everything comes live from
/// Firestore: messes/{id}/activity_logs and messes/{id}/notices.
class ActivityNoticesScreen extends StatefulWidget {
  const ActivityNoticesScreen({super.key});

  @override
  State<ActivityNoticesScreen> createState() => _ActivityNoticesScreenState();
}

class _ActivityNoticesScreenState extends State<ActivityNoticesScreen> {
  String? _uid;
  FeedScope? _scope;
  DateTime? _seen; // previous visit: newer items get the NEW badge
  Object? _error;
  bool _checking = true;
  bool _gotActivity = false;
  bool _gotNotices = false;
  List<FeedItem> _activity = const [];
  List<FeedItem> _notices = const [];
  StreamSubscription<List<FeedItem>>? _aSub;
  StreamSubscription<List<FeedItem>>? _nSub;

  int _tab = 0; // 0 All, 1 Activity, 2 Notices
  String _filter = 'all';

  static const _filters = [
    ('all', 'All'),
    ('payment', 'Payments'),
    ('bazar', 'Bazar'),
    ('meal', 'Meals'),
    ('member', 'Members'),
    ('settings', 'Settings'),
  ];

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final user = AuthService.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _checking = false);
      return;
    }
    _uid = user.uid;
    try {
      final scope = await FeedService.instance.scopeOf(user.uid);
      if (!mounted) return;
      if (scope == null) {
        setState(() => _checking = false);
        return;
      }
      final seen = await FeedService.instance.lastSeen(user.uid, scope.messId);
      if (!mounted) return;
      setState(() {
        _scope = scope;
        _seen = seen;
        _checking = false;
      });
      _aSub = FeedService.instance.activityStream(scope.messId).listen((v) {
        if (!mounted) return;
        setState(() {
          _activity = v;
          _gotActivity = true;
        });
      }, onError: _fail);
      _nSub = FeedService.instance
          .noticeStream(scope.messId, manager: scope.isManager)
          .listen((v) {
        if (!mounted) return;
        setState(() {
          _notices = v;
          _gotNotices = true;
        });
      }, onError: _fail);
    } catch (e) {
      _fail(e);
    }
  }

  void _fail(Object e) {
    if (mounted) {
      setState(() {
        _error = e;
        _checking = false;
      });
    }
  }

  void _retry() {
    _aSub?.cancel();
    _nSub?.cancel();
    setState(() {
      _error = null;
      _checking = true;
      _gotActivity = false;
      _gotNotices = false;
      _scope = null;
    });
    _start();
  }

  @override
  void dispose() {
    _aSub?.cancel();
    _nSub?.cancel();
    final scope = _scope;
    final uid = _uid;
    if (scope != null && uid != null) {
      unawaited(FeedService.instance.markSeen(uid, scope.messId));
    }
    super.dispose();
  }

  // ── derived lists ──

  bool _isNew(FeedItem i) {
    final s = _seen;
    return s != null && i.time.isAfter(s);
  }

  static int _byTimeDesc(FeedItem a, FeedItem b) => b.time.compareTo(a.time);

  bool get _waiting =>
      _scope != null && _error == null && !(_gotActivity && _gotNotices);

  int get _newActivity => _activity.where(_isNew).length;
  int get _newNotices => _notices.where(_isNew).length;

  List<FeedItem> get _pinned =>
      _notices.where((n) => n.pinned).toList()..sort(_byTimeDesc);

  List<FeedItem> get _unpinnedNotices =>
      _notices.where((n) => !n.pinned).toList()..sort(_byTimeDesc);

  // ── navigation ──

  void _onNav(int index) {
    Widget? target;
    switch (index) {
      case 0:
        Navigator.of(context).popUntil((r) => r.isFirst);
      case 1:
        target = const DailyScreen();
      case 2:
        target = const RequestsScreen();
      case 3:
        target = const ChatsScreen();
      case 4:
        target = const BazarScreen();
    }
    if (target != null) {
      final page = target;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => page),
      );
    }
  }

  void _openNotice(FeedItem n) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.75,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            20 + MediaQuery.viewPaddingOf(ctx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      n.title.isEmpty ? 'Notice' : n.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: MessLifeColors.textPrimary,
                      ),
                    ),
                  ),
                  if (n.important)
                    const _Chip(text: 'IMPORTANT', color: MessLifeColors.danger),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (n.byline.isNotEmpty) n.byline,
                  _ago(n.time),
                ].where((s) => s.isNotEmpty).join(' · '),
                style: const TextStyle(
                  fontSize: 12,
                  color: MessLifeColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: SelectableText(
                    n.subtitle.isEmpty ? '—' : n.subtitle,
                    style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.45,
                      color: MessLifeColors.textPrimary,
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

  // ── build ──

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MessLifeColors.background,
      body: Column(
        children: [
          _Header(onBack: () => Navigator.of(context).maybePop()),
          _Tabs(
            selected: _tab,
            onSelect: (i) => setState(() => _tab = i),
            allCount: _newActivity + _newNotices,
            activityCount: _newActivity,
            noticeCount: _newNotices,
          ),
          Expanded(child: _body()),
          DashboardBottomNavigation(selectedIndex: 0, onSelected: _onNav),
        ],
      ),
    );
  }

  Widget _body() {
    if (_checking || _waiting) {
      return const Center(
        child: CircularProgressIndicator(color: MessLifeColors.primary),
      );
    }
    if (_error != null) {
      final denied =
          _error is FirebaseException && (_error as FirebaseException).code == 'permission-denied';
      return _Message(
        icon: Icons.cloud_off_rounded,
        title: denied ? 'Not allowed to load this' : "Couldn't load updates",
        text: denied
            ? 'Please check that the latest Firestore rules are published.'
            : 'Check your connection and try again.',
        action: 'Retry',
        onAction: _retry,
      );
    }
    if (_scope == null) {
      return const _Message(
        icon: Icons.home_work_outlined,
        title: "You're not in a mess yet",
        text: 'Join or create a mess to see its activity and notices here.',
      );
    }
    switch (_tab) {
      case 1:
        return _activityTab();
      case 2:
        return _noticesTab();
      default:
        return _allTab();
    }
  }

  Widget _card(FeedItem i) => _FeedCard(
    item: i,
    isNew: _isNew(i),
    onTap: i.kind == FeedKind.notice ? () => _openNotice(i) : null,
  );

  Widget _allTab() {
    final pinned = _pinned;
    final rest = [..._activity, ..._unpinnedNotices]..sort(_byTimeDesc);
    if (pinned.isEmpty && rest.isEmpty) {
      return const _Message(
        icon: Icons.notifications_none_rounded,
        title: 'Nothing here yet',
        text: 'New activity and notices from your mess will show up here.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        if (pinned.isNotEmpty) ...[
          const _SectionTitle('PINNED', pin: true),
          for (final n in pinned) _card(n),
        ],
        if (rest.isNotEmpty) ...[
          const _SectionTitle('RECENT UPDATES'),
          for (final i in rest) _card(i),
        ],
      ],
    );
  }

  Widget _activityTab() {
    final list = _activity
        .where((a) => _filter == 'all' || a.category == _filter)
        .toList()
      ..sort(_byTimeDesc);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(2, 0, 2, 8),
          child: Text(
            'FILTER ACTIVITY',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textSecondary,
            ),
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final f in _filters)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FilterChip(
                    label: f.$2,
                    selected: _filter == f.$1,
                    onTap: () => setState(() => _filter = f.$1),
                  ),
                ),
            ],
          ),
        ),
        const _SectionTitle('ACTIVITY'),
        if (list.isEmpty)
          const _InlineEmpty('No activity yet.')
        else
          for (final a in list) _card(a),
      ],
    );
  }

  Widget _noticesTab() {
    final pinned = _pinned;
    final rest = _unpinnedNotices;
    if (pinned.isEmpty && rest.isEmpty) {
      return const _Message(
        icon: Icons.campaign_outlined,
        title: 'No notices yet',
        text: 'Notices posted by your mess admin will show up here.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        if (pinned.isNotEmpty) ...[
          const _SectionTitle('PINNED', pin: true),
          for (final n in pinned) _card(n),
        ],
        if (rest.isNotEmpty) ...[
          const _SectionTitle('ALL NOTICES'),
          for (final n in rest) _card(n),
        ],
      ],
    );
  }
}

// ───────── time ─────────

const _shortMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _ago(DateTime t) {
  if (t.millisecondsSinceEpoch == 0) return '';
  final d = DateTime.now().toUtc().difference(t);
  String n(int v, String unit) => '$v $unit${v == 1 ? '' : 's'} ago';
  if (d.inSeconds < 60) return 'just now';
  if (d.inMinutes < 60) return n(d.inMinutes, 'minute');
  if (d.inHours < 24) return n(d.inHours, 'hour');
  if (d.inDays < 30) return n(d.inDays, 'day');
  final l = dhakaNow(t);
  return '${l.day} ${_shortMonths[l.month - 1]} ${l.year}';
}

// ───────── header & tabs ─────────

class _Header extends StatelessWidget {
  const _Header({required this.onBack});
  final VoidCallback onBack;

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
            MediaQuery.paddingOf(context).top + 28,
            16,
            20,
          ),
          child: Row(
            children: [
              Material(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onBack,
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
                  'Activity & Notices',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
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

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.selected,
    required this.onSelect,
    required this.allCount,
    required this.activityCount,
    required this.noticeCount,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final int allCount;
  final int activityCount;
  final int noticeCount;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('All', allCount),
      ('Activity', activityCount),
      ('Notices', noticeCount),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: MessLifeColors.border)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _TabButton(
                label: items[i].$1,
                count: items[i].$2,
                selected: selected == i,
                onTap: () => onSelect(i),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? MessLifeColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? MessLifeColors.primary : MessLifeColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : MessLifeColors.textSecondary,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : const Color(0xFFC62F26),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: selected ? MessLifeColors.primary : Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ───────── list pieces ─────────

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.pin = false});
  final String text;
  final bool pin;

  @override
  Widget build(BuildContext context) {
    final color = pin ? MessLifeColors.danger : MessLifeColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 10),
      child: Row(
        children: [
          if (pin) ...[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFFCE0E2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('📌', style: TextStyle(fontSize: 12)),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(child: Divider(height: 1, color: MessLifeColors.border)),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? MessLifeColors.primary : MessLifeColors.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected
                ? MessLifeColors.primary
                : MessLifeColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          color: color,
        ),
      ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({required this.item, required this.isNew, this.onTap});

  final FeedItem item;
  final bool isNew;
  final VoidCallback? onTap;

  (String, Color) _icon() {
    if (item.kind == FeedKind.notice) {
      if (item.pinned) return ('📌', const Color(0xFFFCE0E2));
      if (item.important) return ('📢', const Color(0xFFFFE6D9));
      return ('📢', const Color(0xFFFFF1DC));
    }
    switch (item.category) {
      case 'payment':
        return ('💰', const Color(0xFFDDF4E8));
      case 'bazar':
        return ('🛒', const Color(0xFFFFF1C9));
      case 'meal':
        return ('🍽️', const Color(0xFFE3EEFB));
      case 'member':
        return ('👤', const Color(0xFFEFE6FB));
      case 'settings':
        return ('⚙️', const Color(0xFFE3EFEA));
      case 'room':
        return ('🛏️', const Color(0xFFEFE6FB));
      case 'listing':
        return ('🏠', const Color(0xFFE3EEFB));
      default:
        return ('🔔', const Color(0xFFE3EFEA));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNotice = item.kind == FeedKind.notice;
    final (emoji, tile) = _icon();

    final Color bg;
    final Color border;
    if (item.pinned) {
      bg = const Color(0xFFFEEFEF);
      border = const Color(0xFFF3C2C4);
    } else if (isNew) {
      bg = const Color(0xFFEAF6EF);
      border = const Color(0xFFBFE3D0);
    } else {
      bg = Colors.white;
      border = MessLifeColors.border;
    }

    final labelColor = item.pinned
        ? MessLifeColors.danger
        : isNotice
        ? const Color(0xFFC9700A)
        : MessLifeColors.primary;
    final label = item.pinned
        ? 'PINNED NOTICE'
        : isNotice
        ? 'NOTICE'
        : 'ACTIVITY';
    final when = _ago(item.time);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tile,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(emoji, style: const TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                letterSpacing: 0.6,
                                fontWeight: FontWeight.w800,
                                color: labelColor,
                              ),
                            ),
                          ),
                          if (isNotice && item.important) ...[
                            const SizedBox(width: 6),
                            const _Chip(
                              text: 'IMPORTANT',
                              color: MessLifeColors.danger,
                            ),
                          ],
                          const Spacer(),
                          if (isNew)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: const Text(
                                'NEW',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: MessLifeColors.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title.isEmpty ? '—' : item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: MessLifeColors.textPrimary,
                        ),
                      ),
                      if (item.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: MessLifeColors.textSecondary,
                          ),
                        ),
                      ],
                      if (when.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          when,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: MessLifeColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 30),
    child: Center(
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          color: MessLifeColors.textSecondary,
        ),
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 38, color: MessLifeColors.primary),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: MessLifeColors.textSecondary,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: MessLifeColors.primary,
                  side: const BorderSide(color: MessLifeColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(action!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}