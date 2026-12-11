// File: lib/screens/create_mess/widgets/choice_controls.dart
import 'package:flutter/material.dart';

import '../../../core/messlife_colors.dart';

/// Mess-type tile, +/- stepper and meal switch.

class MessTypeTile extends StatelessWidget {
  const MessTypeTile({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? MessLifeColors.mintTint : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? MessLifeColors.primary : MessLifeColors.border,
            width: selected ? 1.6 : 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: selected
                    ? MessLifeColors.primary
                    : MessLifeColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StepperRow extends StatelessWidget {
  const StepperRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String title;
  final String subtitle;
  final int value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, VoidCallback? onTap, {required bool filled}) {
      final enabled = onTap != null;
      return Material(
        color: filled
            ? (enabled ? MessLifeColors.primary : const Color(0xFFB9DCCF))
            : MessLifeColors.paleGreen,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              size: 20,
              color: filled
                  ? Colors.white
                  : (enabled
                  ? MessLifeColors.primary
                  : MessLifeColors.primary.withValues(alpha: 0.35)),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: MessLifeColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        btn(Icons.remove_rounded, onMinus, filled: false),
        SizedBox(
          width: 44,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textPrimary,
            ),
          ),
        ),
        btn(Icons.add_rounded, onPlus, filled: true),
      ],
    );
  }
}

class MealSwitch extends StatelessWidget {
  const MealSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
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
                    (s) => s.contains(WidgetState.selected)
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