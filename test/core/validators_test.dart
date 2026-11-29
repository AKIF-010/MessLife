import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/core/validators.dart';

void main() {
  group('asciiDigits', () {
    test('converts Bangla digits to ASCII', () {
      expect(asciiDigits('০১৭১২৩৪৫৬৭৮'), '01712345678');
    });
    test('keeps ASCII digits and other characters unchanged', () {
      expect(asciiDigits('abc 123 +'), 'abc 123 +');
    });
    test('handles mixed Bangla and ASCII digits', () {
      expect(asciiDigits('০1২3'), '0123');
    });
    test('empty string returns empty string', () {
      expect(asciiDigits(''), '');
    });
  });

  group('normalizeBdPhone', () {
    test('accepts number starting with 0', () {
      expect(normalizeBdPhone('01712345678'), '+8801712345678');
    });
    test('accepts number without leading 0', () {
      expect(normalizeBdPhone('1712345678'), '+8801712345678');
    });
    test('accepts +880 format', () {
      expect(normalizeBdPhone('+8801712345678'), '+8801712345678');
    });
    test('accepts 880 format', () {
      expect(normalizeBdPhone('8801712345678'), '+8801712345678');
    });
    test('accepts Bangla digits', () {
      expect(normalizeBdPhone('০১৭১২৩৪৫৬৭৮'), '+8801712345678');
    });
    test('ignores spaces and dashes', () {
      expect(normalizeBdPhone('0171-234 5678'), '+8801712345678');
    });
    test('rejects operator prefix 12 (must be 13-19)', () {
      expect(normalizeBdPhone('01212345678'), isNull);
    });
    test('accepts boundary prefixes 13 and 19', () {
      expect(normalizeBdPhone('01312345678'), '+8801312345678');
      expect(normalizeBdPhone('01912345678'), '+8801912345678');
    });
    test('rejects too short number', () {
      expect(normalizeBdPhone('0171234567'), isNull);
    });
    test('rejects too long number', () {
      expect(normalizeBdPhone('017123456789'), isNull);
    });
    test('rejects empty and non-numeric input', () {
      expect(normalizeBdPhone(''), isNull);
      expect(normalizeBdPhone('abcdef'), isNull);
    });
  });

  group('splitFullName', () {
    test('splits two-word name', () {
      final r = splitFullName('Akif Rahman');
      expect(r.first, 'Akif');
      expect(r.last, 'Rahman');
    });
    test('last word becomes last name for 3+ words', () {
      final r = splitFullName('Md Akif Rahman');
      expect(r.first, 'Md Akif');
      expect(r.last, 'Rahman');
    });
    test('single word has empty last name', () {
      final r = splitFullName('Akif');
      expect(r.first, 'Akif');
      expect(r.last, '');
    });
    test('empty and whitespace-only give empty parts', () {
      expect(splitFullName('').first, '');
      expect(splitFullName('   ').last, '');
    });
    test('trims and collapses extra spaces', () {
      final r = splitFullName('  Akif    Rahman  ');
      expect(r.first, 'Akif');
      expect(r.last, 'Rahman');
    });
  });
}