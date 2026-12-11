// File: lib/screens/create_mess/steps/location_step.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../../core/messlife_colors.dart';
import '../create_mess_form.dart';
import '../widgets/form_parts.dart';

const _dhaka = LatLng(23.8103, 90.4125);
const _userAgent = 'MessLifeBD/1.0 (com.messlife.bd)'; // Nominatim policy

/// Step 2: choose the mess location on the map (OpenStreetMap + Nominatim).
///
/// 1. Pick view (full height, NOT inside a scroll view, so pan / pinch-zoom /
///    double-tap zoom all work): the pin stays fixed in the middle, the user
///    moves the map under it; a card fixed on the map shows the live address.
///    "Confirm pin here" locks it.
/// 2. Locked view: a small map with the marker fixed on the chosen point, the
///    Area and Full address boxes already filled from the map (editable), and
///    the exact / area-only choice. "Change pin" goes back to the pick view.
class LocationStep extends StatefulWidget {
  const LocationStep({super.key, required this.form, required this.showErrors});

  final CreateMessForm form;
  final bool showErrors;

  @override
  State<LocationStep> createState() => _LocationStepState();
}

class _LocationStepState extends State<LocationStep> {
  final _map = MapController();
  final _searchCtrl = TextEditingController();
  Timer? _geoTimer;

  late LatLng _center;
  String? _liveAddress;
  String? _liveArea;
  bool _resolving = false;
  bool _searching = false;
  bool _locating = false;
  List<_Place> _results = const [];

  CreateMessForm get _f => widget.form;
  bool get _locked => _f.pinLocked && _f.lat != null;

  @override
  void initState() {
    super.initState();
    _center = _f.lat != null ? LatLng(_f.lat!, _f.lng!) : _dhaka;
  }

  @override
  void dispose() {
    _geoTimer?.cancel();
    _searchCtrl.dispose();
    _map.dispose();
    super.dispose();
  }

