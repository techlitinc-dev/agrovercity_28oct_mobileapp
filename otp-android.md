# Firebase Phone Verification (OTP) — Android/Flutter Integration Guide

Companion to the website integration guide `otp.md` (in the project workspace).
Same architecture, same backend contract, applied to this Flutter app
(`techlitinc-dev/agrovercity_28oct_mobileapp`).

## Goal

Replace the current backend-generated demo OTP (the `devOtp` returned by
`/v1/auth/otp/send` and auto-filled into the OTP field) with **real SMS OTP via
Firebase Authentication (Phone provider)**, exactly like the website.

## How it fits together

```
User enters phone → Firebase Flutter SDK sends real SMS
User enters OTP   → Firebase confirms → Firebase ID token
App               → POST /v1/auth/firebase-verify { idToken }
Backend           → verifies ID token with firebase-admin → issues app tokens
```

**Backend endpoint is already live:** `POST /v1/auth/firebase-verify` at
`AGROVERCITY_05_10_2026/backend/app/routers/auth.py:440` — verifies the token
with `firebase_admin`, upserts the user in Firestore, and returns the same
`{ accessToken, refreshToken, isNewUser, user }` contract as `/auth/otp/verify`.
Same Firebase project as the website: `agrovercity-bafec`.

Two small backend patches are still required — see **Step 0** before writing
any app code.

---

## Current state of the app (what you're replacing)

| File | What it does today |
|---|---|
| `lib/screens/registration_wizard_screen.dart:214` `_handleSendOtp` | `ApiService.sendOtp(phone)` → POST `/v1/auth/otp/send`; stores `otpSessionId` and **auto-fills `devOtp`** into the OTP field |
| `lib/screens/registration_wizard_screen.dart:253` `_handleVerifyOtp` | `ApiService.verifyOtp(...)` → POST `/v1/auth/otp/verify`; proceeds to MPIN step, then `submitRegistrationProfile` / `onboardUser` |
| `lib/widgets/forgot_mpin_sheet.dart:42` | same send/verify pair, then `resetMpin(idToken: auth.accessToken)` — **passes the app accessToken where the backend expects a Firebase ID token** (works only on backends with a lenient/dev reset; the current backend 401s it — see Step 4c) |
| `lib/screens/login_screen.dart` | phone + MPIN → `/v1/auth/login`. **No OTP — untouched by this change** |
| `lib/services/api_service.dart:39` | `baseUrl = 'http://65.20.92.22:8000'`; `formatPhone()` normalizes to 10 digits |

Unchanged after integration: MPIN login, token refresh (`/v1/auth/refresh`),
`onboardUser` (Path A), `submitRegistrationProfile`, `completeRegistration`,
KYC upload. They all run off the app token pair that `firebase-verify` returns,
so only the OTP send/confirm transport swaps.

---

## Step 0 — Backend prerequisites (REQUIRED, two patches)

The deployed backend already has `/auth/firebase-verify`, but reading
`AGROVERCITY_05_10_2026/backend/app/routers/auth.py` as-is shows two gaps that
will bite the mobile flow (the website has the same latent issues):

### Patch A — `firebase-verify` must start the registration journey for new users

`otp_verify` (auth.py:584-595) marks brand-new users:

```python
user.update({
    "registrationStatus": "pendingProfile",
    "kycStatus": "unverified",
    "registrationMobileVerifiedAt": now.isoformat(),
})
```

`firebase_verify` (auth.py:447) does **not**. Consequences:

1. `_issue_session` (auth.py:130) only issues the restricted **onboarding**
   token when `registrationStatus` is pending — new users get a **full access
   token**, and `POST /auth/registration/profile` requires an onboarding token
   (`onboarding_user_id` in `app/core/deps.py:36`) → 401 for new registrations.
2. `POST /auth/registration/complete` hard-fails with
   `403 REGISTRATION_MOBILE_UNVERIFIED` when `registrationMobileVerifiedAt` is
   missing (`app/routers/registration.py:130`).

Apply the same block in `firebase_verify` right after the upsert:

```python
    user, is_new = await upsert_user_from_firebase(uid, phone)
    now = datetime.now(timezone.utc)
    if is_new:
        user.update({
            "registrationStatus": "pendingProfile",
            "kycStatus": "unverified",
            "registrationMobileVerifiedAt": now.isoformat(),
        })
        await set_doc("users", uid, user)
    elif user.get("registrationStatus") in REGISTRATION_PENDING_STATES:
        user["registrationMobileVerifiedAt"] = now.isoformat()
        await set_doc("users", uid, user)
```

### Patch B — legacy account identity migration (duplicate-account guard)

