// File: lib/services/meal_service.dart
// Daily meals: messes/{id}/months/{MM_YYYY}/meals/{YYYY-MM-DD} (plan 3.3.3)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/firestore_paths.dart';
import '../core/money.dart';
import 'month_service.dart';
import 'user_service.dart';

/// A general member tried to change a meal after the cut-off time or after
/// the day was finalized.
class MealLockedException implements Exception {
  MealLockedException(this.reason);
  final String reason; // 'cutoff' | 'finalized'
  @override
  String toString() => reason == 'cutoff'
      ? 'The meal cut-off time has passed.'
      : 'This day is already finalized.';
}

class MealService {
  MealService._();
  static final MealService instance = MealService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const slotNames = ['breakfast', 'lunch', 'dinner'];

  /// Sets one member's meals for one day.
  /// [counts] = {breakfast, lunch, dinner} (e.g. 1, 0.5, 2). Slots the mess
  /// has turned off are saved as 0. total = sum(count x slot weight).
  /// Members change their own meals until the cut-off; admin / manager any
  /// time (until the day is locked).
  Future<void> setMemberMeals(
      User user,
      String messId, {
        required String dateId, // YYYY-MM-DD
        required String memberId,
        required Map<String, double> counts,
      }) async {
    final now = UserService.nowIso();
    final messRef = _db.mess(messId);
    final meRef = _db.members(messId).doc(user.uid);

    await _db.runTransaction<void>((tx) async {
      final mess = (await tx.get(messRef)).data();
      final me = (await tx.get(meRef)).data();
      if (mess == null || me == null || me['is_active'] == false) {
        throw StateError('You are not an active member of this mess.');
      }
      final staff = me['role'] == 'admin' || me['is_manager'] == true;
      if (!staff && memberId != user.uid) {
        throw StateError('You can only change your own meals.');
      }

      final key = (mess['current_month_key'] as String?) ?? monthKeyOf();
      if (monthKeyFromDateId(dateId) != key) {
        throw ArgumentError('Date is not in the current month ($key).');
      }
      final monthRef = _db.month(messId, key);
      final exists = await checkMonthOpen(tx, monthRef, key);
      final mealRef = monthRef.collection(Col.meals).doc(dateId);
      final day = (await tx.get(mealRef)).data();

      final status = (day?['status'] as String?) ?? 'open';
      if (day?['is_locked'] == true || status == 'locked') {
        throw MealLockedException('finalized');
      }
      if (!staff) {
        if (status == 'finalized') throw MealLockedException('finalized');
        final cutoff = mess['meal_cutoff_time'] as String?;
        if (cutoff != null && dateId == dateIdOf()) {
          final t = dhakaNow();
          final nowMin = t.hour * 60 + t.minute;
          final p = cutoff.split(':');
          final cutMin =
              (int.tryParse(p.first) ?? 24) * 60 + (int.tryParse(p.last) ?? 0);
          if (nowMin > cutMin) throw MealLockedException('cutoff');
        }
      }

      // The day's slot setup: kept from the day's first write, so a later
      // change of the mess config never rewrites old days.
      final snapshot = (day?['slots_snapshot'] as Map?) ??
          (mess['meal_slots'] as Map?) ??
          const {};
      double weightOf(String s) {
        final m = snapshot[s];
        if (m is Map && m['enabled'] == true) {
          return m['weight'] is num ? toD(m['weight']) : 1.0;
        }
        return -1; // off
      }

      final entry = <String, dynamic>{};
      var total = 0.0;
      for (final s in slotNames) {
        final w = weightOf(s);
        final c = w < 0 ? 0.0 : roundMoney(counts[s] ?? 0).clamp(0.0, 10.0);
        entry[s] = c;
        if (w >= 0) total = roundMoney(total + c * w);
      }
      entry['guest'] = 0.0;
      entry['total'] = total;
      entry['source'] = staff && memberId != user.uid
          ? 'admin_override'
          : (staff ? 'manual' : 'member_change');

      // Rebuild the day's totals from the member map.
      final members = <String, dynamic>{
        for (final e in ((day?['member_meals'] as Map?) ?? const {}).entries)
          '${e.key}': e.value,
      };
      final oldTotal = members[memberId] is Map
          ? toD((members[memberId] as Map)['total'])
          : 0.0;
      members[memberId] = entry;

      final totals = <String, double>{
        'breakfast': 0, 'lunch': 0, 'dinner': 0, 'guest_meals': 0,
        'all_meals': 0,
      };
      for (final v in members.values) {
        if (v is! Map) continue;
        for (final s in slotNames) {
          totals[s] = roundMoney(totals[s]! + toD(v[s]));
        }
        totals['all_meals'] = roundMoney(totals['all_meals']! + toD(v['total']));
      }

      tx.set(
        mealRef,
        {
          'date': dateId,
          'is_locked': false,
          'status': status,
          'slots_snapshot': snapshot,
          'member_meals': {memberId: entry},
          'totals': totals,
        },
        SetOptions(merge: true),
      );

      writeMonthTotals(
        tx,
        monthRef,
        exists: exists,
        key: key,
        now: now,
        increments: {'total_mess_meals': roundMoney(total - oldTotal)},
      );
    });
  }
}