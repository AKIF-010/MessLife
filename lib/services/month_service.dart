// File: lib/services/month_service.dart
// Shared month rules used by the bazar / payment / meal services.
import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/firestore_paths.dart';

/// Thrown when someone tries to write into a month that is closing / locked.
class MonthClosedException implements Exception {
  MonthClosedException(this.monthKey);
  final String monthKey;
  @override
  String toString() => 'Month $monthKey is closed. Add an adjustment in the '
      'current month instead.';
}

/// A fresh months/{monthKey} document (plan 3.3).
Map<String, dynamic> newMonthData(
    String key,
    String now, {
      bool carryOverApplied = false,
    }) =>
    {
      'month_key': key,
      'bazar_budget': 0.0,
      'total_bazar_cost': 0.0,
      'total_mess_meals': 0.0,
      'meal_rate': 0.0,
      'utility_bills': <String, double>{},
      'total_utility_cost': 0.0,
      'utility_published': false,
      'total_deposit': 0.0,
      'net_balance': 0.0,
      'is_closed': false,
      'status': 'open',
      'close_checklist': {
        'bazar_complete': false,
        'meals_finalized': false,
        'rent_processed': false,
        'utility_published': false,
        'no_pending_approvals': false,
      },
      'carry_over_applied': carryOverApplied,
      'created_at': now,
      'schema_version': kSchemaVersion,
    };

/// "2026-11-05" -> "11_2026".
String monthKeyFromDateId(String dateId) {
  final p = dateId.split('-');
  if (p.length != 3) throw ArgumentError('Bad date: $dateId');
  return '${p[1]}_${p[0]}';
}

/// READ step of a transaction (do every read before the first write).
/// Returns false when the month document does not exist yet.
/// Throws [MonthClosedException] when the month is not open.
Future<bool> checkMonthOpen(
    Transaction tx,
    DocRef monthRef,
    String key,
    ) async {
  final snap = await tx.get(monthRef);
  if (!snap.exists) return false;
  final d = snap.data()!;
  if (d['is_closed'] == true || ((d['status'] as String?) ?? 'open') != 'open') {
    throw MonthClosedException(key);
  }
  return true;
}

/// WRITE step: creates the month lazily, or adds [increments] to its cached
/// totals (e.g. {'total_bazar_cost': 250.0}).
void writeMonthTotals(
    Transaction tx,
    DocRef monthRef, {
      required bool exists,
      required String key,
      required String now,
      Map<String, double> increments = const {},
    }) {
  if (!exists) {
    final data = newMonthData(key, now);
    increments.forEach((k, v) => data[k] = ((data[k] as double?) ?? 0) + v);
    tx.set(monthRef, data);
  } else if (increments.isNotEmpty) {
    tx.update(monthRef, {
      for (final e in increments.entries) e.key: FieldValue.increment(e.value),
    });
  }
}