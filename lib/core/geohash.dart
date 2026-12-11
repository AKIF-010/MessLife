// File: lib/core/geohash.dart
// Minimal geohash encoder for messes.position.geohash (plan 3.2).
// Precision 9 ~ 5 m. mess_public with location_privacy = area_only should
// use precision 6 (~1.2 km): encodeGeohash(lat, lng, precision: 6).
const _base32 = '0123456789bcdefghjkmnpqrstuvwxyz';

String encodeGeohash(double lat, double lng, {int precision = 9}) {
  final latR = <double>[-90.0, 90.0];
  final lngR = <double>[-180.0, 180.0];
  final out = StringBuffer();
  var evenBit = true;
  var bit = 0;
  var ch = 0;
  while (out.length < precision) {
    final r = evenBit ? lngR : latR;
    final v = evenBit ? lng : lat;
    final mid = (r[0] + r[1]) / 2;
    if (v >= mid) {
      ch = (ch << 1) | 1;
      r[0] = mid;
    } else {
      ch = ch << 1;
      r[1] = mid;
    }
    evenBit = !evenBit;
    if (++bit == 5) {
      out.write(_base32[ch]);
      bit = 0;
      ch = 0;
    }
  }
  return out.toString();
}