// File: lib/core/firestore_paths.dart
// One place for collection names, the month-key format and Dhaka-time helpers.
// Everything follows MessLife_BD_Final_Plan v2.3.
import 'package:cloud_firestore/cloud_firestore.dart';

/// Written into every main document (plan section 3).
const double kSchemaVersion = 1.0;

/// Collection / sub-collection names.
class Col {
  Col._();
  // top level
  static const users = 'users';
  static const publicProfiles = 'public_profiles';
  static const messCodes = 'mess_codes';
  static const messes = 'messes';
  static const messPublic = 'mess_public';
  static const joinRequests = 'join_requests';
  // under messes/{id}
  static const members = 'members';
  static const rooms = 'rooms';
  static const rules = 'rules';
  static const months = 'months';
  // under messes/{id}/months/{monthKey}
  static const expenses = 'expenses';
  static const payments = 'payments';
  static const meals = 'meals';
  static const guestMeals = 'guest_meals';
  static const dues = 'dues';
  static const memberLedger = 'member_ledger';
  static const utilityBills = 'utility_bills';
}

typedef DocRef = DocumentReference<Map<String, dynamic>>;
typedef ColRef = CollectionReference<Map<String, dynamic>>;

/// Short ways to reach the common paths:  db.mess(id).collection(Col.members)
extension MessPaths on FirebaseFirestore {
  DocRef user(String uid) => collection(Col.users).doc(uid);
  DocRef mess(String messId) => collection(Col.messes).doc(messId);
  DocRef messPublic(String messId) => collection(Col.messPublic).doc(messId);
  DocRef messCode(String code) => collection(Col.messCodes).doc(code);
  ColRef members(String messId) => mess(messId).collection(Col.members);
  DocRef month(String messId, String monthKey) =>
      mess(messId).collection(Col.months).doc(monthKey);
}

// ───────────── Asia/Dhaka time (UTC+6, no daylight saving) ─────────────

/// Wall-clock time in Dhaka. Read year/month/day/hour from the result only.
DateTime dhakaNow([DateTime? now]) =>
    (now ?? DateTime.now()).toUtc().add(const Duration(hours: 6));

/// "MM_YYYY" (plan: monthKey), e.g. "11_2026".
String monthKeyOf([DateTime? now]) {
  final d = dhakaNow(now);
  return '${d.month.toString().padLeft(2, '0')}_${d.year}';
}

/// "YYYY-MM-DD" (plan: dateId), e.g. "2026-11-05".
String dateIdOf([DateTime? now]) {
  final d = dhakaNow(now);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// "11_2026" -> (year: 2026, month: 11). Falls back to the current month.
({int year, int month}) parseMonthKey(String key) {
  final p = key.split('_');
  final m = p.length == 2 ? int.tryParse(p[0]) : null;
  final y = p.length == 2 ? int.tryParse(p[1]) : null;
  if (m == null || y == null || m < 1 || m > 12) {
    final d = dhakaNow();
    return (year: d.year, month: d.month);
  }
  return (year: y, month: m);
}

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// How many days of [year]-[month] the member was active, from
/// members/{uid}.membership_periods  [{from:"YYYY-MM-DD", to:"YYYY-MM-DD"?}].
/// No periods (older data) = the whole month.
int activeDaysInMonth(Object? periods, int year, int month) {
  final total = daysInMonth(year, month);
  if (periods is! List || periods.isEmpty) return total;
  final first = DateTime.utc(year, month, 1);
  final last = DateTime.utc(year, month, total);
  var days = 0;
  for (var d = first; !d.isAfter(last); d = d.add(const Duration(days: 1))) {
    for (final p in periods) {
      if (p is! Map) continue;
      final from = DateTime.tryParse('${p['from']}');
      if (from == null) continue;
      final toRaw = p['to'];
      final to = toRaw == null ? null : DateTime.tryParse('$toRaw');
      final f = DateTime.utc(from.year, from.month, from.day);
      final t = to == null ? null : DateTime.utc(to.year, to.month, to.day);
      if (!d.isBefore(f) && (t == null || !d.isAfter(t))) {
        days++;
        break;
      }
    }
  }
  return days;
}