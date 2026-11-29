import 'package:flutter/material.dart';
import 'package:messlife/core/language_controller.dart';

/// Wraps [child] with LanguageScope + MaterialApp, like the real app does.
Widget buildTestApp(Widget child, {LanguageController? controller}) {
  final c = controller ?? LanguageController();
  return LanguageScope(
    controller: c,
    child: MaterialApp(home: child),
  );
}