import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/home_screen.dart';
import 'package:agrovercity_mobile/screens/transporter/transporter_landing_screen.dart';

/// Transporter landing (docs/06) — the farmer-layout persona home with the
/// 4 canonical surfaces (mainfeatures.md §3.3), the live profile card and
/// the sculpted bottom nav. Phase 1: Dashboard + Vehicles and Drivers are
/// live; Booking Requests + My Connections open the phase-2 sheet.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> profilePayload() => {
        'profile': {
          'businessName': 'Dev transporter लॉजिस्टिक्स',
          'vehicleType': 'Tata Ace',
          'operatingRoutes': ['पिंपलगाव ➔ नासिक APMC'],
        },
        'stats': {'totalVehicles': 2, 'totalTrips': 7, 'rating': 4.8, 'verified': true},
      };

  MockClient mockClient() => MockClient((req) async {
        if (req.url.path == '/v1/transport/profile') {
          return jsonResp(profilePayload(), 200);
        }
        return jsonResp({'error': {'code': 'X'}}, 500);
      });

  Future<void> pumpLanding(WidgetTester tester, {Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
    final user = UserModel(
      id: 'u1',
      phone: '+919999999999',
      name: 'Dev Transporter',
      activeProfile: 'transporter',
      linkedProfiles: const ['farmer', 'transporter'],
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

  testWidgets('HomeScreen routes transporter to TransporterLandingScreen', (tester) async {
    await pumpLanding(tester);
    expect(find.byType(TransporterLandingScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('farmer-layout chrome: header, All Services, banner, bottom nav', (tester) async {
    await pumpLanding(tester);
    expect(find.text('Agrovercity'), findsOneWidget);
    expect(find.text('Live Data ⚡'), findsOneWidget);
    expect(find.text('All Services'), findsOneWidget);
    expect(find.text('See all'), findsOneWidget);
    expect(find.text('Switch Persona'), findsOneWidget);
    expect(find.text('AI Bot'), findsOneWidget);
    expect(find.text('All Tools'), findsWidgets); // grid header + bottom nav
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('All Services grid lists the 4 canonical surfaces', (tester) async {
    await pumpLanding(tester);
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.textContaining('Vehicles'), findsWidgets);
    expect(find.textContaining('Booking'), findsWidgets);
    expect(find.textContaining('Connections'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('live profile card shows /v1/transport/profile stats', (tester) async {
    await pumpLanding(tester);
    expect(find.text('My Transporter Profile'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Dev transporter लॉजिस्टिक्स · Tata Ace'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Booking Requests tile opens the job inbox page', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.textContaining('Booking'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Farmer Booking Requests (0)'), findsOneWidget);
      expect(find.text('Crop'), findsOneWidget);
      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('Reset'), findsOneWidget);
      expect(find.text('Inbox zero'), findsOneWidget);
      expect(find.text('Load Templates'), findsOneWidget);
      expect(find.text('New Template'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('My Connections tile opens the connections page', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.textContaining('Connections'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('From my bookings'), findsOneWidget);
      expect(find.text('Chat rooms'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Dashboard tile opens the cockpit page', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.text('Dashboard'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Load Board (Auction)'), findsOneWidget);
      expect(find.text('Active Trips'), findsOneWidget);
      expect(find.text('Bilty Generator'), findsOneWidget);
      expect(find.text('Trip P&L'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });
}
