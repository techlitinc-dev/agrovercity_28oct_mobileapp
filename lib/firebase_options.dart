// Hand-written per otp-android.md Step 2c (flutterfire CLI is the
// alternative). Android reuses the website's web config values
// (AGROVERCITY_05_10_2026/website firebase.ts) — these keys are
// client-side identifiers, not secrets.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'Web FirebaseOptions are not configured for this app.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for $defaultTargetPlatform — '
          'Firebase Phone OTP is Android-only for now (otp-android.md Step 1).',
        );
      default:
        throw UnsupportedError('Unknown platform $defaultTargetPlatform');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDj2XFY_cFr623pLTpqroxvc2noeQJNo_k',
    appId: '1:71490924274:android:5f18c4dce9b2a73ba46a6b',
    messagingSenderId: '71490924274',
    projectId: 'agrovercity-bafec',
    authDomain: 'agrovercity-bafec.firebaseapp.com',
    storageBucket: 'agrovercity-bafec.firebasestorage.app',
  );
}
