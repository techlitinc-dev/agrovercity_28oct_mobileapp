import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/onboarding/permission_onboarding_screen.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// First-launch permission onboarding — shown once per install before any
/// destination. The permission_handler platform channel is mocked (Linux test
/// host has no OS permission service): camera+mic granted, location not
/// requested, photos permanently denied — exercising every status chip.
void main() {
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');

  // permission_handler PermissionConstants indexes.
  const camera = 1;
  const locationWhenInUse = 5;
  const microphone = 7;
  const photos = 9;

  // PermissionStatus codes: denied=0 granted=1 restricted=2 limited=3
  // permanentlyDenied=4 provisional=5
  void mockPlatform({
    int cameraStatus = 1,
    int photosStatus = 4,
    int locationStatus = 0,
    int micStatus = 1,
  }) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'checkPermissionStatus':
          switch (call.arguments as int) {
            case camera:
              return cameraStatus;
            case photos:
              return photosStatus;
            case locationWhenInUse:
              return locationStatus;
            case microphone:
              return micStatus;
            default:
              return 0;
          }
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

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: PermissionOnboardingScreen(
        lang: 'en',
        next: const Scaffold(body: Text('DESTINATION_REACHED')),
      ),
    ));
    await tester.pump();
  }

  testWidgets('shows all four permissions with purposes and status chips',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    mockPlatform();
    await pumpScreen(tester);

    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Photos & Files'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Microphone'), findsOneWidget);
    expect(find.text('AI Crop Scanner, AI Crop Doctor, KYC & document captures'),
        findsOneWidget);
    expect(find.text('Granted'), findsNWidgets(2)); // camera + microphone
    expect(find.text('Not requested'), findsOneWidget); // location
    expect(find.text('Blocked'), findsOneWidget); // photos (permanently denied)
    // Blocked row offers the settings fix action.
    expect(find.text('Fix in settings'), findsOneWidget);
  });

  testWidgets('"Allow all" requests every permission and refreshes chips to Granted',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    mockPlatform();
    await pumpScreen(tester);

    await tester.tap(find.text('Allow all'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Granted'), findsNWidgets(4));
  });

  testWidgets('Continue marks onboarding done and forwards to the destination',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    mockPlatform();
    await pumpScreen(tester);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('DESTINATION_REACHED'), findsOneWidget);
    expect(await StorageService.hasPermissionsOnboarding(), isTrue);
  });
}
