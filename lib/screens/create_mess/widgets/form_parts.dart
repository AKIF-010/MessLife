// File: lib/screens/create_mess/widgets/form_parts.dart
import 'package:flutter/material.dart';

import '../../../core/messlife_colors.dart';

/// Card, card title, field label and the text-field look used by every step.

class MessFormCard extends StatelessWidget {
  const MessFormCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
      child: child,
    );
  }
}

class MessCardTitle extends StatelessWidget {
  const MessCardTitle({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: MessLifeColors.primary, size: 22),
        const SizedBox(width: 10),
        Text(
          text,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: MessLifeColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class MessFieldLabel extends StatelessWidget {
  const MessFieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w800,
        color: Color(0xFF5E7B80),
      ),
    ),
  );
}

InputDecoration messFieldDecoration(String hint, {String? prefix, String? error}) {
  OutlineInputBorder b(Color c, [double w = 1.2]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint.isEmpty ? null : hint,
    prefixText: prefix,
    errorText: error,
    counterText: '',
    hintStyle: const TextStyle(
      color: Color(0xFF8AA0A5),
      fontWeight: FontWeight.w400,
    ),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    border: b(MessLifeColors.border),
    enabledBorder: b(MessLifeColors.border),
    focusedBorder: b(MessLifeColors.primary, 1.6),
    errorBorder: b(MessLifeColors.error),
    focusedErrorBorder: b(MessLifeColors.error, 1.6),
  );
}