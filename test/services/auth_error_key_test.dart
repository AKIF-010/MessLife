import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/core/app_strings.dart';
import 'package:messlife/services/auth_service.dart';

void main() {
  group('authErrorKey', () {
    const expected = {
      'invalid-credential': 'errInvalidCredential',
      'invalid-email': 'errInvalidCredential',
      'user-not-found': 'errUserNotFound',
      'wrong-password': 'errWrongPassword',
      'user-disabled': 'errUserDisabled',
      'too-many-requests': 'errTooMany',
      'network-request-failed': 'errNetwork',
      'email-already-in-use': 'errEmailInUse',
      'weak-password': 'errWeakPassword',
      'google-failed': 'errGoogle',
      'google-no-token': 'errGoogle',
      'account-exists-with-different-credential': 'errGoogle',
    };

    expected.forEach((code, key) {
      test('maps "$code" to $key', () {
        expect(authErrorKey(code), key);
      });
    });

    test('unknown code returns errGeneric', () {
      expect(authErrorKey('something-else'), 'errGeneric');
      expect(authErrorKey(''), 'errGeneric');
    });

    test('every returned key exists in English and Bangla strings', () {
      for (final key in {...expected.values, 'errGeneric'}) {
        expect(AppStrings.of('en', key), isNot(key));
        expect(AppStrings.of('bn', key), isNot(key));
      }
    });
  });
}