
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'live_mess.dart';

class ChatRoomInfo {
  const ChatRoomInfo({
    required this.id,
    required this.type,
    required this.participants,
    required this.lastMessage,
    required this.lastAt,
    required this.lastSender,
    required this.unread,
    required this.names,
  });

  final String id;
  final String type; // group | internal | external
  final List<String> participants;
  final String lastMessage;
  final DateTime? lastAt;
  final String lastSender;
  final int unread; // for the signed-in user
  final Map<String, String> names;
}

class ChatMsg {
  const ChatMsg({
    required this.id,
    required this.text,
    required this.senderId,
    required this.at,
    required this.pending,
  });

  final String id;
  final String text;
  final String senderId;
  final DateTime? at;
  final bool pending; // not yet confirmed by the server
}

class ChatLive extends ChangeNotifier {
  ChatLive._();

  static final ChatLive instance = ChatLive._();

  final _db = FirebaseFirestore.instance;

  // My conversations by id, live.
  Map<String, ChatRoomInfo> rooms = const {};

  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _roomsSub;
  String? _uid;
  String? _lastSync;

  String? get myUid => _uid;

  static String directId(String a, String b) {
    final s = [a, b]..sort();
    return 'dm_${s[0]}_${s[1]}';
  }

  void start() {
    if (_authSub != null) return;

    _authSub = FirebaseAuth.instance.authStateChanges().listen((u) {
      _roomsSub?.cancel();
      _roomsSub = null;
      _uid = u?.uid;
      rooms = const {};
      _lastSync = null;
      notifyListeners();

      if (u == null) return;

      _roomsSub = _db
          .collection('conversations')
          .where('participants', arrayContains: u.uid)
          .snapshots()
          .listen((snap) {
        final out = <String, ChatRoomInfo>{};

        for (final d in snap.docs) {
          final m = d.data();
          final unread = m['unread_count'];
          final names = m['participant_names'];

          out[d.id] = ChatRoomInfo(
            id: d.id,
            type: (m['type'] as String?) ?? 'internal',
            participants: [
              for (final p in (m['participants'] as List? ?? const []))
                '$p'
            ],
            lastMessage: (m['last_message'] as String?) ?? '',
            lastAt: liveParseDate(m['last_message_at']),
            lastSender: (m['last_sender_id'] as String?) ?? '',
            unread: unread is Map && unread[u.uid] is num
                ? (unread[u.uid] as num).round()
                : 0,
            names: names is Map
                ? {
              for (final e in names.entries)
                '${e.key}': '${e.value}'
            }
                : const {},
          );
        }

        rooms = out;
        notifyListeners();
      }, onError: (Object e) => debugPrint('chat rooms: $e'));
    });
  }

  // Group chat housekeeping, exactly as the Security Rules allow:
  // - an admin / manager creates it (participants = only themself);
  // - managers may only REMOVE people who left the mess;
  // - people are ADDED only by themselves inside their "Enter the Mess"
  //   write set — use selfJoinGroupUpdate there (see below).
  Future<void> sync(LiveMessState s) async {
    final uid = _uid;
    if (uid == null || !s.iAmManager) return;

    final uids = s.members.map((m) => m.uid).toSet();
    final room = rooms[s.messId];

    final sig =
        '${s.messId}|${(uids.toList()..sort()).join(',')}|${room?.participants.length}';

    if (sig == _lastSync) return;
    _lastSync = sig;

    final ref = _db.collection('conversations').doc(s.messId);

    try {
      if (room == null) {
        await ref.set({
          'type': 'group',
          'mess_id': s.messId,
          'group_name': s.messName,
          'participants': [uid],
          'participant_names': {uid: s.nameOf(uid)},
          'last_message': '',
          'last_message_at': null,
          'last_sender_id': '',
          'unread_count': <String, dynamic>{},
          'deleted_for': <String>[],
          'blocked_by': <String>[],
          'created_at': DateTime.now().toIso8601String(),
        });
      } else {
        final stay = room.participants.where(uids.contains).toList();

        if (stay.length != room.participants.length) {
          await ref.update({
            'participants': stay,
            'participant_names': {
              for (final p in stay) p: s.nameOf(p)
            },
          });
        }
      }
    } catch (e) {
      debugPrint('group chat sync: $e');
      _lastSync = null;
    }
  }

