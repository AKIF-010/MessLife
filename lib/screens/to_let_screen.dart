// File: lib/screens/to_let_screen.dart
//
// To-Let posts are LIVE: top-level Firestore collection `to_let_posts`
// (Final Plan v2.3 section 3.2.3), filtered by this mess's id. A new mess has
// no posts, so the screen starts empty. Only the admin / managers manage posts
// (Security Rules). The post's gender comes from the mess itself
// (mess_public.gender_type), it is not chosen in the form.
//
// Every create / update / delete / publish toggle also refreshes the public
// listing summary on mess_public (has_mess_listing, has_sublet_listing,
// is_to_let_open, min_rent, max_rent) in the SAME batch (plan 3.2.ক / 23.9).
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/live_mess.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];
const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _monthYear(DateTime d) => '${_months[d.month - 1]} ${d.year}';

/// "YYYY-MM" (the format stored in to_let_posts.available_from).
String _monthKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';

DateTime _parseMonthKey(dynamic v) {
  if (v is String) {
    final p = v.split('-');
    if (p.length >= 2) {
      final y = int.tryParse(p[0]);
      final m = int.tryParse(p[1]);
      if (y != null && m != null && m >= 1 && m <= 12) return DateTime(y, m);
    }
  }
  final n = DateTime.now();
  return DateTime(n.year, n.month);
}

String _taka(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '৳$b';
}

double _n(dynamic v) => v is num ? v.toDouble() : 0.0;
String _nowIso() => DateTime.now().toUtc().toIso8601String();

const _amber = Color(0xFFB56B0A);

const _emojiFor = <String, String>{
  'Boiled': '🔥',
  'Tap': '🚰',
  'Water Filter': '💧',
  'Electric Water Filter': '⚡',
  'Line Gas': '🔥',
  'Cylinder Gas': '🛢',
  'Electric': '⚡',
};

// Default option lists (custom ones can be added in the form).
const _facilityOptions = [
  'AC', 'Fan', 'Attached Bath', 'Common Bath', 'Balcony',
  'Locker', 'Wardrobe', 'Generator', 'Parking',
];
const _kitchenOptions = ['Fridge', 'Microwave', 'Common Kitchen'];
const _waterOptions = [
  'Boiled', 'Tap', 'Water Filter', 'Electric Water Filter',
];
const _fuelOptions = ['Line Gas', 'Cylinder Gas', 'Electric'];

/// (short label, emoji, stored value) for the header filter chips.
const _filterDefs = <(String, String, String)>[
  ('Boiled', '🔥', 'Boiled'),
  ('Tap', '🚰', 'Tap'),
  ('Filter', '💧', 'Water Filter'),
  ('E-Filter', '⚡', 'Electric Water Filter'),
  ('Line Gas', '🔥', 'Line Gas'),
  ('Cylinder', '🛢', 'Cylinder Gas'),
  ('Electric', '⚡', 'Electric'),
];

// Default facilities are stored as keys ("attached_bath"); anything else the
// admin types is stored as custom text (max 10, 30 characters each).
String _keyOf(String label) => label
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
    .replaceAll(RegExp(r'^_+|_+$'), '');

final Set<String> _defaultLabels = {
  ..._facilityOptions,
  ..._kitchenOptions,
};

final Map<String, String> _knownLabels = {
  for (final l in _defaultLabels) _keyOf(l): l,
};

String _labelOf(String key) =>
    _knownLabels[key] ??
        key
            .split('_')
            .where((e) => e.isNotEmpty)
            .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');

/// Bottom-nav taps from the To-Let screens: go back to the dashboard (root)
/// and open the chosen tab on top of it.
void _goNav(BuildContext context, int index) {
  final nav = Navigator.of(context);
  nav.popUntil((r) => r.isFirst);
  if (index == 0) return;
  final Widget page = switch (index) {
    1 => const DailyScreen(),
    2 => const RequestsScreen(),
    3 => const ChatsScreen(),
    _ => const BazarScreen(),
  };
  nav.push(MaterialPageRoute(builder: (_) => page));
}

// ───────── Model ─────────

/// A vacant seat that can be posted (from messes/{id}/rooms).
class _SeatOption {
  const _SeatOption({
    required this.roomId,
    required this.roomName,
    required this.floor,
    required this.seatId,
    required this.seatLabel,
    required this.roomSeats,
    this.rent,
    this.facilityKeys = const [],
  });

  final String roomId;
  final String roomName;
  final String floor;
  final String seatId;
  final String seatLabel;
  final int roomSeats;
  final int? rent;

  /// Room-level + seat-level facility keys (plan 21.3), used to pre-select
  /// the facilities in the form.
  final List<String> facilityKeys;
}

class _Listing {
  _Listing({
    required this.id,
    required this.roomName,
    this.roomId,
    this.seatId,
    this.seat = '',
    this.floor = '',
    this.genderType = 'male',
    this.isMess = true,
    required this.availableFrom,
    this.seats = 1,
    this.rent,
    this.mealRate,
    Set<String>? facilities,
    Set<String>? kitchen,
    this.hasCook,
    Set<String>? water,
    Set<String>? fuel,
    this.description = '',
    this.photoUrls = const [],
    this.photoPublicIds = const [],
    required this.posted,
    this.publishedAt,
    this.views = 0,
    this.status = 'active',
  })  : facilities = facilities ?? <String>{},
        kitchen = kitchen ?? <String>{},
        water = water ?? <String>{},
        fuel = fuel ?? <String>{};

  /// Builds a listing from a to_let_posts document.
  factory _Listing.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const <String, dynamic>{};

    List<String> strs(dynamic v) =>
        [for (final x in (v as List? ?? const [])) '$x'];
    Set<String> parts(dynamic v) => v is String && v.trim().isNotEmpty
        ? v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toSet()
        : <String>{};

    final fac = <String>{};
    final kit = <String>{};
    for (final k in strs(m['facility_keys'])) {
      final label = _labelOf(k);
      (_kitchenOptions.contains(label) ? kit : fac).add(label);
    }
    fac.addAll(strs(m['custom_facilities']));

    final cook = m['cook_option'];
    final seatCount = _n(m['seat_count']).round();
    final rent = _n(m['rent']).round();
    final meal = _n(m['estimated_meal_cost']).round();

