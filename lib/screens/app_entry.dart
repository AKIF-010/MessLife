// File: lib/screens/app_entry.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';

import '../core/language_controller.dart';
import '../services/auth_flow.dart';
import '../services/auth_service.dart';
import '../services/session_flags.dart';
import 'guest_dashboard_screen.dart';
import 'login_screen.dart';

enum _Stage { loading, guest, login, home }

/// Use as MaterialApp(home: AppEntry(homeBuilder: (_) => const YourDashboard())).
///
/// Start-up:   signed in            -> dashboard
///             signed out, used app -> LoginScreen
///             brand new / cleared  -> GuestDashboardScreen
/// Logout:     always LoginScreen (never the guest dashboard)
/// Account deleted: always GuestDashboardScreen (device treated as fresh)
///
/// The home screen no longer depends on the login / registration screens
/// calling back correctly: as soon as users/{uid}.onboarding_complete is true
/// (and the e-mail is trusted) AppEntry itself switches to the home screen.
class AppEntry extends StatefulWidget {
  const AppEntry({super.key, required this.homeBuilder});

  /// Your real post-login dashboard.
  final WidgetBuilder homeBuilder;

  static _AppEntryState? _current;
  static WidgetBuilder? _homeBuilder;
  static bool _deleting = false;

  /// Call when login / verify / registration is finished: clears every screen
  /// above the root, shows the dashboard, and optionally opens [then] on top
  /// (e.g. CreateMessScreen) so that going back lands on the dashboard.
  static void goHome(NavigatorState nav, {WidgetBuilder? then}) {
    final entry = _current;
    if (entry != null) {
      entry._show(_Stage.home);
      nav.popUntil((r) => r.isFirst);
    } else if (_homeBuilder != null) {
      // AppEntry is no longer the root (something replaced the whole stack,
      // e.g. a pushAndRemoveUntil after logout): rebuild the home route.
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: _homeBuilder!),
            (_) => false,
      );
    }
    if (then != null) nav.push(MaterialPageRoute(builder: then));
  }

  /// Call right before deleting the account. The sign-out that follows is then
  /// NOT treated as a normal logout (which would show the login screen).
  static void beginAccountDeletion() => _deleting = true;

  /// Call when the deletion failed or was blocked (normal logout rules again).
  static void endAccountDeletion() => _deleting = false;

  /// After the account is deleted: forget this device and show the guest
  /// dashboard. Returns false when AppEntry is not the root any more, so the
  /// caller can fall back to pushing GuestDashboardScreen itself.
  static bool goGuest(NavigatorState nav) {
    _deleting = false;
    final entry = _current;
    if (entry == null) return false;
    entry._wasSignedIn = false;
    entry._profileSub?.cancel();
    entry._profileSub = null;
    SessionFlags.clear();
    entry._show(_Stage.guest);
    nav.popUntil((r) => r.isFirst);
    return true;
  }

  @override
  State<AppEntry> createState() => _AppEntryState();
}

class _AppEntryState extends State<AppEntry> {
  _Stage _stage = _Stage.loading;
  bool _wasSignedIn = false;
  StreamSubscription<User?>? _sub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;

  @override
  void initState() {
    super.initState();
    AppEntry._current = this;
    AppEntry._homeBuilder = widget.homeBuilder;
    _start();
  }

  Future<void> _start() async {
    // first event = the restored session (or null)
    final user = await FirebaseAuth.instance.authStateChanges().first;
    var target = _Stage.guest;
    var resume = false;
    if (user != null) {
      _wasSignedIn = true;
      await SessionFlags.markSignedIn();
      target = _Stage.home;
      if (!mounted) return;
      try {
        final step = await AuthFlow.resolveStep(user,
            locale: LanguageScope.of(context).code);
        if (step != AuthStep.ready) {
          // signed in but verify / registration unfinished: resume that flow
          target = _Stage.login;
          resume = true;
        }
      } catch (_) {
        // offline: trust the saved session
      }
    } else if (await SessionFlags.hasSignedInBefore()) {
      target = _Stage.login;
    }
    if (!mounted) return;
    _show(target);
    if (resume) {
      WidgetsBinding.instance.addPostFrameCallback((_) => AuthFlow.advance());
    }
    _watchProfile(user);
    _sub = FirebaseAuth.instance.authStateChanges().listen(_onAuth);
  }

  /// Watches users/{uid}. The moment registration is complete we show the
  /// home screen, even if the login / registration screens never called
  /// back (this was the "home does not load until I reopen the app" bug).
  void _watchProfile(User? u) {
    _profileSub?.cancel();
    _profileSub = null;
    if (u == null || AppEntry._deleting) return;
    _profileSub = FirebaseFirestore.instance
        .collection('users')
        .doc(u.uid)
        .snapshots()
        .listen((snap) {
      final done = snap.data()?['onboarding_complete'] == true;
      if (!done || !mounted || _stage == _Stage.home || AppEntry._deleting) {
        return;
      }
      final current = AuthService.instance.currentUser;
      if (current == null || !AuthService.instance.isEmailTrusted(current)) {
        return;
      }
      // finish whatever flow is open and show the home screen
      Navigator.of(context).popUntil((r) => r.isFirst);
      _show(_Stage.home);
    }, onError: (Object e) => debugPrint('AppEntry profile watch: $e'));
  }

  /// A sign-in that arrives while no login screen is open — for example the
  /// browser coming back from the Google account chooser (redirect) — used to
  /// be ignored, which left the guest dashboard on screen. Resolve it here.
  Future<void> _resumeAfterExternalSignIn(User u) async {
    try {
      final step = await AuthFlow.resolveStep(u,
          locale: LanguageScope.of(context).code);
      if (!mounted) return;
      if (step == AuthStep.ready) {
        _show(_Stage.home);
        return;
      }
      _show(_Stage.login);
      WidgetsBinding.instance.addPostFrameCallback((_) => AuthFlow.advance());
    } catch (e) {
      debugPrint('AppEntry resume after sign-in: $e');
    }
  }

  void _onAuth(User? u) {
    _watchProfile(u);
    if (u != null) {
      final external =
          !_wasSignedIn && mounted && !Navigator.of(context).canPop();
      _wasSignedIn = true;
      SessionFlags.markSignedIn();
      if (external && _stage != _Stage.home) _resumeAfterExternalSignIn(u);
    } else if (_wasSignedIn && !AppEntry._deleting) {
      // logged out -> login screen, whatever was open
      // (not while the account is being deleted: goGuest shows the guest screen)
      _wasSignedIn = false;
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      _show(_Stage.login);
    }
  }

  void _show(_Stage s) {
    if (mounted) setState(() => _stage = s);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _profileSub?.cancel();
    if (AppEntry._current == this) AppEntry._current = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (_stage) {
      case _Stage.loading:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case _Stage.guest:
        return const GuestDashboardScreen();
      case _Stage.login:
        return const LoginScreen();
      case _Stage.home:
        return widget.homeBuilder(context);
    }
  }
}