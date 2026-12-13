// File: lib/services/location_service.dart
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationResult {
  LocationResult.ok(this.position)
      : message = null,
        openSettings = null;
  LocationResult.fail(this.message, {this.openSettings}) : position = null;

  final LatLng? position;
  final String? message;
  final Future<bool> Function()? openSettings;
}

class LocationService {
  LocationService._();

  static bool _granted(LocationPermission p) =>
      p == LocationPermission.whileInUse || p == LocationPermission.always;

  static Future<bool> alreadyGranted() async {
    try {
      return _granted(await Geolocator.checkPermission()) &&
          await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  /// Never throws, so the "Locating…" spinner always stops.
  static Future<LocationResult> locate() async {
    try {
      // 1. Ask for the app permission if it isn't given yet.
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.deniedForever) {
        return LocationResult.fail(
          'Location permission is blocked. Enable it from app settings.',
          openSettings: Geolocator.openAppSettings,
        );
      }
      if (!_granted(p)) {
        return LocationResult.fail(
            'Location permission denied. You can search manually.');
      }

      // 2. Check that GPS is on.
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationResult.fail(
          'Location is turned off. Turn on GPS and try again.',
          openSettings: Geolocator.openLocationSettings,
        );
      }

      // 3. Read the position, falling back to the last known one.
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) {
        return LocationResult.fail(
            'Could not get your location. Try again or search manually.');
      }
      return LocationResult.ok(LatLng(pos.latitude, pos.longitude));
    } catch (e) {
      return LocationResult.fail('Location error: $e');
    }
  }
}