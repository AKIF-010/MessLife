// File: lib/models/mess_info.dart
import '../services/mess_service.dart' show MessCreated, MessDraft;

/// Everything the dashboard needs to know about the user's mess.
/// Built from the Create Mess form right after creation, or from a
/// Firestore document with [MessInfo.fromMap].
class MessInfo {
  const MessInfo({
    required this.name,
    required this.code,
    this.type = 'boys',
    this.area = '',
    this.address = '',
    this.rooms = 1,
    this.seats = 1,
    this.seatRent = 0,
    this.utilityPerHead = 0,
    this.meals = const {'breakfast': true, 'lunch': true, 'dinner': true},
    this.rentDueDay = 5,
    this.mealCutoffLabel = '10:00 PM',
    this.rules = const [],
    this.memberCount = 1,
  });

  final String name;
  final String code;
  final String type;
  final String area;
  final String address;
  final int rooms;
  final int seats;
  final int seatRent;
  final int utilityPerHead;
  final Map<String, bool> meals;
  final int rentDueDay;
  final String mealCutoffLabel;
  final List<String> rules;
  final int memberCount;

  /// Used right after "Create mess" succeeds, so the dashboard shows exactly
  /// what the user entered without waiting for a network read.
  factory MessInfo.fromCreation(
      MessDraft d,
      MessCreated c, {
        int memberCount = 1,
      }) {
    return MessInfo(
      name: c.name,
      code: c.code,
      type: d.type,
      area: d.area,
      address: d.address,
      rooms: d.rooms,
      seats: d.seats,
      seatRent: d.seatRent,
      utilityPerHead: d.utilityPerHead,
      meals: Map<String, bool>.from(d.meals),
      rentDueDay: d.rentDueDay,
      mealCutoffLabel: d.mealCutoffLabel,
      rules: List<String>.from(d.rules),
      memberCount: memberCount,
    );
  }

  /// Tolerant reader for a Firestore map (accepts snake_case or camelCase).
  factory MessInfo.fromMap(Map<String, dynamic> m, {int memberCount = 1}) {
    T? pick<T>(List<String> keys) {
      for (final k in keys) {
        final v = m[k];
        if (v is T) return v;
      }
      return null;
    }

    int intOf(List<String> keys, int fallback) {
      for (final k in keys) {
        final v = m[k];
        if (v is num) return v.toInt();
      }
      return fallback;
    }

    final rawMeals = pick<Map>(['meals']);
    return MessInfo(
      name: pick<String>(['name']) ?? 'My Mess',
      code: pick<String>(['code', 'join_code', 'joinCode']) ?? '',
      type: pick<String>(['type']) ?? 'boys',
      area: pick<String>(['area']) ?? '',
      address: pick<String>(['address']) ?? '',
      rooms: intOf(['rooms'], 1),
      seats: intOf(['seats'], 1),
      seatRent: intOf(['seat_rent', 'seatRent'], 0),
      utilityPerHead: intOf(['utility_per_head', 'utilityPerHead'], 0),
      meals: rawMeals == null
          ? const {'breakfast': true, 'lunch': true, 'dinner': true}
          : {for (final e in rawMeals.entries) '${e.key}': e.value == true},
      rentDueDay: intOf(['rent_due_day', 'rentDueDay'], 5),
      mealCutoffLabel:
      pick<String>(['meal_cutoff_label', 'mealCutoffLabel']) ?? '10:00 PM',
      rules: [
        for (final r in (pick<List>(['rules']) ?? const [])) '$r',
      ],
      memberCount: intOf(['member_count', 'memberCount'], memberCount),
    );
  }
}