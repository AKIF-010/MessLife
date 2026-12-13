
import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';

import '../services/chat_live.dart';
import '../services/live_mess.dart';
import 'bazar_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Model ─────────

enum _Group { mess, admin, member, contact }

enum _Role { none, admin, manager, member }

class _Chat {
  _Chat({
    required this.id,
    required this.roomId,
    required this.type,
    required this.names,
    required this.name,
    required this.group,
    required this.last,
    required this.time,
    required this.color,
    this.role = _Role.none,
    this.online = false,
    this.unread = 0,
    this.subtitle,
  });

  final String id;

  /// Firestore conversation id (group = messId, direct = dm_<a>_<b>).
  final String roomId;
  final String type; // group | internal | external

  /// uid -> name of everybody in this conversation.
  final Map<String, String> names;
  final String name;
  final _Group group;
  final _Role role;
  final String last;
  final String time;
  final Color color;
  final bool online;
  final int unread;

  /// Extra line for the mess group, e.g. "7 members".
  final String? subtitle;
}

class _Msg {
  _Msg(this.text, {required this.mine, required this.time, this.sender});

  final String text;
  final bool mine;
  final String time;
  final String? sender; // group chats: who wrote it
}

// ───────── Chat list screen ─────────

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  List<_Chat> _chats = [];

  bool get _hasMess => LiveMess.instance.state != null;

  static const _palette = [
    Color(0xFF0E96A6),
    Color(0xFF8E24AA),
    Color(0xFFE85D04),
    Color(0xFF1B5E20),
    Color(0xFF880E4F),
    Color(0xFF37474F),
    Color(0xFF7C3AED),
    Color(0xFF0284C7),
    Color(0xFF0F9D6B),
  ];

  static const _mon = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _stamp(DateTime? t) {
    if (t == null) return '';

    final n = DateTime.now();
    final sameDay =
        t.year == n.year && t.month == n.month && t.day == n.day;

    if (sameDay) {
      final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
      return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour >= 12 ? 'PM' : 'AM'}';
    }

    final y = n.subtract(const Duration(days: 1));

    if (t.year == y.year && t.month == y.month && t.day == y.day) {
      return 'Yesterday';
    }

    return '${_mon[t.month - 1]} ${t.day}';
  }

  @override
  void initState() {
    super.initState();
    LiveMess.instance.addListener(_onLive);
    ChatLive.instance.addListener(_onLive);
    LiveMess.instance.start();
  }

  void _onLive() {
    if (mounted) setState(() {});
  }

  /// Sync mess chats and external chats.
  /// External chats are available even when the user has no mess.
  void _sync() {
    final live = LiveMess.instance.state;
    final rooms = ChatLive.instance.rooms;
    final me = live?.myUid ?? ChatLive.instance.myUid ?? '';
    final out = <_Chat>[];
    var i = 0;

    String lastOf(ChatRoomInfo? r) {
      if (r == null || r.lastMessage.isEmpty) return 'No messages yet';
      return r.lastSender == me ? 'You: ${r.lastMessage}' : r.lastMessage;
    }

    // Mess chats: only when the user belongs to a mess.
    if (live != null) {
      final g = rooms[live.messId];
      final n = live.members.length;

      if (g != null) {
        out.add(_Chat(
          id: 'g',
          roomId: live.messId,
          type: 'group',
          names: {for (final m in live.members) m.uid: m.name},
          name: live.messName.isEmpty ? 'Mess Group' : live.messName,
          group: _Group.mess,
          last: lastOf(g),
          time: _stamp(g.lastAt),
          color: const Color(0xFF0A3E52),
          unread: g.unread,
          subtitle:
          '${g.participants.length} of $n ${n == 1 ? 'member' : 'members'}',
        ));
      }

      for (final m in live.members) {
        if (m.isMe) continue;

        final id = ChatLive.directId(me, m.uid);
        final r = rooms[id];
        final staff = m.isAdmin || m.isManager;

        out.add(_Chat(
          id: id,
          roomId: id,
          type: 'internal',
          names: {me: live.me?.name ?? 'Me', m.uid: m.name},
          name: m.name,
          group: staff ? _Group.admin : _Group.member,
          role: m.isAdmin
              ? _Role.admin
              : (m.isManager ? _Role.manager : _Role.member),
          last: lastOf(r),
          time: _stamp(r?.lastAt),
          color: _palette[(i++) % _palette.length],
          unread: r?.unread ?? 0,
        ));
      }
    }

    // External chats: available with or without a mess.
    for (final r in rooms.values) {
      if (r.type != 'external') continue;

      final other = r.participants.firstWhere(
            (p) => p != me,
        orElse: () => '',
      );

      out.add(_Chat(
        id: r.id,
        roomId: r.id,
        type: 'external',
        names: r.names,
        name: r.names[other] ?? 'Contact',
        group: _Group.contact,
        last: lastOf(r),
        time: _stamp(r.lastAt),
        color: _palette[(i++) % _palette.length],
        unread: r.unread,
      ));
    }

    _chats = out;
  }

  @override
  void dispose() {
    LiveMess.instance.removeListener(_onLive);
    ChatLive.instance.removeListener(_onLive);
    _searchCtrl.dispose();
    super.dispose();
  }

  List<_Chat> _of(_Group g) {
    final q = _query.trim().toLowerCase();

    return _chats
        .where((c) => c.group == g)
        .where((c) =>
    q.isEmpty ||
        c.name.toLowerCase().contains(q) ||
        c.last.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _open(_Chat chat) async {
    ChatLive.instance.markRead(chat.roomId);
    FocusScope.of(context).unfocus();

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ConversationScreen(
          chat: chat,
          onNav: _onNav,
        ),
      ),
    );

    if (mounted) setState(() {});
  }

  void _onNav(int index) {
    switch (index) {
      case 0:
        Navigator.of(context).pop();
      case 1:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const DailyScreen()),
        );
      case 2:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const RequestsScreen()),
        );
      case 3:
        break;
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
    _sync();

    final showNav = _hasMess;
    final mess = _of(_Group.mess);
    final admin = _of(_Group.admin);
    final members = _of(_Group.member);
    final contacts = _of(_Group.contact);

    final empty =
        mess.isEmpty && admin.isEmpty && members.isEmpty && contacts.isEmpty;

    return Scaffold(
      backgroundColor: MessLifeColors.background,
      body: Column(
        children: [
          _Header(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            onBack: showNav ? null : () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: empty
                ? Center(
              child: Text(
                _hasMess
                    ? 'No chats found'
                    : 'No chats yet.\nMessages with a mess admin appear here.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: MessLifeColors.textSecondary,
                ),
              ),
            )
                : ListView(
              keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
              children: [
                if (mess.isNotEmpty) ...[
                  const _SectionLabel('MESS GROUP'),
                  _CardList(chats: mess, onOpen: _open),
                ],
                if (admin.isNotEmpty) ...[
                  const _SectionLabel('ADMIN & MANAGER'),
                  _CardList(chats: admin, onOpen: _open),
                ],
                if (members.isNotEmpty) ...[
                  const _SectionLabel('MEMBERS'),
                  _CardList(chats: members, onOpen: _open),
                ],
                if (contacts.isNotEmpty) ...[
                  const _SectionLabel('CONTACTS · FROM FIND A MESS'),
                  _CardList(chats: contacts, onOpen: _open),
                ],
              ],
            ),
          ),
          if (showNav)
            DashboardBottomNavigation(
              selectedIndex: 3,
              onSelected: _onNav,
            ),
        ],
      ),
    );
  }
}

