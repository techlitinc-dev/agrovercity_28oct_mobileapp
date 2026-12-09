import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/home_screen.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_vendor_landing_screen.dart';

/// Milk Vendor landing (docs/09) — the farmer-layout persona home with the
/// 9 canonical surfaces (mainfeatures.md §3.6), the live "My Milk Round"
/// context card and the sculpted bottom nav.
void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> analyticsPayload() => {
        'month': '2026-12',
        'clients': {'total': 6, 'active': 5, 'archived': 0, 'newThisMonth': 1},
        'today': {
          'date': '2026-12-09',
          'expectedDeliveries': 5,
          'deliveredCount': 3,
          'missedCount': 0,
          'liters': 14.5,
          'expectedLiters': 22,
        },
        'monthToDate': {'deliveredDays': 8, 'missedDays': 1, 'liters': 180},
      };

  MockClient mockClient() => MockClient((req) async {
        if (req.url.path == '/v1/milk-seller/analytics') {
          return jsonResp(analyticsPayload(), 200);
        }
        return jsonResp({'error': {'code': 'X'}}, 500);
      });

  Future<void> pumpLanding(WidgetTester tester, {Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': fakeAccess});
    final user = UserModel(
      id: 'u1',
      phone: '+919999999999',
      name: 'Dev Milk Vendor',
      activeProfile: 'milkVendor',
      linkedProfiles: const ['farmer', 'milkVendor'],
    );
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: HomeScreen(user: user)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, mockClient);
  }

  testWidgets('HomeScreen routes milkVendor to MilkVendorLandingScreen', (tester) async {
    await pumpLanding(tester);
    expect(find.byType(MilkVendorLandingScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('farmer-layout chrome + 9 canonical surfaces', (tester) async {
    await pumpLanding(tester);
    expect(find.text('Agrovercity'), findsOneWidget);
    expect(find.text('All Services'), findsOneWidget);
    expect(find.text('Switch Persona'), findsOneWidget);
    expect(find.text('AI Bot'), findsOneWidget);
    for (final t in ['Dashboard', 'Schedule', 'Clients', 'Bills', 'Rates', 'Punch', 'Passbook', 'Billing', 'Analytics']) {
      expect(find.textContaining(t), findsWidgets, reason: t);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('live context card shows round stats', (tester) async {
    await pumpLanding(tester);
    expect(find.text('My Milk Round'), findsOneWidget);
    expect(find.text('14.5/22L'), findsOneWidget);
    expect(find.text('3/5'), findsWidgets);
    expect(find.text('5/6'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Todays Schedule tile opens the run page', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.textContaining('Schedule').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('No clients yet'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Punch Sheet tile opens the punch page', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.textContaining('Punch').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Not delivered'), findsNothing);
      expect(find.textContaining('Punch Sheet'), findsWidgets);
    });
    await tester.pumpWidget(const SizedBox());
  });
}
