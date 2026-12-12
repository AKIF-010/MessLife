// File: lib/services/mess_service.dart
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../core/firestore_paths.dart';
import '../core/geohash.dart';
import '../core/money.dart';
import 'month_service.dart';
import 'user_service.dart';

/// Everything the "Create a mess" wizard collects.
class MessDraft {
  MessDraft({
    required this.name,
    required this.type,
    required this.area,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.geohash,
    required this.locationPrivacy,
    required this.rooms,
    required this.seats,
    required this.seatRent,
    required this.utilityPerHead,
    required this.meals,
    required this.rentDueDay,
    required this.mealCutoff,
    required this.mealCutoffLabel,
    required this.rules,
  });

  final String name;
  final String type; // form value: boys | girls | family | coliving
  final String area;
  final String address;

  /// The pinned point (location step). geohash is precision 9.
  final double latitude;
  final double longitude;
  final String geohash;

  /// Plan 21: "exact" | "area_only". Decides what mess_public shows.
  final String locationPrivacy;

  final int rooms;
  final int seats;
  final int seatRent;
  final int utilityPerHead;
  final Map<String, bool> meals; // breakfast / lunch / dinner
  final int rentDueDay; // 1..28
  final String mealCutoff; // "22:00"
  final String mealCutoffLabel; // "10:00 PM" (display only)
  final List<String> rules;

  /// Plan 21.1: gender_type (male | female | mixed) + mess_type
  /// (bachelor | family | student | sublet). "mixed" is valid only for family,
  /// so Co-living is saved as family/mixed until the form gets its own fields.
  String get genderType => switch (type) {
    'boys' => 'male',
    'girls' => 'female',
    _ => 'mixed',
  };
  String get messType => switch (type) {
    'boys' || 'girls' => 'bachelor',
    _ => 'family',
  };

  /// messes/{id}.position — the exact pin (members only).
  Map<String, dynamic> get privatePosition => {
    'geohash': geohash,
    'geopoint': {'latitude': latitude, 'longitude': longitude},
  };

  /// mess_public/{id}.position — the exact pin, or for "area_only" a 6-char
  /// geohash (about 1.2 km) and coordinates rounded to 2 decimals (about 1 km).
  Map<String, dynamic> get publicPosition {
    if (locationPrivacy == 'exact') return privatePosition;
    return {
      'geohash': encodeGeohash(latitude, longitude, precision: 6),
      'geopoint': {
        'latitude': double.parse(latitude.toStringAsFixed(2)),
        'longitude': double.parse(longitude.toStringAsFixed(2)),
      },
    };
  }
}

/// An admin can run only ONE mess. Thrown by [MessService.createMess] when the
/// user is already the admin of an active mess.
class AlreadyAdminException implements Exception {
  AlreadyAdminException(this.messId, this.messName);
  final String messId;
  final String messName;
  @override
  String toString() =>
      'You already manage "$messName". An admin can only have one mess.';
}

/// Plan 5.1: a user is in only one mess at a time. Thrown when
/// users/{uid}.current_mess_id is already set (the rules refuse it too).
class AlreadyInMessException implements Exception {
  AlreadyInMessException(this.messId);
  final String messId;
  @override
  String toString() =>
      'You are already a member of a mess, so you cannot create another one.';
}

class MessCreated {
  const MessCreated({required this.id, required this.code, required this.name});
  final String id;
  final String code;
  final String name;
}

/// What the dashboard needs to know about the signed-in user's mess.
class MessSummary {
  const MessSummary({
    required this.id,
    required this.name,
    required this.code,
    required this.role,
    required this.memberCount,
    required this.seatRent,
    required this.utilityPerHead,
    this.roomCount = 0,
    this.seatCount = 0,
    this.occupiedSeatCount = 0,
    this.defaultSeatRent = 0,
    this.rentDueDay = 5,
    this.enabledMeals = const [],
    this.mealCutoffLabel = '',
  });

  final String id;
  final String name;
  final String code;
  final String role; // admin | general
  final int memberCount;
  final int seatRent; // this member's seat rent
  final int utilityPerHead;

  // From messes/{id}.capacity / default_rent / finance_settings / meal_slots
  final int roomCount;
  final int seatCount;
  final int occupiedSeatCount;
  final int defaultSeatRent; // the mess-wide rent chosen in the wizard
  final int rentDueDay;
  final List<String> enabledMeals; // breakfast / lunch / dinner
  final String mealCutoffLabel; // "HH:mm" as stored
  int get vacantSeatCount => (seatCount - occupiedSeatCount).clamp(0, seatCount);
}

