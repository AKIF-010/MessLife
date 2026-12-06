// File: lib/screens/chats_screen.dart
import 'package:flutter/material.dart';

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
  final String name;
  final _Group group;
  final _Role role;
  String last;
  String time;
  final Color color;
  final bool online;
  int unread;

  /// Extra line for the mess group, e.g. "7 members".
  final String? subtitle;

  /// Messages of this conversation (kept while the app is open).
  final List<_Msg> messages = [];
  bool _seeded = false;

  /// First time the chat is opened, show their last message as history.
  void seedOnce() {
    if (_seeded) return;
    _seeded = true;
    if (time.isNotEmpty) messages.add(_Msg(last, mine: false, time: time));
  }
}

class _Msg {
  _Msg(this.text, {required this.mine, required this.time});
  final String text;
  final bool mine;
  final String time;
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

  // Sample data until chats are stored in Firestore.
  final List<_Chat> _chats = [
    _Chat(
      id: 'g',
      name: 'Mess Group',
      group: _Group.mess,
      last: "I think it's Rakib and Sumon today.",
      time: '1:18 PM',
      color: const Color(0xFF0A3E52),
      unread: 2,
      subtitle: '7 members',
    ),
    _Chat(
      id: 'a1',
      name: 'Rakib Hasan',
      group: _Group.admin,
      role: _Role.admin,
      last: "Nice, I'll add it to the log.",
      time: '10:05 AM',
      color: const Color(0xFF0E96A6),
      online: true,
    ),
    _Chat(
      id: 'a2',
      name: 'Akif Hossain',
      group: _Group.admin,
      role: _Role.manager,
      last: 'Ok, no problem. Let me know.',
      time: 'Yesterday',
      color: const Color(0xFF0C3B4A),
      online: true,
    ),
    _Chat(
      id: 'm1',
      name: 'Solikath Islam',
      group: _Group.member,
      role: _Role.member,
      last: 'Hey, what time is dinner?',
      time: '8:00 PM',
      color: const Color(0xFF8E24AA),
    ),
    _Chat(
      id: 'm2',
      name: 'Sourov Ahmed',
      group: _Group.member,
      role: _Role.member,
      last: 'Can I skip lunch tomorrow?',
      time: 'Yesterday',
      color: const Color(0xFFE85D04),
    ),
    _Chat(
      id: 'm3',
      name: 'Saiful Alam',
      group: _Group.member,
      role: _Role.member,
      last: 'Power cut again last night 😤',
      time: '7:30 AM',
      color: const Color(0xFF1B5E20),
      online: true,
    ),
    _Chat(
      id: 'm4',
      name: 'Mushfiq Ullah',
      group: _Group.member,
      role: _Role.member,
      last: 'Added chicken to bazar list.',
      time: '9:00 AM',
      color: const Color(0xFF880E4F),
    ),
    _Chat(
      id: 'm5',
      name: 'Maruf Hossain',
      group: _Group.member,
      role: _Role.member,
      last: 'Running late, save dinner for me please.',
      time: '7:45 PM',
      color: const Color(0xFF37474F),
    ),
    _Chat(
      id: 'c1',
      name: 'Rahim Uddin',
      group: _Group.contact,
      last: 'Hey! Saw your mess on the app.',
      time: 'Yesterday',
      color: const Color(0xFFD62828),
    ),
    _Chat(
      id: 'c2',
      name: 'Karim Sheikh',
      group: _Group.contact,
      last: 'Is there a seat available?',
      time: '2 days ago',
      color: const Color(0xFF7C3AED),
      online: true,
    ),
    _Chat(
      id: 'c3',
      name: 'Nayem Islam',
      group: _Group.contact,
      last: 'No messages yet',
      time: '',
      color: const Color(0xFF0284C7),
    ),
    _Chat(
      id: 'c4',
      name: 'Farhan Ali',
      group: _Group.contact,
      last: "What's the rent at your mess?",
      time: '3 days ago',
      color: const Color(0xFF0F9D6B),
      online: true,
    ),
  ];

  @override
  void dispose() {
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
    setState(() => chat.unread = 0);
    FocusScope.of(context).unfocus();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ConversationScreen(chat: chat, onNav: _onNav),
      ),
    );
    if (mounted) setState(() {}); // pick up the new last message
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
        break; // already here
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
          ),
          Expanded(
            child: empty
                ? const Center(
              child: Text(
                'No chats found',
                style: TextStyle(color: MessLifeColors.textSecondary),
              ),
            )
                : ListView(
              keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
              children: [
                if (mess.isNotEmpty) ...[
                  const _SectionLabel('MESS GROUP'),
                  _CardList(
                    chats: mess,
                    onOpen: _open,
                  ),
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
          DashboardBottomNavigation(selectedIndex: 3, onSelected: _onNav),
        ],
      ),
    );
  }
}

// ───────── Header ─────────

class _Header extends StatelessWidget {
  const _Header({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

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
              const Text(
                'Chats',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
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
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white70, size: 18),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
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
                ? Icon(Icons.groups_2_outlined,
                color: Colors.white, size: size * 0.5)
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
  final ValueChanged<int> onNav; // bottom-bar handler of the chat list

  @override
  State<_ConversationScreen> createState() => _ConversationState();
}

class _ConversationState extends State<_ConversationScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  List<_Msg> get _messages => widget.chat.messages;

  @override
  void initState() {
    super.initState();
    widget.chat.seedOnce();
    _input.addListener(() => setState(() {})); // tint the send icon
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom(jump: true));
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static String _now() {
    final n = DateTime.now();
    final h = n.hour % 12 == 0 ? 12 : n.hour % 12;
    final m = n.minute.toString().padLeft(2, '0');
    return '$h:$m ${n.hour >= 12 ? 'PM' : 'AM'}';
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

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final time = _now();
    setState(() {
      _messages.add(_Msg(text, mine: true, time: time));
      widget.chat.last = 'You: $text';
      widget.chat.time = time;
    });
    _input.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
  }

  void _go(int index) {
    Navigator.of(context).pop(); // leave the conversation
    if (index != 3) widget.onNav(index); // then act on the chat list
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

          // ── Bottom bar (hidden while typing so the keyboard has room) ──
          if (!keyboardOpen)
            DashboardBottomNavigation(selectedIndex: 3, onSelected: _go),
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