The demo OTP path derives uids deterministically from the phone:
`user_<last 10 digits>` (auth.py:582). The Firebase path uses the **Firebase
uid** (a long random string). `upsert_user_from_firebase`
(`app/services/users.py:20`) looks up **by uid only**, so a phone that already
has a demo-created account gets a **second, empty account** after Firebase OTP —
losing MPIN, persona and farm data, and breaking forgot-MPIN recovery.

Add a find-or-migrate helper in `auth.py` and use it in `firebase_verify` and
`register` (and in `mpin_reset` for its `get_doc("users", uid)` lookup):

```python
async def _find_or_migrate_firebase_user(uid: str, phone: str) -> tuple[dict, bool]:
    """Firebase-uid lookup first; fall back to the legacy phone-derived doc
    and migrate it to the Firebase uid so one phone never has two accounts."""
    user = await get_doc("users", uid)
    if user is not None:
        return user, False
    matches = await query("users", [("phone", "==", phone)])
    if matches:
        legacy = matches[0]
        legacy_id = legacy.get("id")
        legacy["id"] = uid
        legacy["firebaseUid"] = uid
        await set_doc("users", uid, legacy)
        if legacy_id and legacy_id != uid:
            await delete_doc("users", legacy_id)
        return legacy, False
    return await upsert_user_from_firebase(uid, phone)
```

`delete_doc` already exists in `app/core/db.py:61`.

> Deploy both patches to `65.20.92.22:8000` before shipping the app. The dev
> token bypass (`_verify_firebase_token` accepts `dev-*`/`demo-*` tokens when
> `env == "dev"`, auth.py:76) keeps existing E2E scripts working.

---

## Step 1 — Firebase Console setup (project `agrovercity-bafec`)

1. <https://console.firebase.google.com> → project **`agrovercity-bafec`**.
2. **Phone provider**: Build → Authentication → Sign-in method → enable
   **Phone**. Requires the **Blaze** plan (free tier: 10 SMS/day in India).
3. **Register the Android app**: Project settings → General → "Your apps" →
   Add app → Android:
   - Package name: **`com.agrovercity.agrovercity_mobile`** (must equal
     `applicationId` in `android/app/build.gradle.kts`).
   - Debug SHA-1 (get it with):
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore \
       -alias androiddebugkey -storepass android -keypass android
     ```
     SHA-256 can be added too (Play Integrity uses SHA-256).
   - The release build currently signs with the **debug** key
     (`signingConfig = signingConfigs.getByName("debug")` in
     `android/app/build.gradle.kts`), so the debug SHA-1 covers release for
     now. **When a real upload keystore is introduced, add its SHA-1 too** or
     phone auth silently breaks in the Play build. This is the Android
     equivalent of the website's "authorized domains" gotcha — an unregistered
     fingerprint fails verification with a generic error.
4. **Test phone numbers** (recommended): Authentication → Sign-in method →
   Phone → "Test phone numbers" → e.g. `+919876543210` / code `123456`.
   These bypass SMS billing and let E2E tests log in deterministically.
5. Download **`google-services.json`** for the Android app.

> The website's web app in the same project is unaffected by adding an Android
> app. No iOS setup is covered here — out of scope.

---

## Step 2 — Dependencies and Android wiring

### 2a. pubspec

```bash
cd agrovercity_28oct_mobileapp
flutter pub add firebase_core firebase_auth
```

(Adds the latest compatible versions; both are pure-Dart config, no secrets.)

### 2b. Android native wiring (this repo uses **Kotlin DSL** — edit both files)

`android/build.gradle.kts` — add the plugin to the `plugins` block:

```kotlin
plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.0" apply false
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
    // Firebase Phone Auth:
    id("com.google.gms.google-services") version "4.4.2" apply false
}
```

`android/app/build.gradle.kts` — apply the plugin and pin minSdk:

```kotlin
plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")   // <-- add
}

android {
    ...
    defaultConfig {
        applicationId = "com.agrovercity.agrovercity_mobile"
        minSdk = 23          // was: flutter.minSdkVersion — firebase_auth needs ≥ 21; pin 23
        ...
    }
}
```

Copy `google-services.json` to **`android/app/google-services.json`**.

No `AndroidManifest.xml` changes are needed — unlike the website, Android has
no reCAPTCHA widget; Play Integrity (registered fingerprints) plays that role,
and the `firebase_auth` plugin bundles the `androidx.browser` dependency used
for the rare reCAPTCHA fallback.

### 2c. Initialize Firebase in `lib/main.dart`

```dart
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';   // generated by FlutterFire CLI (see below)

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const AgrovercityApp());
}
```

Generate `lib/firebase_options.dart` either with the CLI
(`dart pub global activate flutterfire_cli` then
`flutterfire configure --project=agrovercity-bafec`) or by hand — the Android
entry just reuses the web config values from
`AGROVERCITY_05_10_2026/website/src/lib/firebase.ts` (`apiKey`,
`authDomain`, `projectId: 'agrovercity-bafec'`, `appId`). These keys are
client-side identifiers, not secrets.

---

## Step 3 — New service: `lib/services/firebase_otp_service.dart`

One class encapsulates send / confirm / auto-retrieval, mirroring the website's
`useFirebaseOtp.ts`:

```dart
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';