  void _snack(String t) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t)));
  }

  // ── map events ──

  void _onMove(MapCamera cam, bool byGesture) {
    _center = cam.center;
    if (_locked) return;
    _geoTimer?.cancel();
    _geoTimer = Timer(const Duration(milliseconds: 700), _resolve);
    // Refresh the live coordinates after this frame (never during build).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_locked) setState(() => _resolving = true);
    });
  }

  Future<void> _resolve() async {
    final p = _center;
    final r = await _reverse(p);
    if (!mounted || _locked || p != _center) return;
    setState(() {
      _liveAddress = r?.address;
      _liveArea = r?.area;
      _resolving = false;
    });
  }

  Future<void> _confirm() async {
    _geoTimer?.cancel();
    var address = _liveAddress;
    var area = _liveArea;
    // The user may confirm before the 700 ms lookup finished: look it up now.
    if (address == null && area == null) {
      final r = await _reverse(_center);
      address = r?.address;
      area = r?.area;
    }
    if (!mounted) return;
    _f.setPin(
      latitude: _center.latitude,
      longitude: _center.longitude,
      address: address,
      area: area,
    );
  }

  // ── search / my location ──

  Future<void> _search() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 3) return;
    FocusScope.of(context).unfocus();
    setState(() => _searching = true);
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': q,
        'format': 'jsonv2',
        'limit': '4',
        'countrycodes': 'bd',
        'accept-language': 'en',
      });
      final res = await http
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 10));
      final list = (jsonDecode(res.body) as List)
          .map((e) => _Place(
        name: e['display_name'] as String,
        point: LatLng(double.parse(e['lat'] as String),
            double.parse(e['lon'] as String)),
      ))
          .toList();
      if (!mounted) return;
      setState(() => _results = list);
      if (list.isEmpty) _snack('No place found. Try a nearby landmark.');
    } catch (_) {
      if (mounted) _snack('Search failed. Check your internet.');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _pick(_Place p) {
    setState(() => _results = const []);
    _map.move(p.point, 17);
  }

  Future<void> _myLocation() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _snack('Turn on location services.');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _snack('Location permission is off. You can still search or move the map.');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
        const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (mounted) _map.move(LatLng(pos.latitude, pos.longitude), 17);
    } catch (_) {
      if (mounted) _snack('Could not get your location.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  // ── build ──

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: _locked ? _buildLocked() : _buildPicker(),
      ),
    );
  }

  // ---------- 1. pick view (full height, fully interactive map) ----------

  Widget _buildPicker() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        children: [
          MessFormCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const MessCardTitle(
                    icon: Icons.location_on_outlined,
                    text: 'Where is your mess?'),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration:
                  messFieldDecoration('Search area or landmark').copyWith(
                    suffixIcon: _searching
                        ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                        : IconButton(
                      icon: const Icon(Icons.search_rounded),
                      onPressed: _search,
                    ),
                  ),
                ),
                for (final r in _results)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.place_outlined,
                        color: MessLifeColors.primary),
                    title: Text(r.name,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () => _pick(r),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom: _f.lat != null ? 17 : 13,
                      minZoom: 5,
                      maxZoom: 19,
                      onPositionChanged: _onMove,
                      interactionOptions: InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                    ),
                    children: [
                      _tiles(),
                      _attribution(),
                    ],
                  ),
                  // The pin stays fixed in the middle; the map moves under it.
                  const IgnorePointer(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 48),
                        child: Icon(Icons.location_on,
                            size: 48, color: MessLifeColors.primary),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      elevation: 3,
                      child: IconButton(
                        onPressed: _locating ? null : _myLocation,
                        icon: _locating
                            ? const SizedBox(
                          width: 18,
                          height: 18,
                          child:
                          CircularProgressIndicator(strokeWidth: 2),
                        )
                            : const Icon(Icons.my_location_rounded,
                            color: MessLifeColors.primary),
                      ),
                    ),
                  ),
                  if (widget.showErrors && _f.pinError != null)
                    Positioned(
                      top: 10,
                      left: 10,
                      right: 64,
                      child: Material(
                        color: MessLifeColors.error,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 7),
                          child: Text(
                            _f.pinError!,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  // Info of the pin, fixed on the map.
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 22,
                    child: _PinInfoCard(
                      resolving: _resolving,
                      area: _liveArea,
                      address: _liveAddress,
                      point: _center,
                      onConfirm: _confirm,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- 2. locked view: small fixed map + the filled boxes ----------

  Widget _buildLocked() {
    final p = LatLng(_f.lat!, _f.lng!);
    final area = _f.pinArea;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        MessFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MessCardTitle(
                  icon: Icons.lock_rounded, text: 'Pin location fixed'),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 190,
                  child: IgnorePointer(
                    // Fixed: this map is only a preview of the confirmed pin.
                    child: FlutterMap(
                      key: ValueKey('${p.latitude},${p.longitude}'),
                      options: MapOptions(
                        initialCenter: p,
                        initialZoom: 17,
                        interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none),
                      ),
                      children: [
                        _tiles(),
                        MarkerLayer(markers: [
                          Marker(
                            point: p,
                            width: 48,
                            height: 96,
                            child: const Align(
                              alignment: Alignment.topCenter,
                              child: Icon(Icons.location_on,
                                  size: 48, color: MessLifeColors.primary),
                            ),
                          ),
                        ]),
                        _attribution(),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (area != null && area.isNotEmpty)
                              ? area
                              : 'Selected point',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: MessLifeColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${p.latitude.toStringAsFixed(5)}, '
                              '${p.longitude.toStringAsFixed(5)}',
                          style: const TextStyle(
                              fontSize: 11.5,
                              color: MessLifeColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      _center = p;
                      _f.unlockPin();
                    },
                    icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
                    label: const Text('Change pin'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        MessFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MessCardTitle(
                  icon: Icons.home_work_outlined, text: 'Area and address'),
              const SizedBox(height: 4),
              const Text(
                'Filled from the map. Edit anything that is not right.',
                style: TextStyle(
                    fontSize: 12, color: MessLifeColors.textSecondary),
              ),
              const SizedBox(height: 14),
              const MessFieldLabel('AREA'),
              TextField(
                controller: _f.areaCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 60,
                onChanged: (_) => _f.touch(),
                decoration: messFieldDecoration('e.g. Mirpur-10, Dhaka'),
              ),
              const SizedBox(height: 12),
              const MessFieldLabel('FULL ADDRESS'),
              TextField(
                controller: _f.addressCtrl,
                minLines: 3,
                maxLines: 4,
                maxLength: 160,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => _f.touch(),
                decoration: messFieldDecoration(
                    'House, road, floor and a nearby landmark'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        MessFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MessCardTitle(
                  icon: Icons.visibility_outlined,
                  text: 'Who sees the exact pin?'),
              const SizedBox(height: 4),
              const Text(
                'Area only shows a rounded location (about 1 km) to people '
                    'outside your mess.',
                style: TextStyle(
                    fontSize: 12, color: MessLifeColors.textSecondary),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'exact', label: Text('Exact')),
                    ButtonSegment(
                        value: 'area_only', label: Text('Area only')),
                  ],
                  selected: {_f.locationPrivacy},
                  onSelectionChanged: (s) => _f.setLocationPrivacy(s.first),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  TileLayer _tiles() => TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.messlife.bd',
  );

  Widget _attribution() => const RichAttributionWidget(
    alignment: AttributionAlignment.bottomLeft,
    attributions: [
      TextSourceAttribution('OpenStreetMap contributors'),
    ],
  );
}

class _PinInfoCard extends StatelessWidget {
  const _PinInfoCard({
    required this.resolving,
    required this.area,
    required this.address,
    required this.point,
    required this.onConfirm,
  });

  final bool resolving;
  final String? area;
  final String? address;
  final LatLng point;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final title = (area != null && area!.isNotEmpty)
        ? area!
        : (resolving ? 'Finding address…' : 'Selected point');
    return Material(
      color: Colors.white,
      elevation: 4,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.push_pin_outlined,
                    size: 18, color: MessLifeColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: MessLifeColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (address != null && address!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                address!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12, color: MessLifeColors.textSecondary),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              '${point.latitude.toStringAsFixed(5)}, '
                  '${point.longitude.toStringAsFixed(5)}',
              style: const TextStyle(
                  fontSize: 11.5, color: MessLifeColors.textSecondary),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onConfirm,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Confirm pin here'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Nominatim helpers ──

class _Place {
  const _Place({required this.name, required this.point});
  final String name;
  final LatLng point;
}

class _Reverse {
  const _Reverse({this.address, this.area});
  final String? address;
  final String? area;
}

Future<_Reverse?> _reverse(LatLng p) async {
  try {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'lat': p.latitude.toString(),
      'lon': p.longitude.toString(),
      'format': 'jsonv2',
      'zoom': '18',
      'accept-language': 'en',
    });
    final res = await http
        .get(uri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 8));
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final a = (j['address'] as Map<String, dynamic>?) ?? const {};
    String? pick(List<String> keys) {
      for (final k in keys) {
        final v = a[k];
        if (v is String && v.isNotEmpty) return v;
      }
      return null;
    }

    final area =
    pick(['suburb', 'neighbourhood', 'quarter', 'city_district', 'village']);
    final city = pick(['city', 'town', 'state_district']);
    return _Reverse(
      address: j['display_name'] as String?,
      area: area == null ? city : (city == null ? area : '$area, $city'),
    );
  } catch (_) {
    return null;
  }
}