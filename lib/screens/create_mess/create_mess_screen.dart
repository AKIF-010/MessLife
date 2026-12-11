// File: lib/screens/create_mess/create_mess_screen.dart
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/material.dart';

import '../../core/geohash.dart';
import '../../core/messlife_colors.dart';
import '../../services/auth_service.dart';
import '../../services/mess_service.dart';
import '../../services/user_service.dart';
import '../home_screen.dart';
import 'create_mess_form.dart';
import 'steps/capacity_step.dart';
import 'steps/identity_step.dart';
import 'steps/location_step.dart';
import 'steps/routine_step.dart';
import 'widgets/create_mess_bottom_bar.dart';
import 'widgets/create_mess_header.dart';
import 'widgets/mess_created_view.dart';

/// "Create a mess" wizard (plan section 5 / 21): 4 steps, one transaction at
/// the end ([MessService.createMess]).
///   identity_step  ->  location_step  ->  capacity_step  ->  routine_step
/// All typed values live in [CreateMessForm]; this screen only handles the
/// step, the validation display and the final submit.
///
/// Reached from the guest dashboard (Login -> Registration -> here) or from the
/// no-mess home. When it finishes it opens a fresh [HomeScreen], which shows
/// the dashboard of the new mess.
class CreateMessScreen extends StatefulWidget {
  const CreateMessScreen({super.key});

  @override
  State<CreateMessScreen> createState() => _CreateMessScreenState();
}

class _CreateMessScreenState extends State<CreateMessScreen> {
  final _form = CreateMessForm();
  int _step = 0; // 0..3
  bool _showErrors = false;
  bool _creating = false;
  MessCreated? _created;

  @override
  void initState() {
    super.initState();
    _form.addListener(_onFormChanged);
    _checkAlreadyInMess();
  }

  @override
  void dispose() {
    _form.removeListener(_onFormChanged);
    _form.dispose();
    super.dispose();
  }

  void _onFormChanged() {
    if (mounted) setState(() {});
  }

  // ── navigation ──

  void _next() {
    FocusScope.of(context).unfocus();
    if (!_form.stepValid(_step)) {
      setState(() => _showErrors = true);
      return;
    }
    if (_step < 3) {
      setState(() {
        _step++;
        _showErrors = false;
      });
    } else {
      _create();
    }
  }

  void _back() {
    FocusScope.of(context).unfocus();
    if (_creating) return;
    if (_step == 0) {
      Navigator.of(context).maybePop();
    } else {
      setState(() {
        _step--;
        _showErrors = false;
      });
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // ── one mess per user (plan 5.1) ──

  /// A user is in one mess at a time and an admin manages only one: stop here,
  /// before the wizard is filled. The createMess transaction and the Firestore
  /// rules enforce the same thing, so an offline failure of this check is safe.
  Future<void> _checkAlreadyInMess() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    try {
      String? title;
      String? body;

      final mine = await MessService.instance.adminMessOf(user.uid);
      if (mine != null) {
        title = 'You already have a mess';
        body = 'You are the admin of "${mine.name}". An admin can only '
            'manage one mess, so you cannot create another.';
      } else {
        final currentId = await MessService.instance.currentMessIdOf(user.uid);
        if (currentId != null) {
          title = 'You are already in a mess';
          body = 'You can only be a member of one mess at a time. Leave your '
              'current mess before creating a new one.';
        }
      }
      if (title == null || !mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Text(title!),
          content: Text(body!),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      // Offline: the transaction in createMess still enforces the rule.
    }
  }

  // ── submit ──

  Future<void> _create() async {
    final user = AuthService.instance.currentUser;
    if (user == null) {
      _snack('Please sign in again.');
      return;
    }
    setState(() => _creating = true);
    try {
      // Name shown in the members list: the user's registered full name.
      var memberName = (user.displayName ?? '').trim();
      try {
        final p = await UserService.instance.getUser(user.uid);
        final first = (p?['first_name'] as String?)?.trim() ?? '';
        final last = (p?['last_name'] as String?)?.trim() ?? '';
        final full = '$first $last'.trim();
        if (full.isNotEmpty) memberName = full;
      } catch (_) {}
      if (memberName.isEmpty) memberName = 'Admin';

      final cutoffLabel =
          kMealCutoffs.firstWhere((c) => c.$2 == _form.cutoff, orElse: () => kMealCutoffs[4]).$1;

      final created = await MessService.instance.createMess(
        user,
        MessDraft(
          name: _form.nameCtrl.text.trim(),
          type: _form.type,
          area: _form.areaCtrl.text.trim(),
          address: _form.addressCtrl.text.trim(),
          latitude: _form.lat!,
          longitude: _form.lng!,
          geohash: encodeGeohash(_form.lat!, _form.lng!),
          locationPrivacy: _form.locationPrivacy,
          rooms: _form.rooms,
          seats: _form.seats,
          seatRent: _form.rent,
          utilityPerHead: _form.util,
          meals: Map<String, bool>.from(_form.meals),
          rentDueDay: _form.rentDay,
          mealCutoff: _form.cutoff,
          mealCutoffLabel: cutoffLabel,
          rules: List<String>.from(_form.rules),
        ),
        memberName: memberName,
      );
      if (!mounted) return;
      setState(() {
        _created = created;
        _creating = false;
      });
    } on AlreadyAdminException catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      _snack(e.toString());
    } on AlreadyInMessException catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      _snack(e.toString());
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      _snack(
        e.code == 'permission-denied'
            ? 'Permission denied. Finish your profile setup and publish the '
            'latest Firestore rules, then try again.'
            : e.code == 'unavailable'
            ? 'No connection. Check your internet and try again.'
            : 'Could not create the mess (${e.code}).',
      );
    } catch (e, st) {
      debugPrint('createMess failed: $e\n$st');
      if (!mounted) return;
      setState(() => _creating = false);
      _snack('Could not create the mess: $e');
    }
  }

  void _openDashboard() {
    // Fresh home: it loads the user's new mess from Firestore and shows the
    // dashboard (HomeScreen -> DashboardScreen).
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
          (_) => false,
    );
  }

  // ── build ──

  @override
  Widget build(BuildContext context) {
    final created = _created;
    if (created != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _openDashboard();
        },
        child: MessCreatedView(created: created, onOpen: _openDashboard),
      );
    }

    return PopScope(
      canPop: _step == 0 && !_creating,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: MessLifeColors.background,
        body: Column(
          children: [
            CreateMessHeader(step: _step, onBack: _back),
            Expanded(
              // The map step handles its own layout: a map inside a scroll view
              // cannot be panned or zoomed (the scroll view steals the drag).
              child: _step == 1
                  ? LocationStep(form: _form, showErrors: _showErrors)
                  : SingleChildScrollView(
                keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: switch (_step) {
                      0 => IdentityStep(form: _form, showErrors: _showErrors),
                      2 => CapacityStep(form: _form, showErrors: _showErrors),
                      _ => RoutineStep(form: _form, showErrors: _showErrors),
                    },
                  ),
                ),
              ),
            ),
            CreateMessBottomBar(
              showBack: _step > 0,
              loading: _creating,
              label: _step == 3 ? 'Create mess' : 'Continue',
              icon: _step == 3
                  ? Icons.apartment_rounded
                  : Icons.arrow_forward_rounded,
              onBack: _back,
              onNext: _next,
            ),
          ],
        ),
      ),
    );
  }
}