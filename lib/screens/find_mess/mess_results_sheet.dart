// File: lib/screens/find_mess/mess_results_sheet.dart
import 'package:flutter/material.dart';

import '../../models/mess.dart';
import 'fm_theme.dart';

/// Draggable bottom sheet that lists the nearby messes.
class MessResultsSheet extends StatelessWidget {
  const MessResultsSheet({
    super.key,
    required this.messes,
    required this.title,
    required this.subtitle,
    required this.loading,
    required this.failed,
    required this.selectedId,
    required this.extent,
    required this.onSelect,
    required this.onOpen,
    required this.onRetry,
  });

  final List<Mess> messes;
  final String title;
  final String subtitle;
  final bool loading;
  final bool failed;
  final String? selectedId;
  final ValueNotifier<double> extent;
  final ValueChanged<Mess> onSelect;
  final ValueChanged<Mess> onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // selected mess first
    final list = [...messes];
    final i = list.indexWhere((m) => m.id == selectedId);
    if (i > 0) list.insert(0, list.removeAt(i));

    return NotificationListener<DraggableScrollableNotification>(
      onNotification: (n) {
        if ((n.extent - extent.value).abs() > 0.001) extent.value = n.extent;
        return false;
      },
      child: DraggableScrollableSheet(
        initialChildSize: 0.40,
        minChildSize: 0.16,
        maxChildSize: 0.88,
        snap: true,
        snapSizes: const [0.40],
        builder: (context, controller) {
          return Container(
            decoration: const BoxDecoration(
              gradient: FM.gradient,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 24)],
            ),
            child: ListView(
              controller: controller,
              padding: EdgeInsets.only(
                  bottom: 24 + MediaQuery.of(context).padding.bottom),
              children: [
                _header(),
                if (loading && messes.isEmpty)
                  ...List.generate(2, (_) => const _SkeletonCard())
                else if (failed)
                  _message(Icons.cloud_off_rounded, 'Could not load messes',
                      'Check your connection and try again.',
                      action: TextButton(
                          onPressed: onRetry,
                          child: const Text('Retry',
                              style: TextStyle(color: FM.neon))))
                else if (messes.isEmpty)
                    _message(Icons.home_work_outlined, 'No messes listed here yet',
                        'Try another area, or move the map and tap “Search this area”.')
                  else
                    ...list.map((m) => _MessCard(
                      mess: m,
                      selected: m.id == selectedId,
                      onTap: () => onSelect(m),
                      onOpen: () => onOpen(m),
                    )),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
    child: Column(
      children: [
        Container(
          width: 38,
          height: 4,
          decoration: BoxDecoration(
              color: Colors.white24, borderRadius: BorderRadius.circular(4)),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.place_outlined,
                          size: 13, color: FM.sub),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(subtitle,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: FM.sub, fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: FM.neon.withAlpha(36),
                borderRadius: BorderRadius.circular(20),
              ),
              child: loading
                  ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: FM.neon))
                  : Text('${messes.length} found',
                  style: const TextStyle(
                      color: FM.neon,
                      fontSize: 12,
                      fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _message(IconData icon, String t, String s, {Widget? action}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(30, 20, 30, 10),
        child: Column(
          children: [
            Icon(icon, color: FM.mint, size: 40),
            const SizedBox(height: 12),
            Text(t,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(s,
                textAlign: TextAlign.center,
                style: const TextStyle(color: FM.sub, fontSize: 12.5, height: 1.4)),
            if (action != null) action,
          ],
        ),
      );
}

class _MessCard extends StatelessWidget {
  const _MessCard({
    required this.mess,
    required this.selected,
    required this.onTap,
    required this.onOpen,
  });
  final Mess mess;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final statusColor = mess.isToLet ? FM.neon : FM.full;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: FM.glass,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: selected ? FM.neon : FM.stroke, width: selected ? 1.6 : 1),
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius:
                const BorderRadius.vertical(top: Radius.circular(19)),
                child: SizedBox(
                  height: 118,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _photo(),
                      Positioned(
                        left: 10,
                        top: 10,
                        child: _chip(
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                    color: statusColor,
                                    shape: BoxShape.circle)),
                            const SizedBox(width: 5),
                            Text(mess.isToLet ? 'To-Let' : 'Full',
                                style: TextStyle(
                                    color: statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800)),
                          ]),
                        ),
                      ),
                      if (mess.ratingCount > 0)
                        Positioned(
                          right: 10,
                          top: 10,
                          child: _chip(Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.star_rounded,
                                    color: Color(0xFFFFB84D), size: 13),
                                const SizedBox(width: 3),
                                Text(mess.rating.toStringAsFixed(1),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800)),
                                Text(' (${mess.ratingCount})',
                                    style: const TextStyle(
                                        color: FM.sub, fontSize: 10)),
                              ])),
                        ),
                      Positioned(
                        left: 10,
                        bottom: 10,
                        child: _chip(Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.near_me_rounded,
                                  color: FM.mint, size: 12),
                              const SizedBox(width: 4),
                              Text(mess.distanceLabel,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800)),
                            ])),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(mess.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Row(children: [
                            const Icon(Icons.place_outlined,
                                size: 13, color: FM.sub),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                mess.isToLet && mess.vacantSeats > 0
                                    ? '${mess.area} · ${mess.vacantSeats} seat${mess.vacantSeats > 1 ? 's' : ''} open'
                                    : mess.area,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: FM.sub, fontSize: 12),
                              ),
                            ),
                          ]),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('৳${mess.rent}',
                            style: const TextStyle(
                                color: FM.neon,
                                fontSize: 17,
                                fontWeight: FontWeight.w800)),
                        const Text('/month',
                            style: TextStyle(color: FM.sub, fontSize: 10.5)),
                      ],
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: onOpen,
                      icon: const Icon(Icons.chevron_right_rounded,
                          color: FM.mint),
                      visualDensity: VisualDensity.compact,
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

  Widget _photo() {
    final fallback = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B4A52), Color(0xFF0E7C5A)]),
      ),
      child: const Center(child: Text('🏠', style: TextStyle(fontSize: 44))),
    );
    final url = mess.photoUrl;
    if (url == null || url.isEmpty) return fallback;
    return Image.network(url,
        fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback);
  }

  Widget _chip(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xB30A2E3B),
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
    height: 190,
    decoration: BoxDecoration(
      color: FM.glass,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: FM.stroke),
    ),
  );
}