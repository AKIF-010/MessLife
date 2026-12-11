// File: lib/services/session_flags.dart
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers (on this device only) that someone has signed in before.
/// A fresh install or "clear data" wipes it -> the guest dashboard shows again.
class SessionFlags {
  static const _key = 'has_signed_in_before';

  static Future<bool> hasSignedInBefore() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  static Future<void> markSignedIn() async =>
      (await SharedPreferences.getInstance()).setBool(_key, true);
}