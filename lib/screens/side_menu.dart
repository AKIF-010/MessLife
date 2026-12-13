// File: lib/screens/side_menu.dart
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/user_service.dart';
import 'account_screen.dart';
import 'admin_panel_screen.dart';
import 'dashboard_screen.dart';
import 'meal_sheet_screen.dart';
import 'members_screen.dart';
import 'monthly_summary_screen.dart';
import 'rooms_seats_screen.dart';
import 'settings_screen.dart';
import 'shared_info_screen.dart';
import 'statistics_screen.dart';
import 'system_guide_screen.dart';
import 'to_let_screen.dart';
import '../widgets/busy_overlay.dart';
import 'guest_dashboard_screen.dart';
import 'login_screen.dart';
import '../services/auth_flow.dart';
import 'find_mess/find_mess_screen.dart';

/// Height of DashboardBottomNavigation. The menu stops above it so the
/// bottom bar stays visible, as in the design.
const double _kNavHeight = 72;

/// Opens the side menu. Call from the dashboard's menu (☰) button.
/// [messName] is shown in the profile card ("Manager · <messName>").
///
/// [fromAdminDashboard]: pass true from the admin dashboard so that Settings
/// shows "Delete Mess". From the home screen leave it false (default): Settings
/// opens with "Delete Mess" hidden.
Future<void> showSideMenu(
    BuildContext context, {
      String? messName,
      bool fromAdminDashboard = false,
    }) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close menu',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, _, _) => _SideMenuPanel(
      messName: messName,
      fromAdminDashboard: fromAdminDashboard,
    ),
    transitionBuilder: (ctx, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final panelWidth =
      (MediaQuery.sizeOf(ctx).width * 0.76).clamp(260.0, 330.0).toDouble();
      final bottom = MediaQuery.paddingOf(ctx).bottom + _kNavHeight;

      return Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Stack(
          children: [
            // Blurred, dimmed dashboard behind the menu. Tap to close.
            Positioned.fill(
              child: FadeTransition(
                opacity: curved,
                child: GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: const ColoredBox(color: Color(0x66073847)),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(-1, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: SizedBox(
                  width: panelWidth,
                  height: double.infinity,
                  child: child,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _SideMenuPanel extends StatefulWidget {
  const _SideMenuPanel({
    this.messName,
    this.fromAdminDashboard = false,
  });

  final String? messName;

  /// true = opened from the admin dashboard (Settings shows Delete Mess).
  final bool fromAdminDashboard;

  @override
  State<_SideMenuPanel> createState() => _SideMenuPanelState();
}

class _SideMenuPanelState extends State<_SideMenuPanel> {
  String _name = '';

  @override
  void initState() {
    super.initState();
    _loadName();
  }

  Future<void> _loadName() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    var name = (user.displayName ?? '').trim();
    try {
      final data = await UserService.instance.getUser(user.uid);
      final first = (data?['first_name'] as String?)?.trim() ?? '';
      final last = (data?['last_name'] as String?)?.trim() ?? '';
      final full = '$first $last'.trim();
      if (full.isNotEmpty) name = full;
    } catch (_) {
      // Offline: keep the Auth display name.
    }
    if (mounted) setState(() => _name = name);
  }

  String get _initials {
    final parts =
    _name.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  void _close() => Navigator.of(context).pop();

  void _soon() {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(const SnackBar(content: Text('Coming soon')));
  }

  void _openFindMess() => _open(const FindMessScreen());

  /// Closes the menu, then opens [page] on top of the dashboard.
  void _open(Widget page) {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute(builder: (_) => page));
  }

  void _openAdminPanel() => _open(const AdminPanelScreen());

  void _openRooms() => _open(const RoomsSeatsScreen());

  void _openAccount() => _open(const AccountScreen());

  /// Delete Mess is shown only when the menu was opened from the admin
  /// dashboard; from the home screen it is hidden.
  void _openSettings() =>
      _open(SettingsScreen(showDeleteMess: widget.fromAdminDashboard));

  void _openToLet() => _open(const ToLetScreen());

  void _openMembers() => _open(const MembersScreen());

  void _openSharedInfo() => _open(const SharedInfoScreen());

  void _openMealSheet() => _open(const MealSheetScreen());

  void _openMonthlySummary() => _open(const MonthlySummaryScreen());

  void _openStatistics() => _open(const StatisticsScreen());

  void _openGuide() => _open(const SystemGuideScreen());

  Future<void> _logout() async {
    final nav = Navigator.of(context);

    try {
      await Busy.run(() => AuthService.instance.signOut());
    } catch (_) {
      return;
    }

    // Plain login (no screen waiting for the result): after sign-in,
    // AuthFlow checks the account and opens the right screen.
    AuthFlow.abort();
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.horizontal(right: Radius.circular(28));

    return Theme(
      data: buildMessLifeTheme(),
      child: GestureDetector(
        // Swipe left to close.
        onHorizontalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) < -300) _close();
        },
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: Color(0x40051928),
                blurRadius: 40,
                offset: Offset(10, 0),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Material(
              color: const Color(0xFAFBFEFC),
              child: Column(
                children: [
                  _header(context),
                  Expanded(
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context)
                          .copyWith(overscroll: false),
                      child: ListView(
                        physics: const ClampingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 18),
                        children: [
                          const _SectionLabel('ADMIN'),
                          _MenuItem(
                            icon: Icons.shield_outlined,
                            label: 'Admin Panel',
                            onTap: _openAdminPanel,
                          ),
                          _MenuItem(
                            icon: Icons.meeting_room_outlined,
                            label: 'Rooms & Seats',
                            onTap: _openRooms,
                          ),
                          _MenuItem(
                            icon: Icons.account_balance_wallet_outlined,
                            label: 'Account',
                            onTap: _openAccount,
                          ),
                          const _SectionLabel('GENERAL'),
                          _MenuItem(
                            icon: Icons.home_outlined,
                            label: 'Dashboard',
                            active: true,
                            onTap: _close,
                          ),
                          _MenuItem(
                            icon: Icons.search_rounded,
                            label: 'Find a Mess',
                            onTap: _openFindMess,
                          ),
                          const _SectionLabel('MY MESS'),
                          _MenuItem(
                            icon: Icons.home_work_outlined,
                            label: 'To-Let Posts',
                            onTap: _openToLet,
                          ),
                          _MenuItem(
                            icon: Icons.group_outlined,
                            label: 'Members',
                            onTap: _openMembers,
                          ),
                          _MenuItem(
                            icon: Icons.campaign_outlined,
                            label: 'Shared Info',
                            onTap: _openSharedInfo,
                          ),
                          _MenuItem(
                            icon: Icons.table_chart_outlined,
                            label: 'Meal Sheet',
                            onTap: _openMealSheet,
                          ),
                          _MenuItem(
                            icon: Icons.description_outlined,
                            label: 'Monthly Summary',
                            onTap: _openMonthlySummary,
                          ),
                          _MenuItem(
                            icon: Icons.bar_chart_rounded,
                            label: 'Statistics',
                            onTap: _openStatistics,
                          ),
                          const _SectionLabel('APP'),
                          _MenuItem(
                            icon: Icons.settings_outlined,
                            label: 'Settings',
                            onTap: _openSettings,
                          ),
                          _MenuItem(
                            icon: Icons.map_outlined,
                            label: 'System Guide',
                            onTap: _openGuide,
                          ),
                          _MenuItem(
                            icon: Icons.logout_rounded,
                            label: 'Log out',
                            danger: true,
                            onTap: _logout,
                          ),
                          const Padding(
                            padding: EdgeInsets.only(top: 14),
                            child: Center(
                              child: Text(
                                'MESSLIFE · VERSION 1.0',
                                style: TextStyle(
                                  color: MessLifeColors.textSecondary,
                                  fontSize: 10,
                                  letterSpacing: 0.8,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final messName = (widget.messName ?? '').trim();

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: MessLifeColors.headerGradient),
      child: RingsOverlay(
        alignment: const Alignment(0.9, -0.3),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, top + 14, 16, 16),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.home_outlined,
                    size: 26,
                    color: MessLifeColors.brandGreen,
                  ),
                  const SizedBox(width: 8),
                  const Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                      children: [
                        TextSpan(
                          text: 'Mess',
                          style: TextStyle(color: Colors.white),
                        ),
                        TextSpan(
                          text: 'Life',
                          style: TextStyle(color: MessLifeColors.brandGreen),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _close,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0x1FFFFFFF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0x24FFFFFF)),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Profile card: tap to open Settings.
              GestureDetector(
                onTap: _openSettings,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0x1FFFFFFF),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0x24FFFFFF)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: MessLifeColors.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _name.isEmpty ? 'Member' : _name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Manager · ${messName.isEmpty ? 'My Mess' : messName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xB3FFFFFF),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: const Color(0x1FFFFFFF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ],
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: MessLifeColors.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(child: Divider(height: 1, color: MessLifeColors.border)),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final titleColor = danger
        ? MessLifeColors.danger
        : active
        ? MessLifeColors.primary
        : MessLifeColors.textPrimary;
    final tileColor = danger
        ? const Color(0xFFFAD9DB)
        : active
        ? MessLifeColors.primary
        : MessLifeColors.paleGreen;
    final iconColor = danger
        ? MessLifeColors.danger
        : active
        ? Colors.white
        : const Color(0xFF2F5E55);
    final background = danger
        ? MessLifeColors.dangerBackground
        : active
        ? MessLifeColors.mintTint
        : Colors.transparent;
    final borderColor = danger
        ? const Color(0xFFF3C2C4)
        : active
        ? const Color(0xFFBFE7D2)
        : Colors.transparent;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: borderColor),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: tileColor,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(icon, size: 19, color: iconColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: titleColor,
                          fontSize: 14,
                          fontWeight: active || danger
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: danger
                          ? MessLifeColors.danger
                          : MessLifeColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (active)
            Positioned(
              left: -12,
              top: 9,
              bottom: 9,
              child: Container(
                width: 4,
                decoration: const BoxDecoration(
                  color: MessLifeColors.primary,
                  borderRadius: BorderRadius.horizontal(
                    right: Radius.circular(4),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}