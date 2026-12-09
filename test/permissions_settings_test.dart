import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agrovercity_mobile/screens/settings/permissions_settings_page.dart';

/// Permissions & Privacy page — the in-app equivalent of Android/iOS "App
/// permissions" and the browser "Site permissions" panel. The
/// permission_handler platform channel is mocked here (Linux test host has
/// no OS permission service): camera+mic granted, location not requested,
/// photos permanently denied — exercising every status chip + action.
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

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: PermissionsSettingsPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('rows render with status chips for every permission', (tester) async {
    mockPlatform();
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    await pumpPage(tester);

    for (final title in ['Camera', 'Photos & Files', 'Location', 'Microphone']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('Granted'), findsNWidgets(2)); // camera + microphone
    expect(find.text('Not requested'), findsOneWidget); // location
    expect(find.text('Blocked'), findsOneWidget); // photos (permanently denied)
    // Purposes mapped to real app features.
    expect(find.textContaining('AI Crop Scanner'), findsOneWidget);
    expect(find.textContaining('Document vault'), findsOneWidget);
    expect(find.textContaining('mandi rates'), findsOneWidget);
    expect(find.textContaining('Voice search'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Allow requests the permission and refreshes the chip', (tester) async {
    mockPlatform(locationStatus: 0);
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    await pumpPage(tester);
    expect(find.text('Not requested'), findsOneWidget);

    await tester.tap(find.text('Allow'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Granted'), findsNWidgets(3)); // location joined
    expect(find.text('Not requested'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Blocked rows offer "Fix in settings" + device settings row', (tester) async {
    mockPlatform();
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    await pumpPage(tester);
    expect(find.text('Fix in settings'), findsOneWidget);
    expect(find.text('Open device app settings'), findsOneWidget);
    expect(find.textContaining('device settings'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}
