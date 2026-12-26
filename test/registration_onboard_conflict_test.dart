import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/login_screen.dart';
import 'package:agrovercity_mobile/screens/registration_wizard_screen.dart';
import 'package:agrovercity_mobile/services/firebase_otp_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Regression: first-time registration failed with 409 ACCOUNT_EXISTS
/// ("user registered already") because the wizard's final step called
/// Path A POST /v1/auth/onboard — which per swagger serves "genuinely NEW
/// phone numbers only" — AFTER step 1's OTP verify had already done
/// find-or-create on the number. The wizard must complete via the
/// OTP-verified flow (/v1/auth/registration/profile → registration/complete)
/// and only fall back to onboard when there is no onboarding token.
///
/// These tests exercise the wizard pipeline behind the OTP transport, so
/// they force the demo path — Firebase plugins cannot run under flutter_test.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  kUseFirebaseOtp = false;

  const newUserVerify = {
    'accessToken': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    'refreshToken': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig',
    'isNewUser': true,
    'user': {
      'id': 'u_new',
      'name': 'Test Farmer',
      'phone': '9998887776',
      'registrationStatus': 'pendingProfile',
      'linkedProfiles': ['farmer'],
    },
  };

  MockClient wizardMock({
    required List<String> requestLog,
    Map<String, dynamic> verifyPayload = newUserVerify,
    int profileStatus = 200,
    int onboardStatus = 200,
  }) {
    return MockClient((request) async {
      final path = request.url.path;
      requestLog.add('${request.method} $path');
      switch (path) {
        case '/v1/auth/otp/send':
          return http.Response(
              jsonEncode({
                'otpSessionId': 'ots_1',
                'expiresInSec': 300,
                'resendAfterSec': 30,
                'devOtp': '1234',
              }),
              200);
        case '/v1/auth/otp/verify':
          return http.Response(jsonEncode(verifyPayload), 200);
        case '/v1/auth/registration/profile':
          if (profileStatus == 200) {
            return http.Response(
                jsonEncode({
                  'registrationStatus': 'pendingKyc',
                  'user': {
                    'id': 'u_new',
                    'name': 'Test Farmer',
                    'phone': '9998887776',
                    'registrationStatus': 'pendingKyc',
                    'linkedProfiles': ['farmer'],
                  },
                }),
                200);
          }
          return http.Response(
              '{"error":{"code":"INVALID_TOKEN","message":"invalid or expired token"}}',
              profileStatus);
        case '/v1/auth/onboard':
          if (onboardStatus == 200) {
            return http.Response(jsonEncode(newUserVerify), 200);
          }
          // The server's 409 message contains an em-dash — respond with an
          // explicit UTF-8 charset like the real API (plain http.Response
          // would latin1-encode and throw on non-ASCII).
          return http.Response.bytes(
              utf8.encode(
                  '{"error":{"code":"ACCOUNT_EXISTS","message":"an account already exists for this number — log in with your MPIN, or verify OTP to resume registration"}}'),
              onboardStatus,
              headers: {'content-type': 'application/json; charset=utf-8'});
        case '/v1/users/me':
        case '/v1/users/me/persona-setup':
          // Onboarding tokens are scoped out of /v1/users/me/* (live-verified).
          return http.Response(
              '{"error":{"code":"INVALID_TOKEN","message":"invalid or expired token"}}',
              401);
        case '/v1/auth/refresh':
          return http.Response(
              '{"error":{"code":"INVALID_TOKEN","message":"invalid or expired token"}}',
              401);
        default:
          return http.Response('{"data":[]}', 200);
      }
    });
  }

  Finder fieldByHint(String hint) => find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == hint);

  Future<void> pumpWizard(WidgetTester tester, MockClient client) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(900, 1700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await http.runWithClient(
      () async {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: RegistrationWizardScreen(onSwitchToLogin: () {}),
          ),
        ));
        await tester.pump();
      },
      () => client,
    );
  }

  /// Drives step 1 (name/phone → Send OTP → Verify) inside the mock zone.
  /// [afterVerify] runs inside the same zone right after the verify tap —
  /// assertions on transient UI (SnackBars) must live there.
  Future<void> driveStep1(WidgetTester tester, MockClient client,
      [Future<void> Function()? afterVerify]) async {
    await http.runWithClient(
      () async {
        await tester.enterText(fieldByHint('Enter your full name'), 'Test Farmer');
        await tester.enterText(
            fieldByHint('Enter 10-digit mobile number'), '9998887776');
        await tester.tap(find.text('Send OTP →'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // devOtp auto-fills the OTP field.
        await tester.tap(find.text('✓ Verify OTP & Continue →'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        if (afterVerify != null) await afterVerify();
      },
      () => client,
    );
  }

  /// Drives step 2 (MPIN + persona → Save) and skips KYC, landing on the
  /// farm-details step.
  Future<void> driveStep2AndSkipKyc(WidgetTester tester, MockClient client) async {
    await http.runWithClient(
      () async {
        await tester.enterText(
            fieldByHint('Enter 4-digit MPIN (e.g. 1234)'), '4321');
        await tester.enterText(fieldByHint('Re-enter the same MPIN'), '4321');
        await tester.ensureVisible(find.text('Farmer'));
        await tester.tap(find.text('Farmer'));
        await tester.pump();
        await tester.ensureVisible(find.text('🔒 Save MPIN & Continue →'));
        await tester.tap(find.text('🔒 Save MPIN & Continue →'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // KYC step → skip.
        await tester.ensureVisible(find.text('Skip for now →'));
        await tester.tap(find.text('Skip for now →'));
        await tester.pump();
      },
      () => client,
    );
  }

  testWidgets(
      'first-time registration completes via the OTP flow — /v1/auth/onboard is never called',
      (tester) async {
    final log = <String>[];
    final client = wizardMock(requestLog: log);
    await pumpWizard(tester, client);
    await driveStep1(tester, client);

    // Step 2 reached.
    expect(find.text('Set a Secure 4-Digit MPIN'), findsOneWidget);
    await driveStep2AndSkipKyc(tester, client);

    // Farm details → complete.
    expect(find.text('Farm & Crop Details'), findsOneWidget);
    await http.runWithClient(
      () async {
        await tester.enterText(fieldByHint('Enter village'), 'Dindori');
        await tester.ensureVisible(find.text('✓ Complete Registration →'));
        await tester.tap(find.text('✓ Complete Registration →'));
        // Multi-call completion chain (profile queue, persona setup,
        // clearAll, navigate, post-frame snackbar) spans several frames.
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
      },
      () => client,
    );

    // The bug: onboard must NOT be called for an OTP-verified number.
    expect(log.where((r) => r.contains('/v1/auth/onboard')), isEmpty);
    // Profile submitted once (MPIN step), not duplicated at the final step.
    expect(
        log.where((r) => r == 'POST /v1/auth/registration/profile').length, 1);
    // KYC skipped → no registration/complete, farm details queued locally.
    expect(log.where((r) => r.contains('/v1/auth/registration/complete')),
        isEmpty);
    expect(await StorageService.getPendingProfileUpdate(), isNotNull);
    expect(
        (await StorageService.getPendingProfileUpdate())!['village'],
        'Dindori');

    // Web-flow parity ending: success snackbar + Login screen.
    expect(find.text('Registration successful! Please login with your MPIN.'),
        findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets(
      'lost onboarding token → Path A fallback → 409 ACCOUNT_EXISTS routes to Login with guidance',
      (tester) async {
    final log = <String>[];
    final client = wizardMock(
      requestLog: log,
      profileStatus: 401, // no usable onboarding token anywhere
      onboardStatus: 409, // number taken (stuck mid-registration earlier)
    );
    await pumpWizard(tester, client);
    await driveStep1(tester, client);
    await driveStep2AndSkipKyc(tester, client);

    await http.runWithClient(
      () async {
        await tester.enterText(fieldByHint('Enter village'), 'Dindori');
        await tester.ensureVisible(find.text('✓ Complete Registration →'));
        await tester.tap(find.text('✓ Complete Registration →'));
        // The 401-retry → 409-onboard → clearAll → navigate → post-frame
        // snackbar chain spans several frames.
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }

        // Fallback onboard was attempted and conflicted…
        expect(log.where((r) => r == 'POST /v1/auth/onboard'), isNotEmpty);
        // …and the user is guided to Login instead of the raw 409 text.
        expect(
            find.text(
                'This number is already registered — please log in with your MPIN.'),
            findsOneWidget);
        expect(find.byType(LoginScreen), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      },
      () => client,
    );
  });

  testWidgets(
      'OTP verify for an already-registered number (isNewUser=false) routes to Login at step 1',
      (tester) async {
    final log = <String>[];
    final client = wizardMock(
      requestLog: log,
      verifyPayload: const {
        'accessToken': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
        'refreshToken': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig',
        'isNewUser': false,
        'user': {
          'id': 'u_old',
          'name': 'Old User',
          'phone': '9998887776',
          'registrationStatus': 'completed',
          'linkedProfiles': ['farmer'],
        },
      },
    );
    await pumpWizard(tester, client);
    await driveStep1(tester, client, () async {
      // Never reaches the MPIN step; guided to Login immediately.
      expect(find.text('Set a Secure 4-Digit MPIN'), findsNothing);
      expect(
          find.text(
              'This number is already registered — please log in with your MPIN.'),
          findsWidgets);
      expect(find.byType(LoginScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    // No registration calls at all.
    expect(log.where((r) => r.contains('/v1/auth/registration/')), isEmpty);
    expect(log.where((r) => r.contains('/v1/auth/onboard')), isEmpty);
  });

  testWidgets(
      'mid-registration number (isNewUser=false, pendingProfile) RESUMES the wizard instead of Login',
      (tester) async {
    final log = <String>[];
    final client = wizardMock(
      requestLog: log,
      verifyPayload: const {
        'accessToken': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
        'refreshToken': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig',
        'isNewUser': false,
        'user': {
          'id': 'u_stuck',
          'name': '',
          'phone': '9998887776',
          'registrationStatus': 'pendingProfile',
          'linkedProfiles': ['farmer'],
        },
      },
    );
    await pumpWizard(tester, client);
    await driveStep1(tester, client, () async {
      // Resumes into the wizard — NOT routed to Login (such accounts may
      // have no MPIN yet; login would fail with MPIN_NOT_SET).
      expect(find.text('Set a Secure 4-Digit MPIN'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });
    await driveStep2AndSkipKyc(tester, client);

    await http.runWithClient(
      () async {
        await tester.enterText(fieldByHint('Enter village'), 'Dindori');
        await tester.ensureVisible(find.text('✓ Complete Registration →'));
        await tester.tap(find.text('✓ Complete Registration →'));
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        // Profile (re)submitted with the new MPIN; onboard never called.
        expect(
            log.where((r) => r == 'POST /v1/auth/registration/profile'),
            isNotEmpty);
        expect(log.where((r) => r.contains('/v1/auth/onboard')), isEmpty);
        expect(find.text('Registration successful! Please login with your MPIN.'),
            findsOneWidget);
        expect(find.byType(LoginScreen), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      },
      () => client,
    );
  });
}
