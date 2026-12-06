// File: lib/screens/to_let_screen.dart
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

String _taka(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '৳$b';
}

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

class _Listing {
  _Listing({
    required this.id,
    required this.roomName,
    this.seat = '',
    this.floor = '',
    this.forMale = true,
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
    this.photos = 0,
    required this.posted,
    this.views = 0,
    this.active = true,
  })  : facilities = facilities ?? <String>{},
        kitchen = kitchen ?? <String>{},
        water = water ?? <String>{},
        fuel = fuel ?? <String>{};

  final String id;
  final String roomName;
  final String seat;
  final String floor;
  final bool forMale;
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
  final int photos;
  final DateTime posted;
  final int views;
  bool active;

  String get subtitle =>
      [floor, seat].where((e) => e.trim().isNotEmpty).join(' · ');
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
  int _tab = 0; // 0 = Active, 1 = All
  final Set<String> _filters = {};
  String? _confirmDeleteId;

  // Sample data until listings are stored in Firestore.
  final List<_Listing> _items = [
    _Listing(
      id: '1',
      roomName: 'Room 201',
      seat: 'Seat 4',
      floor: '2nd Floor',
      forMale: true,
      isMess: true,
      availableFrom: DateTime(2026, 9),
      seats: 3,
      rent: 3000,
      mealRate: 1800,
      facilities: {'Fan', 'Balcony', 'Attached Bath'},
      hasCook: true,
      water: {'Boiled'},
      fuel: {'Line Gas'},
      description: 'বালকনি আছে, বাথরুম সংযুক্ত। আলোবাতাস সমৃদ্ধ ও পরিষ্কার পরিচ্ছন্ন।',
      photos: 3,
      posted: DateTime(2026, 8, 5),
      views: 47,
    ),
  ];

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

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openForm([_Listing? listing]) async {
    final res = await Navigator.of(context).push<_Listing>(
      MaterialPageRoute(builder: (_) => _ListingFormScreen(initial: listing)),
    );
    if (res == null || !mounted) return;
    setState(() {
      final i = _items.indexWhere((e) => e.id == res.id);
      if (i >= 0) {
        _items[i] = res;
      } else {
        _items.insert(0, res);
      }
      _confirmDeleteId = null;
    });
    _snack('Listing saved');
  }

  void _toggleActive(_Listing l) {
    setState(() {
      l.active = !l.active;
      _confirmDeleteId = null;
    });
    _snack(l.active ? 'Listing published' : 'Listing unpublished');
  }

  void _delete(_Listing l) {
    setState(() {
      _items.removeWhere((e) => e.id == l.id);
      _confirmDeleteId = null;
    });
    _snack('Listing deleted');
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;

    return _Page(
      header: _header(),
      body: list.isEmpty
          ? _EmptyState(
        filtered: _filters.isNotEmpty && _items.isNotEmpty,
        onCreate: () => _openForm(),
      )
          : ListView.separated(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (_, i) {
          final l = list[i];
          return _ListingCard(
            listing: l,
            confirmingDelete: _confirmDeleteId == l.id,
            onEdit: () => _openForm(l),
            onToggle: () => _toggleActive(l),
            onAskDelete: () => setState(() => _confirmDeleteId = l.id),
            onConfirmDelete: () => _delete(l),
            onKeep: () => setState(() => _confirmDeleteId = null),
          );
        },
      ),
    );
  }

  Widget _header() {
    final active = _activeCount;
    final inactive = _items.length - active;
    final views = _items.fold<int>(0, (s, e) => s + e.views);

    return _GradHeader(
      icon: Icons.arrow_back_rounded,
      onLeading: () => Navigator.of(context).maybePop(),
      label: 'AL-AMIN MESS',
      title: 'To-Let Posts',
      trailing: _NewPostButton(onTap: () => _openForm()),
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
    required this.confirmingDelete,
    required this.onEdit,
    required this.onToggle,
    required this.onAskDelete,
    required this.onConfirmDelete,
    required this.onKeep,
  });

