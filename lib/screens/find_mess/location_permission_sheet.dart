// File: lib/screens/find_mess/location_permission_sheet.dart
import 'package:flutter/material.dart';

import 'fm_theme.dart';

class LocationPermissionSheet extends StatelessWidget {
  const LocationPermissionSheet({
    super.key,
    required this.onAllow,
    required this.onManual,
    required this.onNotNow,
    this.loading = false,
  });

  final VoidCallback onAllow;
  final VoidCallback onManual;
  final VoidCallback onNotNow;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => FractionalTranslation(
        translation: Offset(0, t),
        child: child,
      ),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: FM.gradient,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: EdgeInsets.fromLTRB(
            24, 12, 24, 16 + MediaQuery.of(context).padding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.white24, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 26),
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, color: FM.neon.withAlpha(18)),
                ),
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withAlpha(20),
                    border: Border.all(color: FM.stroke),
                  ),
                  child: const Icon(Icons.location_on_outlined,
                      color: FM.neon, size: 34),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Find your next mess.',
              style: TextStyle(
                  color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Allow location access to discover messes near you, sorted by distance.',
              textAlign: TextAlign.center,
              style: TextStyle(color: FM.sub, fontSize: 13, height: 1.45),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: loading ? null : onAllow,
                style: ElevatedButton.styleFrom(
                  backgroundColor: FM.neon,
                  foregroundColor: FM.deep,
                  disabledBackgroundColor: FM.neon.withAlpha(150),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15),
                ),
                icon: loading
                    ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: FM.deep))
                    : const Icon(Icons.my_location_rounded, size: 20),
                label: Text(loading ? 'Locating…' : 'Allow Location Access'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: loading ? null : onManual,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: FM.glass,
                  side: const BorderSide(color: FM.stroke),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 14),
                ),
                child: const Text('Search Manually Instead'),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: loading ? null : onNotNow,
              child: const Text('Not now',
                  style: TextStyle(color: FM.sub, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }
}