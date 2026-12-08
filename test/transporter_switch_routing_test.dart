import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_landing_screen.dart';
import 'package:agrovercity_mobile/screens/farmer_landing_screen.dart';
import 'package:agrovercity_mobile/screens/landlord/landlord_landing_screen.dart';
import 'package:agrovercity_mobile/screens/transporter/transporter_landing_screen.dart';
import 'package:agrovercity_mobile/screens/woman_hub/woman_hub_landing_screen.dart';

/// Regression tests: switching to the Transporter persona from ANY of the
/// dedicated persona landings must land on the farmer-layout
/// TransporterLandingScreen — not the generic PersonaLandingScreen stub.
/// (Gap fix 2026-12-08: the farmer/WH/AMS/landlord switch callbacks had no
/// transporter branch.)
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  Map<String, dynamic> profilesPayload(String current) => {
        'linkedProfiles': ['farmer', current, 'transporter'],
        'activeProfile': current,
        'primaryProfile': current,
        'disabledProfiles': <dynamic>[],
        'personas': <dynamic>[],
      };

  Map<String, dynamic> transporterUser() => {
        'id': 'u1',
        'name': 'Dev Transporter',
        'phone': '+919999999999',
        'activeProfile': 'transporter',
        'linkedProfiles': ['farmer', 'transporter'],
      };

  MockClient switchMock(String currentPersona) => MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/v1/users/me/profiles') {
          return jsonResp(profilesPayload(currentPersona), 200);
        }
        if (req.method == 'POST' &&
            req.url.path == '/v1/users/me/profiles/transporter/activate') {
          return jsonResp({
            'activeProfile': 'transporter',
            'user': transporterUser(),
          }, 200);
        }
        return jsonResp({'error': {'code': 'X'}}, 500);
      });

  Future<void> pumpAndSwitch(WidgetTester tester, Widget landing, String currentPersona) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': fakeAccess,
      'agrovercity_user': jsonEncode({
        'id': 'u1',
        'name': 'Dev User',
        'phone': '+919999999999',
        'activeProfile': currentPersona,
        'linkedProfiles': ['farmer', currentPersona, 'transporter'],
      }),
    });
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: landing));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // Open the persona switcher from the bottom nav.
      await tester.tap(find.text('Switch Persona'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      // Tap the Transporter tile (title has the preserved 'Transpoter' typo).
      await tester.tap(find.textContaining('Transpoter').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }, () => switchMock(currentPersona));
  }

  UserModel userFor(String active) => UserModel(
        id: 'u1',
        phone: '+919999999999',
        name: 'Dev User',
        activeProfile: active,
        linkedProfiles: ['farmer', active, 'transporter'],
      );

  void expectTransporterHome(WidgetTester tester) {
    expect(find.byType(TransporterLandingScreen), findsOneWidget);
    // Farmer-layout chrome of the transporter home.
    expect(find.text('All Services'), findsOneWidget);
    expect(find.text('My Transporter Profile'), findsOneWidget);
    expect(find.text('AI Bot'), findsOneWidget);
    expect(find.text('All Tools'), findsWidgets);
  }

  testWidgets('from Farmer home → switch to Transporter lands on the transporter home',
      (tester) async {
    await pumpAndSwitch(tester, FarmerLandingScreen(user: userFor('farmer')), 'farmer');
    expectTransporterHome(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('from Woman Hub home → switch to Transporter lands on the transporter home',
      (tester) async {
    await pumpAndSwitch(tester, WomanHubLandingScreen(user: userFor('womenShg')), 'womenShg');
    expectTransporterHome(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('from AMS home → switch to Transporter lands on the transporter home',
      (tester) async {
    await pumpAndSwitch(
        tester, AmsLandingScreen(user: userFor('agriMarketSeller')), 'agriMarketSeller');
    expectTransporterHome(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('from Landlord home → switch to Transporter lands on the transporter home',
      (tester) async {
    await pumpAndSwitch(tester, LandlordLandingScreen(user: userFor('landlord')), 'landlord');
    expectTransporterHome(tester);
    await tester.pumpWidget(const SizedBox());
  });
}
