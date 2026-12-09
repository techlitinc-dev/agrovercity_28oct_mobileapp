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
import 'package:agrovercity_mobile/screens/milk_vendor/milk_vendor_landing_screen.dart';
import 'package:agrovercity_mobile/screens/transporter/transporter_landing_screen.dart';
import 'package:agrovercity_mobile/screens/vyapari/vyapari_landing_screen.dart';
import 'package:agrovercity_mobile/screens/woman_hub/woman_hub_landing_screen.dart';

/// Milk Vendor home parity: switching to the Milk Vendor persona from ANY
/// dedicated persona landing must close the switcher sheet and land on the
/// farmer-layout MilkVendorLandingScreen with its full chrome. The activate
/// call goes to the corrected server type /milkSeller (mapping fixed
/// 2026-12-09).
void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  MockClient switchMock(String currentPersona) => MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/v1/users/me/profiles') {
          return jsonResp({
            'linkedProfiles': ['farmer', currentPersona, 'milkVendor'],
            'activeProfile': currentPersona,
          }, 200);
        }
        // Corrected mapping: milkVendor → milkSeller server type.
        if (req.method == 'POST' &&
            req.url.path == '/v1/users/me/profiles/milkSeller/activate') {
          return jsonResp({
            'activeProfile': 'milkSeller',
            'user': {
              'id': 'u1',
              'name': 'Dev User',
              'phone': '+919999999999',
              'activeProfile': 'milkSeller',
              'linkedProfiles': ['farmer', 'milkSeller'],
            },
          }, 200);
        }
        if (req.url.path == '/v1/milk-seller/analytics') {
          return jsonResp({
            'month': '2026-12',
            'clients': {'total': 2, 'active': 2},
            'today': {'expectedDeliveries': 2, 'deliveredCount': 1, 'missedCount': 0, 'liters': 6, 'expectedLiters': 8},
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
        'linkedProfiles': ['farmer', currentPersona, 'milkVendor'],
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
      await tester.tap(find.text('Milk Vendor').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
    }, () => switchMock(currentPersona));
  }

  UserModel userFor(String active) => UserModel(
        id: 'u1',
        phone: '+919999999999',
        name: 'Dev User',
        activeProfile: active,
        linkedProfiles: ['farmer', active, 'milkVendor'],
      );

  void expectMilkHome(WidgetTester tester) {
    expect(find.text('Profile Switcher'), findsNothing); // sheet closed
    expect(find.byType(MilkVendorLandingScreen), findsOneWidget);
    expect(find.text('All Services'), findsOneWidget);
    expect(find.text('My Milk Round'), findsOneWidget);
    expect(find.text('AI Bot'), findsOneWidget);
    expect(find.text('All Tools'), findsWidgets);
  }

  final cases = <(String, Widget Function(UserModel), String)>[
    ('Farmer', (u) => FarmerLandingScreen(user: u), 'farmer'),
    ('Woman Hub', (u) => WomanHubLandingScreen(user: u), 'womenShg'),
    ('AMS', (u) => AmsLandingScreen(user: u), 'agriMarketSeller'),
    ('Landlord', (u) => LandlordLandingScreen(user: u), 'landlord'),
    ('Transporter', (u) => TransporterLandingScreen(user: u), 'transporter'),
    ('Vyapari', (u) => VyapariLandingScreen(user: u), 'seller'),
    ('Equipment Owner', (u) => EquipmentOwnerLandingScreen(user: u), 'equipmentOwner'),
  ];

  for (final (name, build, key) in cases) {
    testWidgets('from $name home → Milk Vendor home', (tester) async {
      await pumpAndSwitch(tester, build(userFor(key)), key);
      expectMilkHome(tester);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