/// One seat inside rooms/{roomId}.seats.
class SeatInfo {
  const SeatInfo({
    required this.id,
    required this.label,
    required this.memberUid,
    required this.rent,
    required this.status,
  });
  final String id;
  final String label;
  final String? memberUid;
  final int rent;
  final String status; // vacant | occupied | reserved | inactive
  bool get vacant => status == 'vacant';

  factory SeatInfo.fromMap(Map m) => SeatInfo(
    id: '${m['id'] ?? ''}',
    label: '${m['label'] ?? ''}',
    memberUid: m['member_uid'] as String?,
    rent: roundMoney(toD(m['rent'])).round(),
    status: (m['status'] as String?) ??
        ((m['vacant'] as bool? ?? true) ? 'vacant' : 'occupied'),
  );
}

/// messes/{id}/rooms/{roomId}
class RoomInfo {
  const RoomInfo({
    required this.id,
    required this.name,
    required this.floor,
    required this.seats,
    required this.active,
  });
  final String id;
  final String name;
  final String floor;
  final List<SeatInfo> seats;
  final bool active;
  int get vacantCount => seats.where((s) => s.vacant).length;
}

/// Writes follow plan v2.3 section 3.2 and firestore.rules:
///
///  ONE transaction (about 8 documents, well under the 20 access-call limit):
///   mess_codes/{code}            unique join code
///   messes/{id}                  private, members only
///   mess_public/{id}             search / map view
///   messes/{id}/members/{uid}    the admin
///   messes/{id}/months/{key}     the first month ("MM_YYYY")
///   conversations/{id}           default group chat (plan 9: created with the mess)
///   users/{uid}                  current_mess_id + joined_messes
///
///  Then, in small batches (the mess already exists, so they can never leave a
///  half-created mess behind):
///   messes/{id}/rooms/{roomId}   empty rooms and seats
///   messes/{id}/rules/{ruleId}   house rules
class MessService {
  MessService._();
  static final MessService instance = MessService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final Random _rng = Random.secure();

  // No 0/O/1/I so codes are easy to read out loud.
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// Each room / rule document costs one access call in the rules, and a batch
  /// is limited to 20 — stay below that.
  static const _batchSize = 15;

  String _newCode() =>
      List.generate(6, (_) => _alphabet[_rng.nextInt(_alphabet.length)]).join();

  static String _slug(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\u0980-\u09FF]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  /// users/{uid}.joined_messes entries where the user was the admin.
  static List<Map> _adminEntries(Map<String, dynamic>? userData) {
    final joined = userData?['joined_messes'];
    if (joined is! List) return const [];
    return [
      for (final e in joined)
        if (e is Map && e['role'] == 'admin' && e['mess_id'] != null) e,
    ];
  }

  /// The mess still exists, is not closed, and this user is still its admin
  /// (a stale joined_messes entry, or a transferred admin role, does not count).
  static bool _isLiveAdminOf(Map<String, dynamic>? mess, String uid) {
    if (mess == null) return false;
    final status = (mess['status'] as String?) ?? 'active';
    if (status == 'closed' || status == 'deleted' || status == 'archived') {
      return false;
    }
    return mess['admin_id'] == uid;
  }

  /// The mess this user is already the admin of, or null. Use it to stop the
  /// "Create a mess" wizard before the user fills it in.
  Future<({String id, String name})?> adminMessOf(String uid) async {
    final userData = (await _db.user(uid).get()).data();
    for (final e in _adminEntries(userData)) {
      final id = '${e['mess_id']}';
      final m = (await _db.mess(id).get()).data();
      if (_isLiveAdminOf(m, uid)) {
        return (id: id, name: '${m?['mess_name'] ?? ''}');
      }
    }
    return null;
  }

  /// users/{uid}.current_mess_id, or null when the user is in no mess.
  Future<String?> currentMessIdOf(String uid) async {
    final data = (await _db.user(uid).get()).data();
    final id = (data?['current_mess_id'] as String?) ?? '';
    return id.isEmpty ? null : id;
  }

