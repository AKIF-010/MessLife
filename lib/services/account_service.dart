// File: lib/services/account_service.dart
// In-app account deletion request (Google Play rule, plan 4.5).
// The final delete runs on the server (Edge Function) after a grace period.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/firestore_paths.dart';
import '../core/money.dart';
import 'user_service.dart';

/// The admin of a mess that still has other members cannot delete the account.
class AccountDeletionBlocked implements Exception {
  @override
  String toString() =>
      'Transfer the admin role to another member (or close the mess) first.';
}

class AccountService {
  AccountService._();
  static final AccountService instance = AccountService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> requestDeletion(User user) async {
    final userRef = _db.user(user.uid);
    final messId =
        ((await userRef.get()).data()?['current_mess_id'] as String?) ?? '';
    if (messId.isNotEmpty) {
      final mess = (await _db.mess(messId).get()).data();
      if (mess != null &&
          mess['admin_id'] == user.uid &&
          toD(mess['total_active_members']) > 1) {
        throw AccountDeletionBlocked();
      }
    }
    final now = UserService.nowIso();
    await userRef.update({
      'account_status': 'deletion_requested',
      'deletion_requested_at': now,
      'last_active_at': now,
    });
  }

  /// Changed their mind during the grace period.
  Future<void> cancelDeletion(User user) {
    return _db.user(user.uid).update({
      'account_status': 'active',
      'deletion_requested_at': null,
      'last_active_at': UserService.nowIso(),
    });
  }
}