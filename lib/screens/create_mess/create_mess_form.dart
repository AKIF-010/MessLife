// File: lib/screens/create_mess/create_mess_form.dart
// Everything the "Create a mess" wizard collects, plus its validation.
// The screen listens to it and rebuilds; the step widgets only read it and
// call its methods.
import 'package:flutter/material.dart';

/// (label shown, value stored)
const kMealCutoffs = <(String, String)>[
  ('6:00 PM', '18:00'),
  ('7:00 PM', '19:00'),
  ('8:00 PM', '20:00'),
  ('9:00 PM', '21:00'),
  ('10:00 PM', '22:00'),
  ('11:00 PM', '23:00'),
  ('11:59 PM', '23:59'),
];

/// (value, emoji, label). Mapped to the plan's gender_type + mess_type in
/// MessDraft (see mess_service.dart).
const kMessTypes = <(String, String, String)>[
  ('boys', '👦', 'Boys'),
  ('girls', '👧', 'Girls'),
  ('family', '🏡', 'Family'),
  ('coliving', '👥', 'Co-living'),
];

class CreateMessForm extends ChangeNotifier {
  // ── Step 1: identity ──
  final nameCtrl = TextEditingController();
  final areaCtrl = TextEditingController();
  final addressCtrl = TextEditingController();
  String type = 'boys';

  // ── Step 2: map pin + area / address ──
  double? lat;
  double? lng;
  String? pinAddress;
  String? pinArea;
  bool pinLocked = false;
  String? _privacyOverride;
  String _autoArea = '';
  String _autoAddress = '';

  /// True only after the user confirmed ("fixed") the pin on the map.
  bool get hasPin => lat != null && lng != null && pinLocked;

  /// Plan 21: boys -> exact, girls/family/co-living -> area_only (admin can change).
  String get locationPrivacy =>
      _privacyOverride ?? (type == 'boys' ? 'exact' : 'area_only');

  // ── Step 3: capacity, costs, meals ──
  int rooms = 3;
  int seats = 8;
  final rentCtrl = TextEditingController(text: '3000');
  final utilCtrl = TextEditingController(text: '500');
  final Map<String, bool> meals = {
    'breakfast': true,
    'lunch': true,
    'dinner': true,
  };

  // ── Step 4: routine and rules ──
  int rentDay = 5;
  String cutoff = '22:00';
  final ruleCtrl = TextEditingController();
  final List<String> rules = [
    'Keep common areas clean',
    'Pay rent within the due date',
  ];

  // ── changes (each one tells the screen to rebuild) ──

  /// Call after a text field changed.
  void touch() => notifyListeners();

  void setType(String v) {
    type = v;
    notifyListeners();
  }

  void setPin({
    required double latitude,
    required double longitude,
    String? address,
    String? area,
  }) {
    lat = latitude;
    lng = longitude;
    pinAddress = address;
    pinArea = area;
    pinLocked = true;
    // Fill Area / Full address from the map. A value the user typed themselves
    // is kept; one that was auto-filled earlier follows the new pin.
    final a = area ?? '';
    final ad = (address ?? '').length > 160 ? address!.substring(0, 160) : (address ?? '');
    final areaText = areaCtrl.text.trim();
    final addrText = addressCtrl.text.trim();
    if (a.isNotEmpty && (areaText.isEmpty || areaText == _autoArea)) {
      areaCtrl.text = a;
      _autoArea = a;
    }
    if (ad.isNotEmpty && (addrText.isEmpty || addrText == _autoAddress)) {
      addressCtrl.text = ad;
      _autoAddress = ad;
    }
    notifyListeners();
  }

  void unlockPin() {
    pinLocked = false;
    notifyListeners();
  }

  void setLocationPrivacy(String v) {
    _privacyOverride = v;
    notifyListeners();
  }

  void addRoom() {
    if (rooms >= 50) return;
    rooms++;
    if (seats < rooms) seats = rooms; // at least one seat per room
    notifyListeners();
  }

  void removeRoom() {
    if (rooms <= 1) return;
    rooms--;
    notifyListeners();
  }

  void addSeat() {
    if (seats >= 200) return;
    seats++;
    notifyListeners();
  }

  void removeSeat() {
    if (seats <= rooms) return;
    seats--;
    notifyListeners();
  }

  void setMeal(String key, bool value) {
    meals[key] = value;
    notifyListeners();
  }

  void setRentDay(int v) {
    rentDay = v;
    notifyListeners();
  }

  void setCutoff(String v) {
    cutoff = v;
    notifyListeners();
  }

  /// Adds the typed rule. Returns a message to show when it was refused,
  /// or null (added, or nothing typed).
  String? addRule() {
    final t = ruleCtrl.text.trim();
    if (t.isEmpty) return null;
    if (rules.length >= 15) return 'You can add up to 15 rules';
    if (rules.any((r) => r.toLowerCase() == t.toLowerCase())) {
      return 'That rule is already added';
    }
    rules.add(t);
    ruleCtrl.clear();
    notifyListeners();
    return null;
  }

  void removeRule(int index) {
    rules.removeAt(index);
    notifyListeners();
  }

  // ── validation ──

  String? get nameError {
    final t = nameCtrl.text.trim();
    if (t.isEmpty) return 'Enter your mess name';
    if (t.length < 3) return 'Use at least 3 characters';
    return null;
  }

  int get rent => int.tryParse(rentCtrl.text.trim()) ?? 0;
  int get util => int.tryParse(utilCtrl.text.trim()) ?? 0;

  String? get rentError => rent > 0 ? null : 'Enter the seat rent';
  String? get utilError =>
      utilCtrl.text.trim().isEmpty ? 'Enter 0 if none' : null;
  String? get pinError => hasPin ? null : 'Move the map and confirm the pin';
  String? get mealError =>
      meals.values.any((v) => v) ? null : 'Choose at least one meal';

  bool stepValid(int step) => switch (step) {
    0 => nameError == null,
    1 => pinError == null,
    2 => rentError == null && utilError == null && mealError == null,
    _ => true,
  };

  @override
  void dispose() {
    nameCtrl.dispose();
    areaCtrl.dispose();
    addressCtrl.dispose();
    rentCtrl.dispose();
    utilCtrl.dispose();
    ruleCtrl.dispose();
    super.dispose();
  }
}