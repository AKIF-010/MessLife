// File: lib/screens/rooms_seats_screen.dart
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Model (local, in-memory for now) ─────────

class MessSeat {
  MessSeat({
    required this.label,
    this.occupant,
    this.features = 'Fan',
    this.photos = 0,
  });

  String label; // "A", "B", ...
  String? occupant;
  String features;
  int photos;

  bool get occupied => occupant != null;
}

class MessRoom {
  MessRoom({
    required this.name,
    required this.floor,
    this.fixedRent,
    List<MessSeat>? seats,
  }) : seats = seats ?? [];

  String name;
  String floor;
  int? fixedRent;
  final List<MessSeat> seats;

  int get occupiedCount => seats.where((s) => s.occupied).length;

  /// Fixed room rent divided equally among the seats.
  int? get perSeat => (fixedRent != null && seats.isNotEmpty)
      ? (fixedRent! / seats.length).round()
      : null;

  String nextSeatLabel() {
    final used = seats.map((s) => s.label).toSet();
    for (var i = 0; i < 26; i++) {
      final letter = String.fromCharCode(65 + i);
      if (!used.contains(letter)) return letter;
    }
    return '${seats.length + 1}';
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

const _vacantColor = Color(0xFFE8A317);

// ───────── Screen ─────────

class RoomsSeatsScreen extends StatefulWidget {
  const RoomsSeatsScreen({super.key});

  @override
  State<RoomsSeatsScreen> createState() => _RoomsSeatsScreenState();
}

class _RoomsSeatsScreenState extends State<RoomsSeatsScreen> {
  // Sample data until rooms are stored in Firestore.
  late final List<MessRoom> _rooms = [
    MessRoom(
      name: 'Room 101',
      floor: 'Ground Floor',
      fixedRent: 5800,
      seats: [
        MessSeat(
          label: 'A',
          occupant: 'Akif Hossain',
          features: 'AC, Attached Bath',
          photos: 2,
        ),
        MessSeat(
          label: 'B',
          occupant: 'Rakib Hasan',
          features: 'AC, Attached Bath',
          photos: 1,
        ),
      ],
    ),
    MessRoom(
      name: 'Room 102',
      floor: 'Ground Floor',
      fixedRent: 5000,
      seats: [
        MessSeat(label: 'A', occupant: 'Solikath Islam'),
        MessSeat(label: 'B', occupant: 'Sourov Ahmed'),
      ],
    ),
    MessRoom(
      name: 'Room 201',
      floor: '2nd Floor',
      fixedRent: 12000,
      seats: [
        MessSeat(label: 'A', occupant: 'Saiful Alam'),
        MessSeat(label: 'B', occupant: 'Mushfiq Rahman'),
        MessSeat(label: 'C', occupant: 'Tanvir Hasan'),
        MessSeat(label: 'D'),
      ],
    ),
  ];

  MessRoom? _expanded;
  MessRoom? _editing;

  int get _occupied => _rooms.fold(0, (a, r) => a + r.occupiedCount);
  int get _totalSeats => _rooms.fold(0, (a, r) => a + r.seats.length);
  int get _vacant => _totalSeats - _occupied;

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addRoom() async {
    final data = await showAddRoomSheet(context);
    if (data == null || !mounted) return;
    final room = MessRoom(
      name: data.name,
      floor: data.floor,
      fixedRent: data.rent,
    );
    setState(() {
      _rooms.add(room);
      _expanded = room; // open it so seats can be added right away
    });
  }

  void _toggle(MessRoom room) {
    setState(() => _expanded = identical(_expanded, room) ? null : room);
  }

  void _addSeat(MessRoom room) {
    setState(() => room.seats.add(MessSeat(label: room.nextSeatLabel())));
  }

  Future<void> _toggleOccupant(MessRoom room, MessSeat seat) async {
    if (seat.occupied) {
      final ok = await _confirm(
        title: 'Remove member?',
        message: 'Remove ${seat.occupant} from Seat ${seat.label}?',
        action: 'Remove',
      );
      if (ok && mounted) setState(() => seat.occupant = null);
    } else {
      final name = await showDialog<String>(
        context: context,
        builder: (_) => Theme(
          data: buildMessLifeTheme(),
          child: _NameDialog(seatLabel: seat.label),
        ),
      );
      if (name != null && name.isNotEmpty && mounted) {
        setState(() => seat.occupant = name);
      }
    }
  }

  Future<void> _deleteSeat(MessRoom room, MessSeat seat) async {
    final ok = await _confirm(
      title: 'Delete Seat ${seat.label}?',
      message: seat.occupied
          ? '${seat.occupant} is assigned to this seat. It will be removed.'
          : 'This seat will be removed from ${room.name}.',
      action: 'Delete',
    );
    if (ok && mounted) setState(() => room.seats.remove(seat));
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
              _RoomsHeader(
                rooms: _rooms.length,
                occupied: _occupied,
                vacant: _vacant,
                onBack: () => Navigator.of(context).pop(),
                onAddRoom: _addRoom,
              ),
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(overscroll: false),
                  child: ListView(
                    physics: const ClampingScrollPhysics(),
                    keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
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
                              '${_rooms.length} ${_rooms.length == 1 ? 'room' : 'rooms'}'
                                  ' · $_totalSeats ${_totalSeats == 1 ? 'seat' : 'seats'}',
                              style: const TextStyle(
                                color: MessLifeColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final room in _rooms) ...[
                        _RoomCard(
                          key: ObjectKey(room),
                          room: room,
                          expanded: identical(_expanded, room),
                          editing: identical(_editing, room),
                          onToggle: () => _toggle(room),
                          onEdit: () => setState(() => _editing = room),
                          onSave: (name, rent) => setState(() {
                            room.name = name;
                            room.fixedRent = rent;
                            _editing = null;
                          }),
                          onAddSeat: () => _addSeat(room),
                          onOccupant: (seat) => _toggleOccupant(room, seat),
                          onDelete: (seat) => _deleteSeat(room, seat),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ),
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
    required this.rooms,
    required this.occupied,
    required this.vacant,
    required this.onBack,
    required this.onAddRoom,
  });

  final int rooms;
  final int occupied;
  final int vacant;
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
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AL-AMIN MESS',
                          style: TextStyle(
                            color: Color(0x8CFFFFFF),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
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
                          Icon(Icons.add_rounded, size: 16, color: Colors.white),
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
    required this.expanded,
    required this.editing,
    required this.onToggle,
    required this.onEdit,
    required this.onSave,
    required this.onAddSeat,
    required this.onOccupant,
    required this.onDelete,
    super.key,
  });

  final MessRoom room;
  final bool expanded;
  final bool editing;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final void Function(String name, int? rent) onSave;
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
                        : _RoomSummary(room: room, onEdit: onEdit),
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
  const _RoomSummary({required this.room, required this.onEdit});

  final MessRoom room;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final perSeat = room.perSeat;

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
                    TextSpan(text: '${room.floor}  ·  '),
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
    required this.onAddSeat,
    required this.onOccupant,
    required this.onDelete,
  });

