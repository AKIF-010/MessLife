// File: test/services/account_service_test.dart
// Black-box unit tests for lib/services/account_service.dart
// Run: flutter test test/services/account_service_test.dart
//
// pubspec.yaml (dev_dependencies): fake_cloud_firestore
// Wire the 2 TODO hooks below to your app. Everything else is ready.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/services/account_service.dart';

// ───────────── TODO hooks (adapt to your app) ─────────────

/// Make AccountService use [db] instead of FirebaseFirestore.instance.
/// TODO: inject [db] (constructor param / @visibleForTesting setter).
void useFirestore(FakeFirebaseFirestore db) {
  throw UnimplementedError('useFirestore');
}

/// Fake MessService answers.
/// [currentMessId] -> MessService.instance.currentMessIdOf(uid)
/// [adminMessId]   -> id of MessService.instance.adminMessOf(uid) (null = none)
/// TODO: stub MessService.instance accordingly.
void stubMessService({String? currentMessId, String? adminMessId}) {
  throw UnimplementedError('stubMessService');
}

// ───────────── helpers ─────────────

late FakeFirebaseFirestore db;
late FakeUser user;

class FakeUser extends Fake implements User {
  FakeUser(this._uid, this._onDelete);
  final String _uid;
  final Future<void> Function() _onDelete;
  bool deleted = false;

  @override
  String get uid => _uid;

  @override
  Future<void> delete() async {
    await _onDelete();
    deleted = true;
  }
}

const uid = 'admin1';
const messId = 'mess1';

Future<void> seedMess({
  String id = messId,
  String adminId = uid,
  String? code = 'ABC123',
}) async {
  final ref = db.collection('messes').doc(id);
  await ref.set({
    'admin_id': adminId,
    if (code != null) 'mess_code': code,
  });
  await ref.collection('members').doc(adminId).set({'name': 'Admin'});
}

Future<void> seedUser({
  String? current = messId,
  List<Map<String, dynamic>> joined = const [],
  String? pendingRequestId,
}) async {
  await db.collection('users').doc(uid).set({
    'current_mess_id': current,
    'joined_messes': joined,
    if (pendingRequestId != null) 'pending_request_id': pendingRequestId,
  });
}

Future<bool> exists(DocumentReference ref) async => (await ref.get()).exists;

Future<int> count(CollectionReference c) async => (await c.get()).docs.length;

