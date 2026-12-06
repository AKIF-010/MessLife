// File: lib/core/app_text_styles.dart
// Every TextStyle in one place:  Text('x', style: AppText.error)
import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppText {
  AppText._();

  /// Big white title in the gradient header.
  static const headerTitle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    color: Colors.white,
  );

  /// "STEP 2 OF 3" caption in the header.
  static const headerCaption = TextStyle(
    fontSize: 10,
    letterSpacing: 1.2,
    fontWeight: FontWeight.w700,
    color: AppColors.mintText,
  );

  /// Small caps label above a field / card ("PHONE NUMBER").
  static const label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.8,
    color: AppColors.muted,
  );

  static const body = TextStyle(fontSize: 13, color: AppColors.dark);

  static const bodyStrong = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.dark,
  );

  static const hint = TextStyle(fontSize: 14, color: AppColors.muted);

  /// Small grey helper text.
  static const caption = TextStyle(fontSize: 11, color: AppColors.muted);

  static const error = TextStyle(fontSize: 12, color: AppColors.error);

  static const chip = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
  );
}