  /// Creates the mess in ONE transaction: it fully succeeds or not at all.
  Future<MessCreated> createMess(
      User user,
      MessDraft d, {
        required String memberName,
      }) async {
    final enabled = d.meals.entries.where((e) => e.value).length;
    if (enabled == 0) {
      throw ArgumentError('Turn on at least one meal slot.');
    }

    final now = UserService.nowIso();
    final today = dateIdOf();
    final key = monthKeyOf();
    final messRef = _db.collection(Col.messes).doc();
    final memberRef = _db.members(messRef.id).doc(user.uid);
    final monthRef = _db.month(messRef.id, key);
    final publicRef = _db.messPublic(messRef.id);
    final userRef = _db.user(user.uid);
    // Plan 9: every mess gets its default group chat (doc id = messId).
    final convRef = _db.collection('conversations').doc(messRef.id);

    final slots = <String, Map<String, dynamic>>{
      for (final s in const ['breakfast', 'lunch', 'dinner'])
        s: {'enabled': d.meals[s] ?? false, 'weight': 1.0},
    };
    final enabledSlots = [
      for (final s in const ['breakfast', 'lunch', 'dinner'])
        if (d.meals[s] ?? false) s,
    ];
    // Chosen on the location step (default: boys exact, others area_only).
    final locationPrivacy = d.locationPrivacy;
    final areaId = _slug(d.area);

    for (var attempt = 0; attempt < 10; attempt++) {
      final code = _newCode();
      final codeRef = _db.messCode(code);

      final created = await _db.runTransaction<bool>((tx) async {
        // All reads happen before the first write.
        final existingUser = (await tx.get(userRef)).data();

        // Plan 5.1: one mess at a time (the rules require current_mess_id == null).
        final currentId = (existingUser?['current_mess_id'] as String?) ?? '';
        if (currentId.isNotEmpty) throw AlreadyInMessException(currentId);

        // One mess per admin.
        for (final e in _adminEntries(existingUser)) {
          final id = '${e['mess_id']}';
          final m = (await tx.get(_db.mess(id))).data();
          if (_isLiveAdminOf(m, user.uid)) {
            throw AlreadyAdminException(id, '${m?['mess_name'] ?? ''}');
          }
        }

        if ((await tx.get(codeRef)).exists) return false; // try another code

        tx.set(codeRef, {
          'code': code,
          'mess_id': messRef.id,
          'is_active': true,
          'created_at': now,
          'expires_at': null,
          'max_uses': null,
          'use_count': 0.0,
          'created_by': user.uid,
          'rotated_at': null,
        });

        tx.set(messRef, {
          'mess_name': d.name,
          'mess_code': code,
          'admin_id': user.uid,
          'admin_name': memberName,
          'manager_ids': <String>[],
          'position': d.privatePosition, // exact pin from the map
          'area_name': d.area,
          'area_id': areaId,
          'address': d.address,
          'house_number': '',
          'mess_type': d.messType,
          'gender_type': d.genderType,
          'default_rent': d.seatRent.toDouble(),
          'status': 'active',
          'is_to_let_open': false,
          'is_hidden': false,
          'capacity': {
            'room_count': d.rooms.toDouble(),
            'seat_count': d.seats.toDouble(),
            'occupied_seat_count': 0.0,
          },
          'meal_cutoff_time': d.mealCutoff,
          'auto_meal_enabled': true,
          'finance_settings': {
            'utility_estimate_per_member': d.utilityPerHead.toDouble(),
            'rent_due_day': d.rentDueDay.toDouble(),
            'late_fee_per_day': 0.0,
            'require_bazar_approval': false,
          },
          'facilities': <Map<String, dynamic>>[],
          'facility_keys': <String>[],
          'custom_facilities': <String>[],
          'default_daily_meals': {
            'breakfast': 1.0,
            'lunch': 1.0,
            'dinner': 1.0,
          },
          'meal_slots': slots,
          'meal_slots_history': [
            {
              'effective_from': today,
              'slots': slots,
              'changed_by': user.uid,
              'changed_at': now,
            },
          ],
          'ai_preferences': {
            'exclude_item_keys': <String>[],
            'avoid_dish_keys': <String>[],
          },
          'total_members': 1.0,
          'total_active_members': 1.0,
          'mess_images': <String>[],
          'average_rating': 0.0,
          'review_count': 0.0,
          'location_privacy': locationPrivacy,
          'current_month_key': key,
          'timezone': 'Asia/Dhaka',
          'created_at': now,
          'last_activity_at': now,
          'created_by': user.uid,
          'schema_version': kSchemaVersion,
        });

        tx.set(publicRef, {
          'mess_id': messRef.id,
          'mess_name': d.name,
          'area_name': d.area,
          'area_id': areaId,
          // exact pin, or a rounded one when location_privacy = area_only
          'position': d.publicPosition,
          'mess_type': d.messType,
          'gender_type': d.genderType,
          'default_rent': d.seatRent.toDouble(),
          'meal_slots_enabled': enabledSlots,
          'available_seat_count': d.seats.toDouble(),
          'has_mess_listing': false,
          'has_sublet_listing': false,
          'status': 'active',
          'facility_keys': <String>[],
          'custom_facilities': <String>[],
          'location_privacy': locationPrivacy,
          'created_at': now,
          'mess_images': <String>[],
          'is_to_let_open': false,
          'is_hidden': false,
          'admin_id': user.uid,
          'admin_first_name': memberName.split(' ').first,
          'total_active_members': 1.0,
          'average_rating': 0.0,
          'review_count': 0.0,
          'updated_at': now,
        });

        tx.set(memberRef, {
          'user_id': user.uid,
          'name': memberName,
          'photo_url': null,
          'phone': null,
          'role': 'admin',
          'is_manager': false,
          'is_dummy': false,
          'seat_rent': d.seatRent.toDouble(),
          'current_due': 0.0,
          'meal_preference': {
            for (final s in const ['breakfast', 'lunch', 'dinner'])
              s: d.meals[s] ?? false,
          },
          'joined_at': now,
          'added_by': user.uid,
          'is_active': true,
          'status': 'active',
          'room_id': null,
          'seat_id': null,
          'membership_periods': [
            {'from': today, 'to': null},
          ],
          'schema_version': kSchemaVersion,
        });

        // The first month, so every screen can read months/{current_month_key}.
        tx.set(monthRef, newMonthData(key, now, carryOverApplied: true));

        // Plan 9: the default group chat, created with the mess. Only the admin
        // is inside; members are added when they enter the mess.
        tx.set(convRef, {
          'type': 'group',
          'mess_id': messRef.id,
          'group_name': d.name,
          'participants': <String>[user.uid],
          'participant_names': {user.uid: memberName},
          'last_message': '',
          'last_message_at': FieldValue.serverTimestamp(),
          'last_sender_id': '',
          'unread_count': <String, double>{},
          'created_at': now,
        });

        tx.set(
          userRef,
          {
            'current_mess_id': messRef.id,
            'joined_messes': FieldValue.arrayUnion([
              {
                'mess_id': messRef.id,
                'mess_name': d.name,
                'mess_code': code,
                'role': 'admin',
                'joined_at': now,
              },
            ]),
            'last_active_at': now,
          },
          SetOptions(merge: true),
        );
        return true;
      });

      if (created) {
        // The mess exists now. Rooms / rules are extras: if they fail the user
        // can add them later from the dashboard, so never fail the whole flow.
        try {
          await _writeRoomsAndRules(messRef, d, user, memberName, now);
        } catch (e) {
          debugPrint('createMess: rooms/rules not saved: $e');
        }
        return MessCreated(id: messRef.id, code: code, name: d.name);
      }
    }
    throw StateError('Could not reserve a join code. Please try again.');
  }

