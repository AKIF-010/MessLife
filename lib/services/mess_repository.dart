// File: lib/services/mess_repository.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/mess.dart';

class MessRepository {
  MessRepository._();
  static final instance = MessRepository._();

  // Public listings. `messes` itself is readable by members only.
  final _col = FirebaseFirestore.instance.collection('mess_public');
  static const _distance = Distance();

  /// Messes within [radiusKm] of [center], nearest first.
  /// Distance is filtered on the device (fine while there are few messes).
  Future<List<Mess>> nearby(LatLng center, {double radiusKm = 3}) async {
    try {
      // Both filters are required by the security rules.
      final snap = await _col
          .where('is_hidden', isEqualTo: false)
          .where('status', isEqualTo: 'active')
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
      debugPrint('mess_public: ${snap.docs.length} read, ${result.length} nearby');
      return result;
    } catch (e) {
      debugPrint('mess_public query failed: $e');
      rethrow;
    }
  }
}