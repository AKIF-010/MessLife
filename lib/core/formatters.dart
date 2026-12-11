// File: lib/core/formatters.dart
// Small text / number formatters shared by screens.

const monthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];

/// 12345 -> "12,345"
String commas(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// 12345 -> "৳12,345" (the sign is ignored, use [signedTaka] for +/−).
String taka(int n) => '৳${commas(n)}';

/// +৳1,930 / −৳1,271 / ৳0
String signedTaka(int n) {
  if (n == 0) return taka(0);
  return n < 0 ? '−${taka(n)}' : '+${taka(n)}';
}

/// 4.0 -> "4", 4.5 -> "4.5"
String mealsText(double v) => v % 1 == 0
    ? v.toInt().toString()
    : double.parse(v.toStringAsFixed(2)).toString();

String firstWord(String full) {
  final t = full.trim();
  return t.isEmpty ? '' : t.split(RegExp(r'\s+')).first;
}

/// 1 -> "1st", 2 -> "2nd", 11 -> "11th"
String ordinal(int n) {
  if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}