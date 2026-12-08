import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_landing_screen.dart';
import 'package:agrovercity_mobile/screens/equipment/equipment_owner_landing_screen.dart';
import 'package:agrovercity_mobile/screens/farmer_landing_screen.dart';
import 'package:agrovercity_mobile/screens/landlord/landlord_landing_screen.dart';
import 'package:agrovercity_mobile/screens/transporter/transporter_landing_screen.dart';
import 'package:agrovercity_mobile/screens/vyapari/vyapari_landing_screen.dart';
import 'package:agrovercity_mobile/screens/woman_hub/woman_hub_landing_screen.dart';

/// Equipment Owner home parity: switching to the Equipment Owner persona
/// from ANY dedicated persona landing must close the switcher sheet and
/// land on the farmer-layout EquipmentOwnerLandingScreen with its full
/// chrome (All Services grid · context card · AI Bot · All Tools).
void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  MockClient switchMock(String currentPersona) => MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/v1/users/me/profiles') {
          return jsonResp({
            'linkedProfiles': ['farmer', currentPersona, 'equipmentOwner'],
            'activeProfile': currentPersona,
          }, 200);
        }
        if (req.method == 'POST' &&
            req.url.path == '/v1/users/me/profiles/equipmentOwner/activate') {
          return jsonResp({
            'activeProfile': 'equipmentOwner',
            'user': {
              'id': 'u1',
              'name': 'Dev User',
              'phone': '+919999999999',
              'activeProfile': 'equipmentOwner',
              'linkedProfiles': ['farmer', 'equipmentOwner'],
            },
          }, 200);
        }
        if (req.url.path == '/v1/equipment/owner/dashboard') {
          return jsonResp({
            'machines': {'count': 1, 'todayUtilizationPct': 50.0},
            'pendingApprovals': 0,
            'weeklyIncomePaisa': 0,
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
        'linkedProfiles': ['farmer', currentPersona, 'equipmentOwner'],
      }),
    });
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: landing));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Switch Persona'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Equipment owner').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
    }, () => switchMock(currentPersona));
  }

  UserModel userFor(String active) => UserModel(
        id: 'u1',
        phone: '+919999999999',
        name: 'Dev User',
        activeProfile: active,
        linkedProfiles: ['farmer', active, 'equipmentOwner'],
      );

  void expectEquipmentHome(WidgetTester tester) {
    expect(find.text('Profile Switcher'), findsNothing); // sheet closed
    expect(find.byType(EquipmentOwnerLandingScreen), findsOneWidget);
    expect(find.text('All Services'), findsOneWidget);
    expect(find.text('My Equipment Desk'), findsOneWidget);
    expect(find.text('AI Bot'), findsOneWidget);
    expect(find.text('All Tools'), findsWidgets);
  }

  testWidgets('from Farmer home → Equipment Owner home', (tester) async {
    await pumpAndSwitch(tester, FarmerLandingScreen(user: userFor('farmer')), 'farmer');
    expectEquipmentHome(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('from Woman Hub home → Equipment Owner home', (tester) async {
    await pumpAndSwitch(tester, WomanHubLandingScreen(user: userFor('womenShg')), 'womenShg');
    expectEquipmentHome(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('from AMS home → Equipment Owner home', (tester) async {
    await pumpAndSwitch(
        tester, AmsLandingScreen(user: userFor('agriMarketSeller')), 'agriMarketSeller');
    expectEquipmentHome(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('from Landlord home → Equipment Owner home', (tester) async {
    await pumpAndSwitch(tester, LandlordLandingScreen(user: userFor('landlord')), 'landlord');
    expectEquipmentHome(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('from Transporter home → Equipment Owner home', (tester) async {
    await pumpAndSwitch(tester, TransporterLandingScreen(user: userFor('transporter')), 'transporter');
    expectEquipmentHome(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('from Vyapari home → Equipment Owner home', (tester) async {
    await pumpAndSwitch(tester, VyapariLandingScreen(user: userFor('seller')), 'seller');
    expectEquipmentHome(tester);
    await tester.pumpWidget(const SizedBox());
  });
}
