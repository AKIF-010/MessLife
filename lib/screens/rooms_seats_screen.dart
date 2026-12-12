// File: lib/screens/rooms_seats_screen.dart
import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Model (built from messes/{id}/rooms, live) ─────────

class MessSeat {
  MessSeat({
    required this.label,
    this.id = '',
    this.memberUid,
    this.occupant,
    this.features = '',
    this.facilityKeys = const [],
    this.rent = 0,
    this.photos = 0,
  });

  String id;
  String label; // "1A", "1B", ...
  String? memberUid;
  String? occupant; // display name of the member
  String features;
  List<String> facilityKeys;
  int rent;
  int photos;

  bool get occupied => memberUid != null;
}

class MessRoom {
  MessRoom({
    required this.name,
    required this.floor,
    this.id = '',
    this.fixedRent,
    this.sortOrder = 0,
    List<MessSeat>? seats,
  }) : seats = seats ?? [];

  String id;
  String name;
  String floor;
  int? fixedRent;
  int sortOrder;
  final List<MessSeat> seats;

  int get occupiedCount => seats.where((s) => s.occupied).length;

  /// Fixed room rent divided equally among the seats.
  int? get perSeat => (fixedRent != null && seats.isNotEmpty)
      ? (fixedRent! / seats.length).round()
      : null;

  /// What one seat of this room costs (fixed-rent split, else the seat's own rent).
  int? get shownPerSeat {
    final p = perSeat;
    if (p != null) return p;
    if (seats.isEmpty || seats.first.rent <= 0) return null;
    return seats.first.rent;
  }

  /// "1A" -> prefix "1", next free letter "C" -> "1C".
  String nextSeatLabel() {
    var prefix = '';
    if (seats.isNotEmpty) {
      final m = RegExp(r'^\d+').firstMatch(seats.first.label);
      prefix = m?.group(0) ?? '';
    }
    final used = seats.map((s) => s.label).toSet();
    for (var i = 0; i < 26; i++) {
      final label = '$prefix${String.fromCharCode(65 + i)}';
      if (!used.contains(label)) return label;
    }
    return '$prefix${seats.length + 1}';
  }
}

String _taka(int v) {
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '৳${v < 0 ? '-' : ''}$b';
}

double _n(dynamic v) => v is num ? v.toDouble() : 0.0;
String _nowIso() => DateTime.now().toUtc().toIso8601String();

const _vacantColor = Color(0xFFE8A317);

typedef _Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

// ───────── Screen ─────────

class RoomsSeatsScreen extends StatefulWidget {
  const RoomsSeatsScreen({super.key});

  @override
  State<RoomsSeatsScreen> createState() => _RoomsSeatsScreenState();
}

class _RoomsSeatsScreenState extends State<RoomsSeatsScreen> {
  final _db = FirebaseFirestore.instance;

  String? _uid;
  String? _messId;
  bool _loading = true;
  bool _isManager = false;
  Object? _error;

  String _messName = '';
  int _defaultRent = 0;
  List<_Doc> _roomDocs = [];
  List<_Doc> _memberDocs = [];

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _messSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _membersSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _roomsSub;

  String? _expandedId;
  String? _editingId;

  DocumentReference<Map<String, dynamic>> get _messRef =>
      _db.collection('messes').doc(_messId);
  CollectionReference<Map<String, dynamic>> get _roomsCol =>
      _messRef.collection('rooms');
  CollectionReference<Map<String, dynamic>> get _membersCol =>
      _messRef.collection('members');

  @override
  void initState() {
    super.initState();
    _uid = AuthService.instance.currentUser?.uid;
    if (_uid == null) {
      _loading = false;
    } else {
      _listenUser();
    }
  }

  @override
  void dispose() {
    _userSub?.cancel();
    _cancelMessSubs();
    super.dispose();
  }

