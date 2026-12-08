// File: lib/models/mess.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

/// A mess listing stored in Firestore: collection `messes`.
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
  final bool isToLet; // status == 'to_let'  (otherwise 'full')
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
      if (m['isPublished'] == false) return null;
      return Mess(
        id: d.id,
        name: (m['name'] ?? 'Unnamed mess').toString(),
        area: (m['area'] ?? '').toString(),
        position: LatLng(
          (m['lat'] as num).toDouble(),
          (m['lng'] as num).toDouble(),
        ),
        rent: (m['rent'] as num?)?.toInt() ?? 0,
        isToLet: (m['status'] ?? 'to_let') == 'to_let',
        rating: (m['rating'] as num?)?.toDouble() ?? 0,
        ratingCount: (m['ratingCount'] as num?)?.toInt() ?? 0,
        vacantSeats: (m['vacantSeats'] as num?)?.toInt() ?? 0,
        photoUrl: m['photoUrl'] as String?,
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