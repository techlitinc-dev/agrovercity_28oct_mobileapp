import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/woman_hub/garden_planner_page.dart';
import 'package:agrovercity_mobile/screens/woman_hub/woman_hub_landing_screen.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Woman Hub landing (docs/03): the persona home reuses the Farmer landing
/// layout end-to-end — emerald header, banner carousel, All Services grid of
/// the 4 canonical WH features, live context card, and the sculpted bottom
/// nav (Switch Persona · AI Bot · All Tools).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  UserModel whUser() => UserModel(
        id: 'w1',
        name: 'Sunita',
        phone: '9876543210',
        district: 'Nashik',
        agriCoins: 120,
        activeProfile: 'womenShg',
        linkedProfiles: const ['womenShg', 'farmer'],
      );

  MockClient landingMock() => MockClient((request) async {
        final path = request.url.path;
        if (path == '/v1/women/dashboard') {
          return jsonRes({
            'garden': {'byStage': {}, 'recent': []},
            'businesses': {'count': 3, 'activeCount': 2},
            'enterprise': {'totalMonthlyProfitPaisa': 300000, 'lineCount': 2},
            'customers': {'count': 0},
            'reminders': [],
            'calendar': {'label': 'Margashirsha 16, 1948 Śaka'},
          });
        }
        if (path == '/v1/women/garden-crops') {
          return jsonRes({'items': [], 'calendar': {'label': 'Margashirsha 16, 1948 Śaka'}});
        }
        if (path == '/v1/women/garden-templates') {
          return jsonRes({'data': []});
        }
        return jsonRes({'data': []});
      });

  Future<void> pumpLanding(WidgetTester tester,
      [Future<void> Function()? body]) async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');
    await StorageService.saveUser(whUser());
    await tester.binding.setSurfaceSize(const Size(900, 1900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await http.runWithClient(
      () async {
        await tester.pumpWidget(MaterialApp(
          home: WomanHubLandingScreen(user: whUser()),
        ));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        if (body != null) await body();
        // Unmount so the banner auto-scroll timer is cancelled in dispose.
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
      () => landingMock(),
    );
  }

  testWidgets('renders the farmer-layout home with WH content end-to-end',
      (tester) async {
    await pumpLanding(tester, () async {
      // Header (shared emerald brand header).
      expect(find.text('Agrovercity'), findsOneWidget);
      expect(find.text('Live Data ⚡'), findsOneWidget);
      expect(find.text('EN'), findsOneWidget);

      // All Services section header.
      expect(find.text('All Services'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget);

      // The 4 canonical Woman Hub feature cards (mainfeatures §3.7).
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('My Business &\nManagement'), findsOneWidget);
      expect(find.text('Kitchen Garden\nPlanner'), findsOneWidget);
      expect(find.text('Home Enterprise\nIncome'), findsOneWidget);
      expect(find.text('Live Hub'), findsOneWidget);
      expect(find.text('Khata'), findsOneWidget);
      expect(find.text('5-Stage'), findsOneWidget);
      expect(find.text('P&L'), findsOneWidget);

      // Context card with live /v1/women/dashboard values.
      expect(find.text('My Woman Hub Profile'), findsOneWidget);
      expect(find.text('3 (2 active)'), findsOneWidget);
      expect(find.text('₹3000'), findsOneWidget);
      expect(find.text('120 Coins'), findsOneWidget);
      expect(find.text('Nashik'), findsOneWidget);

      // Bottom nav: Switch Persona · AI Bot · All Tools.
      expect(find.text('Switch Persona'), findsOneWidget);
      expect(find.text('AI Bot'), findsOneWidget);
      expect(find.text('All Tools'), findsOneWidget);
    });
  });

  testWidgets('service card opens the dedicated WH page', (tester) async {
    await pumpLanding(tester, () async {
      await tester.tap(find.text('Kitchen Garden\nPlanner'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(GardenPlannerPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgets('See all sheet lists the 4 WH services', (tester) async {
    await pumpLanding(tester, () async {
      await tester.tap(find.text('See all'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('My Business & Management'), findsOneWidget);
      expect(find.text('Kitchen Garden Planner'), findsOneWidget);
      expect(find.text('Home Enterprise Income'), findsOneWidget);
      expect(find.text('Garden stages, khata & reminders'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgets('All Tools opens the shared ecosystem menu sheet', (tester) async {
    await pumpLanding(tester, () async {
      await tester.tap(find.text('All Tools'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('AGROVERCITY:', findRichText: true),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgets('AI Bot opens the assistant sheet', (tester) async {
    await pumpLanding(tester, () async {
      await tester.tap(find.text('AI Bot'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Agrovercity AI Companion'), findsOneWidget);
      expect(
          find.textContaining('business, kitchen garden, or home enterprise'),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
