// File: lib/screens/members_screen.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Helpers ─────────

const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _since(DateTime d) => '${_monthsShort[d.month - 1]} ${d.day}';
String _fullDate(DateTime d) =>
    '${_monthsShort[d.month - 1]} ${d.day}, ${d.year}';

String _nowIso() => DateTime.now().toUtc().toIso8601String();

String _firstName(String name) {
  final p = name.trim().split(RegExp(r'\s+'));
  return p.isEmpty || p.first.isEmpty ? 'Member' : p.first;
}

/// Same meaning as `activeData()` in the Security Rules.
bool _isActiveData(Map<String, dynamic> m) =>
    m['is_active'] == true && (m['status'] == null || m['status'] == 'active');

bool _isDummyData(Map<String, dynamic> m) =>
    m['is_dummy'] == true || m['role'] == 'dummy';

/// Bottom-nav taps: go back to the dashboard (root) and open the tab on top.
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

/// Occupation tag colors (background, text).
(Color, Color) _tagColors(String occupation) {
  final o = occupation.toLowerCase();
  if (o.contains('freelanc')) {
    return (const Color(0xFFFDE8DA), const Color(0xFFE85D04));
  }
  if (o.contains('student')) {
    return (const Color(0xFFE6EBEE), const Color(0xFF2F4A55));
  }
  if (o.contains('business')) {
    return (const Color(0xFFFFF1D6), const Color(0xFFB56B0A));
  }
  if (o == 'member') {
    return (const Color(0xFFE6EBEE), const Color(0xFF2F4A55));
  }
  // job / engineer / anything else
  return (const Color(0xFFD8F1F3), const Color(0xFF0E8A99));
}

const _avatarColors = [
  Color(0xFF0B3A4A),
  Color(0xFF0E96A6),
  Color(0xFF7B1FA2),
  Color(0xFFE85D04),
  Color(0xFF1B5E20),
  Color(0xFF8E1050),
  Color(0xFF37474F),
];

/// Date of birth text from a member document. Supports an ISO string
/// (`date_of_birth`) or the plan's three fields (birth_day / month / year).
String? _dobText(Map<String, dynamic> m) {
  final iso = m['date_of_birth'];
  if (iso is String) {
    final d = DateTime.tryParse(iso);
    if (d != null) return _fullDate(d.toLocal());
  }
  int? n(dynamic v) => v is num ? v.toInt() : null;
  final day = n(m['birth_day']);
  final month = n(m['birth_month']);
  final year = n(m['birth_year']);
  if (day == null || month == null || month < 1 || month > 12) return null;
  return year == null
      ? '${_monthsShort[month - 1]} $day'
      : '${_monthsShort[month - 1]} $day, $year';
}

/// A readable failure inside a role-change transaction.
class _RoleError implements Exception {
  const _RoleError(this.message);
  final String message;
}

// ───────── Model ─────────

class _Member {
  const _Member({
    required this.uid,
    required this.name,
    required this.tag,
    required this.since,
    required this.color,
    required this.phone,
    required this.dob,
    this.isAdmin = false,
    this.isManager = false,
    this.isDummy = false,
  });

  final String uid;
  final String name;
  final String tag; // occupation, or "Member" when none is saved
  final DateTime? since;
  final Color color;
  final String phone;
  final String? dob;
  final bool isAdmin;
  final bool isManager; // a member the admin made the manager
  final bool isDummy; // offline member without an account

  String get initial =>
      name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
}