  final MessRoom room;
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
          for (final seat in room.seats) ...[
            _SeatRow(
              seat: seat,
              rent: room.perSeat,
              onOccupant: () => onOccupant(seat),
              onDelete: () => onDelete(seat),
            ),
            const Divider(height: 1),
          ],
          InkWell(
            onTap: onAddSeat,
            child: const SizedBox(
              width: double.infinity,
              height: 46,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(Icons.add_rounded, size: 18, color: MessLifeColors.primary),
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
    required this.onOccupant,
    required this.onDelete,
  });

  final MessSeat seat;
  final int? rent;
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
          if (seat.photos > 0) ...[
            const SizedBox(width: 8),
            const Icon(
              Icons.photo_camera_outlined,
              size: 14,
              color: MessLifeColors.textSecondary,
            ),
            const SizedBox(width: 2),
            Text(
              '${seat.photos}',
              style: const TextStyle(
                color: MessLifeColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(width: 8),
          _MiniIconButton(
            icon: seat.occupied
                ? Icons.person_remove_alt_1_outlined
                : Icons.person_add_alt_1_outlined,
            onTap: onOccupant,
          ),
          const SizedBox(width: 6),
          _MiniIconButton(icon: Icons.delete_outline_rounded, onTap: onDelete),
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

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.seatLabel});

  final String seatLabel;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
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
        'Assign Seat ${widget.seatLabel}',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
        decoration: const InputDecoration(hintText: 'Member name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: const Text(
            'Assign',
            style: TextStyle(
              color: MessLifeColors.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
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