  final _Listing listing;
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
          const Positioned(
            left: 14,
            bottom: 10,
            child: Text(
              'AL-AMIN MESS',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0.9,
                fontWeight: FontWeight.w800,
                color: Color(0xFFD5E6E8),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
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

  List<Widget> _infoTags(_Listing l) => [
    _Tag(
      'From ${_monthYear(l.availableFrom)}',
      MessLifeColors.paleGreen,
      MessLifeColors.primary,
      icon: Icons.calendar_today_outlined,
    ),
    if (l.forMale)
      const _Tag(
        'Male',
        MessLifeColors.informationBackground,
        MessLifeColors.information,
        emoji: '👨',
      )
    else
      const _Tag(
        'Female',
        Color(0xFFFCE8F1),
        Color(0xFFB02A6B),
        emoji: '👩',
      ),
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
  const _ListingFormScreen({this.initial});
  final _Listing? initial;

  @override
  State<_ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<_ListingFormScreen> {
  late bool _male;
  late bool _mess;
  late DateTime _from;
  late int _seats;
  bool? _hasCook;
  late int _photos;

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

    _male = l?.forMale ?? true;
    _mess = l?.isMess ?? true;
    _from = l?.availableFrom ?? DateTime(now.year, now.month);
    _seats = l?.seats ?? 1;
    _hasCook = l?.hasCook;
    _photos = l?.photos ?? 0;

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

  void _save() {
    final room = _editing ? widget.initial!.roomName : _room.text.trim();
    if (room.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Enter a room name')));
      return;
    }
    final rent = int.tryParse(_rent.text.trim());
    final meal = int.tryParse(_meal.text.trim());
    final old = widget.initial;

    Navigator.of(context).pop(
      _Listing(
        id: old?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        roomName: room,
        seat: _editing ? old!.seat : _seatLabel.text.trim(),
        floor: _editing ? old!.floor : _floor.text.trim(),
        forMale: _male,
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
        photos: _photos,
        posted: old?.posted ?? DateTime.now(),
        views: old?.views ?? 0,
        active: old?.active ?? true,
      ),
    );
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
            child: Row(
              children: [
                _BigChoice(
                  label: 'Male',
                  emoji: '👨',
                  selected: _male,
                  onTap: () => setState(() => _male = true),
                ),
                const SizedBox(width: 10),
                _BigChoice(
                  label: 'Female',
                  emoji: '👩',
                  selected: !_male,
                  onTap: () => setState(() => _male = false),
                ),
              ],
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
                                [old!.roomName, old.seat]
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
            child: TextField(
              controller: _desc,
              minLines: 4,
              maxLines: 6,
              style: const TextStyle(fontSize: 14, height: 1.4),
              decoration: _dec(
                'Describe the room — facilities, rules, surroundings…',
              ),
            ),
          ),
          _Section(
            title: 'Photos',
            trailing: Text(
              '$_photos/5',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: MessLifeColors.textSecondary,
              ),
            ),
            child: LayoutBuilder(
              builder: (context, c) {
                final tile = (c.maxWidth - 20) / 3;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (var i = 0; i < 5; i++)
                      _PhotoTile(
                        width: tile,
                        index: i,
                        filled: i < _photos,
                        // Placeholder: wire to image_picker + Storage later.
                        onTap: () => setState(
                              () => i < _photos ? _photos-- : _photos++,
                        ),
                      ),
                  ],
                );
              },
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

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.width,
    required this.index,
    required this.filled,
    required this.onTap,
  });

  final double width;
  final int index;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.photo_camera_outlined,
          size: 18,
          color: filled ? MessLifeColors.primary : MessLifeColors.textSecondary,
        ),
        const SizedBox(height: 6),
        Text(
          filled ? 'Photo ${index + 1}' : 'Add',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: filled
                ? MessLifeColors.primary
                : MessLifeColors.textSecondary,
          ),
        ),
      ],
    );

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: 72,
        child: filled
            ? Container(
          decoration: BoxDecoration(
            color: const Color(0xFFDDF0E6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: MessLifeColors.primary, width: 1.3),
          ),
          child: content,
        )
            : CustomPaint(
          painter: _DashedPainter(
            color: MessLifeColors.primary.withValues(alpha: 0.35),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF2F9F5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

class _DashedPainter extends CustomPainter {
  const _DashedPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(14),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final PathMetric m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPainter old) => old.color != color;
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