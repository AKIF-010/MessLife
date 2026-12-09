// File: lib/screens/create_mess/widgets/create_mess_bottom_bar.dart
import 'package:flutter/material.dart';

import '../../../core/messlife_colors.dart';

class CreateMessBottomBar extends StatelessWidget {
  const CreateMessBottomBar({
    required this.showBack,
    required this.loading,
    required this.label,
    required this.icon,
    required this.onBack,
    required this.onNext,
  });

  final bool showBack;
  final bool loading;
  final String label;
  final IconData icon;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Row(
          children: [
            if (showBack) ...[
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: loading ? null : onBack,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: MessLifeColors.border),
                    ),
                    child: const Icon(Icons.arrow_back_rounded,
                        color: MessLifeColors.textPrimary),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: loading ? null : onNext,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MessLifeColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: MessLifeColors.primary,
                    disabledForegroundColor: Colors.white70,
                    elevation: 4,
                    shadowColor:
                    MessLifeColors.primary.withValues(alpha: 0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: loading
                      ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                      : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(label),
                      const SizedBox(width: 8),
                      Icon(icon, size: 19),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}