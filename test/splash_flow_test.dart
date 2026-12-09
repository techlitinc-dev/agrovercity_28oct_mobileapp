import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agrovercity_mobile/main.dart';
import 'package:agrovercity_mobile/screens/home_screen.dart';
import 'package:agrovercity_mobile/screens/onboarding/permission_onboarding_screen.dart';
import 'package:agrovercity_mobile/screens/registration_wizard_screen.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Verifies the session routing contract:
/// splash → Registration (first-time), splash → Login (returning,
/// logged out), splash → persona dashboard (logged in).
/// Tests that assert a destination seed `agrovercity_permissions_onboarding_done`
/// so the first-launch permissions gate (tested separately below) is bypassed.
Future<void> _pumpPastSplash(WidgetTester tester) async {
  await tester.pumpWidget(const AgrovercityApp());
  await tester.pump(const Duration(seconds: 4)); // splash anim + hold
  await tester.pump(const Duration(seconds: 1)); // fade transition
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
  const onboarded = {'agrovercity_permissions_onboarding_done': true};

  void mockPermissionChannel() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'checkPermissionStatus':
          return 0; // denied / not requested
        case 'requestPermissions':
          return <int, int>{
            for (final p in (call.arguments as List).cast<int>()) p: 1,
          };
        case 'openAppSettings':
          return true;
        default:
          return null;
      }
    });
  }

  testWidgets('first-time user lands on Registration tab after splash',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({...onboarded});
    await _pumpPastSplash(tester);
    expect(find.byType(RegistrationWizardScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('returning logged-out user lands on Login tab after splash',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_has_launched': true,
      ...onboarded,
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
      ...onboarded,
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
    SharedPreferences.setMockInitialValues({...onboarded});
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
      ...onboarded,
      'agrovercity_user':
          '{"id":"u1","name":"Test Farmer","phone":"+919999999999","activeProfile":"farmer"}',
    });
    await _pumpPastSplash(tester);
    expect(find.text('Secure Login'), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  group('first-launch permissions onboarding gate', () {
    testWidgets('first launch shows permission onboarding before the destination; '
        'Continue forwards and marks done', (WidgetTester tester) async {
      mockPermissionChannel();
      SharedPreferences.setMockInitialValues({});
      await _pumpPastSplash(tester);
      expect(find.byType(PermissionOnboardingScreen), findsOneWidget);
      // Destination is underneath, not yet visible.
      expect(find.byType(RegistrationWizardScreen), findsNothing);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.byType(RegistrationWizardScreen), findsOneWidget);
      expect(await StorageService.hasPermissionsOnboarding(), isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Skip for now also dismisses permanently', (WidgetTester tester) async {
      mockPermissionChannel();
      SharedPreferences.setMockInitialValues({});
      await _pumpPastSplash(tester);
      expect(find.byType(PermissionOnboardingScreen), findsOneWidget);

      await tester.tap(find.text('Skip for now'));
      await tester.pumpAndSettle();
      expect(find.byType(RegistrationWizardScreen), findsOneWidget);
      expect(await StorageService.hasPermissionsOnboarding(), isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
