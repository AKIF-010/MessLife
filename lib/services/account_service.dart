// File: lib/services/account_service.dart
// Deletes a mess (admin only) or the signed-in user's own account, directly
// from the app. Uses only the delete permissions that firestore.rules grants:
// the admin may delete everything under messes/{id}; a user may delete their
// own users/{uid} (+ devices, notifications, saved_listings) and public profile.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'mess_service.dart';

/// A rule of the app stops the deletion (shown to the user as is).
class AccountBlockedException implements Exception {
  AccountBlockedException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AccountService {
  AccountService._();
  static final AccountService instance = AccountService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Sub-collections that exist under each level of messes/{id}.
  static const _messSubs = [
    'rooms', 'rules', 'notices', 'leave_requests', 'bazar_checklist',
    'bazar_duties', 'shared_info', 'activity_logs',
  ];
  static const _monthSubs = [
    'expenses', 'payments', 'meals', 'guest_meals', 'daily_notes', 'dues',
    'meal_requests', 'stock', 'ai_suggestions', 'member_ledger',
    'utility_bills',
  ];

  Future<List<DocumentReference<Map<String, dynamic>>>> _refs(
      CollectionReference<Map<String, dynamic>> c, {
        String? skipId,
      }) async {
    final s = await c.get();
    return [
      for (final d in s.docs)
        if (d.id != skipId) d.reference,
    ];
  }

  Future<void> _deleteAll(List<DocumentReference> refs) async {
    for (var i = 0; i < refs.length; i += 400) {
      final b = _db.batch();
      for (final r in refs.skip(i).take(400)) {
        b.delete(r);
      }
      await b.commit();
    }
  }

  /// Runs [fn]; a failure is logged and ignored (leftovers only).
  Future<void> _soft(String what, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      debugPrint('delete: $what not removed: $e');
    }
  }

  /// Deletes the mess and everything inside it. Only its admin can do this.
  /// Other members' users/{uid}.current_mess_id is cleared by
  /// [MessService.verifyCurrentMess] the next time they open the app.
  /// [clearUserPointer] is false when the whole account is being deleted (the
  /// users/{uid} document goes away anyway).
  Future<void> deleteMess(
      String uid,
      String messId, {
        bool clearUserPointer = true,
      }) async {
    final messRef = _db.collection('messes').doc(messId);
    final mess = (await messRef.get()).data();
    if (mess == null) throw AccountBlockedException('This mess no longer exists.');
    if (mess['admin_id'] != uid) {
      throw AccountBlockedException('Only the admin can delete the mess.');
    }
    final code = mess['mess_code'] as String?;

    // 1. everything under messes/{id} except the admin's own member document
    //    (the rules recognise the admin through that document).
    final refs = <DocumentReference<Map<String, dynamic>>>[];

    final months = await messRef.collection('months').get();
    for (final m in months.docs) {
      for (final name in _monthSubs) {
        refs.addAll(await _refs(m.reference.collection(name)));
      }
      refs.add(m.reference);
    }
    final members = await messRef.collection('members').get();
    for (final m in members.docs) {
      refs.addAll(await _refs(m.reference.collection('meal_schedule')));
      if (m.id != uid) refs.add(m.reference);
    }
    for (final name in _messSubs) {
      final col = messRef.collection(name);
      if (name == 'notices') {
        final ns = await col.get();
        for (final n in ns.docs) {
          refs.addAll(await _refs(n.reference.collection('reads')));
          refs.add(n.reference);
        }
      } else {
        refs.addAll(await _refs(col));
      }
    }
    await _deleteAll(refs);

    // 2. the group chat, the public listing, the join code, to-let posts
    await _soft('group chat', () async {
      final conv = _db.collection('conversations').doc(messId);
      await _deleteAll(await _refs(conv.collection('messages')));
      await conv.delete();
    });
    await _soft('to-let posts', () async {
      final posts = await _db
          .collection('to_let_posts')
          .where('mess_id', isEqualTo: messId)
          .get();
      await _deleteAll([for (final d in posts.docs) d.reference]);
    });
    await _soft('public listing', () => _db.collection('mess_public').doc(messId).delete());
    if (code != null && code.isNotEmpty) {
      await _soft('join code', () => _db.collection('mess_codes').doc(code).delete());
    }

    // 3. the mess document, then the admin's member document
    await messRef.delete();
    await messRef.collection('members').doc(uid).delete();

    // 4. the admin's own pointer to the mess (not needed when the account goes too)
    if (clearUserPointer) {
      final userRef = _db.collection('users').doc(uid);
      final u = (await userRef.get()).data();
      final joined = [
        for (final e in (u?['joined_messes'] as List? ?? const []))
          if (!(e is Map && e['mess_id'] == messId)) e,
      ];
      await userRef.update({'current_mess_id': null, 'joined_messes': joined});
    }
  }

  /// Deletes the account: its mess (if the user is the admin), the user's
  /// documents, and the sign-in itself. Call after re-authenticating.
  Future<void> deleteAccount(User user) async {
    final uid = user.uid;
    final userRef = _db.collection('users').doc(uid);

    final currentId = await MessService.instance.currentMessIdOf(uid);
    if (currentId != null) {
      final mine = await MessService.instance.adminMessOf(uid);
      if (mine != null && mine.id == currentId) {
        // the admin's mess goes with the account
        await deleteMess(uid, currentId, clearUserPointer: false);
      } else {
        throw AccountBlockedException(
          'You are a member of a mess. Leave the mess first, then delete your account.',
        );
      }
    }

    // a still-open join request must not stay "pending" for a deleted user
    // (rules: the applicant may set cancelled_by_user — status / responded_at only)
    await _soft('pending join request', () async {
      final pid = (await userRef.get()).data()?['pending_request_id'] as String?;
      if (pid == null) return;
      final jr = _db.collection('join_requests').doc(pid);
      final status = (await jr.get()).data()?['status'];
      if (status == 'pending' || status == 'accepted_pending_entry') {
        await jr.update({
          'status': 'cancelled_by_user',
          'responded_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
    });

    for (final name in const ['devices', 'notifications', 'saved_listings']) {
      await _soft(name, () async => _deleteAll(await _refs(userRef.collection(name))));
    }
    await _soft('public profile',
            () => _db.collection('public_profiles').doc(uid).delete());
    await userRef.delete();

    await user.delete(); // last: Firestore needs the signed-in user until here
  }
}