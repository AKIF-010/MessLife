// File: test/core/firestore_paths_test.dart
// Black-box unit tests for lib/core/firestore_paths.dart
// Run: flutter test test/core/firestore_paths_test.dart

import 'package:flutter_test/flutter_test.dart';
// TODO: replace `messlife_bd` with your actual package name from pubspec.yaml
import 'package:messlife/core/firestore_paths.dart';

void main() {
  // ───────────────────────── constants ─────────────────────────
  group('kSchemaVersion', () {
    test('is 1.0', () {
      expect(kSchemaVersion, 1.0);
    });
  });

  group('Col', () {
    test('top-level collection names', () {
      expect(Col.users, 'users');
      expect(Col.publicProfiles, 'public_profiles');
      expect(Col.messCodes, 'mess_codes');
      expect(Col.messes, 'messes');
      expect(Col.messPublic, 'mess_public');
      expect(Col.joinRequests, 'join_requests');
    });

    test('mess sub-collection names', () {
      expect(Col.members, 'members');
      expect(Col.rooms, 'rooms');
      expect(Col.rules, 'rules');
      expect(Col.months, 'months');
    });

    test('month sub-collection names', () {
      expect(Col.expenses, 'expenses');
      expect(Col.payments, 'payments');
      expect(Col.meals, 'meals');
      expect(Col.guestMeals, 'guest_meals');
      expect(Col.dues, 'dues');
      expect(Col.memberLedger, 'member_ledger');
      expect(Col.utilityBills, 'utility_bills');
    });
  });

  // ───────────────────────── dhakaNow ─────────────────────────
  group('dhakaNow', () {
    test('adds 6 hours to a UTC time', () {
      final r = dhakaNow(DateTime.utc(2026, 11, 5, 10, 30));
      expect(r.year, 2026);
      expect(r.month, 11);
      expect(r.day, 5);
      expect(r.hour, 16);
      expect(r.minute, 30);
    });

    test('rolls over to the next day', () {
      final r = dhakaNow(DateTime.utc(2026, 11, 5, 18, 0));
      expect(r.day, 6);
      expect(r.hour, 0);
    });

    test('rolls over to the next month', () {
      final r = dhakaNow(DateTime.utc(2026, 11, 30, 20, 0));
      expect(r.month, 12);
      expect(r.day, 1);
      expect(r.hour, 2);
    });

    test('rolls over to the next year', () {
      final r = dhakaNow(DateTime.utc(2026, 12, 31, 23, 59));
      expect(r.year, 2027);
      expect(r.month, 1);
      expect(r.day, 1);
      expect(r.hour, 5);
      expect(r.minute, 59);
    });

    test('leap-day rollover (Feb 28 -> Feb 29, 2024)', () {
      final r = dhakaNow(DateTime.utc(2024, 2, 28, 20, 0));
      expect(r.month, 2);
      expect(r.day, 29);
    });

    test('non-leap rollover (Feb 28 -> Mar 1, 2026)', () {
      final r = dhakaNow(DateTime.utc(2026, 2, 28, 20, 0));
      expect(r.month, 3);
      expect(r.day, 1);
    });

    test('same instant in local and UTC form gives the same result', () {
      final utc = DateTime.utc(2026, 7, 15, 9, 45);
      final a = dhakaNow(utc);
      final b = dhakaNow(utc.toLocal());
      expect(a.year, b.year);
      expect(a.month, b.month);
      expect(a.day, b.day);
      expect(a.hour, b.hour);
      expect(a.minute, b.minute);
    });

    test('without argument returns approximately UTC now + 6h', () {
      final before = DateTime.now().toUtc().add(const Duration(hours: 6));
      final r = dhakaNow();
      final after = DateTime.now().toUtc().add(const Duration(hours: 6));
      expect(r.isBefore(before), isFalse);
      expect(r.isAfter(after), isFalse);
    });
  });

  // ───────────────────────── monthKeyOf ─────────────────────────
  group('monthKeyOf', () {
    test('formats as MM_YYYY', () {
      expect(monthKeyOf(DateTime.utc(2026, 11, 5, 12)), '11_2026');
    });

    test('zero-pads single-digit months', () {
      expect(monthKeyOf(DateTime.utc(2026, 3, 10, 12)), '03_2026');
      expect(monthKeyOf(DateTime.utc(2026, 1, 10, 12)), '01_2026');
    });

    test('uses Dhaka time at the month boundary (still previous month)', () {
      // 17:59 UTC = 23:59 Dhaka, Nov 30
      expect(monthKeyOf(DateTime.utc(2026, 11, 30, 17, 59)), '11_2026');
    });

    test('uses Dhaka time at the month boundary (next month)', () {
      // 18:00 UTC = 00:00 Dhaka, Dec 1
      expect(monthKeyOf(DateTime.utc(2026, 11, 30, 18, 0)), '12_2026');
    });

    test('year rollover', () {
      expect(monthKeyOf(DateTime.utc(2026, 12, 31, 18, 0)), '01_2027');
    });

    test('result matches expected pattern', () {
      expect(
        monthKeyOf(DateTime.utc(2026, 6, 15)),
        matches(RegExp(r'^\d{2}_\d{4}$')),
      );
    });

    test('without argument returns a valid key', () {
      expect(monthKeyOf(), matches(RegExp(r'^(0[1-9]|1[0-2])_\d{4}$')));
    });
  });

  // ───────────────────────── dateIdOf ─────────────────────────
  group('dateIdOf', () {
    test('formats as YYYY-MM-DD', () {
      expect(dateIdOf(DateTime.utc(2026, 11, 5, 3)), '2026-11-05');
    });

    test('zero-pads month and day', () {
      expect(dateIdOf(DateTime.utc(2026, 1, 2, 3)), '2026-01-02');
    });

    test('does not pad double-digit month/day', () {
      expect(dateIdOf(DateTime.utc(2026, 12, 25, 3)), '2026-12-25');
    });

    test('before Dhaka midnight stays on the same day', () {
      expect(dateIdOf(DateTime.utc(2026, 11, 5, 17, 59)), '2026-11-05');
    });

    test('at Dhaka midnight moves to the next day', () {
      expect(dateIdOf(DateTime.utc(2026, 11, 5, 18, 0)), '2026-11-06');
    });

    test('year-end rollover', () {
      expect(dateIdOf(DateTime.utc(2026, 12, 31, 17, 59)), '2026-12-31');
      expect(dateIdOf(DateTime.utc(2026, 12, 31, 18, 0)), '2027-01-01');
    });

    test('leap day', () {
      expect(dateIdOf(DateTime.utc(2024, 2, 28, 18, 0)), '2024-02-29');
    });

    test('without argument returns a valid id', () {
      expect(dateIdOf(), matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    });
  });

  // ───────────────────────── parseMonthKey ─────────────────────────
  group('parseMonthKey', () {
    test('parses a valid key', () {
      final r = parseMonthKey('11_2026');
      expect(r.year, 2026);
      expect(r.month, 11);
    });

    test('parses zero-padded month', () {
      final r = parseMonthKey('03_2025');
      expect(r.year, 2025);
      expect(r.month, 3);
    });

    test('parses boundary months 01 and 12', () {
      expect(parseMonthKey('01_2026').month, 1);
      expect(parseMonthKey('12_2026').month, 12);
    });

    test('round-trips with monthKeyOf', () {
      final key = monthKeyOf(DateTime.utc(2027, 4, 10, 12));
      final r = parseMonthKey(key);
      expect(r.year, 2027);
      expect(r.month, 4);
    });

    group('falls back to the current Dhaka month for invalid input', () {
      void expectFallback(String input) {
        final r = parseMonthKey(input);
        final now = dhakaNow();
        expect(r.year, inInclusiveRange(now.year - 1, now.year + 1));
        expect(r.month, inInclusiveRange(1, 12));
        // exact match unless the clock ticked over a month boundary mid-test
        final again = dhakaNow();
        final ok = (r.year == now.year && r.month == now.month) ||
            (r.year == again.year && r.month == again.month);
        expect(ok, isTrue, reason: 'input "$input" did not fall back to now');
      }

      test('month 13', () => expectFallback('13_2026'));
      test('month 00', () => expectFallback('00_2026'));
      test('negative month', () => expectFallback('-1_2026'));
      test('non-numeric month', () => expectFallback('ab_2026'));
      test('non-numeric year', () => expectFallback('11_abcd'));
      test('wrong separator', () => expectFallback('11-2026'));
      test('empty string', () => expectFallback(''));
      test('no separator', () => expectFallback('112026'));
      test('too many parts', () => expectFallback('11_2026_1'));
      test('only separator', () => expectFallback('_'));
    });
  });

  // ───────────────────────── daysInMonth ─────────────────────────
  group('daysInMonth', () {
    test('31-day months', () {
      for (final m in [1, 3, 5, 7, 8, 10, 12]) {
        expect(daysInMonth(2026, m), 31, reason: 'month $m');
      }
    });

    test('30-day months', () {
      for (final m in [4, 6, 9, 11]) {
        expect(daysInMonth(2026, m), 30, reason: 'month $m');
      }
    });

    test('February in a common year', () {
      expect(daysInMonth(2026, 2), 28);
      expect(daysInMonth(2025, 2), 28);
    });

    test('February in a leap year', () {
      expect(daysInMonth(2024, 2), 29);
      expect(daysInMonth(2028, 2), 29);
    });

    test('century rules', () {
      expect(daysInMonth(1900, 2), 28);
      expect(daysInMonth(2100, 2), 28);
      expect(daysInMonth(2000, 2), 29);
    });
  });

  // ───────────────────────── activeDaysInMonth ─────────────────────────
  group('activeDaysInMonth', () {
    group('no usable periods => whole month', () {
      test('null', () {
        expect(activeDaysInMonth(null, 2026, 11), 30);
      });

      test('empty list', () {
        expect(activeDaysInMonth(<dynamic>[], 2026, 11), 30);
      });

      test('non-list value (String)', () {
        expect(activeDaysInMonth('oops', 2026, 11), 30);
      });

      test('non-list value (Map)', () {
        expect(activeDaysInMonth({'from': '2026-11-01'}, 2026, 11), 30);
      });

      test('non-list value (int)', () {
        expect(activeDaysInMonth(5, 2026, 11), 30);
      });

      test('respects month length (31-day month)', () {
        expect(activeDaysInMonth(null, 2026, 12), 31);
      });

      test('respects leap February', () {
        expect(activeDaysInMonth(null, 2024, 2), 29);
        expect(activeDaysInMonth(null, 2026, 2), 28);
      });
    });

    group('single period', () {
      test('open-ended period starting before the month => full month', () {
        final p = [
          {'from': '2026-01-01'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 30);
      });

      test('open-ended period starting on day 1 => full month', () {
        final p = [
          {'from': '2026-11-01'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 30);
      });

      test('open-ended period starting mid-month counts from start day', () {
        final p = [
          {'from': '2026-11-10'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 21); // 10..30
      });

      test('open-ended period starting on the last day => 1', () {
        final p = [
          {'from': '2026-11-30'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 1);
      });

      test('explicit null "to" behaves as open-ended', () {
        final p = [
          {'from': '2026-11-10', 'to': null}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 21);
      });

      test('closed period inside the month is inclusive on both ends', () {
        final p = [
          {'from': '2026-11-10', 'to': '2026-11-20'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 11);
      });

      test('from == to => exactly 1 day', () {
        final p = [
          {'from': '2026-11-15', 'to': '2026-11-15'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 1);
      });

      test('period ending mid-month, started earlier', () {
        final p = [
          {'from': '2026-10-05', 'to': '2026-11-12'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 12);
      });

      test('period spanning the entire month and beyond', () {
        final p = [
          {'from': '2026-10-01', 'to': '2026-12-31'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 30);
      });

      test('period fully before the month => 0', () {
        final p = [
          {'from': '2026-09-01', 'to': '2026-10-31'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 0);
      });

      test('period fully after the month => 0', () {
        final p = [
          {'from': '2026-12-01', 'to': '2026-12-31'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 0);
      });

      test('period ending the day before the month starts => 0', () {
        final p = [
          {'from': '2026-10-01', 'to': '2026-10-31'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 0);
      });

      test('period starting the day after the month ends => 0', () {
        final p = [
          {'from': '2026-12-01'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 0);
      });

      test('"to" earlier than "from" => 0', () {
        final p = [
          {'from': '2026-11-20', 'to': '2026-11-10'}
        ];
        expect(activeDaysInMonth(p, 2026, 11), 0);
      });

      test('leap-year February full coverage', () {
        final p = [
          {'from': '2024-01-01'}
        ];
        expect(activeDaysInMonth(p, 2024, 2), 29);
      });

      test('leap-day only', () {
        final p = [
          {'from': '2024-02-29', 'to': '2024-02-29'}
        ];
        expect(activeDaysInMonth(p, 2024, 2), 1);
      });
    });

    group('multiple periods', () {
      test('two disjoint periods are summed', () {
        final p = [
          {'from': '2026-11-01', 'to': '2026-11-05'},
          {'from': '2026-11-10', 'to': '2026-11-12'},
        ];
        expect(activeDaysInMonth(p, 2026, 11), 8); // 5 + 3
      });

      test('overlapping periods do not double count', () {
        final p = [
          {'from': '2026-11-01', 'to': '2026-11-10'},
          {'from': '2026-11-05', 'to': '2026-11-15'},
        ];
        expect(activeDaysInMonth(p, 2026, 11), 15);
      });

      test('identical periods do not double count', () {
        final p = [
          {'from': '2026-11-01', 'to': '2026-11-10'},
          {'from': '2026-11-01', 'to': '2026-11-10'},
        ];
        expect(activeDaysInMonth(p, 2026, 11), 10);
      });

      test('period contained in another does not double count', () {
        final p = [
          {'from': '2026-11-01', 'to': '2026-11-20'},
          {'from': '2026-11-05', 'to': '2026-11-08'},
        ];
        expect(activeDaysInMonth(p, 2026, 11), 20);
      });

      test('adjacent periods add up (leave and rejoin)', () {
        final p = [
          {'from': '2026-11-01', 'to': '2026-11-10'},
          {'from': '2026-11-11'},
        ];
        expect(activeDaysInMonth(p, 2026, 11), 30);
      });

      test('order of periods does not matter', () {
        final a = [
          {'from': '2026-11-01', 'to': '2026-11-05'},
          {'from': '2026-11-20'},
        ];
        final b = a.reversed.toList();
        expect(activeDaysInMonth(a, 2026, 11),
            activeDaysInMonth(b, 2026, 11));
        expect(activeDaysInMonth(a, 2026, 11), 16); // 5 + 11
      });

      test('relevant and irrelevant periods mixed', () {
        final p = [
          {'from': '2026-01-01', 'to': '2026-03-31'},
          {'from': '2026-11-20', 'to': '2026-11-25'},
        ];
        expect(activeDaysInMonth(p, 2026, 11), 6);
      });
    });

    group('malformed data is tolerated', () {
      test('non-Map entries are skipped', () {
        final p = [
          'garbage',
          42,
          null,
          {'from': '2026-11-01', 'to': '2026-11-05'},
        ];
        expect(activeDaysInMonth(p, 2026, 11), 5);
      });

      test('missing "from" is skipped', () {
        final p = [
          {'to': '2026-11-30'},
          {'from': '2026-11-01', 'to': '2026-11-03'},
        ];
        expect(activeDaysInMonth(p, 2026, 11), 3);
      });

      test('unparseable "from" is skipped', () {
        final p = [
          {'from': 'not-a-date', 'to': '2026-11-30'},
          {'from': '2026-11-01', 'to': '2026-11-03'},
        ];
        expect(activeDaysInMonth(p, 2026, 11), 3);
      });

      test('only malformed entries => 0 active days', () {
        final p = [
          {'from': 'bad'},
          'x',
        ];
        expect(activeDaysInMonth(p, 2026, 11), 0);
      });

      test('unparseable "to" does not crash', () {
        final p = [
          {'from': '2026-11-10', 'to': 'bad-date'},
        ];
        expect(() => activeDaysInMonth(p, 2026, 11), returnsNormally);
      });
    });

    group('result bounds', () {
      test('never negative and never above days in month', () {
        final cases = <Object?>[
          null,
          <dynamic>[],
          [
            {'from': '2020-01-01'}
          ],
          [
            {'from': '2030-01-01'}
          ],
          [
            {'from': '2026-11-01', 'to': '2026-11-30'},
            {'from': '2026-11-01', 'to': '2026-11-30'},
          ],
        ];
        for (final c in cases) {
          final r = activeDaysInMonth(c, 2026, 11);
          expect(r, inInclusiveRange(0, 30));
        }
      });
    });
  });
}