/// Friendly message for a FirebaseAuthException thrown by phone auth.
String firebaseOtpErrorMessage(FirebaseAuthException e) {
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

class FirebaseOtpService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _verificationId;
  int? _resendToken;

  bool get hasPendingSession => _verificationId != null;

  /// Sends the SMS. [e164Phone] must include the country code, e.g. +919876543210.
  /// Completes when the code is sent (or auto-verified). Throws
  /// [FirebaseAuthException] on failure.
  Future<void> sendOtp(String e164Phone) async {
    final completer = Completer<void>();
    await _auth.verifyPhoneNumber(
      phoneNumber: e164Phone,
      forceResendingToken: _resendToken,
      // Android auto-retrieval / instant verification: Firebase signs in
      // without the user typing the code. Callers learn about it via
      // [onAutoVerified] so they can skip the OTP step.
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          await _signIn(credential);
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
    if (user == null) throw StateError('No Firebase session. Verify OTP first.');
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

  /// Clears the on-device Firebase session. Call on app logout alongside the
  /// existing `/v1/auth/logout` + `StorageService.clearAll()` so the next
  /// OTP send starts clean.
  Future<void> signOut() => _auth.signOut();
}
```

Behavioral notes (differ from the demo flow — design the UI around them):

- **Auto-verification**: on many Android devices the SMS is auto-read and
  `verificationCompleted` fires — sign-in succeeds without the user typing
  anything. Expose an `onAutoVerified` callback (or check
  `FirebaseAuth.instance.currentUser != null` when the OTP screen opens) and
  proceed straight to `firebaseVerify`.
- **Resend**: calling `sendOtp` again passes `forceResendingToken`, so Firebase
  throttles resends server-side. The demo flow's 30 s countdown is client-side
  only — keep `_startCountdown(30)` and reuse it, but Firebase returns no
  `resendAfterSec`, so hardcode it.
- **No `devOtp`**: the OTP field is never auto-filled in production. For dev,
  use Firebase console test numbers (Step 1.4) or the backend `dev-*` token
  bypass — not a displayed code.

---

## Step 4 — Rewire the call sites

### 4a. `lib/services/api_service.dart` — add the exchange call

Next to `verifyOtp` (~line 381). Keep `sendOtp`/`verifyOtp` untouched as the
dev/rollback path.

```dart
  /// POST /v1/auth/firebase-verify — exchange a Firebase Phone Auth ID token
  /// for the app token pair. Same response contract as [verifyOtp]; persists
  /// via saveAuthData exactly like the other login methods.
  static Future<AuthResponse> firebaseVerify(String idToken) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/firebase-verify'),
        headers: _headers,
        body: jsonEncode({'idToken': idToken}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final authResponse = AuthResponse.fromJson(data);
        await StorageService.saveAuthData(authResponse);
        return authResponse;
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Firebase verification failed: $e');
    }
  }
```

### 4b. `lib/screens/registration_wizard_screen.dart`

`_handleSendOtp` — replace the API call, drop `otpSessionId`/`devOtp`:

```dart
    try {
      await _otpService.sendOtp('+91$phone');   // was: ApiService.sendOtp(phone)
      setState(() {
        _otpSent = true;
        _errorMessage = null;
        _isLoading = false;
      });
      _startCountdown(30);   // Firebase gives no resendAfterSec
    } on FirebaseAuthException catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = firebaseOtpErrorMessage(e);
      });
    } catch (e) { ... }
```

`_handleVerifyOtp` — swap the transport, keep everything downstream:

```dart
      final idToken = await _otpService.confirmOtp(otp);   // was: ApiService.verifyOtp(...)
      final auth = await ApiService.firebaseVerify(idToken);
