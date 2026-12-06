// File: lib/services/dashboard_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;

double _num(Object? v) => v is num ? v.toDouble() : 0;

bool _filled(Object? v) {
  if (v == null) return false;
  if (v is String) return v.trim().isNotEmpty;
  return true;
}

/// Money / meal figures for ONE member this month.
class MemberFigures {
  const MemberFigures({
    required this.uid,
    required this.name,
    required this.role,
    required this.isMe,
    required this.allocated,
    required this.meals,
    required this.rent,
    required this.utility,
    required this.mealCost,
    required this.paid,
  });

  final String uid;
  final String name;
  final String role; // admin | general
  final bool isMe;

  /// Has a room / seat been given to this member? Rent and utility are only
  /// charged after that, so they stay 0 until the admin allocates seats.
  final bool allocated;
  final double meals;
  final int rent;
  final int utility;
  final int mealCost;
  final int paid;

  int get cost => rent + utility + mealCost;
  int get balance => paid - cost;
}

/// Everything the dashboard shows, already calculated.
class DashboardData {
  const DashboardData({
    required this.messId,
    required this.messName,
    required this.messCode,
    required this.myRole,
    required this.members,
    required this.bazarTotal,
    required this.totalMeals,
    required this.mealRate,
    required this.totalDeposit,
  });

  final String messId;
  final String messName;
  final String messCode;
  final String myRole;
  final List<MemberFigures> members;
  final double bazarTotal;
  final double totalMeals;
  final double mealRate; // bazar / meals, 0 until both exist
  final int totalDeposit;

  int get totalCost => members.fold(0, (s, m) => s + m.cost);
  int get net => totalDeposit - totalCost;

  MemberFigures? get me {
    for (final m in members) {
      if (m.isMe) return m;
    }
    return null;
  }
}

/// Reads the signed-in user's current mess and this month's records.
///
/// Firestore layout (month = "2026-11"):
///   users/{uid}.current_mess_id
///   messes/{id}                      mess_name, mess_code, seat_rent,
///                                    utility_per_head
///   messes/{id}/members/{uid}        name, role, is_active, seat_rent,
///                                    seat_id | room_id | seat (allocation)
///   messes/{id}/bazar/{auto}         month, total  (or lines[].price)
///   messes/{id}/deposits/{auto}      month, uid, amount
///   messes/{id}/meals/{auto}         month, uid, count
///
/// Until bazar / deposits / meals documents exist every total is 0.
class DashboardService {
  DashboardService._();
  static final DashboardService instance = DashboardService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static String monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  static const _allocationKeys = [
    'seat_id',
    'seat',
    'seat_label',
    'room_id',
    'room',
  ];

  /// A missing collection or a missing permission must not break the whole
  /// dashboard: treat it as "no records yet".
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _records(
      CollectionReference<Map<String, dynamic>> col,
      String month,
      String label,
      ) async {
    try {
      final snap = await col.where('month', isEqualTo: month).get();
      return snap.docs;
    } catch (e) {
      debugPrint('Dashboard: could not read $label: $e');
      return const [];
    }
  }

  /// Returns null when the user is not in any mess.
  Future<DashboardData?> load(User user, {DateTime? now}) async {
    final month = monthKey(now ?? DateTime.now());

    final userSnap = await _db.collection('users').doc(user.uid).get();
    final messId = (userSnap.data()?['current_mess_id'] as String?) ?? '';
    if (messId.isEmpty) return null;

    final messRef = _db.collection('messes').doc(messId);
    final mess = (await messRef.get()).data();
    if (mess == null) return null;

    final memberDocs = (await messRef.collection('members').get()).docs
        .where((d) => d.data()['is_active'] != false)
        .toList();

    final results = await Future.wait([
      _records(messRef.collection('bazar'), month, 'bazar'),
      _records(messRef.collection('deposits'), month, 'deposits'),
      _records(messRef.collection('meals'), month, 'meals'),
    ]);

    // ── bazar total ──
    var bazarTotal = 0.0;
    for (final doc in results[0]) {
      final d = doc.data();
      if (d['total'] is num) {
        bazarTotal += _num(d['total']);
      } else if (d['lines'] is List) {
        for (final l in d['lines'] as List) {
          if (l is Map) bazarTotal += _num(l['price']);
        }
      }
    }

    // ── deposits per member ──
    final depositBy = <String, double>{};
    for (final doc in results[1]) {
      final d = doc.data();
      final uid = (d['uid'] as String?) ?? '';
      if (uid.isEmpty) continue;
      depositBy[uid] = (depositBy[uid] ?? 0) + _num(d['amount']);
    }

    // ── meals per member ──
    final mealsBy = <String, double>{};
    for (final doc in results[2]) {
      final d = doc.data();
      final uid = (d['uid'] as String?) ?? '';
      if (uid.isEmpty) continue;
      mealsBy[uid] = (mealsBy[uid] ?? 0) + _num(d['count']);
    }

    final totalMeals = mealsBy.values.fold<double>(0, (s, v) => s + v);
    final rate =
    (bazarTotal > 0 && totalMeals > 0) ? bazarTotal / totalMeals : 0.0;

    final messSeatRent = (mess['seat_rent'] as num?)?.toInt() ?? 0;
    final utilityPerHead = (mess['utility_per_head'] as num?)?.toInt() ?? 0;

    final figures = <MemberFigures>[];
    for (final doc in memberDocs) {
      final m = doc.data();
      final uid = doc.id;
      final allocated = _allocationKeys.any((k) => _filled(m[k]));
      final meals = mealsBy[uid] ?? 0;
      figures.add(
        MemberFigures(
          uid: uid,
          name: ((m['name'] as String?) ?? '').trim().isEmpty
              ? 'Member'
              : (m['name'] as String).trim(),
          role: (m['role'] as String?) ?? 'general',
          isMe: uid == user.uid,
          allocated: allocated,
          meals: meals,
          rent: allocated
              ? ((m['seat_rent'] as num?)?.toInt() ?? messSeatRent)
              : 0,
          utility: allocated ? utilityPerHead : 0,
          mealCost: (meals * rate).round(),
          paid: (depositBy[uid] ?? 0).round(),
        ),
      );
    }

    // Admin first, then alphabetical.
    figures.sort((a, b) {
      if (a.role != b.role) return a.role == 'admin' ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    final myRole = figures
        .firstWhere(
          (f) => f.isMe,
      orElse: () => const MemberFigures(
        uid: '',
        name: '',
        role: 'general',
        isMe: false,
        allocated: false,
        meals: 0,
        rent: 0,
        utility: 0,
        mealCost: 0,
        paid: 0,
      ),
    )
        .role;

    return DashboardData(
      messId: messId,
      messName: (mess['mess_name'] as String?) ?? 'My Mess',
      messCode: (mess['mess_code'] as String?) ?? '',
      myRole: myRole,
      members: figures,
      bazarTotal: bazarTotal,
      totalMeals: totalMeals,
      mealRate: rate,
      totalDeposit: depositBy.values.fold<double>(0, (s, v) => s + v).round(),
    );
  }
}