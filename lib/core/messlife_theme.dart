// File: lib/core/messlife_theme.dart
import 'package:flutter/material.dart';

import 'messlife_colors.dart';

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