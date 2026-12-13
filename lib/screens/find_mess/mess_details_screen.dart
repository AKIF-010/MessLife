// File: lib/screens/find_mess/mess_details_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/auth_flow.dart';
import '../../services/chat_live.dart';
import '../chats_screen.dart' show openChatRoom;

typedef Data = Map<String, dynamic>;

const _deep = Color(0xFF0A2E3B);
const _green = Color(0xFF0E7C5A);
const _pale = Color(0xFFF0F8F5);
const _line = Color(0xFFCFE5DC);
const _grey = Color(0xFF5B7078);

String _money(num v) =>
    '৳${v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';

/// Public details of one mess: mess_public, to_let_posts and reviews.
/// Guests can look around; chatting with the admin or requesting a seat
/// asks them to sign in first.
class MessDetailsScreen extends StatefulWidget {
  const MessDetailsScreen({super.key, required this.messId, this.distance});
  final String messId;
  final double? distance; // metres
  @override
  State<MessDetailsScreen> createState() => _MessDetailsScreenState();
}

class _MessDetailsScreenState extends State<MessDetailsScreen> {
  final _db = FirebaseFirestore.instance;
  late final _mess = _db.collection('mess_public').doc(widget.messId).get();
  late final _posts = _db
      .collection('to_let_posts')
      .where('mess_id', isEqualTo: widget.messId)
      .where('status', isEqualTo: 'active')
      .where('is_hidden_by_report', isEqualTo: false)
      .get();
  late final _reviews = _db
      .collection('reviews')
      .where('mess_id', isEqualTo: widget.messId)
      .where('is_hidden', isEqualTo: false)
      .limit(50)
      .get();
  int _photo = 0;
  bool _sending = false;