  /// Empty rooms with vacant seats (split as evenly as possible) and the house
  /// rules, written in batches of [_batchSize] documents.
  Future<void> _writeRoomsAndRules(
      DocumentReference<Map<String, dynamic>> messRef,
      MessDraft d,
      User user,
      String memberName,
      String now,
      ) async {
    final docs = <MapEntry<DocumentReference<Map<String, dynamic>>,
        Map<String, dynamic>>>[];

    if (d.rooms > 0) {
      final baseSeats = d.seats ~/ d.rooms;
      final extra = d.seats % d.rooms;
      for (var r = 0; r < d.rooms; r++) {
        final roomRef = messRef.collection(Col.rooms).doc();
        final seatCount = baseSeats + (r < extra ? 1 : 0);
        docs.add(MapEntry(roomRef, {
          'name': '${r + 1}',
          'floor': '',
          'fixed_rent': null,
          'seats': [
            for (var s = 0; s < seatCount; s++)
              {
                'id': '${roomRef.id}_${s + 1}',
                'label': '${r + 1}${String.fromCharCode(65 + s)}',
                'member_uid': null,
                'rent': d.seatRent.toDouble(),
                'vacant': true,
                'status': 'vacant',
                'sort_order': s.toDouble(),
                'facility_keys': <String>[],
              },
          ],
          'facility_keys': <String>[],
          'custom_facilities': <String>[],
          'created_at': now,
          'sort_order': r.toDouble(),
          'active': true,
        }));
      }
    }

    for (final text in d.rules) {
      final ruleRef = messRef.collection(Col.rules).doc();
      docs.add(MapEntry(ruleRef, {
        'rule_id': ruleRef.id,
        'text': text,
        'posted_by_id': user.uid,
        'posted_by_name': memberName,
        'posted_at': now,
      }));
    }

    for (var i = 0; i < docs.length; i += _batchSize) {
      final batch = _db.batch();
      for (final e in docs.skip(i).take(_batchSize)) {
        batch.set(e.key, e.value);
      }
      await batch.commit();
    }
  }