void main() {
  setUp(() {
    db = FakeFirebaseFirestore();
    useFirestore(db);
    stubMessService();
    user = FakeUser(uid, () async {});
  });

  // ───────────────────────── exception ─────────────────────────
  group('AccountBlockedException', () {
    test('toString returns the message as is', () {
      expect(AccountBlockedException('Nope').toString(), 'Nope');
    });

    test('exposes message', () {
      expect(AccountBlockedException('Nope').message, 'Nope');
    });
  });

  // ───────────────────────── deleteMess: guards ─────────────────────────
  group('deleteMess - guards', () {
    test('missing mess throws "no longer exists"', () async {
      await expectLater(
        AccountService.instance.deleteMess(uid, 'ghost'),
        throwsA(isA<AccountBlockedException>().having(
                (e) => e.message, 'message', 'This mess no longer exists.')),
      );
    });

    test('non-admin is blocked and nothing is deleted', () async {
      await seedMess(adminId: 'someoneElse');
      await db.collection('messes').doc(messId).collection('rooms').doc('r1').set({});
      await db.collection('mess_public').doc(messId).set({'x': 1});

      await expectLater(
        AccountService.instance.deleteMess(uid, messId),
        throwsA(isA<AccountBlockedException>().having(
                (e) => e.message, 'message', 'Only the admin can delete the mess.')),
      );

      expect(await exists(db.collection('messes').doc(messId)), isTrue);
      expect(await exists(db.collection('messes').doc(messId).collection('rooms').doc('r1')), isTrue);
      expect(await exists(db.collection('mess_public').doc(messId)), isTrue);
    });
  });

  // ───────────────────────── deleteMess: contents ─────────────────────────
  group('deleteMess - removes everything', () {
    test('mess document and admin member document are removed', () async {
      await seedUser();
      await seedMess();

      await AccountService.instance.deleteMess(uid, messId);

      expect(await exists(db.collection('messes').doc(messId)), isFalse);
      expect(
          await exists(db.collection('messes').doc(messId).collection('members').doc(uid)),
          isFalse);
    });

    test('all mess-level sub-collections are removed', () async {
      await seedUser();
      await seedMess();
      final mess = db.collection('messes').doc(messId);
      const subs = [
        'rooms', 'rules', 'leave_requests', 'bazar_checklist',
        'bazar_duties', 'shared_info', 'activity_logs',
      ];
      for (final s in subs) {
        await mess.collection(s).doc('d1').set({'a': 1});
        await mess.collection(s).doc('d2').set({'a': 2});
      }

      await AccountService.instance.deleteMess(uid, messId);

      for (final s in subs) {
        expect(await count(mess.collection(s)), 0, reason: s);
      }
    });

    test('months and their sub-collections are removed', () async {
      await seedUser();
      await seedMess();
      final month = db.collection('messes').doc(messId).collection('months').doc('11_2026');
      await month.set({'x': 1});
      const subs = [
        'expenses', 'payments', 'meals', 'guest_meals', 'daily_notes', 'dues',
        'meal_requests', 'stock', 'ai_suggestions', 'member_ledger',
        'utility_bills',
      ];
      for (final s in subs) {
        await month.collection(s).doc('d1').set({'a': 1});
      }
      await db.collection('messes').doc(messId).collection('months').doc('10_2026').set({'x': 2});

      await AccountService.instance.deleteMess(uid, messId);

      for (final s in subs) {
        expect(await count(month.collection(s)), 0, reason: s);
      }
      expect(await count(db.collection('messes').doc(messId).collection('months')), 0);
    });

    test('other members and their meal_schedule are removed', () async {
      await seedUser();
      await seedMess();
      final members = db.collection('messes').doc(messId).collection('members');
      await members.doc('m2').set({'name': 'M2'});
      await members.doc('m2').collection('meal_schedule').doc('2026-11-01').set({'l': true});
      await members.doc(uid).collection('meal_schedule').doc('2026-11-01').set({'l': true});

      await AccountService.instance.deleteMess(uid, messId);

      expect(await count(members), 0);
      expect(await count(members.doc('m2').collection('meal_schedule')), 0);
      expect(await count(members.doc(uid).collection('meal_schedule')), 0);
    });

    test('notices and their reads are removed', () async {
      await seedUser();
      await seedMess();
      final notices = db.collection('messes').doc(messId).collection('notices');
      await notices.doc('n1').set({'t': 'a'});
      await notices.doc('n1').collection('reads').doc('u1').set({'at': 1});
      await notices.doc('n1').collection('reads').doc('u2').set({'at': 2});
      await notices.doc('n2').set({'t': 'b'});

      await AccountService.instance.deleteMess(uid, messId);

      expect(await count(notices), 0);
      expect(await count(notices.doc('n1').collection('reads')), 0);
    });

    test('group chat and its messages are removed', () async {
      await seedUser();
      await seedMess();
      final conv = db.collection('conversations').doc(messId);
      await conv.set({'x': 1});
      await conv.collection('messages').doc('a').set({'t': 'hi'});
      await conv.collection('messages').doc('b').set({'t': 'yo'});

      await AccountService.instance.deleteMess(uid, messId);

      expect(await exists(conv), isFalse);
      expect(await count(conv.collection('messages')), 0);
    });

    test('only this mess\'s to-let posts are removed', () async {
      await seedUser();
      await seedMess();
      final posts = db.collection('to_let_posts');
      await posts.doc('p1').set({'mess_id': messId});
      await posts.doc('p2').set({'mess_id': messId});
      await posts.doc('p3').set({'mess_id': 'other'});

      await AccountService.instance.deleteMess(uid, messId);

      expect(await exists(posts.doc('p1')), isFalse);
      expect(await exists(posts.doc('p2')), isFalse);
      expect(await exists(posts.doc('p3')), isTrue);
    });

    test('public listing and join code are removed', () async {
      await seedUser();
      await seedMess(code: 'ABC123');
      await db.collection('mess_public').doc(messId).set({'x': 1});
      await db.collection('mess_codes').doc('ABC123').set({'mess_id': messId});
      await db.collection('mess_codes').doc('KEEP').set({'mess_id': 'other'});

      await AccountService.instance.deleteMess(uid, messId);

      expect(await exists(db.collection('mess_public').doc(messId)), isFalse);
      expect(await exists(db.collection('mess_codes').doc('ABC123')), isFalse);
      expect(await exists(db.collection('mess_codes').doc('KEEP')), isTrue);
    });

    test('mess without a code deletes fine', () async {
      await seedUser();
      await seedMess(code: null);
      await db.collection('mess_codes').doc('KEEP').set({'x': 1});

      await AccountService.instance.deleteMess(uid, messId);

      expect(await exists(db.collection('messes').doc(messId)), isFalse);
      expect(await exists(db.collection('mess_codes').doc('KEEP')), isTrue);
    });

    test('mess with empty-string code does not touch mess_codes', () async {
      await seedUser();
      await seedMess(code: '');
      await db.collection('mess_codes').doc('KEEP').set({'x': 1});

      await AccountService.instance.deleteMess(uid, messId);

      expect(await exists(db.collection('mess_codes').doc('KEEP')), isTrue);
    });

    test('other messes are untouched', () async {
      await seedUser();
      await seedMess();
      await seedMess(id: 'mess2', adminId: 'other', code: 'ZZZ');
      await db
          .collection('messes')
          .doc('mess2')
          .collection('rooms')
          .doc('r1')
          .set({'a': 1});

      await AccountService.instance.deleteMess(uid, messId);

      expect(await exists(db.collection('messes').doc('mess2')), isTrue);
      expect(
          await exists(db.collection('messes').doc('mess2').collection('rooms').doc('r1')),
          isTrue);
    });

    test('handles more than 400 documents (batched deletes)', () async {
      await seedUser();
      await seedMess();
      final exp = db
          .collection('messes')
          .doc(messId)
          .collection('months')
          .doc('11_2026')
          .collection('expenses');
      for (var i = 0; i < 850; i++) {
        await exp.doc('e$i').set({'i': i});
      }

      await AccountService.instance.deleteMess(uid, messId);

      expect(await count(exp), 0);
    });
  });

  // ───────────────────────── deleteMess: user pointer ─────────────────────────
  group('deleteMess - user pointer', () {
    test('clears current_mess_id and removes this mess from joined_messes',
            () async {
          await seedMess();
          await seedUser(joined: [
            {'mess_id': messId, 'name': 'A'},
            {'mess_id': 'old', 'name': 'Old'},
          ]);

          await AccountService.instance.deleteMess(uid, messId);

          final u = (await db.collection('users').doc(uid).get()).data()!;
          expect(u['current_mess_id'], isNull);
          final joined = (u['joined_messes'] as List).cast<Map>();
          expect(joined.length, 1);
          expect(joined.first['mess_id'], 'old');
        });

    test('clearUserPointer=false leaves the user document untouched', () async {
      await seedMess();
      await seedUser(joined: [
        {'mess_id': messId, 'name': 'A'},
      ]);

      await AccountService.instance
          .deleteMess(uid, messId, clearUserPointer: false);

      final u = (await db.collection('users').doc(uid).get()).data()!;
      expect(u['current_mess_id'], messId);
      expect((u['joined_messes'] as List).length, 1);
    });

    test('user without joined_messes gets an empty list', () async {
      await seedMess();
      await db.collection('users').doc(uid).set({'current_mess_id': messId});

      await AccountService.instance.deleteMess(uid, messId);

      final u = (await db.collection('users').doc(uid).get()).data()!;
      expect(u['current_mess_id'], isNull);
      expect(u['joined_messes'], isEmpty);
    });
  });

  // ───────────────────────── deleteAccount ─────────────────────────
  group('deleteAccount - user without a mess', () {
    test('deletes user doc, sub-collections, public profile and sign-in',
            () async {
          stubMessService(currentMessId: null);
          await seedUser(current: null);
          final u = db.collection('users').doc(uid);
          for (final s in ['devices', 'notifications', 'saved_listings']) {
            await u.collection(s).doc('a').set({'x': 1});
            await u.collection(s).doc('b').set({'x': 2});
          }
          await db.collection('public_profiles').doc(uid).set({'name': 'A'});
          await db.collection('public_profiles').doc('other').set({'name': 'B'});

          await AccountService.instance.deleteAccount(user);

          expect(await exists(u), isFalse);
          for (final s in ['devices', 'notifications', 'saved_listings']) {
            expect(await count(u.collection(s)), 0, reason: s);
          }
          expect(await exists(db.collection('public_profiles').doc(uid)), isFalse);
          expect(await exists(db.collection('public_profiles').doc('other')), isTrue);
          expect(user.deleted, isTrue);
        });

    test('other users are untouched', () async {
      stubMessService(currentMessId: null);
      await seedUser(current: null);
      await db.collection('users').doc('u2').set({'x': 1});

      await AccountService.instance.deleteAccount(user);

      expect(await exists(db.collection('users').doc('u2')), isTrue);
    });

    test('auth user is deleted last (after Firestore data is gone)', () async {
      stubMessService(currentMessId: null);
      await seedUser(current: null);
      await db.collection('public_profiles').doc(uid).set({'name': 'A'});

      var userDocStillThere = true;
      var profileStillThere = true;
      user = FakeUser(uid, () async {
        userDocStillThere = await exists(db.collection('users').doc(uid));
        profileStillThere = await exists(db.collection('public_profiles').doc(uid));
      });

      await AccountService.instance.deleteAccount(user);

      expect(userDocStillThere, isFalse);
      expect(profileStillThere, isFalse);
      expect(user.deleted, isTrue);
    });
  });

  group('deleteAccount - mess membership', () {
    test('plain member is blocked and nothing is deleted', () async {
      stubMessService(currentMessId: messId, adminMessId: null);
      await seedUser();
      await seedMess(adminId: 'someoneElse');
      await db.collection('public_profiles').doc(uid).set({'name': 'A'});

      await expectLater(
        AccountService.instance.deleteAccount(user),
        throwsA(isA<AccountBlockedException>().having((e) => e.message, 'message',
            'You are a member of a mess. Leave the mess first, then delete your account.')),
      );

      expect(await exists(db.collection('users').doc(uid)), isTrue);
      expect(await exists(db.collection('public_profiles').doc(uid)), isTrue);
      expect(await exists(db.collection('messes').doc(messId)), isTrue);
      expect(user.deleted, isFalse);
    });

    test('admin of a different mess than the current one is blocked',
            () async {
          stubMessService(currentMessId: messId, adminMessId: 'otherMess');
          await seedUser();
          await seedMess(adminId: 'someoneElse');

          await expectLater(
            AccountService.instance.deleteAccount(user),
            throwsA(isA<AccountBlockedException>()),
          );
          expect(user.deleted, isFalse);
        });

    test('admin of the current mess: mess and account are deleted', () async {
      stubMessService(currentMessId: messId, adminMessId: messId);
      await seedUser();
      await seedMess();
      await db.collection('messes').doc(messId).collection('rooms').doc('r1').set({'a': 1});
      await db.collection('mess_public').doc(messId).set({'x': 1});
      await db.collection('mess_codes').doc('ABC123').set({'x': 1});

      await AccountService.instance.deleteAccount(user);

      expect(await exists(db.collection('messes').doc(messId)), isFalse);
      expect(await count(db.collection('messes').doc(messId).collection('rooms')), 0);
      expect(await exists(db.collection('mess_public').doc(messId)), isFalse);
      expect(await exists(db.collection('mess_codes').doc('ABC123')), isFalse);
      expect(await exists(db.collection('users').doc(uid)), isFalse);
      expect(user.deleted, isTrue);
    });
  });

  group('deleteAccount - pending join request', () {
    setUp(() => stubMessService(currentMessId: null));

    test('pending request is cancelled', () async {
      await seedUser(current: null, pendingRequestId: 'jr1');
      await db.collection('join_requests').doc('jr1').set({'status': 'pending'});

      await AccountService.instance.deleteAccount(user);

      final jr = (await db.collection('join_requests').doc('jr1').get()).data()!;
      expect(jr['status'], 'cancelled_by_user');
      expect(jr['responded_at'], isA<String>());
      expect(DateTime.tryParse(jr['responded_at']), isNotNull);
    });

    test('accepted_pending_entry request is cancelled', () async {
      await seedUser(current: null, pendingRequestId: 'jr1');
      await db
          .collection('join_requests')
          .doc('jr1')
          .set({'status': 'accepted_pending_entry'});

      await AccountService.instance.deleteAccount(user);

      expect((await db.collection('join_requests').doc('jr1').get()).data()!['status'],
          'cancelled_by_user');
    });

    test('already-decided request is left alone', () async {
      await seedUser(current: null, pendingRequestId: 'jr1');
      await db.collection('join_requests').doc('jr1').set({'status': 'rejected'});

      await AccountService.instance.deleteAccount(user);

      final jr = (await db.collection('join_requests').doc('jr1').get()).data()!;
      expect(jr['status'], 'rejected');
      expect(jr.containsKey('responded_at'), isFalse);
    });

    test('no pending_request_id: nothing happens, account still deleted',
            () async {
          await seedUser(current: null);
          await db.collection('join_requests').doc('jr1').set({'status': 'pending'});

          await AccountService.instance.deleteAccount(user);

          expect((await db.collection('join_requests').doc('jr1').get()).data()!['status'],
              'pending');
          expect(user.deleted, isTrue);
        });

    test('missing join_request document does not break deletion', () async {
      await seedUser(current: null, pendingRequestId: 'ghost');

      await AccountService.instance.deleteAccount(user);

      expect(await exists(db.collection('users').doc(uid)), isFalse);
      expect(user.deleted, isTrue);
    });
  });
}