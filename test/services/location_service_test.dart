// File: test/services/location_service_test.dart
// Black-box unit tests for lib/services/location_service.dart
// Run: flutter test test/services/location_service_test.dart
//
// pubspec.yaml (dev_dependencies):
//   plugin_platform_interface: any
//   geolocator_platform_interface: any

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:latlong2/latlong.dart';
import 'package:messlife/services/location_service.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class FakeGeolocator extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission permissionAfterRequest = LocationPermission.whileInUse;
  bool serviceEnabled = true;
  Position? current;
  Object? currentError;
  Position? lastKnown;
  Object? checkError;

  int requestCalls = 0;
  int currentCalls = 0;
  int lastKnownCalls = 0;
  int openAppSettingsCalls = 0;
  int openLocationSettingsCalls = 0;

  @override
  Future<LocationPermission> checkPermission() async {
    if (checkError != null) throw checkError!;
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    requestCalls++;
    permission = permissionAfterRequest;
    return permissionAfterRequest;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    currentCalls++;
    if (currentError != null) throw currentError!;
    return current!;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async {
    lastKnownCalls++;
    return lastKnown;
  }

  @override
  Future<bool> openAppSettings() async {
    openAppSettingsCalls++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    openLocationSettingsCalls++;
    return true;
  }
}

