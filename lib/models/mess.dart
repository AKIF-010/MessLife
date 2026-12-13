// File: lib/models/mess.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

/// A public mess listing: collection `mess_public`.
class Mess {
  Mess({
    required this.id,
    required this.name,
    required this.area,
    required this.position,
    required this.rent,
    required this.isToLet,
    this.rating = 0,
    this.ratingCount = 0,
    this.vacantSeats = 0,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String area;
  final LatLng position;
  final int rent;
  final bool isToLet;
  final double rating;
  final int ratingCount;
  final int vacantSeats;
  final String? photoUrl;

  /// Filled by the repository (distance from the search centre).
  double distanceM = 0;

  String get distanceLabel => distanceM < 1000
      ? '${distanceM.round()} m'
      : '${(distanceM / 1000).toStringAsFixed(1)} km';

  static Mess? tryFromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    try {
      final m = d.data();
      final dynamic gp = (m['position'] as Map)['geopoint'];
      final position = gp is GeoPoint
          ? LatLng(gp.latitude, gp.longitude)
          : LatLng(
        (gp['latitude'] as num).toDouble(),
        (gp['longitude'] as num).toDouble(),
      );
      final images = m['mess_images'] as List?;
      return Mess(
        id: d.id,
        name: (m['mess_name'] ?? 'Unnamed mess').toString(),
        area: (m['area_name'] ?? '').toString(),
        position: position,
        rent: ((m['min_rent'] ?? m['default_rent']) as num?)?.toInt() ?? 0,
        isToLet: m['is_to_let_open'] == true,
        rating: (m['average_rating'] as num?)?.toDouble() ?? 0,
        ratingCount: (m['review_count'] as num?)?.toInt() ?? 0,
        vacantSeats: (m['available_seat_count'] as num?)?.toInt() ?? 0,
        photoUrl: images == null || images.isEmpty
            ? null
            : images.first.toString(),
      );
    } catch (_) {
      return null; // skip malformed documents
    }
  }
}

enum PlaceKind { area, university }

/// A searchable area / landmark.
class Place {
  const Place(this.name, this.subtitle, this.lat, this.lng, this.kind);
  final String name;
  final String subtitle;
  final double lat;
  final double lng;
  final PlaceKind kind;
  LatLng get position => LatLng(lat, lng);
}