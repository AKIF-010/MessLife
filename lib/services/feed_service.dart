// File: lib/services/feed_service.dart
// Live data for the "Activity & Notices" screen and the bell dot on Home.
//
// Reads only (plan 3.2.4 / 3.2.6 + firestore.rules):
//   messes/{messId}/notices        members: status == 'published' and audience
//                                  all|members; admin / managers: every published one
//   messes/{messId}/activity_logs  active members; written by the server only
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/firestore_paths.dart';

enum FeedKind { activity, notice }

class FeedItem {
  const FeedItem({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.time,
    this.category = '',
    this.byline = '',
    this.pinned = false,
    this.important = false,
  });

  final FeedKind kind;
  final String id;
  final String title;

  /// Activity: "By Bayezid · ৳2,000". Notice: the full notice text.
  final String subtitle;
  final DateTime time; // UTC; epoch 0 when the document has no valid date
  final String category; // activity_logs.category
  final String byline; // notice: "Posted by ..."
  final bool pinned;
  final bool important;
}

/// Which mess to read and whether the user may see manager-only notices.
class FeedScope {
  const FeedScope(this.messId, this.isManager);
  final String messId;
  final bool isManager;
}

class FeedService {
  FeedService._();
  static final FeedService instance = FeedService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Bumped every time the user has looked at the feed, so the bell dot on
  /// Home refreshes.
  final ValueNotifier<int> seenTick = ValueNotifier<int>(0);

  static final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  static DateTime _parse(Object? v) {
    if (v is Timestamp) return v.toDate().toUtc();
    if (v is String) return DateTime.tryParse(v)?.toUtc() ?? _epoch;
    return _epoch;
  }

  // ───────── who / which mess ─────────

  /// users/{uid}.current_mess_id + the member document. Null = not in a mess.
  Future<FeedScope?> scopeOf(String uid) async {
    final u = (await _db.user(uid).get()).data();
    final id = (u?['current_mess_id'] as String?) ?? '';
    if (id.isEmpty) return null;
    final me = (await _db.members(id).doc(uid).get()).data();
    if (me == null || me['is_active'] != true) return null;
    final manager = me['role'] == 'admin' || me['is_manager'] == true;
    return FeedScope(id, manager);
  }

  // ───────── live streams ─────────