  // ───── listeners ─────

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _error = e;
      _loading = false;
    });
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = null;
    });
  }

  void _cancelMessSubs() {
    _messSub?.cancel();
    _membersSub?.cancel();
    _roomsSub?.cancel();
    _messSub = _membersSub = _roomsSub = null;
  }

  void _listenUser() {
    _userSub = _db.collection('users').doc(_uid).snapshots().listen((s) {
      final id = s.data()?['current_mess_id'] as String?;
      if (id != _messId) {
        _messId = id;
        _listenMess();
      } else if (_loading && id == null) {
        setState(() => _loading = false);
      }
    }, onError: _fail);
  }

  void _listenMess() {
    _cancelMessSubs();
    _roomDocs = [];
    _memberDocs = [];
    _messName = '';
    _isManager = false;
    _error = null;
    if (_messId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);

    _messSub = _messRef.snapshots().listen((s) {
      final d = s.data() ?? {};
      _messName = (d['mess_name'] as String?) ?? '';
      _defaultRent = _n(d['default_rent']).round();
      _refresh();
    }, onError: _fail);

    _membersSub = _membersCol.snapshots().listen((s) {
      _memberDocs = s.docs;
      Map<String, dynamic>? mine;
      for (final d in s.docs) {
        if (d.id == _uid) mine = d.data();
      }
      _isManager = mine != null &&
          mine['is_active'] == true &&
          (mine['role'] == 'admin' || mine['is_manager'] == true);
      _refresh();
    }, onError: _fail);

    _roomsSub = _roomsCol.snapshots().listen((s) {
      _roomDocs = s.docs;
      _refresh();
    }, onError: _fail);
  }

  // ───── derived data ─────

  bool _active(Map<String, dynamic> m) {
    if (m['is_active'] != true) return false;
    final st = m['status'];
    return st == null || st == 'active';
  }

  Map<String, String> get _memberNames => {
    for (final d in _memberDocs)
      d.id: (((d.data()['name'] as String?) ?? '').trim().isEmpty
          ? 'Member'
          : (d.data()['name'] as String).trim()),
  };

  List<MessRoom> get _rooms {
    final names = _memberNames;
    final list = <MessRoom>[];
    for (final d in _roomDocs) {
      final m = d.data();
      final seats = <MessSeat>[];
      for (final raw in (m['seats'] as List? ?? const [])) {
        if (raw is! Map) continue;
        final uid = raw['member_uid'] as String?;
        final has = uid != null && uid.isNotEmpty;
        final keys = [
          for (final k in (raw['facility_keys'] as List? ?? const [])) '$k',
        ];
        seats.add(MessSeat(
          id: '${raw['id'] ?? ''}',
          label: '${raw['label'] ?? ''}',
          memberUid: has ? uid : null,
          occupant: has ? (names[uid] ?? 'Member') : null,
          facilityKeys: keys,
          features: keys.join(', '),
          rent: _n(raw['rent']).round(),
        ));
      }
      final fixed = m['fixed_rent'];
      list.add(MessRoom(
        id: d.id,
        name: '${m['name'] ?? ''}',
        floor: '${m['floor'] ?? ''}',
        fixedRent: fixed is num ? fixed.round() : null,
        sortOrder: _n(m['sort_order']).round(),
        seats: seats,
      ));
    }
    list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  // ───── writes ─────

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() fn) async {
    try {
      await fn();
    } on FirebaseException catch (e) {
      _toast(e.code == 'permission-denied'
          ? 'Only the admin or a manager can change rooms.'
          : (e.message ?? 'Something went wrong'));
    } catch (_) {
      _toast('Something went wrong');
    }
  }

  Map<String, dynamic> _seatToMap(MessSeat s, int i) => {
    'id': s.id,
    'label': s.label,
    'member_uid': s.memberUid,
    'rent': s.rent.toDouble(),
    'vacant': s.memberUid == null,
    'status': s.memberUid == null ? 'vacant' : 'occupied',
    'sort_order': i.toDouble(),
    'facility_keys': s.facilityKeys,
  };

  /// messes/{id}.capacity and mess_public.available_seat_count follow the rooms.
  void _writeCapacity(WriteBatch b, List<MessRoom> next) {
    final seats = next.fold<int>(0, (a, r) => a + r.seats.length);
    final occ = next.fold<int>(0, (a, r) => a + r.occupiedCount);
    final now = _nowIso();
    b.update(_messRef, {
      'capacity': {
        'room_count': next.length.toDouble(),
        'seat_count': seats.toDouble(),
        'occupied_seat_count': occ.toDouble(),
      },
      'last_activity_at': now,
    });
    b.update(_db.collection('mess_public').doc(_messId), {
      'available_seat_count': (seats - occ).toDouble(),
      'updated_at': now,
    });
  }

  /// Saves one room (name / floor / fixed rent / seats), the member documents
  /// that changed seat, and the mess capacity, in one batch.
  Future<void> _commitRoom(
      MessRoom updated, {
        Map<String, Map<String, dynamic>> members = const {},
      }) {
    return _run(() async {
      if (updated.fixedRent != null && updated.seats.isNotEmpty) {
        final per = (updated.fixedRent! / updated.seats.length).round();
        for (final s in updated.seats) {
          s.rent = per;
        }
      }
      final b = _db.batch();
      b.update(_roomsCol.doc(updated.id), {
        'name': updated.name,
        'floor': updated.floor,
        'fixed_rent': updated.fixedRent?.toDouble(),
        'seats': [
          for (var i = 0; i < updated.seats.length; i++)
            _seatToMap(updated.seats[i], i),
        ],
      });
      members.forEach((uid, data) => b.update(_membersCol.doc(uid), data));
      final next = [
        for (final r in _rooms) r.id == updated.id ? updated : r,
      ];
      _writeCapacity(b, next);
      await b.commit();
    });
  }

  MessRoom _copy(MessRoom r, {String? name, int? fixedRent, bool setRent = false}) =>
      MessRoom(
        id: r.id,
        name: name ?? r.name,
        floor: r.floor,
        fixedRent: setRent ? fixedRent : r.fixedRent,
        sortOrder: r.sortOrder,
        seats: [
          for (final s in r.seats)
            MessSeat(
              id: s.id,
              label: s.label,
              memberUid: s.memberUid,
              occupant: s.occupant,
              features: s.features,
              facilityKeys: s.facilityKeys,
              rent: s.rent,
              photos: s.photos,
            ),
        ],
      );

  Future<void> _addRoom() async {
    final data = await showAddRoomSheet(context);
    if (data == null || !mounted) return;
    await _run(() async {
      final current = _rooms;
      final ref = _roomsCol.doc();
      final room = MessRoom(
        id: ref.id,
        name: data.name,
        floor: data.floor,
        fixedRent: data.rent,
        sortOrder: current.length,
      );
      final b = _db.batch();
      b.set(ref, {
        'name': room.name,
        'floor': room.floor,
        'fixed_rent': room.fixedRent?.toDouble(),
        'seats': <Map<String, dynamic>>[],
        'facility_keys': <String>[],
        'custom_facilities': <String>[],
        'created_at': _nowIso(),
        'sort_order': current.length.toDouble(),
        'active': true,
      });
      _writeCapacity(b, [...current, room]);
      await b.commit();
      if (mounted) setState(() => _expandedId = ref.id); // add seats right away
    });
  }

  /// Removes a whole room. Members seated in it lose their seat; the mess
  /// capacity is recalculated in the same batch.
  Future<void> _deleteRoom(MessRoom room) async {
    final seated = room.occupiedCount;
    final ok = await _confirm(
      title: 'Delete ${room.name}?',
      message: seated > 0
          ? '$seated ${seated == 1 ? 'member is' : 'members are'} seated in '
          'this room. They will lose their seat, and the room with its '
          '${room.seats.length} ${room.seats.length == 1 ? 'seat' : 'seats'} '
          'will be removed.'
          : room.seats.isEmpty
          ? 'This room will be removed.'
          : 'This room and its ${room.seats.length} '
          '${room.seats.length == 1 ? 'seat' : 'seats'} will be removed.',
      action: 'Delete',
    );
    if (!ok || !mounted) return;
    await _run(() async {
      final b = _db.batch();
      b.delete(_roomsCol.doc(room.id));
      for (final s in room.seats) {
        final uid = s.memberUid;
        if (uid != null) {
          b.update(_membersCol.doc(uid), {'room_id': null, 'seat_id': null});
        }
      }
      _writeCapacity(b, [
        for (final r in _rooms)
          if (r.id != room.id) r,
      ]);
      await b.commit();
      if (!mounted) return;
      setState(() {
        if (_expandedId == room.id) _expandedId = null;
        if (_editingId == room.id) _editingId = null;
      });
    });
  }

  Future<void> _saveRoomEdit(MessRoom room, String name, int? rent) async {
    setState(() => _editingId = null);
    await _commitRoom(_copy(room, name: name, fixedRent: rent, setRent: true));
  }

  Future<void> _addSeat(MessRoom room) async {
    final updated = _copy(room);
    updated.seats.add(MessSeat(
      id: '${room.id}_${DateTime.now().microsecondsSinceEpoch}',
      label: room.nextSeatLabel(),
      rent: room.shownPerSeat ?? _defaultRent,
    ));
    await _commitRoom(updated);
  }

  Future<void> _toggleOccupant(MessRoom room, MessSeat seat) async {
    if (seat.occupied) {
      final ok = await _confirm(
        title: 'Remove member?',
        message: 'Remove ${seat.occupant} from Seat ${seat.label}?',
        action: 'Remove',
      );
      if (!ok || !mounted) return;
      final updated = _copy(room);
      final s = updated.seats.firstWhere((e) => e.id == seat.id);
      final uid = s.memberUid!;
      s.memberUid = null;
      s.occupant = null;
      await _commitRoom(updated, members: {
        uid: {'room_id': null, 'seat_id': null},
      });
      return;
    }

    // Members who do not have a seat yet.
    final seated = {
      for (final r in _rooms)
        for (final s in r.seats)
          if (s.memberUid != null) s.memberUid!,
    };
    final options = <(String, String)>[
      for (final d in _memberDocs)
        if (_active(d.data()) && !seated.contains(d.id))
          (d.id, _memberNames[d.id] ?? 'Member'),
    ];
    if (options.isEmpty) {
      _toast('Every member already has a seat.');
      return;
    }
    final uid = await showDialog<String>(
      context: context,
      builder: (_) => Theme(
        data: buildMessLifeTheme(),
        child: _MemberPickDialog(seatLabel: seat.label, options: options),
      ),
    );
    if (uid == null || !mounted) return;

    final updated = _copy(room);
    final s = updated.seats.firstWhere((e) => e.id == seat.id);
    s.memberUid = uid;
    s.occupant = _memberNames[uid];
    final perSeat = updated.fixedRent != null && updated.seats.isNotEmpty
        ? (updated.fixedRent! / updated.seats.length).round()
        : s.rent;
    await _commitRoom(updated, members: {
      uid: {
        'room_id': room.id,
        'seat_id': s.id,
        'seat_rent': perSeat.toDouble(),
      },
    });
  }

  Future<void> _deleteSeat(MessRoom room, MessSeat seat) async {
    final ok = await _confirm(
      title: 'Delete Seat ${seat.label}?',
      message: seat.occupied
          ? '${seat.occupant} is assigned to this seat. It will be removed.'
          : 'This seat will be removed from ${room.name}.',
      action: 'Delete',
    );
    if (!ok || !mounted) return;
    final updated = _copy(room);
    updated.seats.removeWhere((e) => e.id == seat.id);
    await _commitRoom(updated, members: {
      if (seat.memberUid != null)
        seat.memberUid!: {'room_id': null, 'seat_id': null},
    });
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Theme(
        data: buildMessLifeTheme(),
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: Text(
            message,
            style: const TextStyle(color: MessLifeColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                action,
                style: const TextStyle(
                  color: MessLifeColors.danger,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  void _toggle(MessRoom room) {
    setState(() => _expandedId = _expandedId == room.id ? null : room.id);
  }

  void _onNav(int index) {
    final nav = Navigator.of(context);
    switch (index) {
      case 0:
        nav.pop();
      case 1:
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => const DailyScreen()));
      case 2:
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => const RequestsScreen()));
      case 3:
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => const ChatsScreen()));
      default:
        _toast('Coming soon');
    }
  }

  // ───── build ─────

  Widget _stateMessage(String text, IconData icon) {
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

  Widget _body(List<MessRoom> rooms, int totalSeats) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: MessLifeColors.primary),
      );
    }
    if (_error != null) {
      return _stateMessage("Couldn't load rooms.", Icons.cloud_off_rounded);
    }
    if (_messId == null) {
      return _stateMessage("You're not in a mess yet.", Icons.home_work_outlined);
    }
    if (rooms.isEmpty) {
      return _stateMessage(
        _isManager
            ? 'No rooms yet. Tap "Add Room" to create the first one.'
            : 'No rooms have been added yet.',
        Icons.meeting_room_outlined,
      );
    }

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: ListView(
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 22),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Row(
              children: [
                const Text(
                  'ALL ROOMS',
                  style: TextStyle(
                    color: MessLifeColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                Text(
                  '${rooms.length} ${rooms.length == 1 ? 'room' : 'rooms'}'
                      ' · $totalSeats ${totalSeats == 1 ? 'seat' : 'seats'}',
                  style: const TextStyle(
                    color: MessLifeColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          for (final room in rooms) ...[
            _RoomCard(
              key: ValueKey(room.id),
              room: room,
              canEdit: _isManager,
              expanded: _expandedId == room.id,
              editing: _editingId == room.id,
              onToggle: () => _toggle(room),
              onEdit: () => setState(() => _editingId = room.id),
              onSave: (name, rent) => _saveRoomEdit(room, name, rent),
              onDeleteRoom: () => _deleteRoom(room),
              onAddSeat: () => _addSeat(room),
              onOccupant: (seat) => _toggleOccupant(room, seat),
              onDelete: (seat) => _deleteSeat(room, seat),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final rooms = _rooms;
    final totalSeats = rooms.fold<int>(0, (a, r) => a + r.seats.length);
    final occupied = rooms.fold<int>(0, (a, r) => a + r.occupiedCount);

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
              _RoomsHeader(
                messName: _messName,
                rooms: rooms.length,
                occupied: occupied,
                vacant: totalSeats - occupied,
                canEdit: _isManager && _messId != null,
                onBack: () => Navigator.of(context).pop(),
                onAddRoom: _addRoom,
              ),
              Expanded(child: _body(rooms, totalSeats)),
              if (!keyboardOpen)
                DashboardBottomNavigation(
                  selectedIndex: 0,
                  onSelected: _onNav,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────── Header ─────────

class _RoomsHeader extends StatelessWidget {
  const _RoomsHeader({
    required this.messName,
    required this.rooms,
    required this.occupied,
    required this.vacant,
    required this.canEdit,
    required this.onBack,
    required this.onAddRoom,
  });

  final String messName;
  final int rooms;
  final int occupied;
  final int vacant;
  final bool canEdit;
  final VoidCallback onBack;
  final VoidCallback onAddRoom;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;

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
          padding: EdgeInsets.fromLTRB(16, top + 30, 16, 18),
          child: Column(
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: onBack,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0x1FFFFFFF),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: const Color(0x24FFFFFF)),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        size: 22,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          messName.isEmpty
                              ? 'MESSLIFE BD'
                              : messName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0x8CFFFFFF),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(height: 1),
                        const Text(
                          'Rooms & Seats',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (canEdit)
                    GestureDetector(
                      onTap: onAddRoom,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x1FFFFFFF),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: const Color(0x40FFFFFF)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded,
                                size: 16, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              'Add Room',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatPill('$rooms ${rooms == 1 ? 'Room' : 'Rooms'}'),
                    _StatPill(
                      '$occupied Occupied',
                      background: const Color(0x4D11CE7E),
                      border: const Color(0x669FE6C5),
                    ),
                    _StatPill('$vacant Vacant'),
                    _StatPill(
                      '$vacant To-Let Eligible',
                      background: const Color(0x4DB8A038),
                      border: const Color(0x66D6C25A),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill(
      this.text, {
        this.background = const Color(0x1FFFFFFF),
        this.border = const Color(0x24FFFFFF),
      });

  final String text;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: border),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ───────── Room card ─────────

class _RoomCard extends StatelessWidget {
  const _RoomCard({
    required this.room,
    required this.canEdit,
    required this.expanded,
    required this.editing,
    required this.onToggle,
    required this.onEdit,
    required this.onSave,
    required this.onDeleteRoom,
    required this.onAddSeat,
    required this.onOccupant,
    required this.onDelete,
    super.key,
  });

  final MessRoom room;
  final bool canEdit;
  final bool expanded;
  final bool editing;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final void Function(String name, int? rent) onSave;
  final VoidCallback onDeleteRoom;
  final VoidCallback onAddSeat;
  final void Function(MessSeat seat) onOccupant;
  final void Function(MessSeat seat) onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14073847),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: editing ? null : onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                children: [
                  Expanded(
                    child: editing
                        ? _RoomEditor(room: room, onSave: onSave)
                        : _RoomSummary(
                      room: room,
                      canEdit: canEdit,
                      onEdit: onEdit,
                      onDelete: onDeleteRoom,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!editing) _OccupancyDots(room: room),
                  if (!editing) const SizedBox(width: 10),
                  _ChevronButton(expanded: expanded, onTap: onToggle),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? _SeatsPanel(
              room: room,
              canEdit: canEdit,
              onAddSeat: onAddSeat,
              onOccupant: onOccupant,
              onDelete: onDelete,
            )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _RoomSummary extends StatelessWidget {
  const _RoomSummary({
    required this.room,
    required this.canEdit,
    required this.onEdit,
    required this.onDelete,
  });

  final MessRoom room;
  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final perSeat = room.shownPerSeat;
    final floorText = room.floor.trim().isEmpty ? '' : '${room.floor}  ·  ';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                room.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (room.fixedRent != null) ...[
              const SizedBox(width: 8),
              Text(
                _taka(room.fixedRent!),
                style: const TextStyle(
                  color: MessLifeColors.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
            if (canEdit) ...[
              GestureDetector(
                onTap: onEdit,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(
                    Icons.edit_outlined,
                    size: 15,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
              ),
              GestureDetector(
                onTap: onDelete,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: MessLifeColors.danger,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 13,
              color: MessLifeColors.textSecondary,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(
                    color: MessLifeColors.textSecondary,
                    fontSize: 11,
                  ),
                  children: [
                    TextSpan(text: floorText),
                    TextSpan(
                      text: '${room.occupiedCount}/${room.seats.length} occupied',
                      style: const TextStyle(
                        color: MessLifeColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (perSeat != null) ...[
                      const TextSpan(text: '  ·  '),
                      TextSpan(
                        text: '${_taka(perSeat)}/seat',
                        style: const TextStyle(
                          color: MessLifeColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Inline editor shown when the pencil is tapped (name + fixed rent).
class _RoomEditor extends StatefulWidget {
  const _RoomEditor({required this.room, required this.onSave});

  final MessRoom room;
  final void Function(String name, int? rent) onSave;

  @override
  State<_RoomEditor> createState() => _RoomEditorState();
}

class _RoomEditorState extends State<_RoomEditor> {
  late final TextEditingController _name =
  TextEditingController(text: widget.room.name);
  late final TextEditingController _rent = TextEditingController(
    text: widget.room.fixedRent?.toString() ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _rent.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    widget.onSave(
      name.isEmpty ? widget.room.name : name,
      int.tryParse(_rent.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    const line = UnderlineInputBorder(
      borderSide: BorderSide(color: MessLifeColors.primary, width: 1.6),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          textInputAction: TextInputAction.next,
          style: const TextStyle(
            color: MessLifeColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(vertical: 6),
            enabledBorder: line,
            focusedBorder: line,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text(
              'Fixed Rent ৳',
              style: TextStyle(
                color: MessLifeColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 86,
              child: TextField(
                controller: _rent,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onSubmitted: (_) => _save(),
                style: const TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 5),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: MessLifeColors.border),
                  ),
                  focusedBorder: line,
                ),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _save,
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: MessLifeColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Save',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OccupancyDots extends StatelessWidget {
  const _OccupancyDots({required this.room});

  final MessRoom room;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < room.seats.length; i++)
          Container(
            width: 9,
            height: 9,
            margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: room.seats[i].occupied
                  ? MessLifeColors.primary
                  : _vacantColor,
            ),
          ),
      ],
    );
  }
}

class _ChevronButton extends StatelessWidget {
  const _ChevronButton({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: MessLifeColors.paleGreen,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          expanded
              ? Icons.keyboard_arrow_up_rounded
              : Icons.keyboard_arrow_down_rounded,
          size: 20,
          color: MessLifeColors.primary,
        ),
      ),
    );
  }
}

// ───────── Seats ─────────

class _SeatsPanel extends StatelessWidget {
  const _SeatsPanel({
    required this.room,
    required this.canEdit,
    required this.onAddSeat,
    required this.onOccupant,
    required this.onDelete,
  });

  final MessRoom room;
  final bool canEdit;
  final VoidCallback onAddSeat;
  final void Function(MessSeat seat) onOccupant;
  final void Function(MessSeat seat) onDelete;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MessLifeColors.alternateSurface,
      child: Column(
        children: [
          const Divider(height: 1),
          if (room.seats.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No seats in this room yet',
                style: TextStyle(
                  color: MessLifeColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
            ),
          for (final seat in room.seats) ...[
            _SeatRow(
              seat: seat,
              rent: seat.rent > 0 ? seat.rent : room.shownPerSeat,
              canEdit: canEdit,
              onOccupant: () => onOccupant(seat),
              onDelete: () => onDelete(seat),
            ),
            const Divider(height: 1),
          ],
          if (canEdit)
            InkWell(
              onTap: onAddSeat,
              child: const SizedBox(
                width: double.infinity,
                height: 46,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Icon(Icons.add_rounded,
                          size: 18, color: MessLifeColors.primary),
                      SizedBox(width: 6),
                      Text(
                        'Add Seat',
                        style: TextStyle(
                          color: MessLifeColors.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SeatRow extends StatelessWidget {
  const _SeatRow({
    required this.seat,
    required this.rent,
    required this.canEdit,
    required this.onOccupant,
    required this.onDelete,
  });

  final MessSeat seat;
  final int? rent;
  final bool canEdit;
  final VoidCallback onOccupant;
  final VoidCallback onDelete;

  static const _bg = [
    Color(0xFFE4EFEA),
    Color(0xFFD7EEF6),
    Color(0xFFECDFF6),
    Color(0xFFFFE4D6),
    Color(0xFFDDEFE2),
  ];
  static const _fg = [
    Color(0xFF2E4A44),
    Color(0xFF16708C),
    Color(0xFF7B3FA8),
    Color(0xFFD9622B),
    Color(0xFF1E8E5A),
  ];

  @override
  Widget build(BuildContext context) {
    final name = seat.occupant;
    final colorIndex =
    name == null ? 0 : name.codeUnits.fold<int>(0, (a, b) => a + b) % 5;
    final tileBg = name == null ? const Color(0xFFFFF1DC) : _bg[colorIndex];
    final tileFg = name == null ? _vacantColor : _fg[colorIndex];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tileBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tileFg.withValues(alpha: 0.30)),
            ),
            child: name == null
                ? Icon(Icons.event_seat_outlined, size: 18, color: tileFg)
                : Text(
              name.substring(0, 1).toUpperCase(),
              style: TextStyle(
                color: tileFg,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Seat ${seat.label}',
                  style: const TextStyle(
                    color: MessLifeColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      color: MessLifeColors.textSecondary,
                      fontSize: 11,
                    ),
                    children: [
                      if (name == null)
                        const TextSpan(
                          text: 'Vacant',
                          style: TextStyle(
                            color: _vacantColor,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      else
                        TextSpan(text: name),
                      if (seat.features.isNotEmpty)
                        TextSpan(text: ' · ${seat.features}'),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            rent == null ? '—' : _taka(rent!),
            style: const TextStyle(
              color: MessLifeColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (canEdit) ...[
            const SizedBox(width: 8),
            _MiniIconButton(
              icon: seat.occupied
                  ? Icons.person_remove_alt_1_outlined
                  : Icons.person_add_alt_1_outlined,
              onTap: onOccupant,
            ),
            const SizedBox(width: 6),
            _MiniIconButton(
                icon: Icons.delete_outline_rounded, onTap: onDelete),
          ],
        ],
      ),
    );
  }
}

class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: const Color(0xFFEDF4F1),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 16, color: MessLifeColors.textSecondary),
      ),
    );
  }
}

/// Pick one of the mess's members who has no seat yet.
class _MemberPickDialog extends StatelessWidget {
  const _MemberPickDialog({required this.seatLabel, required this.options});

  final String seatLabel;
  final List<(String, String)> options; // (uid, name)

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Assign Seat $seatLabel',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final o in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: MessLifeColors.paleGreen,
                  child: Text(
                    o.$2.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                      color: MessLifeColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Text(
                  o.$2,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () => Navigator.of(context).pop(o.$1),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

// ───────── Add Room bottom sheet ─────────

class NewRoomData {
  const NewRoomData({required this.name, required this.floor, this.rent});

  final String name;
  final String floor;
  final int? rent;
}

/// Same height as DashboardBottomNavigation, so the bottom bar stays visible.
const double _kNavHeight = 72;

Future<NewRoomData?> showAddRoomSheet(BuildContext context) {
  return showGeneralDialog<NewRoomData>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, _, _) => const _AddRoomSheet(),
    transitionBuilder: (ctx, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final keyboard = MediaQuery.viewInsetsOf(ctx).bottom;
      final nav = MediaQuery.paddingOf(ctx).bottom + _kNavHeight;

      return Padding(
        padding: EdgeInsets.only(bottom: keyboard > 0 ? keyboard : nav),
        child: Stack(
          children: [
            Positioned.fill(
              child: FadeTransition(
                opacity: curved,
                child: GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: const ColoredBox(color: Color(0x66073847)),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 1),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _AddRoomSheet extends StatefulWidget {
  const _AddRoomSheet();

  @override
  State<_AddRoomSheet> createState() => _AddRoomSheetState();
}

class _AddRoomSheetState extends State<_AddRoomSheet> {
  static const _floors = [
    'Ground Floor',
    '1st Floor',
    '2nd Floor',
    '3rd Floor',
    '4th Floor',
    'Rooftop',
  ];

  final _name = TextEditingController();
  final _rent = TextEditingController();
  String _floor = _floors.first;
  bool _nameError = false;

  @override
  void dispose() {
    _name.dispose();
    _rent.dispose();
    super.dispose();
  }

  void _create() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = true);
      return;
    }
    Navigator.of(context).pop(
      NewRoomData(
        name: name,
        floor: _floor,
        rent: int.tryParse(_rent.text.trim()),
      ),
    );
  }

  InputDecoration _decoration({
    required String hint,
    Widget? prefix,
    String? error,
  }) {
    OutlineInputBorder border(Color c, [double w = 1.2]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: MessLifeColors.textSecondary,
        fontSize: 14,
      ),
      prefixIcon: prefix,
      errorText: error,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      enabledBorder: border(MessLifeColors.border),
      focusedBorder: border(MessLifeColors.primary, 1.6),
      errorBorder: border(MessLifeColors.error),
      focusedErrorBorder: border(MessLifeColors.error, 1.6),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: buildMessLifeTheme(),
      child: Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: MessLifeColors.mint,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Add New Room',
                style: TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_nameError) setState(() => _nameError = false);
                },
                style: const TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 15,
                ),
                decoration: _decoration(
                  hint: 'Room name (e.g. Room 101, Annex Room)',
                  error: _nameError ? 'Enter a room name' : null,
                ),
              ),
              const SizedBox(height: 16),
              const Text.rich(
                TextSpan(
                  style: TextStyle(
                    color: MessLifeColors.textSecondary,
                    fontSize: 12,
                  ),
                  children: [
                    TextSpan(
                      text: 'Fixed Room Rent',
                      style: TextStyle(
                        color: MessLifeColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(text: ' (optional — auto-divides among seats)'),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _rent,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onSubmitted: (_) => _create(),
                style: const TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 15,
                ),
                decoration: _decoration(
                  hint: 'e.g. 6000',
                  prefix: const Padding(
                    padding: EdgeInsets.only(left: 14, right: 8),
                    child: Text(
                      '৳',
                      style: TextStyle(
                        color: MessLifeColors.textSecondary,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ).copyWith(
                  prefixIconConstraints: const BoxConstraints(minWidth: 0),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Floor',
                style: TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final floor in _floors)
                    GestureDetector(
                      onTap: () => setState(() => _floor = floor),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: floor == _floor
                              ? MessLifeColors.paleGreen
                              : Colors.white,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: floor == _floor
                                ? MessLifeColors.primary
                                : MessLifeColors.border,
                            width: floor == _floor ? 1.4 : 1.2,
                          ),
                        ),
                        child: Text(
                          floor,
                          style: TextStyle(
                            color: floor == _floor
                                ? MessLifeColors.primary
                                : MessLifeColors.textPrimary,
                            fontSize: 12.5,
                            fontWeight: floor == _floor
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              GestureDetector(
                onTap: _create,
                child: Container(
                  width: double.infinity,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0B3A47), Color(0xFF0E7C6B)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'Create Room',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}