  /// Call when the app opens. If users/{uid}.current_mess_id points to a mess
  /// whose member document no longer exists (the admin deleted the mess), the
  /// pointer is cleared. Returns true when the user really is in a mess.
  Future<bool> verifyCurrentMess(String uid) async {
    final userRef = _db.user(uid);
    final u = (await userRef.get()).data();
    final id = (u?['current_mess_id'] as String?) ?? '';
    if (id.isEmpty) return false;

    final me = await _db.members(id).doc(uid).get();
    if (me.exists) return true;

    final joined = [
      for (final e in (u?['joined_messes'] as List? ?? const []))
        if (!(e is Map && e['mess_id'] == id)) e,
    ];
    await userRef.update({'current_mess_id': null, 'joined_messes': joined});
    return false;
  }

  /// Live list of the mess's rooms and seats (messes/{id}/rooms), as created by
  /// the wizard. Rooms / seats / rent screens should read from here.
  Stream<List<RoomInfo>> watchRooms(String messId) {
    return _db
        .mess(messId)
        .collection(Col.rooms)
        .orderBy('sort_order')
        .snapshots()
        .map((snap) => [
      for (final doc in snap.docs)
        RoomInfo(
          id: doc.id,
          name: '${doc.data()['name'] ?? ''}',
          floor: '${doc.data()['floor'] ?? ''}',
          active: (doc.data()['active'] as bool?) ?? true,
          seats: [
            for (final m in (doc.data()['seats'] as List? ?? const []))
              if (m is Map) SeatInfo.fromMap(m),
          ],
        ),
    ]);
  }

  /// The mess in users/{uid}.current_mess_id, or null when the user has none
  /// (or it was deleted).
  Future<MessSummary?> loadCurrentMess(String uid) async {
    final userSnap = await _db.user(uid).get();
    final id = (userSnap.data()?['current_mess_id'] as String?) ?? '';
    if (id.isEmpty) return null;

    final messRef = _db.mess(id);
    final d = (await messRef.get()).data();
    if (d == null) return null;

    final finance = (d['finance_settings'] as Map?) ?? const {};
    var seatRent = roundMoney(toD(d['default_rent'])).round();
    var role = 'general';
    try {
      final me = (await _db.members(id).doc(uid).get()).data();
      if (me != null) {
        if (me['seat_rent'] is num) {
          seatRent = roundMoney(toD(me['seat_rent'])).round();
        }
        role = (me['role'] as String?) ?? role;
      }
    } catch (_) {}

    var count = toD(d['total_active_members']).round();
    try {
      final agg = await _db
          .members(id)
          .where('is_active', isEqualTo: true)
          .count()
          .get();
      count = agg.count ?? count;
    } catch (_) {}

    final cap = (d['capacity'] as Map?) ?? const {};
    final slotsMap = (d['meal_slots'] as Map?) ?? const {};
    final enabledMeals = [
      for (final s in const ['breakfast', 'lunch', 'dinner'])
        if ((slotsMap[s] as Map?)?['enabled'] == true) s,
    ];

    return MessSummary(
      id: id,
      roomCount: toD(cap['room_count']).round(),
      seatCount: toD(cap['seat_count']).round(),
      occupiedSeatCount: toD(cap['occupied_seat_count']).round(),
      defaultSeatRent: roundMoney(toD(d['default_rent'])).round(),
      rentDueDay: toD(finance['rent_due_day']).round(),
      enabledMeals: enabledMeals,
      mealCutoffLabel: (d['meal_cutoff_time'] as String?) ?? '',
      name: (d['mess_name'] as String?) ?? '',
      code: (d['mess_code'] as String?) ?? '',
      role: role,
      memberCount: count < 1 ? 1 : count,
      seatRent: seatRent,
      utilityPerHead:
      roundMoney(toD(finance['utility_estimate_per_member'])).round(),
    );
  }
}