import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/services/user_service.dart';

void main() {
  group('RegistrationData', () {
    test('stores required fields and defaults optional ones to null', () {
      final d = RegistrationData(
        fullName: 'Akif Rahman',
        gender: 'male',
        phone: '+8801712345678',
        birthDay: 1,
        birthMonth: 2,
        birthYear: 2002,
        occupationType: 'student',
        occupationLabel: 'Student',
      );
      expect(d.fullName, 'Akif Rahman');
      expect(d.gender, 'male');
      expect(d.phone, '+8801712345678');
      expect(d.birthYear, 2002);
      expect(d.bloodGroup, isNull);
      expect(d.religion, isNull);
      expect(d.emergency, isNull);
    });
    test('stores optional fields', () {
      final d = RegistrationData(
        fullName: 'A B',
        gender: 'female',
        phone: '+8801812345678',
        birthDay: 5,
        birthMonth: 6,
        birthYear: 2000,
        occupationType: 'job',
        occupationLabel: 'Engineer',
        bloodGroup: 'O+',
        religion: 'Islam',
        emergency: {'name': 'X', 'phone': '+8801912345678', 'relation': 'father'},
      );
      expect(d.bloodGroup, 'O+');
      expect(d.emergency!['relation'], 'father');
    });
  });

  group('UserService helpers', () {
    test('kTermsVersion is 1.0', () {
      expect(kTermsVersion, '1.0');
    });
    test('nowIso returns parseable UTC ISO8601 ending with Z', () {
      final s = UserService.nowIso();
      expect(s.endsWith('Z'), isTrue);
      expect(DateTime.parse(s).isUtc, isTrue);
    });
  });
}