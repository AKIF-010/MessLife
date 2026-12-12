// File: lib/screens/dashboard_screen/rings.dart
import 'package:flutter/material.dart';

class _RingsPainter extends CustomPainter {
  const _RingsPainter(this.alignment);
  final Alignment alignment;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x0FFFFFFF);
    final center = alignment.alongSize(size);
    for (var i = 1; i <= 8; i++) {
      canvas.drawCircle(center, 34.0 * i, paint);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.alignment != alignment;
}

/// Draws faint concentric rings behind [child]. Put it inside a clipped,
/// gradient container.
class RingsOverlay extends StatelessWidget {
  const RingsOverlay({
    required this.child,
    this.alignment = const Alignment(0.9, -0.2),
    super.key,
  });

  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _RingsPainter(alignment)),
          ),
        ),
        child,
      ],
    );
  }
}
