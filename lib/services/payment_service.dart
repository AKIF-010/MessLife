// File: lib/services/payment_service.dart
// Deposits: messes/{id}/months/{MM_YYYY}/payments/{paymentId} (plan 3.3.2)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/firestore_paths.dart';
import '../core/money.dart';
import 'month_service.dart';
import 'user_service.dart';

class PaymentService {
  PaymentService._();
  static final PaymentService instance = PaymentService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const types = ['full', 'partial', 'advance', 'adjustment', 'refund'];
  static const methods = ['cash', 'bkash', 'nagad', 'rocket', 'bank', 'other'];

  /// Refunds take money out, everything else puts money in.
  static double signed(String type, double amount) =>
      type == 'refund' ? -amount : amount;

  /// Records a deposit (admin / manager only) and updates the month's cached
  /// total_deposit in the same transaction.
  Future<String> addPayment(
      User user,
      String messId, {
        required String memberId,
        required String memberName,
        required double amount,
        String type = 'full',
        String method = 'cash',
        String? reference,
        String? note,
      }) async {
    final value = roundMoney(amount);
    if (value <= 0) throw ArgumentError('Amount must be more than 0.');
    if (!types.contains(type)) throw ArgumentError('Unknown type: $type');
    if (!methods.contains(method)) throw ArgumentError('Unknown method.');

    final now = UserService.nowIso();
    final messRef = _db.mess(messId);
    final meRef = _db.members(messId).doc(user.uid);

    return _db.runTransaction<String>((tx) async {
      final mess = (await tx.get(messRef)).data();
      final me = (await tx.get(meRef)).data();
      if (mess == null || me == null) throw StateError('Not allowed.');
      if (!(me['role'] == 'admin' || me['is_manager'] == true)) {
        throw StateError('Only an admin or manager can record payments.');
      }
      final key = (mess['current_month_key'] as String?) ?? monthKeyOf();
      final monthRef = _db.month(messId, key);
      final exists = await checkMonthOpen(tx, monthRef, key);

      final ref = monthRef.collection(Col.payments).doc();
      tx.set(ref, {
        'payment_id': ref.id,
        'member_id': memberId,
        'member_name': memberName,
        'amount': value,
        'payment_type': type,
        'method': method,
        'reference': reference,
        'receipt_url': null,
        'receipt_public_id': null,
        'note': note,
        'recorded_by_id': user.uid,
        'recorded_by_name': (me['name'] as String?) ?? '',
        'timestamp': now,
        'is_voided': false,
        'voided_by': null,
        'void_reason': null,
      });
      writeMonthTotals(
        tx,
        monthRef,
        exists: exists,
        key: key,
        now: now,
        increments: {'total_deposit': signed(type, value)},
      );
      return ref.id;
    });
  }

  /// A wrong deposit is voided, never deleted: it leaves the totals but the
  /// history stays.
  Future<void> voidPayment(
      User user,
      String messId,
      String paymentId, {
        required String reason,
        String? monthKey,
      }) async {
    final now = UserService.nowIso();
    final messRef = _db.mess(messId);
    final meRef = _db.members(messId).doc(user.uid);

    await _db.runTransaction<void>((tx) async {
      final mess = (await tx.get(messRef)).data();
      final me = (await tx.get(meRef)).data();
      if (mess == null || me == null) throw StateError('Not allowed.');
      if (!(me['role'] == 'admin' || me['is_manager'] == true)) {
        throw StateError('Only an admin or manager can void payments.');
      }
      final key =
          monthKey ?? (mess['current_month_key'] as String?) ?? monthKeyOf();
      final monthRef = _db.month(messId, key);
      final exists = await checkMonthOpen(tx, monthRef, key);
      final ref = monthRef.collection(Col.payments).doc(paymentId);
      final p = (await tx.get(ref)).data();
      if (p == null || p['is_voided'] == true) return;

      tx.update(ref, {
        'is_voided': true,
        'voided_by': user.uid,
        'void_reason': reason,
      });
      writeMonthTotals(
        tx,
        monthRef,
        exists: exists,
        key: key,
        now: now,
        increments: {
          'total_deposit': -signed(
            (p['payment_type'] as String?) ?? 'full',
            toD(p['amount']),
          ),
        },
      );
    });
  }
}