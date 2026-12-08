// File: lib/screens/find_mess/fm_theme.dart
import 'package:flutter/material.dart';

/// MessLife BD palette (navy / teal / green / mint) used by the Find Mess flow.
/// If you already have these in AppColors, point these constants to them.
class FM {
  FM._();
  static const deep = Color(0xFF0A2E3B); // navy
  static const teal = Color(0xFF0F5457);
  static const neon = Color(0xFF19E68C); // green
  static const mint = Color(0xFFB9F3DD);
  static const sub = Color(0xFF9FC4C4);
  static const full = Color(0xFFFF6B6B);
  static const glass = Color(0x14FFFFFF);
  static const stroke = Color(0x24FFFFFF);
  static const neonFaint = Color(0x1419E68C);
  static const neonLine = Color(0x6619E68C);

  static const gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [deep, teal],
  );
}