  /// Newest 100 entries. "notice" entries are skipped: they already show on the
  /// Notices tab.
  Stream<List<FeedItem>> activityStream(String messId) {
    return _db
        .mess(messId)
        .collection('activity_logs')
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => [
      for (final d in snap.docs)
        if ((d.data()['category'] ?? '') != 'notice')
          _activityItem(d.id, d.data()),
    ]);
  }

  /// Published notices. Scheduled (publish_at in the future) and expired
  /// (expires_at in the past) ones are hidden. No orderBy on purpose: that
  /// would need a composite index; the screen sorts them.
  Stream<List<FeedItem>> noticeStream(String messId, {required bool manager}) {
    Query<Map<String, dynamic>> q = _db
        .mess(messId)
        .collection('notices')
        .where('status', isEqualTo: 'published');
    if (!manager) q = q.where('audience', whereIn: const ['all', 'members']);
    return q.limit(200).snapshots().map((snap) {
      final now = DateTime.now().toUtc();
      final out = <FeedItem>[];
      for (final d in snap.docs) {
        final m = d.data();
        final publishAt = m['publish_at'] == null ? null : _parse(m['publish_at']);
        final expiresAt = m['expires_at'] == null ? null : _parse(m['expires_at']);
        if (publishAt != null && publishAt.isAfter(now)) continue;
        if (expiresAt != null &&
            expiresAt.millisecondsSinceEpoch > 0 &&
            expiresAt.isBefore(now)) {
          continue;
        }
        final by = ((m['posted_by_name'] as String?) ?? '').trim();
        out.add(FeedItem(
          kind: FeedKind.notice,
          id: d.id,
          title: ((m['title'] as String?) ?? '').trim(),
          subtitle: ((m['body'] as String?) ?? '').trim(),
          time: _parse(m['posted_at']),
          byline: by.isEmpty ? '' : 'Posted by $by',
          pinned: m['is_pinned'] == true,
          important: m['is_important'] == true,
        ));
      }
      return out;
    });
  }

  FeedItem _activityItem(String id, Map<String, dynamic> m) {
    final summary = ((m['summary'] as String?) ?? '').trim();
    final action = ((m['action_type'] as String?) ?? '').trim();
    final by = ((m['performed_by_name'] as String?) ?? '').trim();
    final amount = m['amount'];
    final parts = <String>[
      if (by.isNotEmpty) 'By $by',
      if (amount is num && amount > 0) _taka(amount),
    ];
    return FeedItem(
      kind: FeedKind.activity,
      id: id,
      title: summary.isNotEmpty ? summary : _humanize(action),
      subtitle: parts.join(' · '),
      time: _parse(m['timestamp']),
      category: ((m['category'] as String?) ?? 'system').trim(),
    );
  }

  static String _humanize(String action) {
    if (action.isEmpty) return 'Activity';
    final s = action.replaceAll('_', ' ');
    return s[0].toUpperCase() + s.substring(1);
  }

  static String _taka(num n) {
    final s = n.abs().round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return '৳$b';
  }

  // ───────── "NEW" tracking (this device only, no Firestore writes) ─────────

  String _seenKey(String uid, String messId) => 'feed_seen_${uid}_$messId';

  /// When the user last looked at the feed. First time ever = now, so old
  /// history is not flagged as NEW.
  Future<DateTime> lastSeen(String uid, String messId) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_seenKey(uid, messId));
    final parsed = raw == null ? null : DateTime.tryParse(raw);
    if (parsed != null) return parsed.toUtc();
    final now = DateTime.now().toUtc();
    await p.setString(_seenKey(uid, messId), now.toIso8601String());
    return now;
  }

  Future<void> markSeen(String uid, String messId) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _seenKey(uid, messId),
      DateTime.now().toUtc().toIso8601String(),
    );
    seenTick.value++;
  }

  /// Number of activity + notices newer than the last visit. Live: it changes
  /// when something new arrives and drops to 0 after the feed was opened.
  Stream<int> unreadCount(String uid) {
    late final StreamController<int> ctrl;
    StreamSubscription<List<FeedItem>>? aSub;
    StreamSubscription<List<FeedItem>>? nSub;
    var activity = const <FeedItem>[];
    var notices = const <FeedItem>[];
    DateTime? seen;
    String? messId;

    void emit() {
      final s = seen;
      if (ctrl.isClosed || s == null) return;
      ctrl.add(activity.where((i) => i.time.isAfter(s)).length +
          notices.where((i) => i.time.isAfter(s)).length);
    }

    Future<void> reloadSeen() async {
      final id = messId;
      if (id == null) return;
      seen = await lastSeen(uid, id);
      emit();
    }

    ctrl = StreamController<int>(
      onListen: () async {
        try {
          final scope = await scopeOf(uid);
          if (ctrl.isClosed) return;
          if (scope == null) {
            ctrl.add(0);
            return;
          }
          messId = scope.messId;
          seen = await lastSeen(uid, scope.messId);
          aSub = activityStream(scope.messId).listen((v) {
            activity = v;
            emit();
          }, onError: (Object _) {});
          nSub = noticeStream(scope.messId, manager: scope.isManager).listen((v) {
            notices = v;
            emit();
          }, onError: (Object _) {});
          seenTick.addListener(reloadSeen);
        } catch (_) {
          if (!ctrl.isClosed) ctrl.add(0);
        }
      },
      onCancel: () async {
        seenTick.removeListener(reloadSeen);
        await aSub?.cancel();
        await nSub?.cancel();
      },
    );
    return ctrl.stream;
  }
}