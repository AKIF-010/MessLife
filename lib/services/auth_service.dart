
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const _rememberKey = 'remember_me';
  static const _seenKey = 'has_signed_in_before';
  static const _pendingLogoutKey = 'pending_logout';
  static const _savedEmailsKey = 'saved_emails';

  final FirebaseAuth _auth = FirebaseAuth.instance;
  bool _googleInitialized = false;

  User? get currentUser => _auth.currentUser;

  // Google accounts are already verified; email/password accounts must verify.
  bool isEmailTrusted(User u) =>
      u.emailVerified || u.providerData.any((p) => p.providerId == 'google.com');

  // "google" or "email" (matches users/{uid}.auth_provider in the plan).
  String providerOf(User u) =>
      u.providerData.any((p) => p.providerId == 'google.com')
          ? 'google'
          : 'email';

  // ---- Returning user ----
  // The Guest Dashboard is only for people who never signed in on this phone.
  // After a logout (or an app restart while signed out) they get Login.
  Future<bool> hasSignedInBefore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_seenKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> markSignedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_seenKey, true);
    } catch (_) {}
  }

  Future<void> _ensureGoogleInit() async {
    if (_googleInitialized) return;
    await GoogleSignIn.instance.initialize();
    _googleInitialized = true;
  }

  // ---- Remember me ----
  // Web: Firebase persistence (LOCAL vs SESSION).
  // Mobile: Firebase always persists, so we store a flag and sign out at the
  // next app start when the user did not tick "Remember me".
  Future<void> _setRemember(bool remember) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_rememberKey, remember);
    } catch (_) {}

    if (kIsWeb) {
      await _auth.setPersistence(
        remember ? Persistence.LOCAL : Persistence.SESSION,
      );
    }
  }

  Future<List<String>> savedEmails() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getStringList(_savedEmailsKey) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveEmail(String email) async {
    final e = email.trim().toLowerCase();
    if (e.isEmpty) return;
    final p = await SharedPreferences.getInstance();
    final list = [...(p.getStringList(_savedEmailsKey) ?? const <String>[])]
      ..remove(e)
      ..insert(0, e);
    await p.setStringList(_savedEmailsKey, list.take(5).toList());
  }

  Future<void> forgetEmail(String email) async {
    final p = await SharedPreferences.getInstance();
    final list = [...(p.getStringList(_savedEmailsKey) ?? const <String>[])]
      ..remove(email.trim().toLowerCase());
    await p.setStringList(_savedEmailsKey, list);
  }

  Future<void> _setPendingLogout(bool v) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pendingLogoutKey, v);
    } catch (_) {}
  }

  // Call once at startup, after Firebase.initializeApp.
  Future<void> applyRememberPolicy() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      if (prefs.getBool(_pendingLogoutKey) ?? false) {
        await signOut();
        return;
      }
    } catch (_) {}

    if (kIsWeb || _auth.currentUser == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final remember = prefs.getBool(_rememberKey) ?? true;

      if (!remember) await signOut();
    } catch (_) {}
  }

  Future<UserCredential> signInWithEmail(
      String email,
      String password, {
        bool remember = true,
      }) async {
    await _setRemember(remember);

    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    await markSignedIn();
    return cred;
  }

  Future<UserCredential> createAccount(String email, String password) async {
    await _setRemember(true);

    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    await markSignedIn();
    return cred;
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> sendEmailVerification() async {
    final u = _auth.currentUser;
    if (u == null) return;

    await u.sendEmailVerification();
  }

  // Refreshes the user from the server. When the email just became verified,
  // the ID token is refreshed too (so Firestore rules see email_verified).
  Future<User?> reloadUser() async {
    final u = _auth.currentUser;
    if (u == null) return null;

    await u.reload();

    final fresh = _auth.currentUser;

    if (fresh != null && fresh.emailVerified) {
      await fresh.getIdToken(true);
    }

    return fresh;
  }

  // Returns null if the user cancelled the Google dialog.
  Future<UserCredential?> signInWithGoogle() async {
    try {
      await _setRemember(true);

      if (kIsWeb) {
        final cred = await _auth.signInWithPopup(GoogleAuthProvider());
        await markSignedIn();
        return cred;
      }

      await _ensureGoogleInit();

      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;

      if (idToken == null) {
        throw FirebaseAuthException(code: 'google-no-token');
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final cred = await _auth.signInWithCredential(credential);

      await markSignedIn();
      return cred;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw FirebaseAuthException(code: 'google-failed');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        return null;
      }

      rethrow;
    }
  }

  Future<void> signOut() async {
    await _setPendingLogout(true);

    try {
      await _auth.signOut();
    } catch (e) {
      await _setPendingLogout(false);
      rethrow;
    }

    if (!kIsWeb) {
      try {
        await _ensureGoogleInit();
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }

    await _setPendingLogout(false);
  }
}

// Maps a Firebase error code to a key in AppStrings.
String authErrorKey(String code) {
  switch (code) {
    case 'invalid-credential':
    case 'invalid-email':
      return 'errInvalidCredential';
    case 'user-not-found':
      return 'errUserNotFound';
    case 'wrong-password':
      return 'errWrongPassword';
    case 'user-disabled':
      return 'errUserDisabled';
    case 'too-many-requests':
      return 'errTooMany';
    case 'network-request-failed':
      return 'errNetwork';
    case 'email-already-in-use':
      return 'errEmailInUse';
    case 'weak-password':
      return 'errWeakPassword';
    case 'google-failed':
    case 'google-no-token':
    case 'account-exists-with-different-credential':
      return 'errGoogle';
    default:
      return 'errGeneric';
  }
}
