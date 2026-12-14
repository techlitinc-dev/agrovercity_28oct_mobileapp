import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agrovercity_mobile/main.dart';
import 'package:agrovercity_mobile/screens/home_screen.dart';
import 'package:agrovercity_mobile/screens/registration_wizard_screen.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Verifies the session routing contract:
/// splash → Registration (first-time), splash → Login (returning,
/// logged out), splash → persona dashboard (logged in).
/// (The first-launch permissions onboarding was removed 2026-12-14 —
/// splash now goes straight to the destination; permissions are requested
/// in-context by the OS and managed in Settings → Permissions & Privacy.)
Future<void> _pumpPastSplash(WidgetTester tester) async {
  await tester.pumpWidget(const AgrovercityApp());
  await tester.pump(const Duration(seconds: 4)); // splash anim + hold
  await tester.pump(const Duration(seconds: 1)); // fade transition
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('first-time user goes straight to Registration after splash (no permissions gate)',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(const {});
    await _pumpPastSplash(tester);
    expect(find.byType(RegistrationWizardScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('returning logged-out user lands on Login tab after splash',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_has_launched': true,
    });
    await _pumpPastSplash(tester);
    expect(find.text('Secure Login'), findsOneWidget);
    expect(find.byType(RegistrationWizardScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('logged-in user (user + valid token) lands on selected persona dashboard',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_has_launched': true,
      'agrovercity_user':
          '{"id":"u1","name":"Test Farmer","phone":"+919999999999","activeProfile":"farmer"}',
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiJ9.test',
      'agrovercity_refresh_token': 'eyJhbGciOiJIUzI1NiJ9.refresh',
    });
    await _pumpPastSplash(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RegistrationWizardScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('fresh cold start creates no session (regression: no auth warm-up)',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(const {});
    await tester.pumpWidget(const AgrovercityApp());
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    // Registration tab shown AND no session was silently created
    expect(find.byType(RegistrationWizardScreen), findsOneWidget);
    final token = await StorageService.getAccessToken();
    final user = await StorageService.getUser();
    expect(token, isNull);
    expect(user, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('stale session (user without token) lands on Login tab',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_has_launched': true,
      'agrovercity_user':
          '{"id":"u1","name":"Test Farmer","phone":"+919999999999","activeProfile":"farmer"}',
    });
    await _pumpPastSplash(tester);
    expect(find.text('Secure Login'), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
