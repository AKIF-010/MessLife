// File: lib/services/join_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/firestore_paths.dart';
import '../core/money.dart';
import 'user_service.dart';

class JoinException implements Exception {
  JoinException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// কোড দিয়ে আবেদনের আগে দেখানো নিরাপদ তথ্য (mess_public থেকে)
class MessPreview {
  const MessPreview({
    required this.messId,
    required this.code,
    required this.name,
    required this.area,
    required this.genderType,
    required this.messType,
    required this.adminName,
    required this.members,
    required this.freeSeats,
  });
  final String messId, code, name, area, genderType, messType, adminName;
  final int members, freeSeats;
}

class MyJoinRequest {
  const MyJoinRequest({
    required this.id,
    required this.messName,
    required this.status,
    required this.requestedAt,
    this.rejectionReason,
  });
  final String id, messName, status;
  final DateTime? requestedAt;
  final String? rejectionReason;
  bool get isOpen => status == 'pending' || status == 'accepted_pending_entry';
}

class JoinService {
  JoinService._();
  static final JoinService instance = JoinService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // MessService এর alphabet: 0/O/1/I নেই
  static final _codeRe = RegExp(r'^[A-HJ-NP-Z2-9]{6}$');
  static String cleanCode(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();

  Future<MessPreview> previewCode(String raw) async {
    final code = cleanCode(raw);
    if (!_codeRe.hasMatch(code)) {
      throw JoinException('Enter the 6-character code exactly as the admin gave it.');
    }
    final c = (await _db.messCode(code).get()).data();
    if (c == null || c['is_active'] != true) {
      throw JoinException('This code is not valid. Check it and try again.');
    }
    final exp = DateTime.tryParse('${c['expires_at'] ?? ''}');
    if (exp != null && DateTime.now().isAfter(exp)) {
      throw JoinException('This code has expired. Ask the admin for a new one.');
    }
    final maxUses = c['max_uses'];
    if (maxUses is num && toD(c['use_count']) >= maxUses) {
      throw JoinException('This code has reached its limit. Ask the admin for a new one.');
    }
    final messId = '${c['mess_id']}';
    final p = (await _db.messPublic(messId).get()).data();
    if (p == null || p['is_hidden'] == true || (p['status'] ?? 'active') != 'active') {
      throw JoinException('This mess is not accepting requests right now.');
    }
    return MessPreview(
      messId: messId,
      code: code,
      name: '${p['mess_name'] ?? ''}',
      area: '${p['area_name'] ?? ''}',
      genderType: '${p['gender_type'] ?? 'mixed'}',
      messType: '${p['mess_type'] ?? ''}',
      adminName: '${p['admin_first_name'] ?? ''}',
      members: toD(p['total_active_members']).round(),
      freeSeats: toD(p['available_seat_count']).round(),
    );
  }

  /// ইউজারের সব আবেদন, নতুন আগে (index লাগে না: শুধু একটা equality)
  Stream<List<MyJoinRequest>> watchMine(String uid) {
    return _db
        .collection(Col.joinRequests)
        .where('requester_id', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = [
        for (final d in snap.docs)
          MyJoinRequest(
            id: d.id,
            messName: '${d.data()['mess_name'] ?? ''}',
            status: '${d.data()['status'] ?? ''}',
            requestedAt: DateTime.tryParse('${d.data()['requested_at'] ?? ''}'),
            rejectionReason: d.data()['rejection_reason'] as String?,
          ),
      ];
      list.sort((a, b) => (b.requestedAt ?? DateTime(2000))
          .compareTo(a.requestedAt ?? DateTime(2000)));
      return list;
    });
  }

  /// একটাই transaction: আবেদন তৈরি + users.pending_request_id সেট
  Future<void> sendRequest(User user, MessPreview p, {String? message}) async {
    final userRef = _db.user(user.uid);
    final reqRef = _db.collection(Col.joinRequests).doc();
    final now = UserService.nowIso();
    final msg = (message ?? '').trim();
    if (msg.length > 200) {
      throw JoinException('Message can be at most 200 characters.');
    }

    await _db.runTransaction((tx) async {
      // সব read আগে, write পরে
      final u = (await tx.get(userRef)).data();
      if (u == null) throw JoinException('Finish your profile setup first.');

      if (((u['current_mess_id'] as String?) ?? '').isNotEmpty) {
        throw JoinException('You are already in a mess.');
      }

      final pid = (u['pending_request_id'] as String?) ?? '';
      if (pid.isNotEmpty) {
        final old = (await tx.get(_db.collection(Col.joinRequests).doc(pid))).data();
        final st = '${old?['status'] ?? ''}';
        if (st == 'pending' || st == 'accepted_pending_entry') {
          throw JoinException('You already have an open request. Cancel it first.');
        }
      }

      final gender = u['gender'] as String?;
      if (gender != 'male' && gender != 'female') {
        throw JoinException('Set your gender in your profile first.');
      }
      if (p.genderType != 'mixed' && p.genderType != gender) {
        throw JoinException(p.genderType == 'male'
            ? 'This mess is for male members only.'
            : 'This mess is for female members only.');
      }

      final first = '${u['first_name'] ?? ''}'.trim();
      final last = '${u['last_name'] ?? ''}'.trim();

      tx.set(reqRef, {
        'request_id': reqRef.id,
        'mess_id': p.messId,
        'mess_name': p.name,
        'mess_code': p.code,
        'requester_gender': gender,
        if (p.genderType == 'mixed') 'acknowledged_gender_type': 'mixed',
        'requester_id': user.uid,
        'requester_name': '$first $last'.trim(),
        'requester_photo': u['photo_url'],
        'requester_phone': u['phone'],
        'status': 'pending',
        'requested_at': now,
        'accepted_at': null,
        'entered_at': null,
        'responded_at': null,
        'responded_by': null,
        'rejection_reason': null,
        'merged_dummy_id': null,
        // ফাঁকা হলে এই key ই লেখা হয় না (null লিখলে rules এ আটকে যায়)
        if (msg.isNotEmpty) 'message': msg,
        'desired_seat_id': null,
        'source': 'join_code',
      });
      tx.update(userRef, {'pending_request_id': reqRef.id});
    });
  }

  Future<void> cancel(User user, String requestId) async {
    final userRef = _db.user(user.uid);
    final reqRef = _db.collection(Col.joinRequests).doc(requestId);
    await _db.runTransaction((tx) async {
      final r = (await tx.get(reqRef)).data();
      final st = '${r?['status'] ?? ''}';
      if (st != 'pending' && st != 'accepted_pending_entry') return;
      tx.update(reqRef, {'status': 'cancelled_by_user'});
      tx.update(userRef, {'pending_request_id': null});
    });
  }
}