  void _say(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t)));
  }

  // ───────── chat with the admin (login first) ─────────

  Future<void> _chatOwner(Data mess) async {
    if (_sending) return;
    // not signed in -> Login (-> verify -> registration), then back to this page
    final ok = await AuthFlow.ensureReady(context, reasonKey: 'reasonChat');
    if (!ok || !mounted) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final adminId = '${mess['admin_id'] ?? ''}';
    final adminName = '${mess['admin_first_name'] ?? ''}'.trim().isEmpty
        ? 'Admin'
        : '${mess['admin_first_name']}'.trim();
    if (adminId.isEmpty) return _say('This mess has no admin to chat with yet.');
    if (adminId == user.uid) return _say('This is your own mess.');

    setState(() => _sending = true);
    try {
      ChatLive.instance.start();
      final me = (await _db.collection('users').doc(user.uid).get()).data() ?? {};
      var myName = '${me['first_name'] ?? ''} ${me['last_name'] ?? ''}'.trim();
      if (myName.isEmpty) myName = 'User';

      final roomId = await ChatLive.instance.ensureExternalChat(
        messId: widget.messId,
        messName: '${mess['mess_name'] ?? ''}',
        adminId: adminId,
        adminName: adminName,
        myName: myName,
      );
      if (!mounted) return;
      await openChatRoom(
        context,
        roomId: roomId,
        title: adminName,
        names: {user.uid: myName, adminId: adminName},
      );
    } on FirebaseException catch (e) {
      _say(e.code == 'unavailable'
          ? 'No connection. Check your internet.'
          : 'Could not open the chat (${e.code}).');
    } catch (e) {
      _say('Could not open the chat.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ───────── request a seat (login first) ─────────

  Future<void> _requestSeat(Data mess) async {
    if (_sending) return;
    final ok = await AuthFlow.ensureReady(context, reasonKey: 'reasonJoin');
    if (!ok || !mounted) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _sending = true);
    try {
      final userRef = _db.collection('users').doc(user.uid);
      final u = (await userRef.get()).data() ?? {};
      final gender = u['gender'];
      final type = mess['gender_type'];
      if (u['current_mess_id'] != null) return _say('You are already in a mess.');
      if (u['pending_request_id'] != null) {
        return _say('You already have a pending request.');
      }
      if (u['onboarding_complete'] != true || gender == null) {
        return _say('Complete your profile first.');
      }
      if (type != 'mixed' && type != gender) {
        return _say('This mess is for $type members only.');
      }
      final req = _db.collection('join_requests').doc();
      final batch = _db.batch()
        ..set(req, {
          'request_id': req.id,
          'mess_id': widget.messId,
          'mess_name': mess['mess_name'],
          'requester_id': user.uid,
          'requester_name':
          '${u['first_name'] ?? ''} ${u['last_name'] ?? ''}'.trim(),
          'requester_photo': u['photo_url'] ?? '',
          'requester_phone': u['phone'] ?? '',
          'requester_gender': gender,
          if (type == 'mixed') 'acknowledged_gender_type': 'mixed',
          'status': 'pending',
          'source': 'to_let_post',
          'requested_at': DateTime.now().toUtc().toIso8601String(),
        })
        ..update(userRef, {'pending_request_id': req.id});
      await batch.commit();
      _say('Request sent.');
    } on FirebaseException catch (e) {
      _say('Could not send request (${e.code}).');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Data>>(
      future: _mess,
      builder: (context, snap) {
        final m = snap.data?.data();
        if (m == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: snap.connectionState != ConnectionState.done
                  ? const CircularProgressIndicator()
                  : const Text('Could not load this mess.'),
            ),
          );
        }
        return DefaultTabController(
          length: 3,
          child: Scaffold(
            backgroundColor: _pale,
            body: Column(children: [
              _photos(m),
              _summary(m),
              const Material(
                color: Colors.white,
                child: TabBar(
                  labelColor: _green,
                  unselectedLabelColor: _grey,
                  indicatorColor: _green,
                  tabs: [
                    Tab(text: 'Overview'),
                    Tab(text: 'Rooms & Pricing'),
                    Tab(text: 'Reviews'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                    children: [_overview(m), _rooms(), _reviewList(m)]),
              ),
            ]),
            bottomNavigationBar: _actions(m),
          ),
        );
      },
    );
  }

  Widget _photos(Data m) {
    final images = List<String>.from(m['mess_images'] ?? []);
    const house = Center(child: Text('🏠', style: TextStyle(fontSize: 72)));
    final d = widget.distance;
    return Container(
      height: 230,
      color: _deep,
      child: Stack(fit: StackFit.expand, children: [
        if (images.isEmpty)
          house
        else
          PageView.builder(
            itemCount: images.length,
            onPageChanged: (i) => setState(() => _photo = i),
            itemBuilder: (_, i) => Image.network(images[i],
                fit: BoxFit.cover, errorBuilder: (_, _, _) => house),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Stack(children: [
              IconButton.filledTonal(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back)),
              Align(
                alignment: Alignment.topRight,
                child: IconButton.filledTonal(
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(
                        text: '${m['mess_name']}, ${m['area_name'] ?? ''}'));
                    _say('Mess name and area copied.');
                  },
                ),
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Wrap(spacing: 8, children: [
                  Chip(
                      label: Text(
                          m['is_to_let_open'] == true ? 'To-Let' : 'Full')),
                  if (d != null)
                    Chip(
                        label: Text(
                            '${(d / 1000).toStringAsFixed(1)} km away')),
                ]),
              ),
              if (images.length > 1)
                Align(
                  alignment: Alignment.bottomRight,
                  child: Chip(label: Text('${_photo + 1} / ${images.length}')),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _summary(Data m) {
    final rent = (m['min_rent'] ?? m['default_rent'] ?? 0) as num;
    final rating = (m['average_rating'] ?? 0) as num;
    Widget stat(String v, String label) => Expanded(
      child: Column(children: [
        Text(v,
            style: const TextStyle(
                fontWeight: FontWeight.w800, color: _deep)),
        Text(label, style: const TextStyle(fontSize: 10, color: _grey)),
      ]),
    );
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${m['mess_name'] ?? ''}',
                style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: _deep)),
          ),
          const Icon(Icons.star_rounded, color: Colors.orange, size: 18),
          Text(
              ' ${rating.toStringAsFixed(1)} (${((m['review_count'] ?? 0) as num).round()})'),
        ]),
        Text('${m['area_name'] ?? ''}', style: const TextStyle(color: _grey)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              color: _pale,
              border: Border.all(color: _line),
              borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            stat(_money(rent), 'RENT /MO'),
            stat('${((m['available_seat_count'] ?? 0) as num).round()} free',
                'SEATS'),
            stat('${((m['total_active_members'] ?? 0) as num).round()}',
                'MEMBERS'),
            stat('${m['gender_type'] ?? '-'}'.toUpperCase(), 'FOR'),
          ]),
        ),
      ]),
    );
  }

  Widget _card(String title, Widget child) => Card(
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _grey)),
            const SizedBox(height: 8),
            child,
          ]),
    ),
  );

  Widget _overview(Data m) {
    final meals = List<String>.from(m['meal_slots_enabled'] ?? []);
    final facilities = [
      ...List<String>.from(m['facility_keys'] ?? []),
      ...List<String>.from(m['custom_facilities'] ?? []),
    ];
    Widget chips(List<String> items) => items.isEmpty
        ? const Text('Not added yet')
        : Wrap(spacing: 8, runSpacing: 4, children: [
      for (final i in items) Chip(label: Text(i.replaceAll('_', ' ')))
    ]);
    return ListView(padding: const EdgeInsets.all(16), children: [
      _card('ABOUT', Text('${m['description'] ?? 'No description yet'}')),
      _card('NEARBY LANDMARK', Text('${m['landmark'] ?? 'Not added yet'}')),
      _card('MEAL SYSTEM', chips(meals)),
      _card('FACILITIES', chips(facilities)),
    ]);
  }

  Widget _rooms() => FutureBuilder<QuerySnapshot<Data>>(
    future: _posts,
    builder: (context, s) {
      if (s.hasError) {
        return const Center(child: Text('Could not load rooms.'));
      }
      if (!s.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final posts = s.data!.docs.map((d) => d.data()).toList();
      if (posts.isEmpty) {
        return const Center(child: Text('No seats are listed right now.'));
      }
      return ListView(padding: const EdgeInsets.all(16), children: [
        for (final p in posts) _post(p),
      ]);
    },
  );

  Widget _post(Data p) {
    Widget row(String label, Object? v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(label)),
        Text(v is num ? _money(v) : 'Not stated',
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ]),
    );
    final total = ['rent', 'estimated_meal_cost', 'service_charge']
        .fold<num>(0, (sum, k) => sum + ((p[k] as num?) ?? 0));
    final photos = (p['photo_urls'] as List?)?.length ?? 0;
    return _card(
      '${p['room_name'] ?? p['title'] ?? 'Seat'} · ${p['seat_label'] ?? ''}',
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Floor: ${p['floor'] ?? '-'} · $photos photo(s)',
            style: const TextStyle(color: _grey)),
        row('Monthly rent', p['rent']),
        row('Meal cost (estimate)', p['estimated_meal_cost']),
        row('Service charge', p['service_charge']),
        row('Security deposit (one-time)', p['deposit_amount']),
        row('Advance (one-time)', p['advance_amount']),
        const Divider(),
        row('Est. monthly total', total),
      ]),
    );
  }

  Widget _reviewList(Data m) => FutureBuilder<QuerySnapshot<Data>>(
    future: _reviews,
    builder: (context, s) {
      if (s.hasError) {
        return const Center(child: Text('Log in to see reviews.'));
      }
      if (!s.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final list = s.data!.docs.map((d) => d.data()).toList()
        ..sort(
                (a, b) => '${b['timestamp']}'.compareTo('${a['timestamp']}'));
      if (list.isEmpty) return const Center(child: Text('No reviews yet.'));
      num stars(Data r) => (r['ratings']?['overall'] ?? 0) as num;
      return ListView(padding: const EdgeInsets.all(16), children: [
        _card(
          'RATINGS',
          Column(children: [
            for (var n = 5; n >= 1; n--)
              Row(children: [
                SizedBox(width: 16, child: Text('$n')),
                Expanded(
                  child: LinearProgressIndicator(
                    color: Colors.orange,
                    backgroundColor: _line,
                    value:
                    list.where((r) => stars(r).round() == n).length /
                        list.length,
                  ),
                ),
              ]),
          ]),
        ),
        for (final r in list)
          _card(
            '${r['reviewer_name'] ?? 'Member'} · ${'★' * stars(r).round()} · ${'${r['timestamp'] ?? ''}'.split('T').first}',
            Text('${r['comment'] ?? ''}'),
          ),
      ]);
    },
  );

  Widget _actions(Data m) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _sending ? null : () => _chatOwner(m),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Chat Owner'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _deep),
            onPressed: _sending || m['is_to_let_open'] != true
                ? null
                : () => _requestSeat(m),
            child: Text(_sending ? 'Please wait…' : 'Request a Seat →'),
          ),
        ),
      ]),
    ),
  );
}