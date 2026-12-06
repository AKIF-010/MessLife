// File: lib/screens/settings_screen.dart
import 'package:flutter/material.dart';

import '../services/auth_flow.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../widgets/phone_field.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'guest_dashboard_screen.dart';
import 'requests_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Map<String, dynamic>? _profile;
  bool _loadFailed = false;

  // Notification switches (keys match users/{uid}.notification_prefs).
  final Map<String, bool> _prefs = {
    'meal_reminder': true,
    'bazar_reminder': true,
    'notice_board': true,
    'payment_due': true,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    try {
      final data = await UserService.instance.getUser(user.uid);
      if (!mounted) return;
      final saved = data?['notification_prefs'];
      setState(() {
        _profile = data;
        if (saved is Map) {
          for (final k in _prefs.keys) {
            final v = saved[k];
            if (v is bool) _prefs[k] = v;
          }
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  // ── derived profile text ──

  String get _name {
    final p = _profile;
    final first = (p?['first_name'] as String?)?.trim() ?? '';
    final last = (p?['last_name'] as String?)?.trim() ?? '';
    final full = '$first $last'.trim();
    if (full.isNotEmpty) return full;
    return AuthService.instance.currentUser?.displayName?.trim() ?? 'You';
  }

  String get _email =>
      (_profile?['email'] as String?) ??
          AuthService.instance.currentUser?.email ??
          '';

  String get _occupation => (_profile?['occupation'] as String?)?.trim() ?? '';

  /// "+8801712345678" -> "+880 1712-345678"
  String get _phone {
    final raw = (_profile?['phone'] as String?)?.trim() ?? '';
    if (raw.isEmpty) return 'Not added';
    final parts = PhoneRules.fromE164(raw);
    if (parts == null) return raw;
    final c = parts.$1;
    final n = parts.$2;
    if (c.iso == 'BD' && n.length == 10) {
      return '${c.dialText} ${n.substring(0, 4)}-${n.substring(4)}';
    }
    return '${c.dialText} $n';
  }

  bool get _isGoogle {
    final u = AuthService.instance.currentUser;
    return u != null && AuthService.instance.providerOf(u) == 'google';
  }

  // ── actions ──

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _togglePref(String key, bool value) async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    setState(() => _prefs[key] = value); // optimistic
    try {
      await UserService.instance.setNotificationPref(user.uid, key, value);
    } catch (_) {
      if (!mounted) return;
      setState(() => _prefs[key] = !value); // put it back
      _snack('Could not save. Check your connection.');
    }
  }

  Future<void> _changePassword() async {
    if (_isGoogle) {
      _snack('You signed in with Google. Manage your password in your Google account.');
      return;
    }
    final email = _email;
    if (email.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change password'),
        content: Text('We will send a password reset link to\n$email'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send link'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AuthService.instance.sendPasswordReset(email);
      if (mounted) _snack('Reset link sent to $email');
    } catch (_) {
      if (mounted) _snack('Could not send the link. Try again later.');
    }
  }

  Future<void> _deleteAccount() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account'),
        content: const Text(
          'Account deletion is not available in the app yet. '
              'Please contact support to delete your account and data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _logOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can sign in again any time.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: MessLifeColors.danger,
            ),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AuthService.instance.signOut();
    } catch (_) {
      if (mounted) _snack('Could not log out. Try again.');
      return;
    }
    AuthFlow.navKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const GuestDashboardScreen()),
          (_) => false,
    );
  }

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MessLifeColors.background,
      body: Column(
        children: [
          const _Header(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              children: [
                _ProfileCard(
                  name: _name,
                  occupation: _occupation.isNotEmpty ? _occupation : _email,
                  loading: _profile == null && !_loadFailed,
                  onEdit: () => _snack('Edit profile is coming soon'),
                ),
                const _SectionLabel('NOTIFICATIONS'),
                _CardGroup(
                  children: [
                    _SwitchRow(
                      emoji: '🍽️',
                      title: 'Meal Reminders',
                      value: _prefs['meal_reminder']!,
                      onChanged: (v) => _togglePref('meal_reminder', v),
                    ),
                    _SwitchRow(
                      emoji: '🛒',
                      title: 'Bazar Reminders',
                      value: _prefs['bazar_reminder']!,
                      onChanged: (v) => _togglePref('bazar_reminder', v),
                    ),
                    _SwitchRow(
                      emoji: '📢',
                      title: 'Notice Board',
                      value: _prefs['notice_board']!,
                      onChanged: (v) => _togglePref('notice_board', v),
                    ),
                    _SwitchRow(
                      emoji: '💰',
                      title: 'Payment Due',
                      value: _prefs['payment_due']!,
                      onChanged: (v) => _togglePref('payment_due', v),
                    ),
                  ],
                ),
                const _SectionLabel('ACCOUNT'),
                _CardGroup(
                  children: [
                    _NavRow(
                      emoji: '🔒',
                      title: 'Change Password',
                      subtitle: _isGoogle
                          ? 'Signed in with Google'
                          : 'Email/password account',
                      onTap: _changePassword,
                    ),
                    _NavRow(
                      emoji: '📱',
                      title: 'Linked Phone',
                      subtitle: _phone,
                      onTap: () => _snack('Changing your phone is coming soon'),
                    ),
                    _NavRow(
                      emoji: '📧',
                      title: 'Linked Email',
                      subtitle: _email.isEmpty ? 'Not added' : _email,
                      onTap: () =>
                          _snack('Your sign-in email cannot be changed here'),
                    ),
                    _NavRow(
                      icon: Icons.delete_outline_rounded,
                      title: 'Delete Account',
                      danger: true,
                      onTap: _deleteAccount,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Material(
                  color: MessLifeColors.dangerBackground,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _logOut,
                    child: const SizedBox(
                      height: 56,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.logout_rounded,
                              size: 20, color: MessLifeColors.danger),
                          SizedBox(width: 8),
                          Text(
                            'Log out',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: MessLifeColors.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          DashboardBottomNavigation(selectedIndex: 0, onSelected: _onNav),
        ],
      ),
    );
  }
}

// ───────── Header ─────────

class _Header extends StatelessWidget {
  const _Header();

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
              const Text(
                'Settings',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────── Profile card ─────────

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.occupation,
    required this.loading,
    required this.onEdit,
  });

  final String name;
  final String occupation;
  final bool loading;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final t = name.trim();
    final letter = t.isEmpty ? '?' : t.characters.first.toUpperCase();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: onEdit,
                child: SizedBox(
                  width: 74,
                  height: 74,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 74,
                        height: 74,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: MessLifeColors.metricsGradient,
                        ),
                        child: Text(
                          letter,
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: MessLifeColors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(
                            Icons.edit_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: loading
                    ? const SizedBox(
                  height: 40,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                  ),
                )
                    : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: MessLifeColors.textPrimary,
                      ),
                    ),
                    if (occupation.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        occupation,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: MessLifeColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: onEdit,
              style: OutlinedButton.styleFrom(
                foregroundColor: MessLifeColors.primary,
                side: const BorderSide(
                  color: MessLifeColors.primary,
                  width: 1.4,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('Edit Profile'),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Shared pieces ─────────

BoxDecoration _cardDecoration() => BoxDecoration(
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
);

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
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

class _CardGroup extends StatelessWidget {
  const _CardGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, color: MessLifeColors.paleGreen),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.emoji,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String emoji;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(emoji, style: const TextStyle(fontSize: 20)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: MessLifeColors.textPrimary,
                ),
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: MessLifeColors.primary,
              activeThumbColor: Colors.white,
              inactiveTrackColor: const Color(0xFFD7E5DE),
              inactiveThumbColor: Colors.white,
              trackOutlineColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                    ? MessLifeColors.mint
                    : MessLifeColors.border,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.title,
    required this.onTap,
    this.emoji,
    this.icon,
    this.subtitle,
    this.danger = false,
  });

  final String title;
  final String? subtitle;
  final String? emoji;
  final IconData? icon;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = danger ? MessLifeColors.danger : MessLifeColors.textPrimary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: emoji != null
                  ? Text(emoji!, style: const TextStyle(fontSize: 21))
                  : Icon(icon, size: 21, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: danger ? FontWeight.w800 : FontWeight.w700,
                      color: color,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: MessLifeColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}