```

The rest of the function (the `!auth.isNewUser && registrationStatus ==
'completed'` → route-to-login guard, the MPIN step, persona selection,
`submitRegistrationProfile`, `onboardUser`) is unchanged: after Step 0 Patch A,
`firebase-verify` returns the restricted **onboarding** pair for new/pending
users, which is exactly what `/auth/registration/*` expects, and a full pair
for completed users. Remove the `_otpSessionId` / `_devOtp` state fields and
the `_devOtp` auto-fill block. Wire an `onAutoVerified` handler (from Step 3)
to run the same two lines and skip the OTP screen when auto-retrieval fires.

### 4c. `lib/widgets/forgot_mpin_sheet.dart` — also fixes a live bug

Today `_handleVerifyOtp` stores `auth.accessToken` and `_handleResetMpin`
sends it as `idToken` to `/v1/auth/mpin/reset`. That endpoint verifies it with
`firebase_admin` (auth.py:831), so a JWT access token gets
`401 INVALID_FIREBASE_TOKEN` — recovery only works against lenient backends.
With Firebase OTP the app finally has a genuine Firebase ID token:

```dart
    // _handleSendOtp — same replacement as 4b.
    await _otpService.sendOtp('+91$phone');

    // _handleVerifyOtp:
    final idToken = await _otpService.confirmOtp(otp);
    setState(() {
      _verifiedFirebaseIdToken = idToken;   // Firebase ID token, NOT the accessToken
      _step = 3;
      _isLoading = false;
    });

    // _handleResetMpin:
    await ApiService.resetMpin(
      idToken: _verifiedFirebaseIdToken!,
      newMpin: newMpin,
    );
```

Optionally call `ApiService.firebaseVerify(idToken)` right after confirm
(website parity) so the user also gets a fresh app session. Note the backend
rate-limits `mpin/reset` (5/10 min per phone, auth.py:833), so keep the
resend/set-MPIN UI from allowing tight retry loops.

### 4d. `lib/screens/login_screen.dart`

No change. Existing users with an MPIN keep logging in via `/v1/auth/login`.
If you later add a "Login with OTP" option, reuse `FirebaseOtpService` +
`ApiService.firebaseVerify` verbatim.

### 4e. Logout

In `ApiService.logout()` (api_service.dart:1306), after clearing local
session data, also call `FirebaseAuth.instance.signOut()` (via a
`FirebaseOtpService` instance) so the next login starts without a stale
Firebase user.

---

## Step 5 — Verify

```bash
flutter clean && flutter pub get
flutter run            # debug build — debug SHA-1 must be registered (Step 1.3)
```

Smoke-test matrix:

- [ ] **New number** → real SMS arrives → OTP verifies → wizard MPIN step →
      persona → profile submitted → `registrationStatus: pendingKyc` →
      KYC → `completeRegistration` returns a full token pair (fails with 401/
      403 here ⇒ Step 0 Patch A missing on the deployed backend).
- [ ] **Demo-era number** (created via old OTP path, id `user_…`) logs in with
      its MPIN; doing forgot-MPIN recovery migrates the account to the
      Firebase uid and keeps name/persona/farm data (⇒ Patch B check).
- [ ] Same phone can never produce two user docs (Firestore: query `users`
      by phone — exactly one doc).
- [ ] **Auto-retrieval**: on a device with Google Play services, the code is
      read automatically and the OTP screen is skipped.
- [ ] **Wrong OTP** → "Incorrect OTP…" message, no crash; verifier recovers.
- [ ] **Resend** after the 30 s countdown → second SMS arrives.
- [ ] **Test number** (`+919876543210` / `123456` from Step 1.4) logs in
      without any SMS — this replaces the old `devOtp` E2E path.
- [ ] MPIN login regression: existing users unaffected.
- [ ] **Release build** (`flutter build apk --release`, still debug-signed) —
      works because debug SHA-1 is registered; repeat after introducing a
      real keystore with its SHA-1 added.

## Rollback

Everything is additive: keep `ApiService.sendOtp`/`verifyOtp` and gate the
transport with one flag:

```dart
const bool kUseFirebaseOtp = true;   // false → old demo path instantly
```

Flip to `false` and the previous demo flow is back without touching Firebase.

## Endpoint contract reference (for debugging)

| Endpoint | Token it expects |
|---|---|
| `POST /v1/auth/firebase-verify` `{idToken}` | Firebase ID token → app pair |
| `POST /v1/auth/register` `{idToken, phone, mpin, …}` | Firebase ID token; phone must match the token's phone |
| `POST /v1/auth/mpin/reset` `{idToken, newMpin}` | **Firebase** ID token (not the app accessToken) |
| `POST /v1/auth/registration/profile`, `/complete` | app **onboarding** token (auto-issued to pending users) |
| `POST /v1/auth/onboard`, `/login`, `/refresh` | unchanged |
