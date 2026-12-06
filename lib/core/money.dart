// File: lib/core/money.dart
// Money rules from plan section 3: values are double, rounded to 2 decimals
// after every add / multiply / divide, never compared with ==.

double roundMoney(num v) => (v * 100).roundToDouble() / 100;

/// Safe read from Firestore: it may return an int for a whole number,
/// so never cast with `as double`.
double toD(Object? v) => v is num ? v.toDouble() : 0.0;

/// |value| < 0.01 counts as zero.
bool isZeroMoney(num v) => v.abs() < 0.01;