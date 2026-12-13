// File: lib/services/user_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../core/firestore_paths.dart';
import '../core/validators.dart';

/// Version of the Terms/Privacy text the user agreed to (plan section 4.6).
const String kTermsVersion = '1.0';

class RegistrationData {
  RegistrationData({
    required this.fullName,
    required this.gender,
    required this.phone,
    required this.birthDay,
    required this.birthMonth,
    required this.birthYear,
    required this.occupationType,
    required this.occupationLabel,
    this.bloodGroup,
    this.religion,
    this.emergency,
    this.verificationDocPath, // ignored: identity verification is not in v1 (plan 23.12)
  });

  final String fullName;
  final String gender; // "male" | "female"
  final String phone; // E.164
  final int birthDay;
  final int birthMonth;
  final int birthYear;
  final String occupationType; // student | job | business | freelance | other
  final String occupationLabel;
  final String? bloodGroup;
  final String? religion;
  final Map<String, String>? emergency; // {name, phone, relation}
  final String? verificationDocPath;
}

/// What the Edit Profile screen can change (gender, email and photo are not
/// editable there).
class ProfileEdit {
  ProfileEdit({
    required this.fullName,
    required this.phone,
    required this.birthDay,
    required this.birthMonth,
    required this.birthYear,
    required this.occupationType,
    required this.occupationLabel,
    this.bloodGroup,
    this.religion,
    this.emergency,
  });

  final String fullName;
  final String phone; // E.164
  final int birthDay;
  final int birthMonth;
  final int birthYear;
  final String occupationType;
  final String occupationLabel;
  final String? bloodGroup;
  final String? religion;
  final Map<String, String>? emergency; // {name, phone, relation} or null
}

/// Reads/writes users/{uid} (private) and public_profiles/{uid}.
/// Every field written here must exist in the plan's users schema (3.1) and in
/// userKeys() of firestore.rules.
class UserService {
  UserService._();
  static final UserService instance = UserService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  DocRef _user(String uid) => _db.user(uid);
  DocRef _public(String uid) => _db.collection(Col.publicProfiles).doc(uid);

  /// ISO8601 UTC with Z (plan section 3 rule).
  static String nowIso() => DateTime.now().toUtc().toIso8601String();

  Future<Map<String, dynamic>?> getUser(String uid) async {
    final snap = await _user(uid).get();
    return snap.data();
  }

  /// Returns the existing profile, or creates the base profile
  /// (onboarding_complete = false) from whatever we already know.
  /// Gender is NEVER guessed (plan 4.7): it stays unset until the user picks it
  /// in registration, unless a caller passes the user's own choice.
  Future<Map<String, dynamic>> ensureProfile(
      User user, {
        String? fullName,
        String? phone,
        String? gender,
        required String provider,
        required String locale,
      }) async {
    final existing = await getUser(user.uid);
    if (existing != null) return existing;

    final now = nowIso();
    final name = splitFullName(fullName ?? user.displayName ?? '');
    final lastName = name.last.isEmpty ? null : name.last;

    final data = <String, dynamic>{
      'first_name': name.first,
      'last_name': lastName,
      'name_lower': '${name.first} ${name.last}'.trim().toLowerCase(),
      'photo_url': null,
      'photo_public_id': null,
      'avatar_color': null,
      'email': user.email,
      'phone': phone,
      'auth_provider': provider,
      'current_mess_id': null,
      'joined_messes': <Map<String, dynamic>>[],
      'notification_prefs': {
        'meal_reminder': true,
        'bazar_reminder': true,
        'notice_board': true,
        'payment_due': true,
        'join_request_update': true,
        'chat_message': true,
        'join_request': true,
      },
      'created_at': now,
      'last_active_at': now,
      'pending_request_id': null,
      'account_status': 'active',
      // no 'deleted_at' on create (set only by the deletion flow, plan 4.5)
      'app_locale': locale,
      'onboarding_complete': false,
      'ui_preferences': {
        'theme': 'system',
        'location_discovery_enabled': true,
      },
      'schema_version': 1.0,
    };
    if (gender == 'male' || gender == 'female') {
      data['gender'] = gender;
      data['gender_updated_at'] = now;
    }

    final batch = _db.batch();
    batch.set(_user(user.uid), data);
    batch.set(_public(user.uid), {
      'uid': user.uid,
      'first_name': name.first,
      'last_name': lastName,
      'photo_url': null,
      'updated_at': now,
    });
    await batch.commit();
    return data;
  }