    return _Listing(
      id: d.id,
      roomId: m['room_id'] as String?,
      seatId: m['seat_id'] as String?,
      roomName: '${m['room_name'] ?? m['title'] ?? ''}',
      seat: '${m['seat_label'] ?? ''}',
      floor: '${m['floor'] ?? ''}',
      genderType: '${m['gender_type'] ?? 'male'}',
      isMess: m['listing_type'] != 'sublet',
      availableFrom: _parseMonthKey(m['available_from']),
      seats: seatCount < 1 ? 1 : seatCount,
      rent: rent > 0 ? rent : null,
      mealRate: meal > 0 ? meal : null,
      facilities: fac,
      kitchen: kit,
      hasCook: cook == 'has_cook'
          ? true
          : cook == 'no_cook'
          ? false
          : null,
      water: parts(m['water_option']),
      fuel: parts(m['gas_option']),
      description: '${m['description'] ?? ''}',
      photoUrls: strs(m['photo_urls']),
      photoPublicIds: strs(m['photo_public_ids']),
      posted: liveParseDate(m['posted_at']) ?? DateTime.now(),
      publishedAt: m['published_at'] as String?,
      views: _n(m['views']).round(),
      status: '${m['status'] ?? 'active'}',
    );
  }

  final String id; // document id ('' for a listing not saved yet)
  final String? roomId;
  final String? seatId;
  final String roomName;
  final String seat;
  final String floor;
  final String genderType; // male | female | mixed (copied from the mess)
  final bool isMess; // false = sublet
  final DateTime availableFrom;
  final int seats;
  final int? rent;
  final int? mealRate;
  final Set<String> facilities;
  final Set<String> kitchen;
  final bool? hasCook;
  final Set<String> water;
  final Set<String> fuel;
  final String description;
  final List<String> photoUrls;
  final List<String> photoPublicIds;
  final DateTime posted;
  final String? publishedAt;
  final int views;
  final String status; // draft | active | paused | filled | archived

  bool get active => status == 'active';
  int get photos => photoUrls.length;

  String get seatText {
    final s = seat.trim();
    if (s.isEmpty) return '';
    return s.toLowerCase().startsWith('seat') ? s : 'Seat $s';
  }

  String get subtitle =>
      [floor, seatText].where((e) => e.trim().isNotEmpty).join(' · ');

  /// Default facilities -> catalog-style keys.
  List<String> get facilityKeys => [
    for (final f in [...facilities, ...kitchen])
      if (_defaultLabels.contains(f)) _keyOf(f),
  ];

  /// Everything the admin typed himself.
  List<String> get customFacilities => [
    for (final f in [...facilities, ...kitchen])
      if (!_defaultLabels.contains(f)) f,
  ];
}

// ───────── Shared page shell ─────────