  // Put this in the SAME batch / transaction as the new member's own member
  // document when they press "Enter the Mess".
  // tx.update(db.collection('conversations').doc(messId),
  //     ChatLive.selfJoinGroupUpdate(uid, name));
  static Map<String, dynamic> selfJoinGroupUpdate(
      String uid,
      String name,
      ) =>
      {
        'participants': FieldValue.arrayUnion([uid]),
        'participant_names.$uid': name,
      };

  Stream<List<ChatMsg>> messages(String roomId) {
    return _db
        .collection('conversations')
        .doc(roomId)
        .collection('messages')
        .orderBy('sent_at')
        .limitToLast(200)
        .snapshots()
        .map((snap) => [
      for (final d in snap.docs)
        ChatMsg(
          id: d.id,
          text: (d.data()['text'] as String?) ?? '',
          senderId: (d.data()['sender_id'] as String?) ?? '',
          at: liveParseDate(d.data()['sent_at']),
          pending: d.metadata.hasPendingWrites,
        ),
    ]);
  }

  /// Find Mess থেকে মেসের admin এর সাথে চ্যাট: id = ext_<messId>_<আমার uid>
  static String externalId(String messId, String renterUid) =>
      'ext_${messId}_$renterUid';

  /// চ্যাট না থাকলে বানায়, থাকলে সেটারই id ফেরত দেয়।
  Future<String> ensureExternalChat({
    required String messId,
    required String messName,
    required String adminId,
    required String adminName,
    required String myName,
  }) async {
    final me = FirebaseAuth.instance.currentUser?.uid;

    if (me == null) {
      throw StateError('Please sign in first.');
    }

    final id = externalId(messId, me);

    // নিজের সব চ্যাটের তালিকা থেকে existing chat খুঁজি।
    final mine = await _db
        .collection('conversations')
        .where('participants', arrayContains: me)
        .get();

    if (mine.docs.any((d) => d.id == id)) return id;

    await _db.collection('conversations').doc(id).set({
      'type': 'external',
      'mess_id': messId,
      'mess_name': messName,
      'admin_id': adminId,
      'renter_id': me,
      'participants': [me, adminId],
      'participant_names': {
        me: myName,
        adminId: adminName,
      },
      'last_message': '',
      'last_message_at': FieldValue.serverTimestamp(),
      'last_sender_id': '',
      'unread_count': <String, dynamic>{},
      'deleted_for': <String>[],
      'blocked_by': <String>[],
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });

    return id;
  }

  /// Sends a text message. [others] are the other participants' uids
  /// (everybody in the mess for the group chat).
  Future<void> send({
    required String roomId,
    required String type,
    required String text,
    required Map<String, String> names, // uid -> name of all participants
    String? messId,
    String? groupName,
  }) async {
    final me = _uid ?? FirebaseAuth.instance.currentUser?.uid;
    final t = text.trim();

    if (me == null || t.isEmpty) return;

    final convRef = _db.collection('conversations').doc(roomId);
    final msgRef = convRef.collection('messages').doc();
    final room = rooms[roomId];

    final others = (room?.participants ?? names.keys.toList())
        .where((k) => k != me)
        .toList();

    final batch = _db.batch();

    batch.set(msgRef, {
      'sender_id': me,
      'text': t,
      'sent_at': FieldValue.serverTimestamp(),
      'is_edited': false,
      'deleted_for': <String>[],
      'type': 'text',
    });

    if (rooms.containsKey(roomId) || type == 'external') {
      batch.update(convRef, {
        'last_message': t,
        'last_message_at': FieldValue.serverTimestamp(),
        'last_sender_id': me,
        for (final o in others) 'unread_count.$o': FieldValue.increment(1),
      });
    } else if (type == 'internal') {
      batch.set(convRef, {
        'type': 'internal',
        'mess_id': messId,
        'participants': names.keys.toList(),
        'participant_names': names,
        'last_message': t,
        'last_message_at': FieldValue.serverTimestamp(),
        'last_sender_id': me,
        'unread_count': {for (final o in others) o: 1},
        'deleted_for': <String>[],
        'blocked_by': <String>[],
      });
    } else {
      throw StateError(
        'The group chat is still being set up. Try again in a moment.',
      );
    }

    await batch.commit();
  }

  Future<void> markRead(String roomId) async {
    final me = _uid;
    final room = rooms[roomId];

    if (me == null || room == null || room.unread == 0) return;

    try {
      await _db
          .collection('conversations')
          .doc(roomId)
          .update({'unread_count.$me': 0});
    } catch (_) {}
  }
}
