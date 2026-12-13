// File: lib/screens/find_mess/find_mess_screen.dart
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/mess.dart';
import '../../services/location_service.dart';
import '../../services/mess_repository.dart';
import 'area_search_screen.dart';
import 'fm_theme.dart';
import 'location_permission_sheet.dart';
import 'map_pins.dart';
import 'mess_details_screen.dart';
import 'mess_results_sheet.dart';

enum _Mode { prompt, general, place, located }

/// Find Mess: map with mess pins. The permission popup shows only the first
/// time, and only if location permission isn't already given.
class FindMessScreen extends StatefulWidget {
  const FindMessScreen({super.key});
  @override
  State<FindMessScreen> createState() => _FindMessScreenState();
}

class _FindMessScreenState extends State<FindMessScreen> {
  static const _dhaka = LatLng(23.8103, 90.4125);
  static const _radiusKm = 3.0;
  static const _allPinsKm = 600.0; // covers all of Bangladesh
  static const _askedKey = 'find_mess_location_asked';

  final _map = MapController();
  final _extent = ValueNotifier<double>(0.40);

  _Mode _mode = _Mode.general;
  bool _locating = false;
  bool _loading = false;
  bool _failed = false;
  bool _showSearchHere = false;

  LatLng? _user;
  Place? _place;
  LatLng? _searchCenter; // non-null => results sheet is visible
  LatLng _viewCenter = _dhaka;
  String _title = 'Mess Near You';
  String _subtitle = '';
  List<Mess> _messes = [];
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _loadAllPins();
    _maybeShowPrompt();
  }

  @override
  void dispose() {
    _extent.dispose();
    _map.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- actions

  Future<void> _maybeShowPrompt() async {
    try {
      final p = await Geolocator.checkPermission();
      if (p == LocationPermission.whileInUse ||
          p == LocationPermission.always) {
        return; // already given: no popup
      }
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_askedKey) ?? false) return; // asked before
      await prefs.setBool(_askedKey, true);
      if (mounted && _searchCenter == null) {
        setState(() => _mode = _Mode.prompt);
      }
    } catch (_) {
      // Stay on the map; the location button can still ask.
    }
  }

  /// Pins shown as soon as the map opens, before any search.
  Future<void> _loadAllPins() async {
    try {
      final list = await MessRepository.instance
          .nearby(_dhaka, radiusKm: _allPinsKm);
      if (!mounted || _searchCenter != null) return;
      setState(() => _messes = list);
    } catch (_) {
      if (mounted) _snack('Could not load messes', null);
    }
  }

  Future<void> _allow() async {
    if (_locating) return;
    setState(() => _locating = true);
    final r = await LocationService.locate();
    if (!mounted) return;

    final pos = r.position;
    if (pos == null) {
      setState(() {
        _locating = false;
        if (_mode == _Mode.prompt) _mode = _Mode.general;
      });
      _snack(r.message ?? 'Could not get location', r.openSettings);
      return;
    }
    setState(() {
      _locating = false;
      _user = pos;
      _place = null;
      _mode = _Mode.located;
      _showSearchHere = false;
    });
    _focus(pos, 15);
    _load(pos, title: 'Mess Near You', subtitle: 'Near your location');
  }

  Future<void> _openSearch() async {
    final p = await Navigator.of(context).push<Place>(
      MaterialPageRoute(builder: (_) => const AreaSearchScreen()),
    );
    if (p == null || !mounted) return;
    setState(() {
      _place = p;
      _mode = _Mode.place;
      _showSearchHere = false;
    });
    _focus(p.position, 15);
    _load(p.position, title: 'Mess near ${p.name}', subtitle: p.subtitle);
  }

  void _notNow() => setState(() => _mode = _Mode.general);

  void _searchThisArea() {
    setState(() {
      _showSearchHere = false;
      if (_mode == _Mode.general) _mode = _Mode.place;
    });
    _load(_viewCenter, title: 'Mess in this area', subtitle: 'Map area');
  }

  Future<void> _load(LatLng center,
      {required String title, required String subtitle}) async {
    setState(() {
      _searchCenter = center;
      _title = title;
      _subtitle = subtitle;
      _loading = true;
      _failed = false;
      _selectedId = null;
    });
    try {
      final list = await MessRepository.instance
          .nearby(center, radiusKm: _radiusKm);
      if (!mounted || _searchCenter != center) return;
      setState(() {
        _messes = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messes = [];
        _loading = false;
        _failed = true;
      });
    }
  }

  void _retry() {
    final c = _searchCenter;
    if (c != null) _load(c, title: _title, subtitle: _subtitle);
  }

  void _selectMess(Mess m) {
    setState(() => _selectedId = m.id);
    _focus(m.position, 16);
  }

  void _openMess(Mess m) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => MessDetailsScreen(
        messId: m.id,
        distance: _user == null ? null : const Distance()(_user!, m.position),
      ),
    ));
  }

  /// The round button: always gets a fresh location.
  void _myLocationButton() => _allow();

  /// Moves the map so [p] shows in the visible area ABOVE the results sheet.
  void _focus(LatLng p, double zoom) {
    final sheetOpen = _mode != _Mode.general;
    final h = MediaQuery.of(context).size.height;
    final degPerPx =
        360 / (256 * math.pow(2, zoom)) * math.cos(p.latitudeInRad);
    final shift = sheetOpen ? h * 0.19 * degPerPx : 0.0;
    _map.move(LatLng(p.latitude - shift, p.longitude), zoom);
  }

  void _snack(String msg, Future<bool> Function()? settings) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: FM.deep,
        action: settings == null
            ? null
            : SnackBarAction(
            label: 'Settings', textColor: FM.neon, onPressed: settings),
      ));
  }

  // ------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final top = MediaQuery.of(context).padding.top;
    final sheetVisible = _mode != _Mode.prompt && _searchCenter != null;
    final prompt = _mode == _Mode.prompt;

    return Scaffold(
      backgroundColor: FM.deep,
      body: Stack(
        children: [
          IgnorePointer(ignoring: prompt, child: _buildMap()),

          // search bar + legend
          Positioned(
            top: top + 10,
            left: 16,
            right: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _searchBar(),
                const SizedBox(height: 10),
                Row(children: const [
                  _LegendChip('To-Let', FM.neon),
                  SizedBox(width: 8),
                  _LegendChip('Full', FM.full),
                ]),
              ],
            ),
          ),

          if (!prompt && _showSearchHere)
            Positioned(
              top: top + 118,
              left: 0,
              right: 0,
              child: Center(
                child: ElevatedButton.icon(
                  onPressed: _searchThisArea,
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: const Text('Search this area'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: FM.neon,
                    foregroundColor: FM.deep,
                    elevation: 4,
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
              ),
            ),

          // my-location button + attribution (rides above the sheet)
          if (!prompt)
            ValueListenableBuilder<double>(
              valueListenable: _extent,
              builder: (context, e, _) => Positioned(
                left: 16,
                right: 16,
                bottom: (sheetVisible
                    ? h * e
                    : MediaQuery.of(context).padding.bottom) +
                    14,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Expanded(
                      child: Text('© OpenStreetMap contributors',
                          style: TextStyle(
                              fontSize: 9.5,
                              color: Colors.black54,
                              backgroundColor: Color(0x99FFFFFF))),
                    ),
                    Material(
                      color: FM.deep,
                      elevation: 6,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: _locating ? null : _myLocationButton,
                        child: SizedBox(
                          width: 50,
                          height: 50,
                          child: _locating
                              ? const Padding(
                              padding: EdgeInsets.all(15),
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.4, color: FM.neon))
                              : const Icon(Icons.my_location_rounded,
                              color: FM.neon),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (sheetVisible)
            Positioned.fill(
              child: MessResultsSheet(
                messes: _messes,
                title: _title,
                subtitle: _subtitle,
                loading: _loading,
                failed: _failed,
                selectedId: _selectedId,
                extent: _extent,
                onSelect: _selectMess,
                onOpen: _openMess,
                onRetry: _retry,
              ),
            ),

          // permission popup over a dimmed + blurred map
          if (prompt) ...[
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
                child: Container(color: const Color(0x80051D26)),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: LocationPermissionSheet(
                loading: _locating,
                onAllow: _allow,
                onManual: _openSearch,
                onNotNow: _notNow,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: const Color(0xEB0A2E3B),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 14)],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _openSearch,
              child: const Align(
                alignment: Alignment.centerLeft,
                child: Text('Search area, mess, university…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: FM.sub, fontSize: 14)),
              ),
            ),
          ),
          IconButton(
            onPressed: _openSearch,
            icon: const Icon(Icons.search_rounded, color: FM.neon),
          ),
        ],
      ),
    );
  }

  Widget _buildMap() {
    final center = _searchCenter;
    final showRadius = center != null && _mode != _Mode.general;

    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: _dhaka,
        initialZoom: 11.5,
        minZoom: 5,
        maxZoom: 18,
        onPositionChanged: (camera, hasGesture) {
          _viewCenter = camera.center;
          if (hasGesture && _mode != _Mode.prompt && !_showSearchHere) {
            setState(() => _showSearchHere = true);
          }
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.messlife.bd', // <- use your applicationId
        ),
        if (showRadius)
          CircleLayer(circles: [
            CircleMarker(
              point: center,
              radius: _radiusKm * 1000,
              useRadiusInMeter: true,
              color: FM.neonFaint,
              borderColor: FM.neonLine,
              borderStrokeWidth: 1.5,
            ),
          ]),
        MarkerLayer(markers: [
          if (_place != null)
            Marker(
              point: _place!.position,
              width: 40,
              height: 40,
              child: const PlacePin(),
            ),
          if (_user != null)
            Marker(
              point: _user!,
              width: 56,
              height: 56,
              child: const UserDot(),
            ),
          for (final m in _messes)
            Marker(
              point: m.position,
              width: 44,
              height: 44,
              child: GestureDetector(
                onTap: () => _openMess(m),
                child: MessPin(mess: m, selected: m.id == _selectedId),
              ),
            ),
        ]),
      ],
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip(this.label, this.color);
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xEB0A2E3B),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(label,
          style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700)),
    ]),
  );
}