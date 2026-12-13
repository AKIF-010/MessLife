// File: lib/screens/home_screen.dart
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/firestore_paths.dart' show dhakaNow;
import '../core/language_controller.dart';
import '../services/auth_flow.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../widgets/common_widgets.dart';
import 'activity_notices_screen.dart';
import 'chats_screen.dart';
import 'create_mess_screen.dart';
import 'dashboard_screen.dart';
import 'guest_dashboard_screen.dart';
import 'find_mess/find_mess_screen.dart';
import 'settings_screen.dart';
import '../widgets/busy_overlay.dart';
import 'join_with_code_screen.dart';

/// Post-login home. One screen handles every case:
///   not signed in          -> GuestDashboardScreen
///   signed in + in a mess  -> DashboardScreen
///   signed in + no mess    -> guest-style home (welcome, ☰ menu, profile)
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _loading = true;
  bool _signedIn = true;
  bool _inMess = false;

  String _first = '';
  String _full = '';
  String _email = '';
  String? _photoUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = AuthService.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _signedIn = false;
          _loading = false;
        });
      }
      return;
    }

    var full = (user.displayName ?? '').trim();
    var first = full.isEmpty ? '' : full.split(RegExp(r'\s+')).first;
    String? photo = user.photoURL;
    var inMess = false;

    try {
      final d = await UserService.instance.getUser(user.uid);
      final f = (d?['first_name'] as String?)?.trim() ?? '';
      final l = (d?['last_name'] as String?)?.trim() ?? '';
      if (f.isNotEmpty) {
        first = f;
        full = '$f $l'.trim();
      }
      final p = d?['photo_url'] as String?;
      if (p != null && p.isNotEmpty) photo = p;
      inMess = ((d?['current_mess_id'] as String?) ?? '').isNotEmpty;
    } catch (_) {
      // Offline / rules problem: DashboardScreen has its own retry card.
      inMess = true;
    }

    if (!mounted) return;
    setState(() {
      _first = first;
      _full = full;
      _email = user.email ?? '';
      _photoUrl = photo;
      _inMess = inMess;
      _loading = false;
    });
  }

  // ── actions ──

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  void _openSettings() => _push(const SettingsScreen());

  /// Closes the side menu, then opens [page].
  void _openFromMenu(Widget page) {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _logout() async {
    Navigator.of(context).pop(); // close the side menu

    try {
      await Busy.run(() => AuthService.instance.signOut());
    } catch (_) {
      if (mounted) showAppSnack(context, context.tr('errGeneric'));
      return;
    }

    AuthFlow.navKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const GuestDashboardScreen()),
          (_) => false,
    );
  }

  String _dateText(BuildContext context) {
    final d = dhakaNow();
    return '${d.day} ${context.tr('month${d.month}')} ${d.year}';
  }

  // ── build ──

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppColors.pageBg,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }
    if (!_signedIn) return const GuestDashboardScreen();
    if (_inMess) return const DashboardScreen();
    return _noMessView(context);
  }

  Widget _noMessView(BuildContext context) {
    final welcome = _first.isEmpty
        ? '${context.tr('homeWelcome')}!'
        : '${context.tr('homeWelcome')}, $_first!';

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.white,
      drawer: _SideDrawer(
        name: _full,
        email: _email,
        photoUrl: _photoUrl,
        onChat: () => _openFromMenu(const ChatsScreen()),
        onSettings: () => _openFromMenu(const SettingsScreen()),
        onLogout: _logout,
      ),
      body: Column(
        children: [
          GradientHeader(
            bottomRadius: 30,
            bottomPadding: 26,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Top left: ☰ opens the side menu.
                    HeaderIconButton(
                      icon: Icons.menu_rounded,
                      onTap: _openDrawer,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [

                          Text(
                            welcome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _dateText(context),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.mintText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Bell -> Activity & Notices (a user with no mess sees an
                    // "not in a mess yet" message there).
                    HeaderIconButton(
                      icon: Icons.notifications_none_rounded,
                      onTap: () => _push(const ActivityNoticesScreen()),
                    ),
                    const SizedBox(width: 10),
                    // Top right: round profile picture -> Settings.
                    GestureDetector(
                      onTap: _openSettings,
                      child: _Avatar(name: _full, photoUrl: _photoUrl, size: 42),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  context.tr('dashTitle'),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  context.tr('dashSubtitle'),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.mintText,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(context.tr('dashAsk')),
                        const SizedBox(height: 12),
                        _ActionCard(
                          icon: Icons.search_rounded,
                          title: context.tr('findMess'),
                          subtitle: context.tr('findMessSub'),
                          color: AppColors.cardMint,
                          onTap: () => _push(const FindMessScreen()),
                        ),
                        const SizedBox(height: 12),
                        _ActionCard(
                          icon: Icons.home_outlined,
                          title: context.tr('createMess'),
                          subtitle: context.tr('createMessSub'),
                          color: AppColors.cardMint,
                          onTap: () => _push(const CreateMessScreen()),
                        ),
                        const SizedBox(height: 12),
                        _ActionCard(
                          icon: Icons.lock_outline_rounded,
                          title: context.tr('joinCode'),
                          subtitle: context.tr('joinCodeSub'),
                          color: AppColors.cardMintAlt,
                          onTap: () => _push(const JoinWithCodeScreen()),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Side menu ─────────────────────────

class _SideDrawer extends StatelessWidget {
  const _SideDrawer({
    required this.name,
    required this.email,
    required this.photoUrl,
    required this.onChat,
    required this.onSettings,
    required this.onLogout,
  });

  final String name;
  final String email;
  final String? photoUrl;
  final VoidCallback onChat;
  final VoidCallback onSettings;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      width: 300,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
      ),
      child: Column(
        children: [
          GradientHeader(
            bottomRadius: 28,
            bottomPadding: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top left: profile picture, language toggle beside it.

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween, // 👈 টগলটিকে একদম ডানপাশে সরাতে
                  children: [
                    _Avatar(name: name, photoUrl: photoUrl, size: 54),
                    const LanguageToggle(onDark: true),
                  ],
                )
                ,
                const SizedBox(height: 14),
                Text(
                  name.isEmpty ? 'MessLife BD' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.mintText,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
              children: [
                _DrawerItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: context.tr('menuChat'),
                  onTap: onChat,
                ),
                const SizedBox(height: 8),
                _DrawerItem(
                  icon: Icons.settings_outlined,
                  label: context.tr('menuSettings'),
                  onTap: onSettings,
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: _DrawerItem(
                icon: Icons.logout_rounded,
                label: context.tr('signOut'),
                danger: true,
                onTap: onLogout,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final fg = danger ? AppColors.error : AppColors.primary;
    final bg = danger ? const Color(0xFFFCE8E9) : AppColors.cardMint;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: fg, size: 21),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: fg, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Small widgets ─────────────────────────

/// Round profile picture. Falls back to the first letter of the name.
class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.name,
    required this.photoUrl,
    required this.size,
  });

  final String name;
  final String? photoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = name.trim();
    final letter = t.isEmpty ? '?' : t.characters.first.toUpperCase();
    final fallback = Center(
      child: Text(
        letter,
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
    final url = photoUrl;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.buttonEnd,
        border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 2),
      ),
      child: ClipOval(
        child: (url == null || url.isEmpty)
            ? fallback
            : Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }
}

/// Same card as on the guest dashboard.
class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.primary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}