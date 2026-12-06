// File: lib/screens/members_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

String _since(DateTime d) => '${_monthsShort[d.month - 1]} ${d.day}';
String _sinceLong(DateTime d) =>
    '${d.day} ${_monthsFull[d.month - 1]} ${d.year}';

/// Bottom-nav taps: go back to the dashboard (root) and open the tab on top.
void _goNav(BuildContext context, int index) {
  final nav = Navigator.of(context);
  nav.popUntil((r) => r.isFirst);
  if (index == 0) return;
  final Widget page = switch (index) {
    1 => const DailyScreen(),
    2 => const RequestsScreen(),
    3 => const ChatsScreen(),
    _ => const BazarScreen(),
  };
  nav.push(MaterialPageRoute(builder: (_) => page));
}

// Role tag colors (background, text).
(Color, Color) _roleColors(String role) {
  switch (role.toLowerCase()) {
    case 'student':
      return (const Color(0xFFE6EBEE), const Color(0xFF2F4A55));
    case 'software eng.':
      return (const Color(0xFFD8F1F3), const Color(0xFF0E8A99));
    case 'freelancer':
      return (const Color(0xFFFDE3D3), const Color(0xFFD2622A));
    case 'job holder':
      return (const Color(0xFFDDF0E6), const Color(0xFF1E7A4F));
    default:
      return (const Color(0xFFEDEFF0), MessLifeColors.textSecondary);
  }
}

// ───────── Model ─────────

class _Member {
  const _Member({
    required this.name,
    required this.role,
    required this.since,
    required this.color,
    this.isAdmin = false,
  });

  final String name;
  final String role;
  final DateTime since;
  final Color color;
  final bool isAdmin;

  String get initial =>
      name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
}

// ───────── Screen ─────────

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final _search = TextEditingController();
  String _query = '';

  // Sample data until mess membership is stored in Firestore.
  final List<_Member> _members = [
    _Member(
      name: 'Akif Hossain',
      role: 'Student',
      since: DateTime(2026, 1, 12),
      color: const Color(0xFF0B3A4A),
      isAdmin: true,
    ),
    _Member(
      name: 'Rakib Hasan',
      role: 'Software Eng.',
      since: DateTime(2026, 1, 12),
      color: const Color(0xFF0E96A6),
    ),
    _Member(
      name: 'Solikath Islam',
      role: 'Student',
      since: DateTime(2026, 2, 3),
      color: const Color(0xFF7B1FA2),
    ),
    _Member(
      name: 'Sourov Ahmed',
      role: 'Freelancer',
      since: DateTime(2026, 2, 3),
      color: const Color(0xFFE85D04),
    ),
    _Member(
      name: 'Saiful Alam',
      role: 'Job Holder',
      since: DateTime(2026, 3, 20),
      color: const Color(0xFF1B5E20),
    ),
    _Member(
      name: 'Mushfiq Ullah',
      role: 'Student',
      since: DateTime(2026, 3, 20),
      color: const Color(0xFF8E1050),
    ),
    _Member(
      name: 'Maruf Hossain',
      role: 'Job Holder',
      since: DateTime(2026, 4, 1),
      color: const Color(0xFF37474F),
    ),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<_Member> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _members;
    return _members
        .where(
          (m) =>
      m.name.toLowerCase().contains(q) ||
          m.role.toLowerCase().contains(q) ||
          (m.isAdmin && 'admin'.contains(q)),
    )
        .toList();
  }

  void _openDetail(_Member m) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _MemberSheet(member: m),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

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
              _header(context),
              Expanded(
                child: list.isEmpty
                    ? const _EmptyState()
                    : ListView.separated(
                  physics: const ClampingScrollPhysics(),
                  keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _MemberCard(
                    member: list[i],
                    onTap: () => _openDetail(list[i]),
                  ),
                ),
              ),
              if (!keyboardOpen)
                DashboardBottomNavigation(
                  selectedIndex: 0,
                  onSelected: (i) => _goNav(context, i),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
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
                          'AL-AMIN MESS',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9DB8BD),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Members',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Text(
                      '${_members.length} members',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  cursorColor: Colors.white,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search by name or role...',
                    hintStyle: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w400,
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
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

// ───────── Widgets ─────────

class _Avatar extends StatelessWidget {
  const _Avatar({required this.member, this.size = 48});
  final _Member member;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: member.color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: member.color.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Text(
        member.initial,
        style: TextStyle(
          fontSize: size * 0.38,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _RoleTag extends StatelessWidget {
  const _RoleTag(this.role);
  final String role;

  @override
  Widget build(BuildContext context) {
    final c = _roleColors(role);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: c.$1,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        role,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: c.$2,
        ),
      ),
    );
  }
}

class _AdminBadge extends StatelessWidget {
  const _AdminBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: MessLifeColors.primary,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'ADMIN',
        style: TextStyle(
          fontSize: 9.5,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.member, required this.onTap});

  final _Member member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
          decoration: BoxDecoration(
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
          child: Row(
            children: [
              _Avatar(member: member),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            member.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: MessLifeColors.textPrimary,
                            ),
                          ),
                        ),
                        if (member.isAdmin) ...[
                          const SizedBox(width: 8),
                          const _AdminBadge(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        _RoleTag(member.role),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Since ${_since(member.since)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: MessLifeColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: MessLifeColors.textPrimary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('🔍', style: TextStyle(fontSize: 46)),
            SizedBox(height: 12),
            Text(
              'No members found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.textPrimary,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Try a different name or role',
              style: TextStyle(
                fontSize: 13,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────── Detail sheet ─────────

class _MemberSheet extends StatelessWidget {
  const _MemberSheet({required this.member});
  final _Member member;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: MessLifeColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 22),
              _Avatar(member: member, size: 68),
              const SizedBox(height: 14),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      member.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: MessLifeColors.textPrimary,
                      ),
                    ),
                  ),
                  if (member.isAdmin) ...[
                    const SizedBox(width: 8),
                    const _AdminBadge(),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              _RoleTag(member.role),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: MessLifeColors.paleGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                      color: MessLifeColors.primary,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Member since',
                        style: TextStyle(
                          fontSize: 13,
                          color: MessLifeColors.textSecondary,
                        ),
                      ),
                    ),
                    Text(
                      _sinceLong(member.since),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: MessLifeColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MessLifeColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}