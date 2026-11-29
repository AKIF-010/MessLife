import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/core/app_strings.dart';

void main() {
  group('AppStrings.of', () {
    test('returns English text', () {
      expect(AppStrings.of('en', 'signIn'), 'Sign In');
    });
    test('returns Bangla text for bn', () {
      final bn = AppStrings.of('bn', 'signIn');
      expect(bn, isNotEmpty);
      expect(bn, isNot('Sign In'));
    });
    test('unknown language falls back to English', () {
      expect(AppStrings.of('fr', 'signIn'), 'Sign In');
    });
    test('unknown key returns the key itself', () {
      expect(AppStrings.of('en', 'doesNotExist'), 'doesNotExist');
      expect(AppStrings.of('bn', 'doesNotExist'), 'doesNotExist');
    });
    test('every English key has a Bangla translation', () {
      const keys = [
        'welcomeTitle', 'emailLabel', 'passwordLabel', 'forgotPassword',
        'signUp', 'emailRequired', 'passwordShort', 'errGeneric',
        'next', 'completeSetup', 'leave', 'stay',
      ];
      for (final k in keys) {
        expect(AppStrings.of('bn', k), isNot(k), reason: 'missing bn: $k');
        expect(AppStrings.of('en', k), isNot(k), reason: 'missing en: $k');
      }
    });
  });
}