// File: lib/screens/find_mess/area_search_screen.dart
import 'package:flutter/material.dart';

import '../../data/bd_places.dart';
import '../../models/mess.dart';
import 'fm_theme.dart';

/// Pops with the chosen [Place].
class AreaSearchScreen extends StatefulWidget {
  const AreaSearchScreen({super.key});
  @override
  State<AreaSearchScreen> createState() => _AreaSearchScreenState();
}

class _AreaSearchScreenState extends State<AreaSearchScreen> {
  String _q = '';

  List<Place> _filter(List<Place> src) {
    if (_q.isEmpty) return src;
    return src
        .where((p) =>
    p.name.toLowerCase().contains(_q) ||
        p.subtitle.toLowerCase().contains(_q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final areas = _filter(BdPlaces.areas);
    final unis = _filter(BdPlaces.universities);

    return Scaffold(
      backgroundColor: FM.deep,
      body: Container(
        decoration: const BoxDecoration(gradient: FM.gradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Material(
                  color: FM.glass,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(context).pop(),
                    child: const SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(Icons.arrow_back_rounded,
                          color: Colors.white, size: 20),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Text('Find your next mess.',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text(
                  'Search for an area or landmark to discover available messes nearby.',
                  style: TextStyle(color: FM.mint, fontSize: 13, height: 1.45),
                ),
                const SizedBox(height: 18),
                TextField(
                  onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  cursorColor: FM.neon,
                  decoration: InputDecoration(
                    hintText: 'Search Mirpur 10, Dhanmondi, Uttara…',
                    hintStyle: const TextStyle(color: FM.sub, fontSize: 13),
                    prefixIcon:
                    const Icon(Icons.search_rounded, color: FM.sub),
                    filled: true,
                    fillColor: FM.glass,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: FM.stroke),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: FM.neon, width: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: (areas.isEmpty && unis.isEmpty)
                      ? const Center(
                      child: Text('No match. Try a nearby area name.',
                          style: TextStyle(color: FM.sub)))
                      : ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      if (areas.isNotEmpty) ...[
                        const _Header('POPULAR AREAS IN DHAKA'),
                        ...areas.map(_tile),
                      ],
                      if (unis.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        const _Header('NEAR UNIVERSITIES & INSTITUTIONS'),
                        ...unis.map(_tile),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(Place p) {
    final isUni = p.kind == PlaceKind.university;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: FM.glass,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).pop(p),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: FM.stroke),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isUni ? Colors.white12 : FM.neon.withAlpha(36),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isUni ? Icons.school_outlined : Icons.location_on_outlined,
                    color: isUni ? FM.mint : FM.neon,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(p.subtitle,
                          style:
                          const TextStyle(color: FM.sub, fontSize: 11.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 2),
    child: Text(text,
        style: const TextStyle(
            color: FM.sub,
            fontSize: 10.5,
            letterSpacing: 1,
            fontWeight: FontWeight.w800)),
  );
}