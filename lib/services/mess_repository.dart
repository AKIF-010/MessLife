// File: lib/services/mess_repository.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../models/mess.dart';

class MessRepository {
  MessRepository._();
  static final instance = MessRepository._();

  final _col = FirebaseFirestore.instance.collection('messes');
  static const _distance = Distance();

  /// Messes within [radiusKm] of [center], nearest first.
  /// Uses ONE range field (`lat`) so no composite index is needed;
  /// longitude + exact distance are filtered on the device.
  Future<List<Mess>> nearby(LatLng center, {double radiusKm = 3}) async {
    final dLat = radiusKm / 111.0;
    final snap = await _col
        .where('lat', isGreaterThanOrEqualTo: center.latitude - dLat)
        .where('lat', isLessThanOrEqualTo: center.latitude + dLat)
        .limit(200)
        .get();

    final result = <Mess>[];
    for (final doc in snap.docs) {
      final m = Mess.tryFromDoc(doc);
      if (m == null) continue;
      m.distanceM = _distance(center, m.position);
      if (m.distanceM <= radiusKm * 1000) result.add(m);
    }
    result.sort((a, b) => a.distanceM.compareTo(b.distanceM));
    return result;
  }
}