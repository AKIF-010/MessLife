// File: lib/screens/dashboard_screen/formatters.dart
//
// Internal helpers for the dashboard files. Deliberately NOT exported from
// dashboard_screen.dart, so they cannot clash with the private helpers in
// other screens.

const kMonthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];

/// 12345 -> "৳12,345" (sign is ignored, use [formatSigned] for +/−).
String formatTaka(num n) {
  final s = n.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '৳$b';
}

/// +৳1,930 / −৳1,271 / ৳0
String formatSigned(num n) {
  final r = n.round();
  if (r == 0) return formatTaka(0);
  return r < 0 ? '−${formatTaka(r)}' : '+${formatTaka(r)}';
}

String formatMeals(double v) => v % 1 == 0
    ? v.toInt().toString()
    : double.parse(v.toStringAsFixed(2)).toString();

String firstWord(String full) {
  final t = full.trim();
  return t.isEmpty ? '' : t.split(RegExp(r'\s+')).first;
}