// ───────── Screen ─────────

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final _db = FirebaseFirestore.instance;
  final _search = TextEditingController();
  String _query = '';
  String? _expandedUid; // only one card open at a time
  String? _busyUid; // a role change is running for this member

  String? _uid;
  String? _messId;
  bool _loading = true;
  Object? _error;
  String _messName = '';
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _docs = [];

  /// My own member card (phone, date of birth, occupation) is copied from my
  /// profile once per screen visit — see [_syncMyCard].
  bool _synced = false;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _messSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _membersSub;

  @override
  void initState() {
    super.initState();
    _uid = AuthService.instance.currentUser?.uid;
    if (_uid == null) {
      _loading = false;
    } else {
      _listenUser();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _userSub?.cancel();
    _messSub?.cancel();
    _membersSub?.cancel();
    super.dispose();
  }

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _error = e;
      _loading = false;
    });
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = null;
    });
    _syncMyCard();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _listenUser() {
    _userSub = _db.collection('users').doc(_uid).snapshots().listen((s) {
      final id = s.data()?['current_mess_id'] as String?;
      if (id != _messId) {
        _messId = id;
        _listenMess();
      } else if (_loading && id == null) {
        setState(() => _loading = false);
      }
    }, onError: _fail);
  }

  void _listenMess() {
    _messSub?.cancel();
    _membersSub?.cancel();
    _messSub = _membersSub = null;
    _docs = [];
    _messName = '';
    _error = null;
    _expandedUid = null;
    _busyUid = null;
    _synced = false;
    final id = _messId;
    if (id == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);

    final mess = _db.collection('messes').doc(id);
    _messSub = mess.snapshots().listen((s) {
      _messName = (s.data()?['mess_name'] as String?) ?? '';
      _refresh();
    }, onError: _fail);
    _membersSub = mess.collection('members').snapshots().listen((s) {
      _docs = s.docs;
      _refresh();
    }, onError: _fail);
  }

  /// Phone, date of birth and occupation live in the PRIVATE users/{uid}
  /// document (plan 3.1: only its owner can read it), so other members can
  /// never fetch them from there. Each member therefore keeps a copy on their
  /// own members/{uid} card, which every active member may read.
  ///
  /// createMess / "Enter the Mess" write that copy, and this method repairs
  /// cards created earlier (or after a profile edit): once per visit it copies
  /// the values that are missing or changed. The rules let a member update
  /// only these fields of their own card.
  Future<void> _syncMyCard() async {
    final uid = _uid;
    final messId = _messId;
    if (_synced || uid == null || messId == null) return;

    Map<String, dynamic>? mine;
    for (final d in _docs) {
      if (d.id == uid) {
        mine = d.data();
        break;
      }
    }
    if (mine == null || !_isActiveData(mine) || _isDummyData(mine)) return;
    _synced = true;

    try {
      final u = (await _db.collection('users').doc(uid).get()).data();
      if (u == null) return;
      final patch = <String, dynamic>{};
      for (final k in const [
        'phone',
        'occupation',
        'birth_day',
        'birth_month',
        'birth_year',
      ]) {
        final v = u[k];
        if (v != null && v != '' && mine[k] != v) patch[k] = v;
      }
      if (patch.isEmpty) return;
      await _db
          .collection('messes')
          .doc(messId)
          .collection('members')
          .doc(uid)
          .update(patch);
    } catch (_) {
      // Best effort (offline / not allowed): the card is simply left as it is.
    }
  }

  /// I am the admin when MY member document is active with role "admin".
  /// Live: as soon as the admin role moves to someone else, this turns false.
  bool get _iAmAdmin {
    final uid = _uid;
    if (uid == null) return false;
    for (final d in _docs) {
      if (d.id != uid) continue;
      final m = d.data();
      return _isActiveData(m) && m['role'] == 'admin';
    }
    return false;
  }

  List<_Member> get _members {
    final list = <_Member>[];
    for (final d in _docs) {
      final m = d.data();
      if (!_isActiveData(m)) continue;

      final isAdmin = m['role'] == 'admin';
      final isManager = !isAdmin && m['is_manager'] == true;
      final name = ((m['name'] as String?) ?? '').trim();
      final occupation = ((m['occupation'] as String?) ?? '').trim();

      list.add(_Member(
        uid: d.id,
        name: name.isEmpty ? 'Member' : name,
        tag: occupation.isEmpty ? (isManager ? 'Manager' : 'Member') : occupation,
        since: DateTime.tryParse((m['joined_at'] as String?) ?? '')?.toLocal(),
        color: _avatarColors[
        name.codeUnits.fold<int>(0, (a, b) => a + b) % _avatarColors.length],
        phone: ((m['phone'] as String?) ?? '').trim(),
        dob: _dobText(m),
        isAdmin: isAdmin,
        isManager: isManager,
        isDummy: _isDummyData(m),
      ));
    }
    list.sort((a, b) {
      if (a.isAdmin != b.isAdmin) return a.isAdmin ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  /// The member the admin delegated the manager role to, or null. While there
  /// is none, the admin is the manager too (the rules give the admin every
  /// manager permission).
  _Member? _currentManager(List<_Member> all) {
    for (final m in all) {
      if (m.isManager) return m;
    }
    return null;
  }

  List<_Member> _filtered(List<_Member> all) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where((m) =>
    m.name.toLowerCase().contains(q) ||
        m.tag.toLowerCase().contains(q) ||
        (m.isAdmin && 'admin'.contains(q)) ||
        (m.isManager && 'manager'.contains(q)))
        .toList();
  }

  // ───────── Role changes (admin only) ─────────

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
    bool danger = false,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: Text(
          body,
          style: const TextStyle(
            fontSize: 14,
            height: 1.4,
            color: MessLifeColors.textSecondary,
          ),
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
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: danger ? MessLifeColors.danger : MessLifeColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _runRole(
      String uid,
      Future<void> Function() fn,
      String okMsg,
      ) async {
    if (_busyUid != null) return;
    setState(() => _busyUid = uid);
    try {
      await fn();
      _snack(okMsg);
      if (mounted) setState(() => _expandedUid = null);
    } on _RoleError catch (e) {
      _snack(e.message);
    } on FirebaseException catch (e) {
      _snack(
        e.code == 'permission-denied'
            ? 'Only the admin can change roles.'
            : e.code == 'unavailable'
            ? 'Internet is needed to change roles.'
            : (e.message ?? 'Something went wrong'),
      );
    } catch (_) {
      _snack('Something went wrong');
    } finally {
      if (mounted) setState(() => _busyUid = null);
    }
  }

  /// Make [target] the (only) manager, or take the manager role away from them.
  ///
  /// Role model: the admin is the manager too while nobody else holds the
  /// role. Making a member the manager hands the manager duties to them and
  /// the admin stays admin only; a mess has one admin and at most one manager,
  /// so a new manager replaces the previous one. Taking the role back makes the
  /// admin the manager again.
  ///
  /// Everything is one transaction (plan 23.9): messes.manager_ids and the
  /// members.is_manager mirrors always change together (the rules check this).
  Future<void> _toggleManager(
      _Member target,
      List<_Member> all, {
        required bool make,
      }) async {
    final messId = _messId;
    final me = _uid;
    if (messId == null || me == null) return;

    final prev = _currentManager(all);
    final replacing = make && prev != null && prev.uid != target.uid;

    final ok = await _confirm(
      title: make
          ? 'Make ${target.name} the manager?'
          : 'Take back the manager role?',
      body: make
          ? (replacing
          ? '${target.name} will handle the manager duties. ${prev.name} '
          'goes back to being a regular member. You stay the admin.'
          : '${target.name} will handle the manager duties. You stay the '
          'admin, and you can take the role back any time.')
          : '${target.name} will become a regular member again, and you will '
          'be the admin and the manager.',
      action: make ? 'Make Manager' : 'Take back',
      danger: !make,
    );
    if (!ok || !mounted) return;

    await _runRole(target.uid, () async {
      await _db.runTransaction((tx) async {
        final messRef = _db.collection('messes').doc(messId);
        final members = messRef.collection('members');

        // ── reads first ──
        final messSnap = await tx.get(messRef);
        final mess = messSnap.data();
        if (mess == null || mess['admin_id'] != me) {
          throw const _RoleError('Only the admin can change roles.');
        }
        final targetRef = members.doc(target.uid);
        final t = (await tx.get(targetRef)).data();
        if (t == null || !_isActiveData(t) || _isDummyData(t) ||
            t['role'] == 'admin') {
          throw const _RoleError("This member's role can't be changed.");
        }
        final oldIds = [
          for (final x in (mess['manager_ids'] as List? ?? const [])) '$x',
        ];
        final prevRefs = <DocumentReference<Map<String, dynamic>>>[];
        final prevData = <Map<String, dynamic>?>[];
        for (final id in oldIds) {
          if (id == target.uid) continue;
          final r = members.doc(id);
          prevRefs.add(r);
          prevData.add((await tx.get(r)).data());
        }

        // ── writes ──
        final newIds = make
            ? <String>[target.uid]
            : [for (final id in oldIds) if (id != target.uid) id];
        tx.update(messRef, {'manager_ids': newIds});
        tx.update(targetRef, {'is_manager': make});
        if (make) {
          // one manager only: demote everybody else
          for (var i = 0; i < prevRefs.length; i++) {
            if (prevData[i] != null && prevData[i]!['is_manager'] == true) {
              tx.update(prevRefs[i], {'is_manager': false});
            }
          }
        }
      });
    }, make
        ? '${target.name} is now the manager'
        : 'You are the admin and the manager again');
  }

  /// Transfer the admin role to [target]. The current admin (me) becomes a
  /// regular member. One transaction: messes.admin_id/admin_name/manager_ids,
  /// both member docs and the public mess_public.admin_* copy.
  Future<void> _makeAdmin(_Member target) async {
    final messId = _messId;
    final me = _uid;
    if (messId == null || me == null) return;

    final ok = await _confirm(
      title: 'Make ${target.name} the admin?',
      body: 'A mess has only one admin. ${target.name} will become the admin '
          '(and manage the mess as the manager too) and you will become a '
          'regular member, losing admin access.',
      action: 'Make Admin',
      danger: true,
    );
    if (!ok || !mounted) return;

    await _runRole(target.uid, () async {
      await _db.runTransaction((tx) async {
        final messRef = _db.collection('messes').doc(messId);
        final members = messRef.collection('members');
        final pubRef = _db.collection('mess_public').doc(messId);

        // ── reads first ──
        final mess = (await tx.get(messRef)).data();
        if (mess == null || mess['admin_id'] != me) {
          throw const _RoleError('Only the admin can change roles.');
        }
        final meRef = members.doc(me);
        final meData = (await tx.get(meRef)).data();
        if (meData == null || meData['role'] != 'admin') {
          throw const _RoleError('Only the admin can change roles.');
        }
        final targetRef = members.doc(target.uid);
        final t = (await tx.get(targetRef)).data();
        if (t == null || !_isActiveData(t) || _isDummyData(t)) {
          throw const _RoleError("This member can't become the admin.");
        }
        final pubSnap = await tx.get(pubRef);

        final rawName = ((t['name'] as String?) ?? '').trim();
        final adminName = rawName.isEmpty ? target.name : rawName;
        final oldIds = [
          for (final x in (mess['manager_ids'] as List? ?? const [])) '$x',
        ];
        // the new admin can't also be a separate manager (the admin already
        // holds every manager permission)
        final newIds = [for (final id in oldIds) if (id != target.uid) id];

        // ── writes ──
        tx.update(messRef, {
          'admin_id': target.uid,
          'admin_name': adminName,
          'manager_ids': newIds,
        });
        tx.update(meRef, {'role': 'general', 'is_manager': false});
        tx.update(targetRef, {'role': 'admin', 'is_manager': false});
        if (pubSnap.exists) {
          tx.update(pubRef, {
            'admin_id': target.uid,
            'admin_first_name': _firstName(adminName),
            'updated_at': _nowIso(),
          });
        }
      });
    }, '${target.name} is now the admin');
  }

  // ───────── UI ─────────

  Widget _stateMessage(String text, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 34, color: MessLifeColors.primary),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: MessLifeColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(List<_Member> all, List<_Member> list) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: MessLifeColors.primary),
      );
    }
    if (_error != null) {
      return _stateMessage("Couldn't load members.", Icons.cloud_off_rounded);
    }
    if (_messId == null) {
      return _stateMessage("You're not in a mess yet.", Icons.home_work_outlined);
    }
    if (list.isEmpty) return const _EmptyState();

    final iAmAdmin = _iAmAdmin;
    final delegate = _currentManager(all);
    // While nobody else is the manager, the admin is the manager too.
    final adminIsAlsoManager = delegate == null;

    return ListView.separated(
      physics: const ClampingScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final m = list[i];

        // Only the admin changes roles, never on an offline (dummy) member.
        final canChangeRole =
            iAmAdmin && m.uid != _uid && !m.isAdmin && !m.isDummy;
        // The admin's own card: explains "Admin & Manager" and lets him take
        // the manager role back from the member he delegated it to.
        final isMyAdminCard = iAmAdmin && m.uid == _uid && m.isAdmin;

        Widget? footer;
        if (canChangeRole) {
          footer = _RoleActions(
            member: m,
            busy: _busyUid == m.uid,
            disabled: _busyUid != null,
            onManager: () => _toggleManager(m, all, make: !m.isManager),
            onAdmin: () => _makeAdmin(m),
          );
        } else if (isMyAdminCard) {
          footer = _AdminRolePanel(
            delegate: delegate,
            busy: delegate != null && _busyUid == delegate.uid,
            disabled: _busyUid != null,
            onTakeBack: delegate == null
                ? null
                : () => _toggleManager(delegate, all, make: false),
          );
        }

        return _MemberCard(
          member: m,
          expanded: _expandedUid == m.uid,
          alsoManager: m.isAdmin && adminIsAlsoManager,
          onTap: () => setState(
                () => _expandedUid = _expandedUid == m.uid ? null : m.uid,
          ),
          footer: footer,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _members;
    final list = _filtered(all);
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
              _header(context, all.length),
              Expanded(child: _body(all, list)),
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

  Widget _header(BuildContext context, int count) {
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
            16,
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
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _messName.isEmpty
                              ? 'MESSLIFE BD'
                              : _messName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9DB8BD),
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Members',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Text(
                      '$count ${count == 1 ? 'member' : 'members'}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  cursorColor: Colors.white,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search by name or role...',
                    hintStyle: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w400,
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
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

// ───────── Widgets ─────────

class _Avatar extends StatelessWidget {
  const _Avatar({required this.member, this.size = 52});
  final _Member member;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: member.color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: member.color.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Text(
        member.initial,
        style: TextStyle(
          fontSize: size * 0.38,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _OccupationTag extends StatelessWidget {
  const _OccupationTag(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = _tagColors(label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.$1,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: c.$2,
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 9.5,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.expanded,
    required this.onTap,
    this.alsoManager = false,
    this.footer,
  });

  final _Member member;
  final bool expanded;
  final VoidCallback onTap;

  /// The admin card while nobody else is the manager: shows both badges.
  final bool alsoManager;
  final Widget? footer; // role section (admin only)

  @override
  Widget build(BuildContext context) {
    final m = member;
    final since = m.since;
    final borderColor = expanded
        ? MessLifeColors.primary.withValues(alpha: 0.35)
        : MessLifeColors.border;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2B35),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: borderColor, width: expanded ? 1.3 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
                child: Row(
                  children: [
                    _Avatar(member: m),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  m.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: MessLifeColors.textPrimary,
                                  ),
                                ),
                              ),
                              if (m.isAdmin) ...[
                                const SizedBox(width: 8),
                                const _RoleBadge(
                                  'ADMIN',
                                  MessLifeColors.primary,
                                ),
                                if (alsoManager) ...[
                                  const SizedBox(width: 4),
                                  const _RoleBadge(
                                    'MANAGER',
                                    Color(0xFF0E8A99),
                                  ),
                                ],
                              ] else if (m.isManager) ...[
                                const SizedBox(width: 8),
                                const _RoleBadge(
                                  'MANAGER',
                                  Color(0xFF0E8A99),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Flexible(
                                flex: 0,
                                child: _OccupationTag(m.tag),
                              ),
                              if (since != null) ...[
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Since ${_since(since)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: MessLifeColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: expanded ? 0.25 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        size: 22,
                        color: MessLifeColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: expanded
                  ? _Details(member: m, footer: footer)
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.member, this.footer});
  final _Member member;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final m = member;
    final since = m.since;

    return Column(
      children: [
        const Divider(height: 1, color: MessLifeColors.border),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Column(
            children: [
              _DetailRow(
                icon: Icons.calendar_month_outlined,
                iconBg: const Color(0xFFE3F2EC),
                iconColor: MessLifeColors.primary,
                label: 'JOINED',
                value: since == null ? null : _fullDate(since),
              ),
              const Divider(height: 1, color: MessLifeColors.border),
              _DetailRow(
                icon: Icons.cake_outlined,
                iconBg: const Color(0xFFFDE6EF),
                iconColor: const Color(0xFFD81B60),
                label: 'DATE OF BIRTH',
                value: m.dob,
              ),
              const Divider(height: 1, color: MessLifeColors.border),
              _DetailRow(
                icon: Icons.phone_outlined,
                iconBg: const Color(0xFFE3F2EC),
                iconColor: MessLifeColors.primary,
                label: 'PHONE',
                value: m.phone.isEmpty ? null : m.phone,
              ),
              if (footer != null) ...[
                const Divider(height: 1, color: MessLifeColors.border),
                footer!,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String? value; // null = not provided

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w800,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value ?? 'Not provided',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: value == null ? FontWeight.w500 : FontWeight.w800,
                    color: value == null
                        ? MessLifeColors.textSecondary
                        : MessLifeColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Role" section inside the card of ANOTHER member — shown to the admin only.
class _RoleActions extends StatelessWidget {
  const _RoleActions({
    required this.member,
    required this.busy,
    required this.disabled,
    required this.onManager,
    required this.onAdmin,
  });

  final _Member member;
  final bool busy; // this member's role is being changed
  final bool disabled; // some role change is running
  final VoidCallback onManager;
  final VoidCallback onAdmin;

  @override
  Widget build(BuildContext context) {
    final isMgr = member.isManager;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.shield_outlined,
                size: 15,
                color: MessLifeColors.textSecondary,
              ),
              const SizedBox(width: 6),
              const Text(
                'ROLE',
                style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                isMgr ? 'Manager' : 'Member',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (busy)
            const SizedBox(
              height: 44,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: MessLifeColors.primary,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _RoleBtn(
                    label: isMgr ? 'Remove Manager' : 'Make Manager',
                    icon: isMgr
                        ? Icons.person_remove_outlined
                        : Icons.manage_accounts_outlined,
                    color: isMgr
                        ? MessLifeColors.danger
                        : const Color(0xFF0E8A99),
                    onTap: disabled ? null : onManager,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RoleBtn(
                    label: 'Make Admin',
                    icon: Icons.admin_panel_settings_outlined,
                    color: MessLifeColors.primary,
                    onTap: disabled ? null : onAdmin,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// "Role" section inside the ADMIN's own card (visible to the admin only).
/// The admin is the manager too until he hands the manager role to a member;
/// from here he can take it back.
class _AdminRolePanel extends StatelessWidget {
  const _AdminRolePanel({
    required this.delegate,
    required this.busy,
    required this.disabled,
    required this.onTakeBack,
  });

  final _Member? delegate; // the member who is the manager, if any
  final bool busy;
  final bool disabled;
  final VoidCallback? onTakeBack;

  @override
  Widget build(BuildContext context) {
    final d = delegate;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.shield_outlined,
                size: 15,
                color: MessLifeColors.textSecondary,
              ),
              const SizedBox(width: 6),
              const Text(
                'ROLE',
                style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                d == null ? 'Admin & Manager' : 'Admin',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            d == null
                ? 'You manage the mess as admin and manager. To hand the manager '
                'duties to someone, open their card and tap "Make Manager" - '
                'you stay the admin.'
                : '${d.name} is the manager and you stay the admin. Open '
                'another member\'s card to choose a different manager, or take '
                'the role back yourself.',
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: MessLifeColors.textSecondary,
            ),
          ),
          if (d != null) ...[
            const SizedBox(height: 10),
            if (busy)
              const SizedBox(
                height: 44,
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: MessLifeColors.primary,
                    ),
                  ),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: _RoleBtn(
                  label: 'Take back manager role',
                  icon: Icons.undo_rounded,
                  color: MessLifeColors.primary,
                  onTap: disabled ? null : onTakeBack,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _RoleBtn extends StatelessWidget {
  const _RoleBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = onTap == null ? color.withValues(alpha: 0.45) : color;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: c),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: c,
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

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('🔍', style: TextStyle(fontSize: 46)),
            SizedBox(height: 12),
            Text(
              'No members found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: MessLifeColors.textPrimary,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Try a different name or role',
              style: TextStyle(
                fontSize: 13,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}