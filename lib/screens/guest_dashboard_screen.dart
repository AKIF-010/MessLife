// File: lib/screens/guest_dashboard_screen.dart
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/language_controller.dart';
import '../services/auth_flow.dart';
import '../services/auth_service.dart';
import '../widgets/common_widgets.dart';
import 'create_mess_screen.dart';
import 'find_mess/find_mess_screen.dart';
import 'home_screen.dart';
import 'join_with_code_screen.dart';

/// First screen for everyone who is not signed in. No login needed here.
class GuestDashboardScreen extends StatelessWidget {
  const GuestDashboardScreen({super.key});

  /// Runs Login -> Verify email -> Registration. When everything is done the
  /// guest screen is replaced by Home; [builder] (if any) is opened on top of
  /// it, so "back" from that screen lands on Home.
  Future<void> _gated(
      BuildContext context, {
        required String reasonKey,
        WidgetBuilder? builder,
      }) async {
    final nav = Navigator.of(context);
    final ok = await AuthFlow.ensureReady(context, reasonKey: reasonKey);
    if (!ok) return;
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
          (_) => false,
    );
    if (builder != null) nav.push(MaterialPageRoute(builder: builder));
  }

  /// Find a Mess: no login needed to browse the map. If the user logged in
  /// while browsing (to chat with an admin), go to Home when they come back.
  Future<void> _openFindMess(BuildContext context) async {
    final nav = Navigator.of(context);
    await nav.push(MaterialPageRoute(builder: (_) => const FindMessScreen()));
    if (!nav.mounted) return;
    if (AuthService.instance.currentUser != null) {
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
            (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          GradientHeader(
            bottomRadius: 30,
            bottomPadding: 30,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [BrandTile(size: 56), LanguageToggle(onDark: true)],
                ),
                const SizedBox(height: 22),
                const Text(
                  'MESSLIFE BD',
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mintText,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr('dashTitle'),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('dashSubtitle'),
                  style: const TextStyle(
                    fontSize: 13.5,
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
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(context.tr('dashAsk')),
                        const SizedBox(height: 14),
                        _ActionCard(
                          icon: Icons.search_rounded,
                          title: context.tr('findMess'),
                          subtitle: context.tr('findMessSub'),
                          color: AppColors.cardMint,
                          onTap: () => _openFindMess(context),
                        ),
                        const SizedBox(height: 14),
                        _ActionCard(
                          icon: Icons.home_outlined,
                          title: context.tr('createMess'),
                          subtitle: context.tr('createMessSub'),
                          color: AppColors.cardMint,
                          onTap: () => _gated(
                            context,
                            reasonKey: 'reasonCreate',
                            builder: (_) => const CreateMessScreen(),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _ActionCard(
                          icon: Icons.lock_outline_rounded,
                          title: context.tr('joinCode'),
                          subtitle: context.tr('joinCodeSub'),
                          color: AppColors.cardMintAlt,
                          onTap: () => _gated(
                            context,
                            reasonKey: 'reasonJoin',
                            builder: (_) => const JoinWithCodeScreen(),
                          ),
                        ),
                        const SizedBox(height: 26),
                        Center(
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                context.tr('haveAccount'),
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 13.5,
                                ),
                              ),
                              GestureDetector(
                                onTap: () => _gated(
                                  context,
                                  reasonKey: 'loginBanner',
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Text(
                                    context.tr('signIn'),
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.10),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.primary,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}