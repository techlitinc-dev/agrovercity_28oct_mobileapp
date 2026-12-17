import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/home_screen.dart';
import 'package:agrovercity_mobile/screens/vyapari/vyapari_landing_screen.dart';

/// Vyapari landing (docs/07) — the farmer-layout persona home with the
/// 6 canonical surfaces (mainfeatures.md §3.4), the live context card
/// (dashboard commission + trust tier) and the sculpted bottom nav.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> dashboardPayload() => {
        'activeDeals': 3,
        'newLeads': 5,
        'dealsNeedingEvidence': 1,
        'commission': {'earnedPaisa': 125000, 'pendingPaisa': 40000, 'paidPaisa': 85000},
        'network': {'farmers': 12, 'buyers': 4},
        'offersAwaiting': {'count': 0, 'data': []},
      };

  MockClient mockClient() => MockClient((req) async {
        switch (req.url.path) {
          case '/v1/broker/dashboard':
            return jsonResp(dashboardPayload(), 200);
          case '/v1/broker/trust-tier':
            return jsonResp({'caseStatus': 'missing', 'slaHours': 72, 'proven': false}, 200);
          case '/v1/market/lots/browse':
          case '/v1/market/lots':
            // Find Produce feed (+ the own-open-lots merge) — empty board.
            return jsonResp({'data': [], 'total': 0}, 200);
          default:
            return jsonResp({'error': {'code': 'X'}}, 500);
        }
      });

  Future<void> pumpLanding(WidgetTester tester, {Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
    final user = UserModel(
      id: 'u1',
      phone: '+919999999999',
      name: 'Dev Vyapari',
      activeProfile: 'seller',
      linkedProfiles: const ['farmer', 'seller'],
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

  testWidgets('HomeScreen routes seller to VyapariLandingScreen', (tester) async {
    await pumpLanding(tester);
    expect(find.byType(VyapariLandingScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('farmer-layout chrome: header, All Services, bottom nav', (tester) async {
    await pumpLanding(tester);
    expect(find.text('Agrovercity'), findsOneWidget);
    expect(find.text('Live Data ⚡'), findsOneWidget);
    expect(find.text('All Services'), findsOneWidget);
    expect(find.text('Switch Persona'), findsOneWidget);
    expect(find.text('AI Bot'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('All Services grid lists the 5 canonical surfaces (no Profile & Verification)', (tester) async {
    await pumpLanding(tester);
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.textContaining('Produce'), findsWidgets);
    expect(find.textContaining('Requirement'), findsWidgets);
    expect(find.textContaining('Connections'), findsWidgets);
    expect(find.textContaining('Mandi'), findsWidgets);
    // Profile & Verification was removed from the web "Vyapari Trade" menu
    // and from the app home grid (2026-12-10).
    expect(find.textContaining('Verification'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('live context card shows commission + trust state', (tester) async {
    await pumpLanding(tester);
    expect(find.text('My Vyapari Desk'), findsOneWidget);
    expect(find.text('₹1250'), findsOneWidget); // earned 125000 paisa
    expect(find.text('Unproven'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Find Produce tile opens the lots page', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.textContaining('Produce'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('No Produce Lots Found'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Mandi Prices tile opens the rates page', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.textContaining('Mandi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Vyapari Rates'), findsWidgets);
      expect(find.text('Live Mandi'), findsOneWidget);
      expect(find.text('Compare'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });
}
