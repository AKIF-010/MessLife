// File: lib/screens/create_mess/widgets/mess_created_view.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/messlife_colors.dart';
import '../../../services/mess_service.dart' show MessCreated;
import '../../../widgets/rings_overlay.dart';

class MessCreatedView extends StatelessWidget {
  const MessCreatedView({required this.created, required this.onOpen});

  final MessCreated created;
  final VoidCallback onOpen;

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: created.code));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Join code copied')));
  }

  void _share(BuildContext context) {
    // Copies a ready-to-send invite. Swap for the share sheet once the
    // share_plus package is added.
    Clipboard.setData(
      ClipboardData(
        text: 'Join "${created.name}" on MessLife BD with code ${created.code}',
      ),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Invite message copied. Paste it to share')),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF073847), Color(0xFF0A4A55), Color(0xFF0B6F6B)],
          ),
        ),
        child: RingsOverlay(
          alignment: const Alignment(0.95, 0.95),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 96,
                        height: 96,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: const BoxDecoration(
                            color: MessLifeColors.brandGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 32,
                            color: MessLifeColors.navy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'MESS CREATED',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                          color: MessLifeColors.mint,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${created.name} is ready.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 28,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Invite your members with this code. You can change '
                            'rooms, rent and meal settings later.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: Color(0xCCFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 26),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x40051928),
                              blurRadius: 30,
                              offset: Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'JOIN CODE',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 1.1,
                                fontWeight: FontWeight.w800,
                                color: MessLifeColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                created.code,
                                style: const TextStyle(
                                  fontSize: 38,
                                  letterSpacing: 3,
                                  fontWeight: FontWeight.w800,
                                  color: MessLifeColors.navy,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: OutlinedButton.icon(
                                      onPressed: () => _copy(context),
                                      icon: const Icon(Icons.copy_rounded,
                                          size: 18),
                                      label: const Text('Copy code'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                        MessLifeColors.primary,
                                        backgroundColor:
                                        MessLifeColors.mintTint,
                                        side: const BorderSide(
                                          color: MessLifeColors.border,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(14),
                                        ),
                                        textStyle: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: ElevatedButton.icon(
                                      onPressed: () => _share(context),
                                      icon: const Icon(Icons.share_outlined,
                                          size: 18),
                                      label: const Text('Share'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                        MessLifeColors.primary,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(14),
                                        ),
                                        textStyle: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: onOpen,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: MessLifeColors.brandGreen,
                            foregroundColor: MessLifeColors.navy,
                            elevation: 8,
                            shadowColor: MessLifeColors.brandGreen
                                .withValues(alpha: 0.45),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('Open dashboard'),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward_rounded, size: 19),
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
        ),
      ),
    );
  }
}