// File: lib/services/bazar_service.dart
// Bazar entries: messes/{id}/months/{MM_YYYY}/expenses/{expenseId} (plan 3.3.1)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/firestore_paths.dart';
import '../core/money.dart';
import 'month_service.dart';
import 'user_service.dart';

class ExpenseItem {
  const ExpenseItem({
    this.itemKey,
    this.varietyKey,
    required this.displayName,
    required this.quantity,
    required this.unit,
    required this.price,
  });

  final String? itemKey;
  final String? varietyKey;
  final String displayName;
  final double quantity;
  final String unit;
  final double price;

  Map<String, dynamic> toMap() => {
    'item_key': itemKey,
    'variety_key': varietyKey,
    'display_name': displayName,
    'quantity': quantity,
    'unit': unit,
    'price': roundMoney(price),
  };
}

class BazarService {
  BazarService._();
  static final BazarService instance = BazarService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Adds one bazar entry and updates the month's cached total in the same
  /// transaction. With require_bazar_approval on, a general member's entry
  /// starts as "pending" and is not counted until an admin / manager approves.
  /// Pass [bulkTotal] for "bulk_total" mode (one total for many items).
  Future<String> addExpense(
      User user,
      String messId, {
        required List<ExpenseItem> items,
        double? bulkTotal,
        required List<String> buyerIds,
        required List<String> buyerNames,
        required String date, // YYYY-MM-DD
      }) async {
    if (items.isEmpty) throw ArgumentError('Add at least one item.');
    final amount = roundMoney(
      bulkTotal ?? items.fold<double>(0, (s, i) => s + i.price),
    );
    if (amount <= 0) throw ArgumentError('Amount must be more than 0.');

    final now = UserService.nowIso();
    final messRef = _db.mess(messId);
    final meRef = _db.members(messId).doc(user.uid);

    return _db.runTransaction<String>((tx) async {
      final mess = (await tx.get(messRef)).data();
      if (mess == null) throw StateError('Mess not found.');
      final me = (await tx.get(meRef)).data();
      if (me == null || me['is_active'] == false) {
        throw StateError('You are not an active member of this mess.');
      }
      final key = (mess['current_month_key'] as String?) ?? monthKeyOf();
      if (monthKeyFromDateId(date) != key) {
        throw ArgumentError('Date is not in the current month ($key).');
      }
      final monthRef = _db.month(messId, key);
      final exists = await checkMonthOpen(tx, monthRef, key);

      final staff = me['role'] == 'admin' || me['is_manager'] == true;
      final needsApproval =
          ((mess['finance_settings'] as Map?)?['require_bazar_approval']) ==
              true;
      final approved = !needsApproval || staff;

      final ref = monthRef.collection(Col.expenses).doc();
      tx.set(ref, {
        'expense_id': ref.id,
        'entry_mode': bulkTotal != null ? 'bulk_total' : 'itemized',
        'items': [for (final i in items) i.toMap()],
        'amount': amount,
        'buyer_ids': buyerIds,
        'buyer_names': buyerNames,
        'date': date,
        'timestamp': now,
        'status': approved ? 'approved' : 'pending',
        'is_verified': false,
        'created_by': user.uid,
        'is_edit_request': false,
        'original_id': null,
        'is_deleted': false,
        'deleted_by': null,
        'deleted_at': null,
        'area_id': mess['area_id'],
        'receipt_urls': <String>[],
        'receipt_public_ids': <String>[],
        'approved_by': approved ? user.uid : null,
        'approved_at': approved ? now : null,
        'rejection_reason': null,
      });
      writeMonthTotals(
        tx,
        monthRef,
        exists: exists,
        key: key,
        now: now,
        increments: approved ? {'total_bazar_cost': amount} : const {},
      );
      return ref.id;
    });
  }

  /// Admin / manager approves or rejects a pending entry.
  Future<void> review(
      User user,
      String messId,
      String expenseId, {
        required bool approve,
        String? reason,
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
        throw StateError('Only an admin or manager can review entries.');
      }
      final key =
          monthKey ?? (mess['current_month_key'] as String?) ?? monthKeyOf();
      final monthRef = _db.month(messId, key);
      final exists = await checkMonthOpen(tx, monthRef, key);
      final expRef = monthRef.collection(Col.expenses).doc(expenseId);
      final e = (await tx.get(expRef)).data();
      if (e == null || e['status'] != 'pending' || e['is_deleted'] == true) {
        throw StateError('This entry is not waiting for review.');
      }
      tx.update(expRef, {
        'status': approve ? 'approved' : 'rejected',
        'approved_by': user.uid,
        'approved_at': now,
        'rejection_reason': approve ? null : reason,
      });
      if (approve) {
        writeMonthTotals(
          tx,
          monthRef,
          exists: exists,
          key: key,
          now: now,
          increments: {'total_bazar_cost': toD(e['amount'])},
        );
      }
    });
  }

  /// Soft delete (never a hard delete). Takes the amount out of the month's
  /// total when the entry had been counted.
  Future<void> deleteExpense(
      User user,
      String messId,
      String expenseId, {
        String? monthKey,
      }) async {
    final now = UserService.nowIso();
    final messRef = _db.mess(messId);
    final meRef = _db.members(messId).doc(user.uid);

    await _db.runTransaction<void>((tx) async {
      final mess = (await tx.get(messRef)).data();
      final me = (await tx.get(meRef)).data();
      if (mess == null || me == null) throw StateError('Not allowed.');
      final key =
          monthKey ?? (mess['current_month_key'] as String?) ?? monthKeyOf();
      final monthRef = _db.month(messId, key);
      final exists = await checkMonthOpen(tx, monthRef, key);
      final expRef = monthRef.collection(Col.expenses).doc(expenseId);
      final e = (await tx.get(expRef)).data();
      if (e == null || e['is_deleted'] == true) return;

      final staff = me['role'] == 'admin' || me['is_manager'] == true;
      if (!staff && e['created_by'] != user.uid) {
        throw StateError('You can only delete your own entries.');
      }
      tx.update(expRef, {
        'is_deleted': true,
        'deleted_by': user.uid,
        'deleted_at': now,
      });
      if (e['status'] == 'approved') {
        writeMonthTotals(
          tx,
          monthRef,
          exists: exists,
          key: key,
          now: now,
          increments: {'total_bazar_cost': -toD(e['amount'])},
        );
      }
    });
  }
}