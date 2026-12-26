import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

/// Transport switch for phone verification (otp-android.md "Rollback").
/// `true` → real SMS OTP via Firebase Phone Auth.
/// `false` → the previous backend demo path (`ApiService.sendOtp`/`verifyOtp`
/// with a server-side `devOtp`) instantly, no Firebase involved.
/// Not `const` so widget tests can drive the demo path (Firebase plugins are
/// unavailable under `flutter test`).
bool kUseFirebaseOtp = true;

/// Friendly message for a [FirebaseAuthException] thrown by phone auth.
String firebaseOtpErrorMessage(FirebaseAuthException e) {
  final raw = '${e.code} ${e.message ?? ''}'.toLowerCase();
  // Play Integrity / reCAPTCHA attestation failure — the Android app
  // fingerprint (SHA-1) is not registered in the Firebase console (or the
  // registered google-services.json doesn't match this build). The raw text
  // ("This request is missing a valid app identifier…") sends users to
  // logcat; give them the actual next step instead. Console test phone
  // numbers bypass this path entirely.
  if (raw.contains('missing a valid app identifier') ||
      raw.contains('play integrity') ||
      raw.contains('captcha-check-failed')) {
    return 'SMS verification could not confirm this app build (the Android app fingerprint is not registered with Firebase yet). Please contact support / the admin to add the app SHA-1 in the Firebase console, then try again.';
  }
  switch (e.code) {
    case 'invalid-verification-code':
      return 'Incorrect OTP. Please re-check the code from the SMS and try again.';
    case 'invalid-verification-id':
    case 'code-expired':
      return 'This OTP has expired. Tap Resend to get a new one.';
    case 'too-many-requests':
      return 'Too many attempts. Please wait a few minutes and try again.';
    case 'quota-exceeded':
      return 'SMS quota exceeded for today. Please try again tomorrow or use MPIN login.';
    case 'invalid-phone-number':
      return 'That phone number is not valid. Please re-enter it.';
    case 'captcha-check-failed':
      return 'Security check failed. Please try again.';
    case 'network-request-failed':
      return 'Network error. Check your internet connection and try again.';
    default:
      return e.message ?? 'Verification failed. Please try again.';
  }
}

/// Firebase Phone Auth transport — send / confirm / auto-retrieval,
/// mirroring the website's `useFirebaseOtp.ts`.
///
/// Behavioural notes vs the old demo flow:
/// - Auto-verification: on many Android devices the SMS is auto-read and
///   [onAutoVerified] fires with a Firebase ID token — the caller can skip
///   the OTP screen entirely and exchange the token straight away.
/// - Resend: [sendOtp] passes `forceResendingToken`, Firebase throttles
///   server-side. There is no `resendAfterSec` in the response — callers
///   keep their own countdown (30 s).
/// - There is no `devOtp`: the OTP field is never auto-filled. For E2E,
///   use Firebase console test phone numbers.
class FirebaseOtpService {
  // Lazy: touching FirebaseAuth before Firebase.initializeApp throws, and
  // widget tests construct this class without initializing Firebase.
  FirebaseAuth get _auth => FirebaseAuth.instance;

  String? _verificationId;
  int? _resendToken;

  bool get hasPendingSession => _verificationId != null;

  /// Called when Android auto-retrieval / instant verification signs the
  /// user in without them typing the code. Receives the Firebase ID token,
  /// ready for `ApiService.firebaseVerify` or `ApiService.resetMpin`.
  void Function(String idToken)? onAutoVerified;

  /// Sends the SMS. [e164Phone] must include the country code, e.g.
  /// +919876543210. Completes when the code is sent (or auto-verified).
  /// Throws [FirebaseAuthException] on failure.
  Future<void> sendOtp(String e164Phone) async {
    final completer = Completer<void>();
    await _auth.verifyPhoneNumber(
      phoneNumber: e164Phone,
      forceResendingToken: _resendToken,
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          final idToken = await _signIn(credential);
          onAutoVerified?.call(idToken);
        } on FirebaseAuthException catch (e) {
          if (!completer.isCompleted) completer.completeError(e);
          return;
        }
        if (!completer.isCompleted) completer.complete();
      },
      verificationFailed: (FirebaseAuthException e) {
        if (!completer.isCompleted) completer.completeError(e);
      },
      codeSent: (String verificationId, int? resendToken) {
        _verificationId = verificationId;
        _resendToken = resendToken;
        if (!completer.isCompleted) completer.complete();
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        // Keep the id — the SMS may still arrive and the user can type it.
        _verificationId = verificationId;
      },
    );
    return completer.future;
  }

  /// Confirms the typed code; returns the Firebase ID token for
  /// `ApiService.firebaseVerify`.
  Future<String> confirmOtp(String smsCode) async {
    final vid = _verificationId;
    if (vid == null) {
      throw StateError('No OTP session in progress. Request a new code.');
    }
    final credential = PhoneAuthProvider.credential(
      verificationId: vid,
      smsCode: smsCode,
    );
    return _signIn(credential);
  }

  /// A fresh Firebase ID token for endpoints that verify one directly
  /// (`/v1/auth/mpin/reset`, `/v1/auth/register`). `forceRefresh` because
  /// these tokens expire after ~1 hour.
  Future<String> freshIdToken() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('No Firebase session. Verify OTP first.');
    }
    final token = await user.getIdToken(true);
    if (token == null) throw StateError('Firebase returned no ID token.');
    return token;
  }

  Future<String> _signIn(PhoneAuthCredential credential) async {
    final cred = await _auth.signInWithCredential(credential);
    final token = await cred.user?.getIdToken();
    if (token == null) throw StateError('Firebase returned no ID token.');
    return token;
  }

  /// Clears the on-device Firebase session. Call on app logout alongside
  /// the existing `/v1/auth/logout` + `StorageService.clearAll()` so the
  /// next OTP send starts clean.
  Future<void> signOut() => _auth.signOut();
}
