import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/equipment/equipment_owner_landing_screen.dart';
import 'package:agrovercity_mobile/screens/home_screen.dart';

/// Equipment Owner landing (docs/08) — the farmer-layout persona home with
/// the 5 canonical surfaces (mainfeatures.md §3.5), the live context card
/// (owner dashboard) and the sculpted bottom nav.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> dashboardPayload() => {
        'machines': {'count': 3, 'todayUtilizationPct': 62.0},
        'pendingApprovals': 2,
        'machinesOutNow': {'count': 1, 'data': []},
        'damageClaimsOpen': 1,
        'nextServiceDue': null,
        'weeklyIncomePaisa': 450000,
        'nextPayout': null,
        'maintenanceEntries': 0,
      };

  MockClient mockClient() => MockClient((req) async {
        if (req.url.path == '/v1/equipment/owner/dashboard') {
          return jsonResp(dashboardPayload(), 200);
        }
        // 2026-12-15: list loads surface failures as an error + Retry state,
        // so the mocks must answer list endpoints with an honest empty list.
        if (req.url.path == '/v1/equipment/owner/fleet' || req.url.path == '/v1/equipment') {
          return jsonResp({'data': []}, 200);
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
      name: 'Dev Equipment Owner',
      activeProfile: 'equipmentOwner',
      linkedProfiles: const ['farmer', 'equipmentOwner'],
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

  testWidgets('HomeScreen routes equipmentOwner to EquipmentOwnerLandingScreen', (tester) async {
    await pumpLanding(tester);
    expect(find.byType(EquipmentOwnerLandingScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('farmer-layout chrome + 5 canonical surfaces', (tester) async {
    await pumpLanding(tester);
    expect(find.text('Agrovercity'), findsOneWidget);
    expect(find.text('All Services'), findsOneWidget);
    expect(find.text('Switch Persona'), findsOneWidget);
    expect(find.text('AI Bot'), findsOneWidget);
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.textContaining('Equipment'), findsWidgets);
    expect(find.textContaining('Schedule'), findsWidgets);
    expect(find.textContaining('Booking'), findsWidgets);
    expect(find.textContaining('Progress'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('live context card shows machines, pending, weekly income', (tester) async {
    await pumpLanding(tester);
    expect(find.text('My Equipment Desk'), findsOneWidget);
    expect(find.text('3'), findsWidgets); // machines count
    expect(find.text('₹4500'), findsOneWidget); // weekly 450000 paisa
    expect(find.text('62%'), findsOneWidget); // utilization
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('My Equipment tile opens the fleet page', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.textContaining('Equipment').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('No machines yet'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Booking Request tile opens the requests page', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.textContaining('Booking'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('No pending requests'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Maintenance & TDS tile removed; My Chat tile opens EquipmentChatPage', (tester) async {
    await pumpLanding(tester, act: () async {
      expect(find.textContaining('Maintenance'), findsNothing);
      expect(find.text('Pro'), findsNothing);
      expect(find.text('My\nChat'), findsOneWidget);
      await tester.tap(find.text('My\nChat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('My Chat'), findsOneWidget);
      expect(find.text('Booking chats'), findsOneWidget);
      expect(find.text('All conversations'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });
}
