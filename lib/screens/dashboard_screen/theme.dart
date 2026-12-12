// File: lib/screens/dashboard_screen/theme.dart
import 'package:flutter/material.dart';

// ───────── Colors ─────────

abstract final class MessLifeColors {
  // Brand
  static const navy = Color(0xFF073847);
  static const navySecondary = Color(0xFF0C4A5C);
  static const brandGreen = Color(0xFF11CE7E);
  static const accent = Color(0xFF0FA670);
  static const primary = Color(0xFF0B7A50);

  // Mint and surfaces
  static const mint = Color(0xFF9FE6C5);
  static const mintTint = Color(0xFFEAF9F2);
  static const paleGreen = Color(0xFFE1F0E8);
  static const background = Color(0xFFF1F9F5);
  static const surface = Color(0xFFFFFFFF);
  static const alternateSurface = Color(0xFFF8FCFA);

  // Text
  static const textPrimary = Color(0xFF0A2B35);
  static const textSecondary = Color(0xFF46646C);

  // Borders
  static const border = Color(0xFFCBE3D8);

  // Semantic
  static const success = Color(0xFF1E8E5A);
  static const warning = Color(0xFFD98A0B);
  static const error = Color(0xFFC62F26);
  static const danger = Color(0xFFAE181F);
  static const information = Color(0xFF2F7FC1);

  // Dashboard-specific backgrounds
  static const successBackground = Color(0xFFE6F4ED);
  static const dangerBackground = Color(0xFFFCE8E9);
  static const warningBackground = Color(0xFFFFF5E5);
  static const informationBackground = Color(0xFFEAF4FC);

  // Header
  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF073847), Color(0xFF0C4A5C), Color(0xFF0B6F6B)],
    stops: [0, 0.70, 1],
  );

  static const metricsGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A3E52), Color(0xFF0C5D60)],
  );
}

// ───────── Theme ─────────

ThemeData buildMessLifeTheme() {
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'PlusJakartaSans',
    scaffoldBackgroundColor: MessLifeColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: MessLifeColors.primary,
      primary: MessLifeColors.primary,
      secondary: MessLifeColors.accent,
      surface: MessLifeColors.surface,
      error: MessLifeColors.danger,
    ),
    textTheme: Typography.material2021().black.apply(
      fontFamily: 'PlusJakartaSans',
      bodyColor: MessLifeColors.textPrimary,
      displayColor: MessLifeColors.textPrimary,
    ),
    dividerColor: MessLifeColors.border,
  );
}