/// Theme + status bar + fixed gradient header + body + bottom navigation.
class _Page extends StatelessWidget {
  const _Page({required this.header, required this.body});

  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Theme(
      data: buildMessLifeTheme(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: MessLifeColors.background,
          body: Column(
            children: [
              header,
              Expanded(child: body),
              if (!keyboardOpen)
                DashboardBottomNavigation(
                  selectedIndex: 0,
                  onSelected: (i) => _goNav(context, i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GradHeader extends StatelessWidget {
  const _GradHeader({
    required this.icon,
    required this.onLeading,
    required this.label,
    required this.title,
    this.trailing,
    this.bottom,
  });

  final IconData icon;
  final VoidCallback onLeading;
  final String label;
  final String title;
  final Widget? trailing;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: MessLifeColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      clipBehavior: Clip.antiAlias,
      child: RingsOverlay(
        alignment: const Alignment(0.95, 0.1),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 16,
            16,
            14,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Material(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onLeading,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Icon(icon, color: Colors.white, size: 22),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9DB8BD),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
              if (bottom != null) ...[
                const SizedBox(height: 14),
                bottom!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ───────── To-Let list screen ─────────

class ToLetScreen extends StatefulWidget {
  const ToLetScreen({super.key});

  @override
  State<ToLetScreen> createState() => _ToLetScreenState();
}

class _ToLetScreenState extends State<ToLetScreen> {
  final _db = FirebaseFirestore.instance;

  int _tab = 0; // 0 = Active, 1 = All
  final Set<String> _filters = {};
  String? _confirmDeleteId;

  // live data
  List<_Listing> _items = [];
  bool _loadingPosts = true;
  Object? _error;
  String? _messId;
  bool _isManager = false;
  String _subKey = '';
  Map<String, dynamic>? _pub; // mess_public/{messId}
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;

  String get _messName => LiveMess.instance.state?.messName ?? '';

  @override
  void initState() {
    super.initState();
    LiveMess.instance.addListener(_onLive);
    LiveMess.instance.start();
    _sync();
  }

  @override
  void dispose() {
    LiveMess.instance.removeListener(_onLive);
    _sub?.cancel();
    super.dispose();
  }

  void _onLive() {
    _sync();
    if (mounted) setState(() {});
  }

  /// (Re)attaches the posts listener when the mess or my role changes.
  void _sync() {
    final s = LiveMess.instance.state;
    final id = s?.messId;
    final mgr = s?.iAmManager ?? false;
    final key = '${id ?? ''}|$mgr';
    if (key == _subKey) return;
    _subKey = key;

    _sub?.cancel();
    _sub = null;
    _messId = id;
    _isManager = mgr;
    _items = [];
    _error = null;
    _pub = null;

    if (id == null || !mgr) {
      _loadingPosts = false;
      return;
    }
    _loadingPosts = true;
    _loadPublic(id);
    _sub = _db
        .collection('to_let_posts')
        .where('mess_id', isEqualTo: id)
        .snapshots()
        .listen((snap) {
      final list = [for (final d in snap.docs) _Listing.fromDoc(d)]
        ..sort((a, b) => b.posted.compareTo(a.posted));
      if (!mounted) return;
      setState(() {
        _items = list;
        _loadingPosts = false;
        _error = null;
        if (!list.any((l) => l.id == _confirmDeleteId)) {
          _confirmDeleteId = null;
        }
      });
    }, onError: (Object e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loadingPosts = false;
      });
    });
  }

  /// The mess's public document: gender type, area and map hash are copied
  /// from it into every post (Security Rules require the gender to match).
  Future<bool> _loadPublic(String id) async {
    try {
      final snap = await _db.collection('mess_public').doc(id).get();
      if (id != _messId) return false;
      _pub = snap.data();
      return _pub != null;
    } catch (_) {
      return false;
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<bool> _run(Future<void> Function() fn) async {
    try {
      await fn();
      return true;
    } on FirebaseException catch (e) {
      _snack(e.code == 'permission-denied'
          ? 'Only the admin or a manager can change To-Let posts.'
          : (e.message ?? 'Something went wrong'));
    } catch (_) {
      _snack('Something went wrong');
    }
    return false;
  }

  DocumentReference<Map<String, dynamic>> _postRef(String id) =>
      _db.collection('to_let_posts').doc(id);

  /// Plan 3.2.ক: the public listing summary on mess_public, written in the
  /// same batch as the post so search never shows a stale state.
  Map<String, dynamic> _summary(Iterable<_Listing> active) {
    final list = active.toList();
    final rents = [
      for (final l in list)
        if (l.rent != null) l.rent!.toDouble(),
    ]..sort();
    return {
      'has_mess_listing': list.any((l) => l.isMess),
      'has_sublet_listing': list.any((l) => !l.isMess),
      'is_to_let_open': list.isNotEmpty,
      'min_rent': rents.isEmpty ? null : rents.first,
      'max_rent': rents.isEmpty ? null : rents.last,
      'updated_at': _nowIso(),
    };
  }

  /// Room-level + seat-level facility keys of the chosen seat (plan 21.3):
  /// effective facilities = mess ∪ room ∪ seat.
  Future<Set<String>> _roomSeatKeys(String? roomId, String? seatId) async {
    final id = _messId;
    if (id == null || roomId == null || roomId.isEmpty) return {};
    try {
      final d = await _db
          .collection('messes')
          .doc(id)
          .collection('rooms')
          .doc(roomId)
          .get();
      final m = d.data();
      if (m == null) return {};
      final out = <String>{
        for (final k in (m['facility_keys'] as List? ?? const [])) '$k',
      };
      for (final raw in (m['seats'] as List? ?? const [])) {
        if (raw is Map && '${raw['id']}' == seatId) {
          out.addAll([
            for (final k in (raw['facility_keys'] as List? ?? const [])) '$k',
          ]);
        }
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  /// Vacant seats of this mess that are not posted yet.
  Future<List<_SeatOption>> _vacantSeats() async {
    final id = _messId;
    if (id == null) return const [];
    try {
      final snap =
      await _db.collection('messes').doc(id).collection('rooms').get();
      // A seat is "taken" only by a live post; archived / filled posts free it.
      final used = {
        for (final l in _items)
          if (l.seatId != null &&
              const ['draft', 'active', 'paused'].contains(l.status))
            l.seatId!,
      };
      final docs = snap.docs.toList()
        ..sort((a, b) => _n(a.data()['sort_order'])
            .compareTo(_n(b.data()['sort_order'])));
      final out = <_SeatOption>[];
      for (final d in docs) {
        final m = d.data();
        if (m['active'] == false) continue;
        final seatsRaw = m['seats'] as List? ?? const [];
        final fixed = m['fixed_rent'];
        final roomKeys = [
          for (final k in (m['facility_keys'] as List? ?? const [])) '$k',
        ];
        for (final raw in seatsRaw) {
          if (raw is! Map) continue;
          final uid = raw['member_uid'] as String?;
          if (uid != null && uid.isNotEmpty) continue;
          // v2.3 seat status: only "vacant" seats can be posted.
          final st = raw['status'];
          if (st != null && st != 'vacant') continue;
          if (raw['vacant'] == false) continue;
          final seatId = '${raw['id'] ?? ''}';
          if (seatId.isEmpty || used.contains(seatId)) continue;
          var rent = _n(raw['rent']).round();
          if (rent <= 0 && fixed is num && seatsRaw.isNotEmpty) {
            rent = (fixed / seatsRaw.length).round();
          }
          final seatKeys = [
            for (final k in (raw['facility_keys'] as List? ?? const [])) '$k',
          ];
          out.add(_SeatOption(
            roomId: d.id,
            roomName: '${m['name'] ?? ''}',
            floor: '${m['floor'] ?? ''}',
            seatId: seatId,
            seatLabel: '${raw['label'] ?? ''}',
            roomSeats: seatsRaw.length,
            rent: rent > 0 ? rent : null,
            facilityKeys: {...roomKeys, ...seatKeys}.toList(),
          ));
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _openForm([_Listing? listing]) async {
    final id = _messId;
    if (id == null) return;
    if (_pub == null && !await _loadPublic(id)) {
      _snack("Couldn't load your mess details. Check your connection.");
      return;
    }
    final options =
    listing == null ? await _vacantSeats() : const <_SeatOption>[];
    if (!mounted) return;
    final res = await Navigator.of(context).push<_Listing>(
      MaterialPageRoute(
        builder: (_) => _ListingFormScreen(
          initial: listing,
          genderType: '${_pub?['gender_type'] ?? 'male'}',
          seatOptions: options,
        ),
      ),
    );
    if (res == null || !mounted) return;
    await _saveListing(res, isNew: listing == null);
  }

  Future<void> _saveListing(_Listing l, {required bool isNew}) async {
    final messId = _messId;
    final pub = _pub;
    if (messId == null || pub == null) return;

    final now = _nowIso();
    final messKeys = [
      for (final k in (pub['facility_keys'] as List? ?? const [])) '$k',
    ];
    final own = l.facilityKeys;
    // mess ∪ room ∪ seat (plan 21.3)
    final inherited = await _roomSeatKeys(l.roomId, l.seatId);
    final effective = {...messKeys, ...inherited, ...own}.toList();

    final shared = <String, dynamic>{
      'available_from': _monthKey(l.availableFrom),
      'listing_type': l.isMess ? 'mess_seat' : 'sublet',
      'rent': l.rent?.toDouble(),
      'estimated_meal_cost': l.mealRate?.toDouble(),
      'seat_count': l.seats.toDouble(),
      'cook_option': l.hasCook == true
          ? 'has_cook'
          : l.hasCook == false
          ? 'no_cook'
          : null,
      'water_option': l.water.isEmpty ? null : l.water.join(', '),
      'gas_option': l.fuel.isEmpty ? null : l.fuel.join(', '),
      'facility_keys': own,
      'custom_facilities': l.customFacilities,
      'effective_facility_keys': effective,
      'description': l.description,
      'updated_at': now,
    };

    final ok = await _run(() async {
      final batch = _db.batch();
      final DocumentReference<Map<String, dynamic>> ref =
      isNew ? _db.collection('to_let_posts').doc() : _postRef(l.id);

      if (isNew) {
        batch.set(ref, {
          'post_id': ref.id,
          'mess_id': messId,
          'area_id': pub['area_id'],
          'geohash': (pub['position'] as Map?)?['geohash'],
          'room_id': l.roomId,
          'seat_id': l.seatId,
          'room_name': l.roomName,
          'seat_label': l.seat,
          'floor': l.floor,
          'title': l.roomName.length > 80
              ? l.roomName.substring(0, 80)
              : l.roomName,
          'status': 'active',
          'active': true,
          'inquiry_count': 0.0,
          'views': 0.0,
          'include_mess_facilities': true,
          'gender_type': pub['gender_type'],
          'photo_urls': <String>[],
          'photo_public_ids': <String>[],
          'is_hidden_by_report': false,
          'posted_at': now,
          'published_at': now,
          'created_at': now,
          'schema_version': 1.0,
          ...shared,
        });
      } else {
        batch.update(ref, shared);
      }

      // Public listing summary (mess_public) — same batch.
      final nextActive = [
        ..._items.where((x) => x.id != ref.id && x.active),
        if (isNew || l.active) l,
      ];
      batch.update(
        _db.collection('mess_public').doc(messId),
        _summary(nextActive),
      );
      await batch.commit();
    });
    if (ok) {
      _snack(isNew ? 'Listing published' : 'Listing saved');
      if (mounted) setState(() => _confirmDeleteId = null);
    }
  }

  Future<void> _toggleActive(_Listing l) async {
    final messId = _messId;
    if (messId == null) return;
    final turnOn = !l.active;
    final now = _nowIso();
    final ok = await _run(() async {
      final batch = _db.batch();
      batch.update(_postRef(l.id), {
        'status': turnOn ? 'active' : 'paused',
        'active': turnOn,
        if (turnOn && l.publishedAt == null) 'published_at': now,
        'updated_at': now,
      });
      final nextActive = [
        for (final x in _items)
          if (x.id == l.id ? turnOn : x.active) x,
      ];
      batch.update(
        _db.collection('mess_public').doc(messId),
        _summary(nextActive),
      );
      await batch.commit();
    });
    if (ok) _snack(turnOn ? 'Listing published' : 'Listing unpublished');
    if (mounted) setState(() => _confirmDeleteId = null);
  }

  Future<void> _delete(_Listing l) async {
    final messId = _messId;
    if (messId == null) return;
    final ok = await _run(() async {
      final batch = _db.batch();
      batch.delete(_postRef(l.id));
      final nextActive = [
        for (final x in _items)
          if (x.id != l.id && x.active) x,
      ];
      batch.update(
        _db.collection('mess_public').doc(messId),
        _summary(nextActive),
      );
      await batch.commit();
    });
    if (ok) _snack('Listing deleted');
    if (mounted) setState(() => _confirmDeleteId = null);
  }

  List<_Listing> get _visible {
    Iterable<_Listing> r = _items;
    if (_tab == 0) r = r.where((l) => l.active);
    if (_filters.isNotEmpty) {
      r = r.where(
            (l) => _filters.any((f) => l.water.contains(f) || l.fuel.contains(f)),
      );
    }
    return r.toList();
  }

  int get _activeCount => _items.where((l) => l.active).length;

  @override
  Widget build(BuildContext context) {
    return _Page(header: _header(), body: _body());
  }

  Widget _body() {
    final live = LiveMess.instance;
    if (live.state == null) {
      return live.loading
          ? const _Spinner()
          : const _Message(
        icon: Icons.home_work_outlined,
        text: "You're not in a mess yet.",
      );
    }
    if (!_isManager) {
      return const _Message(
        icon: Icons.lock_outline_rounded,
        text: 'Only the admin or a manager can manage To-Let posts.',
      );
    }
    if (_error != null) {
      return const _Message(
        icon: Icons.cloud_off_rounded,
        text: "Couldn't load your listings.",
      );
    }
    if (_loadingPosts) return const _Spinner();

    final list = _visible;
    if (list.isEmpty) {
      return _EmptyState(
        filtered: _filters.isNotEmpty && _items.isNotEmpty,
        onCreate: () => _openForm(),
      );
    }
    return ListView.separated(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (_, i) {
        final l = list[i];
        return _ListingCard(
          listing: l,
          messName: _messName,
          confirmingDelete: _confirmDeleteId == l.id,
          onEdit: () => _openForm(l),
          onToggle: () => _toggleActive(l),
          onAskDelete: () => setState(() => _confirmDeleteId = l.id),
          onConfirmDelete: () => _delete(l),
          onKeep: () => setState(() => _confirmDeleteId = null),
        );
      },
    );
  }

  Widget _header() {
    final active = _activeCount;
    final inactive = _items.length - active;
    final views = _items.fold<int>(0, (s, e) => s + e.views);

    return _GradHeader(
      icon: Icons.arrow_back_rounded,
      onLeading: () => Navigator.of(context).maybePop(),
      label: _messName.isEmpty ? 'TO-LET' : _messName.toUpperCase(),
      title: 'To-Let Posts',
      trailing: (_isManager && _messId != null)
          ? _NewPostButton(onTap: () => _openForm())
          : null,
      bottom: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatChip('$active Active', highlight: true),
                _StatChip('$inactive Inactive'),
                _StatChip('$views Views'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Tabs(
            labels: ['Active ($active)', 'All (${_items.length})'],
            selected: _tab,
            onChanged: (i) => setState(() {
              _tab = i;
              _confirmDeleteId = null;
            }),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filterDefs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final f = _filterDefs[i];
                final on = _filters.contains(f.$3);
                return GestureDetector(
                  onTap: () => setState(() {
                    on ? _filters.remove(f.$3) : _filters.add(f.$3);
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: on
                          ? MessLifeColors.brandGreen.withValues(alpha: 0.25)
                          : Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: on
                            ? MessLifeColors.brandGreen
                            : Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Text(
                      '${f.$2} ${f.$1}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const Center(
    child: CircularProgressIndicator(color: MessLifeColors.primary),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 34, color: MessLifeColors.primary),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: MessLifeColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewPostButton extends StatelessWidget {
  const _NewPostButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 18, color: Colors.white),
              SizedBox(width: 6),
              Text(
                'New Post',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip(this.text, {this.highlight = false});
  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: highlight
            ? MessLifeColors.brandGreen.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: highlight
              ? MessLifeColors.brandGreen.withValues(alpha: 0.4)
              : Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected == i
                        ? const Color(0xFFEEF2F4)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: selected == i
                          ? MessLifeColors.textPrimary
                          : const Color(0xFFC3D6D8),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────── Empty state ─────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.filtered, required this.onCreate});
  final bool filtered;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🏠', style: TextStyle(fontSize: 54)),
            const SizedBox(height: 14),
            Text(
              filtered ? 'No matching listings' : 'No listings yet',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              filtered
                  ? 'Try removing a filter above'
                  : 'Post a vacant seat to attract new members',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: MessLifeColors.textSecondary,
              ),
            ),
            if (!filtered) ...[
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: onCreate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: MessLifeColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                child: const Text('Create First Listing'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ───────── Listing card ─────────

class _ListingCard extends StatelessWidget {
  const _ListingCard({
    required this.listing,
    required this.messName,
    required this.confirmingDelete,
    required this.onEdit,
    required this.onToggle,
    required this.onAskDelete,
    required this.onConfirmDelete,
    required this.onKeep,
  });

  final _Listing listing;
  final String messName;
  final bool confirmingDelete;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onAskDelete;
  final VoidCallback onConfirmDelete;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    final l = listing;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A073847),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _hero(l),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _titleRow(l),
                const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: _infoTags(l)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: _featureTags(l)),
                if (l.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    l.description,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      color: MessLifeColors.textPrimary,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Divider(height: 1, color: MessLifeColors.border),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'Posted ${_monthsShort[l.posted.month - 1]} ${l.posted.day}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '·',
                        style:
                        TextStyle(color: MessLifeColors.textSecondary),
                      ),
                    ),
                    const Icon(
                      Icons.visibility_outlined,
                      size: 14,
                      color: MessLifeColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${l.views} views',
                      style: const TextStyle(
                        fontSize: 12,
                        color: MessLifeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                confirmingDelete ? _confirmRow() : _actionRow(l),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero(_Listing l) {
    return SizedBox(
      height: 128,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: MessLifeColors.headerGradient,
              ),
              child: const RingsOverlay(
                alignment: Alignment(0.8, -0.2),
                child: SizedBox.expand(),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.35),
                  ],
                ),
              ),
            ),
          ),
          if (l.floor.trim().isNotEmpty)
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  l.floor,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          Positioned(
            right: 12,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: l.active
                    ? MessLifeColors.primary
                    : const Color(0xFF5E7378),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                l.active ? '● ACTIVE' : '● INACTIVE',
                style: const TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 0.4,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              ),
              child: const Icon(
                Icons.home_outlined,
                size: 30,
                color: Colors.white,
              ),
            ),
          ),
          if (messName.isNotEmpty)
            Positioned(
              left: 14,
              bottom: 10,
              right: 70,
              child: Text(
                messName.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.9,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFD5E6E8),
                ),
              ),
            ),
          if (l.photos > 0)
            Positioned(
              right: 12,
              bottom: 10,
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_camera_outlined,
                      size: 12,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${l.photos}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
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

  Widget _titleRow(_Listing l) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.roomName.isEmpty ? 'Untitled room' : l.roomName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
              if (l.subtitle.isNotEmpty) ...[
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: MessLifeColors.textSecondary,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        l.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: MessLifeColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        if (l.rent != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _taka(l.rent!),
                style: const TextStyle(
                  fontSize: 26,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  color: MessLifeColors.navy,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'PER MONTH',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                  color: MessLifeColors.textSecondary,
                ),
              ),
            ],
          )
        else
          const Text(
            'Contact\nfor price',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              height: 1.25,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.navy,
            ),
          ),
      ],
    );
  }

  Widget _genderTag(String g) {
    switch (g) {
      case 'female':
        return const _Tag(
          'Female',
          Color(0xFFFCE8F1),
          Color(0xFFB02A6B),
          emoji: '👩',
        );
      case 'mixed':
        return const _Tag(
          'Mixed',
          Color(0xFFEDE7FB),
          Color(0xFF5B3FB0),
          emoji: '👥',
        );
      default:
        return const _Tag(
          'Male',
          MessLifeColors.informationBackground,
          MessLifeColors.information,
          emoji: '👨',
        );
    }
  }

  List<Widget> _infoTags(_Listing l) => [
    _Tag(
      'From ${_monthYear(l.availableFrom)}',
      MessLifeColors.paleGreen,
      MessLifeColors.primary,
      icon: Icons.calendar_today_outlined,
    ),
    _genderTag(l.genderType),
    if (l.isMess)
      const _Tag(
        'Mess',
        MessLifeColors.paleGreen,
        MessLifeColors.primary,
        emoji: '🏠',
      )
    else
      const _Tag(
        'Sublet',
        MessLifeColors.warningBackground,
        _amber,
        emoji: '🔑',
      ),
    _Tag(
      '${l.seats} Seat',
      const Color(0xFFEDE7FB),
      const Color(0xFF5B3FB0),
      emoji: '🛏',
    ),
    if (l.mealRate != null)
      _Tag(
        '~${_taka(l.mealRate!)}/mo',
        MessLifeColors.warningBackground,
        _amber,
        emoji: '🍽',
      ),
  ];

  List<Widget> _featureTags(_Listing l) => [
    for (final f in [...l.facilities, ...l.kitchen])
      _Tag(f, MessLifeColors.paleGreen, const Color(0xFF2F5E55)),
    if (l.hasCook == true)
      const _Tag(
        'খালা আছে',
        MessLifeColors.warningBackground,
        _amber,
        emoji: '👩‍🍳',
      ),
    if (l.hasCook == false)
      const _Tag(
        'No Cook',
        Color(0xFFEDEFF0),
        MessLifeColors.textSecondary,
      ),
    for (final w in l.water)
      _Tag(
        w,
        MessLifeColors.informationBackground,
        MessLifeColors.information,
        emoji: _emojiFor[w],
      ),
    for (final f in l.fuel)
      _Tag(
        f,
        MessLifeColors.warningBackground,
        _amber,
        emoji: _emojiFor[f],
      ),
  ];

  Widget _actionRow(_Listing l) {
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: _OutlineBtn(
            label: l.active ? 'Unpublish' : 'Publish',
            icon: l.active
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: l.active ? MessLifeColors.danger : MessLifeColors.primary,
            onTap: onToggle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 5,
          child: _OutlineBtn(
            label: 'Edit',
            icon: Icons.edit_outlined,
            color: MessLifeColors.primary,
            onTap: onEdit,
          ),
        ),
        const SizedBox(width: 10),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onAskDelete,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: MessLifeColors.border),
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _confirmRow() {
    Widget btn(String label, Color bg, Color fg, VoidCallback f) => Expanded(
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: f,
          child: SizedBox(
            height: 48,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Row(
      children: [
        btn(
          'Confirm Delete',
          MessLifeColors.dangerBackground,
          MessLifeColors.danger,
          onConfirmDelete,
        ),
        const SizedBox(width: 10),
        btn(
          'Keep',
          const Color(0xFFD3E8DD),
          const Color(0xFF2F5E55),
          onKeep,
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, this.bg, this.fg, {this.emoji, this.icon});

  final String label;
  final Color bg;
  final Color fg;
  final String? emoji;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 5),
          ],
          if (emoji != null) ...[
            Text(emoji!, style: const TextStyle(fontSize: 11)),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _OutlineBtn extends StatelessWidget {
  const _OutlineBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────── New / Edit form ─────────

InputDecoration _dec(String hint, {bool prefixTaka = false}) {
  OutlineInputBorder b(Color c, [double w = 1.2]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      color: MessLifeColors.textSecondary.withValues(alpha: 0.75),
      fontWeight: FontWeight.w400,
      fontSize: 14,
    ),
    isDense: true,
    filled: true,
    fillColor: const Color(0xFFF7FBFA),
    contentPadding: EdgeInsets.symmetric(
      horizontal: prefixTaka ? 4 : 14,
      vertical: 14,
    ),
    prefixIcon: prefixTaka
        ? const Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 8, 0),
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          '৳',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: MessLifeColors.textSecondary,
          ),
        ),
      ),
    )
        : null,
    border: b(MessLifeColors.border),
    enabledBorder: b(MessLifeColors.border),
    focusedBorder: b(MessLifeColors.primary, 1.6),
  );
}

class _ListingFormScreen extends StatefulWidget {
  const _ListingFormScreen({
    this.initial,
    required this.genderType,
    required this.seatOptions,
  });

  final _Listing? initial;
  final String genderType; // from the mess: male | female | mixed
  final List<_SeatOption> seatOptions;

  @override
  State<_ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<_ListingFormScreen> {
  late bool _mess;
  late DateTime _from;
  late int _seats;
  bool? _hasCook;
  String? _roomId;
  String? _seatId;

  final _room = TextEditingController();
  final _seatLabel = TextEditingController();
  final _floor = TextEditingController();
  final _rent = TextEditingController();
  final _meal = TextEditingController();
  final _desc = TextEditingController();

  late final Set<String> _fac;
  late final Set<String> _kit;
  late final Set<String> _water;
  late final Set<String> _fuel;

  late final List<String> _facOpts;
  late final List<String> _kitOpts;
  late final List<String> _waterOpts;
  late final List<String> _fuelOpts;

  static const _presets = [
    ('Budget', 1500),
    ('Standard', 2500),
    ('Premium', 4000),
  ];

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final l = widget.initial;
    final now = DateTime.now();

    _mess = l?.isMess ?? true;
    _from = l?.availableFrom ?? DateTime(now.year, now.month);
    _seats = (l?.seats ?? 1).clamp(1, 6);
    _hasCook = l?.hasCook;
    _roomId = l?.roomId;
    _seatId = l?.seatId;

    _room.text = l?.roomName ?? '';
    _seatLabel.text = l?.seat ?? '';
    _floor.text = l?.floor ?? '';
    _rent.text = l?.rent?.toString() ?? '';
    _meal.text = l?.mealRate?.toString() ?? '';
    _desc.text = l?.description ?? '';

    _fac = {...?l?.facilities};
    _kit = {...?l?.kitchen};
    _water = {...?l?.water};
    _fuel = {...?l?.fuel};

    // Keep any custom values from an existing listing selectable.
    List<String> opts(List<String> base, Set<String> sel) =>
        [...base, ...sel.where((e) => !base.contains(e))];
    _facOpts = opts(_facilityOptions, _fac);
    _kitOpts = opts(_kitchenOptions, _kit);
    _waterOpts = opts(_waterOptions, _water);
    _fuelOpts = opts(_fuelOptions, _fuel);
  }

  @override
  void dispose() {
    _room.dispose();
    _seatLabel.dispose();
    _floor.dispose();
    _rent.dispose();
    _meal.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final options = [
      for (var i = 0; i < 12; i++) DateTime(now.year, now.month + i),
    ];
    if (!options.contains(_from)) options.insert(0, _from);

    final res = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _MonthSheet(options: options, selected: _from),
    );
    if (res != null && mounted) setState(() => _from = res);
  }

  Future<void> _addCustom(
      List<String> opts,
      Set<String> sel,
      String title,
      ) async {
    final v = await showDialog<String>(
      context: context,
      builder: (_) => _TextPrompt(title: title, hint: 'Name'),
    );
    final name = v?.trim() ?? '';
    if (name.isEmpty || !mounted) return;
    setState(() {
      if (!opts.contains(name)) opts.add(name);
      sel.add(name);
    });
  }

  void _toggle(Set<String> set, String v) =>
      setState(() => set.contains(v) ? set.remove(v) : set.add(v));

  /// Fill the room info from a real vacant seat of the mess, and pre-select
  /// the facilities that room / seat already has (plan 21.3).
  void _pickSeat(_SeatOption o) {
    setState(() {
      if (_seatId == o.seatId) {
        _seatId = null;
        _roomId = null;
        return;
      }
      _roomId = o.roomId;
      _seatId = o.seatId;
      _room.text = o.roomName;
      _seatLabel.text = o.seatLabel;
      _floor.text = o.floor;
      if (o.rent != null) _rent.text = '${o.rent}';
      _seats = o.roomSeats.clamp(1, 6);

      for (final k in o.facilityKeys) {
        final label = _knownLabels[k];
        if (label == null) continue; // unknown keys are still merged on save
        (_kitchenOptions.contains(label) ? _kit : _fac).add(label);
      }
    });
  }

  void _error(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _save() {
    final room = _editing ? widget.initial!.roomName : _room.text.trim();
    if (room.isEmpty) {
      _error('Enter a room name');
      return;
    }
    final customs = [
      for (final f in {..._fac, ..._kit})
        if (!_defaultLabels.contains(f)) f,
    ];
    if (customs.length > 10) {
      _error('You can add at most 10 custom facilities.');
      return;
    }
    if (customs.any((f) => f.length > 30)) {
      _error('Custom facility names can be 30 characters at most.');
      return;
    }
    // Plan 3.2.3: water / gas options are limited to 40 characters.
    if (_water.join(', ').length > 40 || _fuel.join(', ').length > 40) {
      _error('Water / cooking options can be 40 characters in total at most.');
      return;
    }

    final rent = int.tryParse(_rent.text.trim());
    final meal = int.tryParse(_meal.text.trim());
    final old = widget.initial;

    Navigator.of(context).pop(
      _Listing(
        id: old?.id ?? '',
        roomId: _roomId,
        seatId: _seatId,
        roomName: room,
        seat: _editing ? old!.seat : _seatLabel.text.trim(),
        floor: _editing ? old!.floor : _floor.text.trim(),
        genderType: widget.genderType,
        isMess: _mess,
        availableFrom: _from,
        seats: _seats,
        rent: (rent != null && rent > 0) ? rent : null,
        mealRate: (meal != null && meal > 0) ? meal : null,
        facilities: {..._fac},
        kitchen: {..._kit},
        hasCook: _hasCook,
        water: {..._water},
        fuel: {..._fuel},
        description: _desc.text.trim(),
        photoUrls: old?.photoUrls ?? const [],
        photoPublicIds: old?.photoPublicIds ?? const [],
        posted: old?.posted ?? DateTime.now(),
        publishedAt: old?.publishedAt,
        views: old?.views ?? 0,
        status: old?.status ?? 'active',
      ),
    );
  }

  String get _genderText {
    switch (widget.genderType) {
      case 'female':
        return '👩  Female only — set by your mess';
      case 'mixed':
        return '👥  Mixed — any member can apply';
      default:
        return '👨  Male only — set by your mess';
    }
  }

  @override
  Widget build(BuildContext context) {
    final old = widget.initial;

    return _Page(
      header: _GradHeader(
        icon: Icons.close_rounded,
        onLeading: () => Navigator.of(context).maybePop(),
        label: 'TO-LET',
        title: _editing ? 'Edit Listing' : 'New Listing',
      ),
      body: ListView(
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
        children: [
          _Section(
            title: 'Gender preference',
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: MessLifeColors.paleGreen,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _genderText,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: MessLifeColors.textPrimary,
                ),
              ),
            ),
          ),
          _Section(
            title: 'Listing type',
            child: Row(
              children: [
                _BigChoice(
                  label: 'Mess',
                  emoji: '🏠',
                  selected: _mess,
                  onTap: () => setState(() => _mess = true),
                ),
                const SizedBox(width: 10),
                _BigChoice(
                  label: 'Sublet',
                  emoji: '🔑',
                  selected: !_mess,
                  onTap: () => setState(() => _mess = false),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Available from',
            child: GestureDetector(
              onTap: _pickMonth,
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: MessLifeColors.primary, width: 1.4),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                      color: MessLifeColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _monthYear(_from),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: MessLifeColors.textPrimary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: MessLifeColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          _Section(
            title: 'Room info',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_editing)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: MessLifeColors.paleGreen,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: MessLifeColors.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.home_outlined,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                [old!.roomName, old.seatText]
                                    .where((e) => e.isNotEmpty)
                                    .join(' — '),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: MessLifeColors.textPrimary,
                                ),
                              ),
                              if (old.floor.isNotEmpty)
                                Text(
                                  old.floor,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: MessLifeColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (widget.seatOptions.isNotEmpty) ...[
                    const _FieldLabel('Pick a vacant seat'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final o in widget.seatOptions)
                          _Choice(
                            label: '${o.roomName} · Seat ${o.seatLabel}',
                            selected: _seatId == o.seatId,
                            onTap: () => _pickSeat(o),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: Text(
                        'No vacant seats found. Add seats in Rooms & Seats, '
                            'or type the details below.',
                        style: TextStyle(
                          fontSize: 12,
                          color: MessLifeColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                  const _FieldLabel('Room Name'),
                  TextField(
                    controller: _room,
                    textInputAction: TextInputAction.next,
                    decoration: _dec('e.g. Room 301'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _FieldLabel('Seat / Bed Label'),
                            TextField(
                              controller: _seatLabel,
                              textInputAction: TextInputAction.next,
                              decoration: _dec('e.g. Seat B'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _FieldLabel('Floor'),
                            TextField(
                              controller: _floor,
                              textInputAction: TextInputAction.done,
                              decoration: _dec('e.g. 2nd Floor'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'কয় সিটের রুম?',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: MessLifeColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var n = 1; n <= 6; n++) ...[
                      if (n > 1) const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _seats = n),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            height: 42,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _seats == n
                                  ? const Color(0xFFDDF0E6)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _seats == n
                                    ? MessLifeColors.primary
                                    : MessLifeColors.border,
                                width: _seats == n ? 1.5 : 1.2,
                              ),
                            ),
                            child: Text(
                              '$n',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: _seats == n
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: _seats == n
                                    ? MessLifeColors.primary
                                    : MessLifeColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          _Section(
            title: 'Monthly rent',
            trailing: const _OptionalLabel(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (var i = 0; i < _presets.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _PresetBox(
                          name: _presets[i].$1,
                          amount: _presets[i].$2,
                          selected: _rent.text == '${_presets[i].$2}',
                          onTap: () => setState(
                                () => _rent.text = '${_presets[i].$2}',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _rent,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: MessLifeColors.textPrimary,
                  ),
                  decoration: _dec('Or enter custom amount', prefixTaka: true),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Leave blank to show "Contact for price".',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Avg meal rate / month',
            trailing: const _OptionalLabel(),
            child: TextField(
              controller: _meal,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.textPrimary,
              ),
              decoration: _dec('e.g. 1800', prefixTaka: true),
            ),
          ),
          _Section(
            title: 'Room & facilities',
            trailing: _PlusButton(
              onTap: () => _addCustom(_facOpts, _fac, 'Add facility'),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _facOpts)
                  _Choice(
                    label: f,
                    selected: _fac.contains(f),
                    onTap: () => _toggle(_fac, f),
                  ),
              ],
            ),
          ),
          _Section(
            title: 'Kitchen & appliances',
            trailing: _PlusButton(
              onTap: () => _addCustom(_kitOpts, _kit, 'Add appliance'),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _kitOpts)
                  _Choice(
                    label: f,
                    selected: _kit.contains(f),
                    onTap: () => _toggle(_kit, f),
                  ),
              ],
            ),
          ),
          _Section(
            title: 'Cook (খালা)',
            child: Row(
              children: [
                _BigChoice(
                  label: 'খালা আছে',
                  emoji: '👩‍🍳',
                  selected: _hasCook == true,
                  onTap: () => setState(() => _hasCook = true),
                ),
                const SizedBox(width: 10),
                _BigChoice(
                  label: 'No Cook',
                  emoji: '❌',
                  selected: _hasCook == false,
                  onTap: () => setState(() => _hasCook = false),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Drinking water source',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final w in _waterOpts)
                  _Choice(
                    label: w,
                    emoji: _emojiFor[w],
                    selected: _water.contains(w),
                    onTap: () => _toggle(_water, w),
                  ),
                _Choice(
                  label: 'Custom',
                  icon: Icons.add_rounded,
                  selected: false,
                  onTap: () => _addCustom(_waterOpts, _water, 'Custom source'),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Cooking',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _fuelOpts)
                  _Choice(
                    label: f,
                    emoji: _emojiFor[f],
                    selected: _fuel.contains(f),
                    onTap: () => _toggle(_fuel, f),
                  ),
              ],
            ),
          ),
          _Section(
            title: 'Description',
            trailing: const _OptionalLabel(),
            child: TextField(
              controller: _desc,
              minLines: 4,
              maxLines: 6,
              maxLength: 200,
              style: const TextStyle(fontSize: 14, height: 1.4),
              decoration: _dec(
                'Describe the room — facilities, rules, surroundings…',
              ),
            ),
          ),
          const _Section(
            title: 'Photos',
            child: Text(
              'Photo upload is not available yet.',
              style: TextStyle(
                fontSize: 12.5,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: MessLifeColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15.5,
                ),
              ),
              child: Text(_editing ? 'Save Changes' : 'Publish Listing'),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── Form widgets ─────────

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2B35),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w800,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _OptionalLabel extends StatelessWidget {
  const _OptionalLabel();

  @override
  Widget build(BuildContext context) => const Text(
    'optional',
    style: TextStyle(
      fontSize: 11.5,
      fontStyle: FontStyle.italic,
      color: MessLifeColors.textSecondary,
    ),
  );
}

class _PlusButton extends StatelessWidget {
  const _PlusButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: MessLifeColors.border),
        ),
        child: const Icon(
          Icons.add_rounded,
          size: 18,
          color: MessLifeColors.primary,
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: MessLifeColors.textPrimary,
      ),
    ),
  );
}

class _BigChoice extends StatelessWidget {
  const _BigChoice({
    required this.label,
    required this.emoji,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFDDF0E6) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? MessLifeColors.primary : MessLifeColors.border,
              width: selected ? 1.5 : 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 13)),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? MessLifeColors.primary
                      : MessLifeColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.emoji,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? emoji;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? MessLifeColors.primary : MessLifeColors.textPrimary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFDDF0E6) : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? MessLifeColors.primary : MessLifeColors.border,
            width: selected ? 1.4 : 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const Icon(
                Icons.check_rounded,
                size: 14,
                color: MessLifeColors.primary,
              ),
              const SizedBox(width: 5),
            ],
            if (icon != null) ...[
              Icon(icon, size: 14, color: MessLifeColors.textSecondary),
              const SizedBox(width: 5),
            ],
            if (emoji != null) ...[
              Text(emoji!, style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetBox extends StatelessWidget {
  const _PresetBox({
    required this.name,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final int amount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFDDF0E6) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? MessLifeColors.primary : MessLifeColors.border,
            width: selected ? 1.5 : 1.2,
          ),
        ),
        child: Column(
          children: [
            Text(
              name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? MessLifeColors.primary
                    : MessLifeColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '~৳$amount',
              style: const TextStyle(
                fontSize: 10.5,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────── Sheets / dialogs ─────────

class _MonthSheet extends StatelessWidget {
  const _MonthSheet({required this.options, required this.selected});

  final List<DateTime> options;
  final DateTime selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: MessLifeColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Available from',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: MessLifeColors.textPrimary,
                  ),
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  for (final m in options)
                    ListTile(
                      title: Text(
                        _monthYear(m),
                        style: TextStyle(
                          fontWeight:
                          m == selected ? FontWeight.w800 : FontWeight.w500,
                          color: m == selected
                              ? MessLifeColors.primary
                              : MessLifeColors.textPrimary,
                        ),
                      ),
                      trailing: m == selected
                          ? const Icon(
                        Icons.check_circle_rounded,
                        color: MessLifeColors.primary,
                      )
                          : null,
                      onTap: () => Navigator.of(context).pop(m),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TextPrompt extends StatefulWidget {
  const _TextPrompt({required this.title, required this.hint});
  final String title;
  final String hint;

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: 30,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context).pop(v),
        decoration: _dec(widget.hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text(
            'Add',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}