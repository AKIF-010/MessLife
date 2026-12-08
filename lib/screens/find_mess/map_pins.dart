import 'package:flutter/material.dart';

import '../../models/mess.dart';
import 'fm_theme.dart';

class MessPin extends StatelessWidget {
  const MessPin({super.key, required this.mess, required this.selected});
  final Mess mess;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = mess.isToLet ? FM.neon : FM.full;
    return AnimatedScale(
      scale: selected ? 1.2 : 1,
      duration: const Duration(milliseconds: 180),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: FM.deep,
          border: Border.all(color: c, width: selected ? 3.5 : 2.5),
          boxShadow: [BoxShadow(color: c.withAlpha(110), blurRadius: 12)],
        ),
        child: Icon(Icons.home_rounded, color: c, size: 22),
      ),
    );
  }
}

/// "You are here" dot.
class UserDot extends StatelessWidget {
  const UserDot({super.key});
  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(
              shape: BoxShape.circle, color: Color(0x3319E68C)),
        ),
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: FM.neon,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Color(0x8819E68C), blurRadius: 10)],
          ),
        ),
      ],
    );
  }
}

/// Marker for the area / university picked in manual search.
class PlacePin extends StatelessWidget {
  const PlacePin({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: FM.neon,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x8819E68C), blurRadius: 14)],
      ),
      child: const Icon(Icons.place_rounded, color: FM.deep, size: 22),
    );
  }
}