  /// Saves one switch of users/{uid}.notification_prefs
  /// (meal_reminder, bazar_reminder, notice_board, payment_due, ...).
  Future<void> setNotificationPref(String uid, String key, bool value) {
    return _user(uid).update({'notification_prefs.$key': value});
  }

  /// Final registration step: saves everything and marks onboarding complete.
  Future<void> completeRegistration(
      User user,
      RegistrationData d, {
        required String locale,
      }) async {
    final now = nowIso();
    final existing = await getUser(user.uid);
    final name = splitFullName(d.fullName);
    final lastName = name.last.isEmpty ? null : name.last;

    final userData = <String, dynamic>{
      'first_name': name.first,
      'last_name': lastName,
      'name_lower': '${name.first} ${name.last}'.trim().toLowerCase(),
      'gender': d.gender,
      'phone': d.phone,
      'birth_day': d.birthDay,
      'birth_month': d.birthMonth,
      'birth_year': d.birthYear,
      'blood_group': d.bloodGroup,
      'religion': d.religion,
      'emergency_contact': d.emergency,
      'occupation': d.occupationLabel,
      'occupation_type': d.occupationType,
      'terms_version': kTermsVersion,
      'terms_accepted_at': now,
      'app_locale': locale,
      'last_active_at': now,
      'onboarding_complete': true,
      'schema_version': 1.0,
    };
    if (existing?['gender'] != d.gender) {
      userData['gender_updated_at'] = now;
    }

    final batch = _db.batch();
    batch.set(_user(user.uid), userData, SetOptions(merge: true));
    batch.set(
      _public(user.uid),
      {
        'uid': user.uid,
        'first_name': name.first,
        'last_name': lastName,
        'updated_at': now,
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  /// Saves the Edit Profile screen.
  ///  1. users/{uid} + public_profiles/{uid}  (one batch, must succeed)
  ///  2. messes/{id}/members/{uid}            the copy other members see
  ///     (name, phone, occupation, birth date: the only fields the rules let a
  ///     member change on their own member document)
  ///  3. if the user is the mess admin: messes/{id}.admin_name and
  ///     mess_public/{id}.admin_first_name
  /// Steps 2 and 3 are best effort: the profile itself is already saved.
  Future<void> updateProfile(User user, ProfileEdit e) async {
    final uid = user.uid;
    final now = nowIso();
    final name = splitFullName(e.fullName);
    final lastName = name.last.isEmpty ? null : name.last;
    final fullName = e.fullName.trim();

    final batch = _db.batch();
    batch.update(_user(uid), {
      'first_name': name.first,
      'last_name': lastName,
      'name_lower': '${name.first} ${name.last}'.trim().toLowerCase(),
      'phone': e.phone,
      'birth_day': e.birthDay,
      'birth_month': e.birthMonth,
      'birth_year': e.birthYear,
      'blood_group': e.bloodGroup,
      'religion': e.religion,
      'emergency_contact': e.emergency,
      'occupation': e.occupationLabel,
      'occupation_type': e.occupationType,
      'last_active_at': now,
    });
    batch.set(
      _public(uid),
      {
        'uid': uid,
        'first_name': name.first,
        'last_name': lastName,
        'updated_at': now,
      },
      SetOptions(merge: true),
    );
    await batch.commit();

    final messId =
        ((await getUser(uid))?['current_mess_id'] as String?) ?? '';
    if (messId.isEmpty) return;

    try {
      await _db.members(messId).doc(uid).update({
        'name': fullName,
        'phone': e.phone,
        'occupation': e.occupationLabel,
        'birth_day': e.birthDay,
        'birth_month': e.birthMonth,
        'birth_year': e.birthYear,
      });
    } catch (err) {
      debugPrint('updateProfile: member copy not updated: $err');
    }

    try {
      final mess = (await _db.mess(messId).get()).data();
      if (mess?['admin_id'] == uid) {
        await _db.mess(messId).update({'admin_name': fullName});
        await _db.messPublic(messId).update({
          'admin_first_name': name.first,
          'updated_at': now,
        });
      }
    } catch (err) {
      debugPrint('updateProfile: admin name not updated: $err');
    }
  }
}