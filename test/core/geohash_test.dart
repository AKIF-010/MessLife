// File: test/core/geohash_test.dart
// Black-box unit tests for lib/core/geohash.dart
// Run: flutter test test/core/geohash_test.dart

import 'package:flutter_test/flutter_test.dart';
// TODO: replace `messlife_bd` with your actual package name from pubspec.yaml
import 'package:messlife/core/geohash.dart';

void main() {
  const validChars = '0123456789bcdefghjkmnpqrstuvwxyz';

  group('encodeGeohash - known reference values', () {
    test('Dhaka (23.8103, 90.4125)', () {
      expect(encodeGeohash(23.8103, 90.4125, precision: 5), 'wh0r3');
    });

    test('Jutland, Denmark (57.64911, 10.40744)', () {
      expect(encodeGeohash(57.64911, 10.40744, precision: 11), 'u4pruydqqvj');
    });

    test('Wikipedia example (42.605, -5.603)', () {
      expect(encodeGeohash(42.605, -5.603, precision: 5), 'ezs42');
    });

    test('Eiffel Tower area (48.8584, 2.2945)', () {
      expect(encodeGeohash(48.8584, 2.2945, precision: 5), 'u09tu');
    });

    test('New York (40.7128, -74.0060)', () {
      expect(encodeGeohash(40.7128, -74.0060, precision: 5), 'dr5re');
    });

    test('Sydney (-33.8688, 151.2093)', () {
      expect(encodeGeohash(-33.8688, 151.2093, precision: 5), 'r3gx2');
    });
  });

  group('encodeGeohash - precision', () {
    test('default precision is 9', () {
      expect(encodeGeohash(23.8103, 90.4125).length, 9);
    });

    test('output length equals requested precision', () {
      for (var p = 1; p <= 12; p++) {
        expect(encodeGeohash(23.8103, 90.4125, precision: p).length, p,
            reason: 'precision $p');
      }
    });

    test('precision 6 (area_only privacy) has length 6', () {
      expect(encodeGeohash(23.8103, 90.4125, precision: 6).length, 6);
    });

    test('lower precision is a prefix of higher precision', () {
      final full = encodeGeohash(23.8103, 90.4125, precision: 9);
      for (var p = 1; p < 9; p++) {
        expect(encodeGeohash(23.8103, 90.4125, precision: p),
            full.substring(0, p),
            reason: 'precision $p');
      }
    });

    test('precision 6 is prefix of default precision 9', () {
      final p9 = encodeGeohash(23.7465, 90.3760);
      final p6 = encodeGeohash(23.7465, 90.3760, precision: 6);
      expect(p9.startsWith(p6), isTrue);
    });
  });

  group('encodeGeohash - output format', () {
    test('only uses valid base32 geohash characters', () {
      final points = <List<double>>[
        [23.8103, 90.4125],
        [-33.8688, 151.2093],
        [0, 0],
        [89.9, 179.9],
        [-89.9, -179.9],
      ];
      for (final pt in points) {
        final h = encodeGeohash(pt[0], pt[1], precision: 12);
        for (final c in h.split('')) {
          expect(validChars.contains(c), isTrue, reason: 'char "$c" in $h');
        }
      }
    });

    test('never contains a, i, l, o', () {
      final h = encodeGeohash(23.8103, 90.4125, precision: 12);
      for (final c in ['a', 'i', 'l', 'o']) {
        expect(h.contains(c), isFalse);
      }
    });

    test('is lowercase', () {
      final h = encodeGeohash(23.8103, 90.4125, precision: 12);
      expect(h, h.toLowerCase());
    });
  });

  group('encodeGeohash - determinism & locality', () {
    test('same input gives same output', () {
      expect(encodeGeohash(23.8103, 90.4125),
          encodeGeohash(23.8103, 90.4125));
    });

    test('very close points share a long prefix', () {
      final a = encodeGeohash(23.810300, 90.412500, precision: 9);
      final b = encodeGeohash(23.810301, 90.412501, precision: 9);
      expect(a.substring(0, 7), b.substring(0, 7));
    });

    test('points in different cities differ at first character or soon', () {
      final dhaka = encodeGeohash(23.8103, 90.4125, precision: 6);
      final sydney = encodeGeohash(-33.8688, 151.2093, precision: 6);
      expect(dhaka, isNot(sydney));
    });

    test('points about 1 km apart share a short prefix but may differ at 6',
            () {
          final a = encodeGeohash(23.7465, 90.3760, precision: 4);
          final b = encodeGeohash(23.7565, 90.3860, precision: 4);
          expect(a, b);
        });

    test('different points give different full hashes', () {
      expect(encodeGeohash(23.8103, 90.4125),
          isNot(encodeGeohash(23.7465, 90.3760)));
    });
  });

  group('encodeGeohash - boundaries', () {
    test('origin (0, 0) at precision 1 is "s"', () {
      expect(encodeGeohash(0, 0, precision: 1), 's');
    });

    test('origin (0, 0) at precision 5 is "s0000"', () {
      expect(encodeGeohash(0, 0, precision: 5), 's0000');
    });

    test('south-west corner (-90, -180) is all zeros', () {
      expect(encodeGeohash(-90, -180, precision: 6), '000000');
    });

    test('north-east corner (90, 180) is all "z"', () {
      expect(encodeGeohash(90, 180, precision: 6), 'zzzzzz');
    });

    test('north-west corner (90, -180)', () {
      expect(encodeGeohash(90, -180, precision: 1), 'b');
    });

    test('south-east corner (-90, 180)', () {
      expect(encodeGeohash(-90, 180, precision: 1), 'p');
    });

    test('equator, prime meridian neighbours', () {
      expect(encodeGeohash(0.0001, 0.0001, precision: 1), 's');
      expect(encodeGeohash(-0.0001, -0.0001, precision: 1), '7');
      expect(encodeGeohash(0.0001, -0.0001, precision: 1), 'e');
      expect(encodeGeohash(-0.0001, 0.0001, precision: 1), 'k');
    });

    test('high precision does not crash', () {
      expect(encodeGeohash(23.8103, 90.4125, precision: 20).length, 20);
    });
  });

  group('encodeGeohash - edge precision', () {
    test('precision 0 returns empty string', () {
      expect(encodeGeohash(23.8103, 90.4125, precision: 0), '');
    });

    test('negative precision returns empty string', () {
      expect(encodeGeohash(23.8103, 90.4125, precision: -1), '');
    });
  });

  group('encodeGeohash - hemispheres', () {
    test('four quadrants give different first characters', () {
      final ne = encodeGeohash(10, 10, precision: 1);
      final nw = encodeGeohash(10, -10, precision: 1);
      final se = encodeGeohash(-10, 10, precision: 1);
      final sw = encodeGeohash(-10, -10, precision: 1);
      expect({ne, nw, se, sw}.length, 4);
    });
  });
}