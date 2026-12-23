import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/landlord/landlord_landing_screen.dart';
import 'package:agrovercity_mobile/screens/landlord/requirement_requests_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Farm Landlord landing (docs/05): the persona home reuses the Farmer
/// landing layout end-to-end — emerald header, banner carousel, All Services
/// grid of the 5 canonical surfaces, live context card, and the sculpted
/// bottom nav (Switch Persona · AI Bot · All Tools).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  UserModel landlordUser() => UserModel(
        id: 'ld1',
        name: 'Tushar Landlord',
        phone: '9876543210',
        district: 'Nashik',
        agriCoins: 210,
        activeProfile: 'landlord',
        linkedProfiles: const ['landlord', 'farmer'],
      );

  MockClient landingMock() => MockClient((request) async {
        final path = request.url.path;
        if (path == '/v1/land/summary') {
          return jsonRes({
            'acresOwned': 12.5,
            'acresLeased': 8,
            'activeLeases': 2,
            'rentDueThisMonthPaisa': 75000,
            'pendingRequests': 3,
            'expiringLeases': 1,
            'totalListings': 4,
            'plotOccupancy': [],
          });
        }
        if (path == '/v1/land/lease-requests') {
          return jsonRes({'data': []});
        }
        if (path == '/v1/land/requirements/browse') {
          return jsonRes({'data': []});
        }
        return jsonRes({'data': []});
      });

  Future<void> pumpLanding(WidgetTester tester,
      [Future<void> Function()? body]) async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');
    await StorageService.saveUser(landlordUser());
    await tester.binding.setSurfaceSize(const Size(900, 1900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await http.runWithClient(
      () async {
        await tester.pumpWidget(MaterialApp(
          home: LandlordLandingScreen(user: landlordUser()),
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

  testWidgets('renders the farmer-layout home with landlord content end-to-end',
      (tester) async {
    await pumpLanding(tester, () async {
      // Header (shared emerald brand header).
      expect(find.text('Agrovercity'), findsOneWidget);
      expect(find.text('Live Data ⚡'), findsOneWidget);
      expect(find.text('EN'), findsOneWidget);

      // All Services section header.
      expect(find.text('All Services'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget);

      // The 4 canonical Farm Landlord feature cards (mainfeatures §3.2 —
      // Land Verification removed 2026-12-14, matching the web sidebar).
      expect(find.text('Dashboard'), findsOneWidget);
      // 2026-12-22: single-line titles wrap inside the fixed 30 px title box
      expect(find.text('Post Land Request'), findsWidgets);
      expect(find.text('Land\nVerification'), findsNothing);
      expect(find.text('Requirement Requests'), findsOneWidget);
      expect(find.text('My Connections'), findsWidgets);
      // Badges.
      expect(find.text('Live Hub'), findsOneWidget);
      expect(find.text('Listings'), findsOneWidget);
      expect(find.text('7/12'), findsNothing);
      expect(find.text('Inbox'), findsOneWidget);
      expect(find.text('Leads'), findsOneWidget);

      // Context card with live /v1/land/summary values.
      expect(find.text('My Landlord Profile'), findsOneWidget);
      expect(find.text('12.5'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('210 Coins'), findsOneWidget);

      // Bottom nav: Switch Persona · AI Bot · All Tools.
      expect(find.text('Switch Persona'), findsOneWidget);
      expect(find.text('AI Bot'), findsOneWidget);
      expect(find.text('All Tools'), findsOneWidget);
    });
  });

  testWidgets('service card opens the dedicated landlord page', (tester) async {
    await pumpLanding(tester, () async {
      await tester.tap(find.text('Requirement Requests'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(RequirementRequestsPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgets('See all sheet lists the 4 landlord services', (tester) async {
    await pumpLanding(tester, () async {
      await tester.tap(find.text('See all'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Post Land Request'), findsWidgets);
      expect(find.text('Land Verification'), findsNothing);
      expect(find.text('My Connections'), findsWidgets);
      expect(find.text('Land summary, profit & dues'), findsOneWidget);
      expect(find.text('Leads by status, notes & chat'), findsOneWidget);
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
      expect(find.textContaining('land listings, lease requests, or verification'),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
