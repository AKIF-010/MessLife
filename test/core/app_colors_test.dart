import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/core/app_colors.dart';

void main() {
  group('AppColors', () {
    test('brand colors have expected values', () {
      expect(AppColors.primary, const Color(0xFF0E7C4F));
      expect(AppColors.accent, const Color(0xFF12C27A));
      expect(AppColors.error, const Color(0xFFD64545));
    });
    test('all colors are fully opaque', () {
      for (final c in [
        AppColors.dark, AppColors.primary, AppColors.accent,
        AppColors.pageBg, AppColors.cardMint, AppColors.headerStart,
        AppColors.buttonEnd,
      ]) {
        expect(c.a, 1.0);
      }
    });
  });
}