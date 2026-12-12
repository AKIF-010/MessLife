// File: lib/screens/mess_setup_card.dart
// Dashboard card that shows what was entered in "Create a mess", live from
// Firestore (messes/{id}): rooms, seats, seat rent, utility per head, meals,
// rent due day and meal cutoff. It updates as soon as the admin changes them.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'dashboard_screen.dart' show MessLifeColors;

class MessSetupCard extends StatefulWidget {
  const MessSetupCard({super.key});

  @override
  State<MessSetupCard> createState() => _MessSetupCardState();
}

class _MessSetupCardState extends State<MessSetupCard> {
  final _db = FirebaseFirestore.instance;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _messSub;
  String? _messId;
  Map<String, dynamic>? _mess;

  @override
  void initState() {
    super.initState();
    final uid = AuthService.instance.currentUser?.uid;
    if (uid == null) return;
    _userSub = _db.collection('users').doc(uid).snapshots().listen((s) {
      final id = s.data()?['current_mess_id'] as String?;
      if (id == _messId) return;
      _messId = id;
      _messSub?.cancel();
      _messSub = null;
      if (id == null) {
        if (mounted) setState(() => _mess = null);
        return;
      }
      _messSub = _db.collection('messes').doc(id).snapshots().listen((m) {
        if (mounted) setState(() => _mess = m.data());
      }, onError: (_) {});
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _userSub?.cancel();
    _messSub?.cancel();
    super.dispose();
  }

  static double _n(dynamic v) => v is num ? v.toDouble() : 0.0;

  static String _taka(num n) {
    final s = n.abs().round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return '৳$b';
  }

  static String _ordinal(int d) {
    if (d >= 11 && d <= 13) return '${d}th';
    return switch (d % 10) {
      1 => '${d}st',
      2 => '${d}nd',
      3 => '${d}rd',
      _ => '${d}th',
    };
  }

  /// "22:00" -> "10:00 PM"
  static String _cutoff(String hhmm) {
    final p = hhmm.split(':');
    if (p.length != 2) return hhmm;
    final h = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    if (h == null || m == null) return hhmm;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    final d = _mess;
    if (d == null) return const SizedBox.shrink();

    final cap = (d['capacity'] as Map?) ?? const {};
    final fin = (d['finance_settings'] as Map?) ?? const {};
    final slots = (d['meal_slots'] as Map?) ?? const {};

    final rooms = _n(cap['room_count']).round();
    final seats = _n(cap['seat_count']).round();
    final occupied = _n(cap['occupied_seat_count']).round();
    final vacant = (seats - occupied).clamp(0, seats);
    final rent = _n(d['default_rent']);
    final util = _n(fin['utility_estimate_per_member']);
    final dueDay = _n(fin['rent_due_day']).round();
    final cutoff = (d['meal_cutoff_time'] as String?) ?? '';
    final area = ((d['area_name'] as String?) ?? '').trim();
    final meals = [
      for (final s in const ['breakfast', 'lunch', 'dinner'])
        if ((slots[s] as Map?)?['enabled'] == true)
          s[0].toUpperCase() + s.substring(1),
    ];

    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.navy,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: MessLifeColors.textSecondary,
            ),
          ),
        ],
      ),
    );

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: MessLifeColors.textPrimary,
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MessLifeColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'MESS SETUP',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
              ),
              if (area.isNotEmpty)
                Flexible(
                  child: Text(
                    area,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: MessLifeColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              children: [
                stat('$rooms', rooms == 1 ? 'ROOM' : 'ROOMS'),
                const VerticalDivider(
                    width: 1, color: MessLifeColors.border),
                stat('$occupied/$seats', 'SEATS TAKEN'),
                const VerticalDivider(
                    width: 1, color: MessLifeColors.border),
                stat('$vacant', 'VACANT'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, color: MessLifeColors.paleGreen),
          row('Seat rent', _taka(rent)),
          const Divider(height: 1, color: MessLifeColors.paleGreen),
          row('Utility per head', _taka(util)),
          const Divider(height: 1, color: MessLifeColors.paleGreen),
          row('Rent due', dueDay > 0 ? '${_ordinal(dueDay)} of month' : '—'),
          const Divider(height: 1, color: MessLifeColors.paleGreen),
          row('Meal change cutoff', cutoff.isEmpty ? '—' : _cutoff(cutoff)),
          const Divider(height: 1, color: MessLifeColors.paleGreen),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                const Text(
                  'Meals',
                  style: TextStyle(
                    fontSize: 13,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final m in meals)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: MessLifeColors.mintTint,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: MessLifeColors.border),
                        ),
                        child: Text(
                          m,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: MessLifeColors.primary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}