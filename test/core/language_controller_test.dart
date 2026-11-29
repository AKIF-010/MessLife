import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/core/language_controller.dart';

void main() {
  group('LanguageController', () {
    late LanguageController c;
    setUp(() => c = LanguageController());

    test('default language is English', () {
      expect(c.code, 'en');
      expect(c.isBangla, isFalse);
    });
    test('setLanguage switches to Bangla', () {
      c.setLanguage('bn');
      expect(c.code, 'bn');
      expect(c.isBangla, isTrue);
    });
    test('notifies listeners when language changes', () {
      var count = 0;
      c.addListener(() => count++);
      c.setLanguage('bn');
      expect(count, 1);
    });
    test('does not notify when language is unchanged', () {
      var count = 0;
      c.addListener(() => count++);
      c.setLanguage('en');
      expect(count, 0);
    });
    test('can switch back to English', () {
      c.setLanguage('bn');
      c.setLanguage('en');
      expect(c.isBangla, isFalse);
    });
  });
}