// ───────── Header ─────────

class _Header extends StatelessWidget {
  const _Header({
    required this.controller,
    required this.onChanged,
    this.onBack,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onBack;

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
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (onBack != null) ...[
                    Material(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: onBack,
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  const Text(
                    'Chats',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  cursorColor: MessLifeColors.mint,
                  decoration: InputDecoration(
                    hintText: 'Search chats...',
                    hintStyle: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                    suffixIcon: controller.text.isEmpty
                        ? null
                        : IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    ),
                    border: InputBorder.none,
                    contentPadding:
                    const EdgeInsets.symmetric(vertical: 13),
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

// ───────── List pieces ─────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          letterSpacing: 1,
          fontWeight: FontWeight.w800,
          color: Color(0xFF5E7B80),
        ),
      ),
    );
  }
}

class _CardList extends StatelessWidget {
  const _CardList({required this.chats, required this.onOpen});

  final List<_Chat> chats;
  final ValueChanged<_Chat> onOpen;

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
          for (var i = 0; i < chats.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, color: MessLifeColors.paleGreen),
            _ChatTile(chat: chats[i], onTap: () => onOpen(chats[i])),
          ],
        ],
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({required this.chat, required this.onTap});

  final _Chat chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = chat;
    final isGroup = c.group == _Group.mess;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _ChatAvatar(chat: c, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: MessLifeColors.textPrimary,
                          ),
                        ),
                      ),
                      if (c.role != _Role.none) ...[
                        const SizedBox(width: 8),
                        _RoleTag(role: c.role),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    c.last,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: c.unread > 0
                          ? MessLifeColors.textPrimary
                          : MessLifeColors.textSecondary,
                      fontWeight:
                      c.unread > 0 ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  if (isGroup && c.subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      c.subtitle!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  c.time,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                if (c.unread > 0) ...[
                  const SizedBox(height: 6),
                  Container(
                    constraints: const BoxConstraints(minWidth: 22),
                    height: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: MessLifeColors.primary,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      '${c.unread}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatAvatar extends StatelessWidget {
  const _ChatAvatar({required this.chat, required this.size});

  final _Chat chat;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isGroup = chat.group == _Group.mess;
    final trimmed = chat.name.trim();
    final letter = trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: chat.color,
              shape: isGroup ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: isGroup ? BorderRadius.circular(16) : null,
            ),
            child: isGroup
                ? Icon(
              Icons.groups_2_outlined,
              color: Colors.white,
              size: size * 0.5,
            )
                : Text(
              letter,
              style: TextStyle(
                fontSize: size * 0.4,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          if (chat.online)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: const Color(0xFF22C55E),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoleTag extends StatelessWidget {
  const _RoleTag({required this.role});

  final _Role role;

  @override
  Widget build(BuildContext context) {
    final (String label, IconData icon, Color fg, Color bg, Color iconColor) =
    switch (role) {
      _Role.admin => (
      'Admin',
      Icons.shield_rounded,
      const Color(0xFF2563EB),
      const Color(0xFFE8F0FE),
      const Color(0xFF2563EB),
      ),
      _Role.manager => (
      'Manager',
      Icons.workspace_premium_rounded,
      const Color(0xFFC2601A),
      const Color(0xFFFFF0DE),
      const Color(0xFFE08A1E),
      ),
      _ => (
      'Member',
      Icons.person_rounded,
      MessLifeColors.primary,
      const Color(0xFFE3F6EE),
      const Color(0xFF6B3FA0),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: iconColor),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Conversation screen ─────────

class _ConversationScreen extends StatefulWidget {
  const _ConversationScreen({required this.chat, required this.onNav});

  final _Chat chat;
  final ValueChanged<int> onNav;

  @override
  State<_ConversationScreen> createState() => _ConversationState();
}

class _ConversationState extends State<_ConversationScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  List<_Msg> _messages = [];
  StreamSubscription<List<ChatMsg>>? _sub;

  static String _fmt(DateTime? t) {
    if (t == null) return '';

    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  void initState() {
    super.initState();

    _input.addListener(() => setState(() {}));

    final me =
        LiveMess.instance.state?.myUid ?? ChatLive.instance.myUid ?? '';

    final chat = widget.chat;

    _sub = ChatLive.instance.messages(chat.roomId).listen((list) {
      if (!mounted) return;

      setState(() {
        _messages = [
          for (final m in list)
            _Msg(
              m.text,
              mine: m.senderId == me,
              time: m.pending ? 'Sending…' : _fmt(m.at),
              sender: chat.group == _Group.mess && m.senderId != me
                  ? liveFirstWord(chat.names[m.senderId] ?? '')
                  : null,
            ),
        ];
      });

      ChatLive.instance.markRead(chat.roomId);
      WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
    }, onError: (Object e) => debugPrint('messages: $e'));
  }

  @override
  void dispose() {
    _sub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom({bool jump = false}) {
    if (!_scroll.hasClients) return;

    final end = _scroll.position.maxScrollExtent;

    if (jump) {
      _scroll.jumpTo(end);
    } else {
      _scroll.animateTo(
        end,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;

    _input.clear();
    final c = widget.chat;

    try {
      await ChatLive.instance.send(
        roomId: c.roomId,
        type: c.type,
        text: text,
        names: c.names,
        messId: LiveMess.instance.state?.messId,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text("Couldn't send: $e")));
    }
  }

  void _go(int index) {
    Navigator.of(context).pop();
    if (index != 3) widget.onNav(index);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.chat;
    final isGroup = c.group == _Group.mess;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final canSend = _input.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: MessLifeColors.background,
      body: Column(
        children: [
          // ── Header ──
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: MessLifeColors.headerGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
            ),
            clipBehavior: Clip.antiAlias,
            child: RingsOverlay(
              alignment: const Alignment(0.2, 0.2),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.paddingOf(context).top + 24,
                  16,
                  14,
                ),
                child: Row(
                  children: [
                    Material(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                          ),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _ChatAvatar(chat: c, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            isGroup
                                ? (c.subtitle ?? '')
                                : (c.online ? 'Online' : 'Offline'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB7D3D6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Messages ──
          Expanded(
            child: _messages.isEmpty
                ? const Center(
              child: Text(
                'No messages yet. Say hi 👋',
                style: TextStyle(color: MessLifeColors.textSecondary),
              ),
            )
                : ListView.builder(
              controller: _scroll,
              keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
              itemCount: _messages.length,
              itemBuilder: (_, i) => _Bubble(msg: _messages[i]),
            ),
          ),

          // ── Input ──
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: const TextStyle(
                      fontSize: 14,
                      color: MessLifeColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      hintStyle: const TextStyle(
                        color: MessLifeColors.textSecondary,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF0F7F6),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide:
                        const BorderSide(color: MessLifeColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide:
                        const BorderSide(color: MessLifeColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: const BorderSide(
                          color: MessLifeColors.primary,
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: canSend
                      ? MessLifeColors.primary
                      : const Color(0xFFF0F7F6),
                  shape: CircleBorder(
                    side: BorderSide(
                      color: canSend
                          ? MessLifeColors.primary
                          : MessLifeColors.border,
                    ),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: canSend ? _send : null,
                    child: SizedBox(
                      width: 46,
                      height: 46,
                      child: Icon(
                        Icons.send_outlined,
                        size: 20,
                        color: canSend
                            ? Colors.white
                            : MessLifeColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom navigation: only for mess users.
          if (!keyboardOpen && LiveMess.instance.state != null)
            DashboardBottomNavigation(
              selectedIndex: 3,
              onSelected: _go,
            ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.msg});

  final _Msg msg;

  @override
  Widget build(BuildContext context) {
    final mine = msg.mine;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment:
        mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (msg.sender != null && msg.sender!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 3),
              child: Text(
                msg.sender!,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: MessLifeColors.textSecondary,
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.75,
            ),
            decoration: BoxDecoration(
              color: mine ? MessLifeColors.navy : Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(mine ? 18 : 4),
                bottomRight: Radius.circular(mine ? 4 : 18),
              ),
              border: mine ? null : Border.all(color: MessLifeColors.border),
            ),
            child: Text(
              msg.text,
              style: TextStyle(
                fontSize: 14,
                height: 1.3,
                color: mine ? Colors.white : MessLifeColors.textPrimary,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: Text(
              msg.time,
              style: const TextStyle(
                fontSize: 10.5,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
/// Find Mess থেকে সরাসরি একটা চ্যাট খোলার জন্য
Future<void> openChatRoom(
    BuildContext context, {
      required String roomId,
      required String title,
      required Map<String, String> names,
    }) {
  final chat = _Chat(
    id: roomId,
    roomId: roomId,
    type: 'external',
    names: names,
    name: title,
    group: _Group.contact,
    last: '',
    time: '',
    color: const Color(0xFF0E96A6),
  );
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => _ConversationScreen(chat: chat, onNav: (_) {}),
    ),
  );
}