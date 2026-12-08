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

  static Future<bool> alreadyGranted() async {
    final p = await Geolocator.checkPermission();
    return (p == LocationPermission.whileInUse ||
        p == LocationPermission.always) &&
        await Geolocator.isLocationServiceEnabled();
  }

  static Future<LocationResult> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationResult.fail(
        'Location services are turned off. Turn on GPS or search manually.',
        openSettings: Geolocator.openLocationSettings,
      );
    }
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
    if (p == LocationPermission.denied) {
      return LocationResult.fail('Location permission denied. You can search manually.');
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return LocationResult.ok(LatLng(pos.latitude, pos.longitude));
    } catch (_) {
      return LocationResult.fail('Could not get your location. Try again or search manually.');
    }
  }
}