Position pos(double lat, double lng) => Position(
  latitude: lat,
  longitude: lng,
  timestamp: DateTime.utc(2026, 11, 5),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  late FakeGeolocator fake;

  setUp(() {
    fake = FakeGeolocator();
    GeolocatorPlatform.instance = fake;
  });

  // ───────────────────────── LocationResult ─────────────────────────
  group('LocationResult', () {
    test('ok carries position and no message / settings action', () {
      final r = LocationResult.ok(const LatLng(1, 2));
      expect(r.position, const LatLng(1, 2));
      expect(r.message, isNull);
      expect(r.openSettings, isNull);
    });

    test('fail carries message and no position', () {
      final r = LocationResult.fail('boom');
      expect(r.position, isNull);
      expect(r.message, 'boom');
      expect(r.openSettings, isNull);
    });

    test('fail can carry an openSettings callback', () async {
      final r = LocationResult.fail('x', openSettings: () async => true);
      expect(r.openSettings, isNotNull);
      expect(await r.openSettings!(), isTrue);
    });
  });

  // ───────────────────────── alreadyGranted ─────────────────────────
  group('alreadyGranted', () {
    test('whileInUse + service on => true', () async {
      fake.permission = LocationPermission.whileInUse;
      expect(await LocationService.alreadyGranted(), isTrue);
    });

    test('always + service on => true', () async {
      fake.permission = LocationPermission.always;
      expect(await LocationService.alreadyGranted(), isTrue);
    });

    test('granted but service off => false', () async {
      fake.serviceEnabled = false;
      expect(await LocationService.alreadyGranted(), isFalse);
    });

    test('denied => false', () async {
      fake.permission = LocationPermission.denied;
      expect(await LocationService.alreadyGranted(), isFalse);
    });

    test('deniedForever => false', () async {
      fake.permission = LocationPermission.deniedForever;
      expect(await LocationService.alreadyGranted(), isFalse);
    });

    test('unableToDetermine => false', () async {
      fake.permission = LocationPermission.unableToDetermine;
      expect(await LocationService.alreadyGranted(), isFalse);
    });

    test('never prompts the user', () async {
      fake.permission = LocationPermission.denied;
      await LocationService.alreadyGranted();
      expect(fake.requestCalls, 0);
    });

    test('plugin error => false (does not throw)', () async {
      fake.checkError = Exception('platform failure');
      expect(await LocationService.alreadyGranted(), isFalse);
    });
  });

  // ───────────────────────── locate: permission ─────────────────────────
  group('locate - permission', () {
    test('already granted does not request permission again', () async {
      fake.current = pos(23.8103, 90.4125);
      await LocationService.locate();
      expect(fake.requestCalls, 0);
    });

    test('denied => requests; granted after request => succeeds', () async {
      fake.permission = LocationPermission.denied;
      fake.permissionAfterRequest = LocationPermission.whileInUse;
      fake.current = pos(23.8103, 90.4125);

      final r = await LocationService.locate();

      expect(fake.requestCalls, 1);
      expect(r.position, isNotNull);
      expect(r.message, isNull);
    });

    test('denied => requests; still denied => fail with manual-search hint',
            () async {
          fake.permission = LocationPermission.denied;
          fake.permissionAfterRequest = LocationPermission.denied;

          final r = await LocationService.locate();

          expect(r.position, isNull);
          expect(r.message, 'Location permission denied. You can search manually.');
          expect(r.openSettings, isNull);
          expect(fake.currentCalls, 0);
        });

    test('denied => requests; becomes deniedForever => blocked message',
            () async {
          fake.permission = LocationPermission.denied;
          fake.permissionAfterRequest = LocationPermission.deniedForever;

          final r = await LocationService.locate();

          expect(r.position, isNull);
          expect(r.message,
              'Location permission is blocked. Enable it from app settings.');
          expect(r.openSettings, isNotNull);
        });

    test('deniedForever => blocked message, no request prompt', () async {
      fake.permission = LocationPermission.deniedForever;

      final r = await LocationService.locate();

      expect(fake.requestCalls, 0);
      expect(r.position, isNull);
      expect(r.message,
          'Location permission is blocked. Enable it from app settings.');
    });

    test('deniedForever => openSettings opens app settings', () async {
      fake.permission = LocationPermission.deniedForever;

      final r = await LocationService.locate();
      await r.openSettings!();

      expect(fake.openAppSettingsCalls, 1);
      expect(fake.openLocationSettingsCalls, 0);
    });

    test('unableToDetermine => treated as denied', () async {
      fake.permission = LocationPermission.unableToDetermine;

      final r = await LocationService.locate();

      expect(r.position, isNull);
      expect(r.message, 'Location permission denied. You can search manually.');
    });

    test('always permission is accepted', () async {
      fake.permission = LocationPermission.always;
      fake.current = pos(1, 2);

      final r = await LocationService.locate();

      expect(r.position, const LatLng(1, 2));
    });
  });

  // ───────────────────────── locate: GPS service ─────────────────────────
  group('locate - GPS service', () {
    test('GPS off => fail with turn-on message', () async {
      fake.serviceEnabled = false;

      final r = await LocationService.locate();

      expect(r.position, isNull);
      expect(r.message, 'Location is turned off. Turn on GPS and try again.');
      expect(r.openSettings, isNotNull);
      expect(fake.currentCalls, 0);
    });

    test('GPS off => openSettings opens location settings', () async {
      fake.serviceEnabled = false;

      final r = await LocationService.locate();
      await r.openSettings!();

      expect(fake.openLocationSettingsCalls, 1);
      expect(fake.openAppSettingsCalls, 0);
    });

    test('permission is checked before GPS state', () async {
      fake.permission = LocationPermission.denied;
      fake.permissionAfterRequest = LocationPermission.denied;
      fake.serviceEnabled = false;

      final r = await LocationService.locate();

      expect(r.message, 'Location permission denied. You can search manually.');
    });
  });

  // ───────────────────────── locate: position ─────────────────────────
  group('locate - position', () {
    test('returns current position as LatLng', () async {
      fake.current = pos(23.8103, 90.4125);

      final r = await LocationService.locate();

      expect(r.position, const LatLng(23.8103, 90.4125));
      expect(r.message, isNull);
      expect(r.openSettings, isNull);
      expect(fake.lastKnownCalls, 0);
    });

    test('latitude and longitude are not swapped', () async {
      fake.current = pos(-33.8688, 151.2093);

      final r = await LocationService.locate();

      expect(r.position!.latitude, -33.8688);
      expect(r.position!.longitude, 151.2093);
    });

    test('current position fails => falls back to last known', () async {
      fake.currentError = Exception('timeout');
      fake.lastKnown = pos(10, 20);

      final r = await LocationService.locate();

      expect(r.position, const LatLng(10, 20));
      expect(fake.lastKnownCalls, 1);
    });

    test('timeout exception => falls back to last known', () async {
      fake.currentError = TimeoutException_();
      fake.lastKnown = pos(5, 6);

      final r = await LocationService.locate();

      expect(r.position, const LatLng(5, 6));
    });

    test('current fails and no last known => fail message', () async {
      fake.currentError = Exception('timeout');
      fake.lastKnown = null;

      final r = await LocationService.locate();

      expect(r.position, isNull);
      expect(r.message,
          'Could not get your location. Try again or search manually.');
      expect(r.openSettings, isNull);
    });
  });

  // ───────────────────────── locate: never throws ─────────────────────────
  group('locate - never throws', () {
    test('unexpected platform error => "Location error: ..." result',
            () async {
          fake.checkError = Exception('kaboom');

          final r = await LocationService.locate();

          expect(r.position, isNull);
          expect(r.message, startsWith('Location error:'));
          expect(r.message, contains('kaboom'));
        });

    test('always returns exactly one of position or message', () async {
      final scenarios = <void Function()>[
            () => fake.current = pos(1, 2),
            () => fake.permission = LocationPermission.deniedForever,
            () => fake.serviceEnabled = false,
            () {
          fake.currentError = Exception('x');
          fake.lastKnown = null;
        },
            () => fake.checkError = Exception('x'),
      ];

      for (final setup in scenarios) {
        fake = FakeGeolocator();
        GeolocatorPlatform.instance = fake;
        setup();
        final r = await LocationService.locate();
        expect((r.position == null) != (r.message == null), isTrue);
      }
    });
  });
}

class TimeoutException_ implements Exception {
  @override
  String toString() => 'TimeoutException';
}