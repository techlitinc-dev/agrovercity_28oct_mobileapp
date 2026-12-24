import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';
import 'package:agrovercity_mobile/screens/farmer/rent_land_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Farmer Rent Land (docs/02 — Find Farm Land / My Land Requests /
/// From Landlords): segmented tabs, aligned status filter grid, the
/// "From Landlords" responses feed with real in-app chat.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  Future<void> seedSession() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LWZhcm1lciIsInR5cGUiOiJhY2Nlc3MiLCJleHAiOjQwMDAwMDAwMDAsImlhdCI6MTcwMDAwMDAwMH0.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LWZhcm1lciIsInR5cGUiOiJyZWZyZXNoIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig');
    await StorageService.saveUser(UserModel(
      id: 'fm1',
      name: 'Ram Kisan',
      phone: '9876500001',
      activeProfile: 'farmer',
      linkedProfiles: const ['farmer'],
    ));
  }

  const listing = {
    'id': 'lst1',
    'village': 'Dindori',
    'district': 'Nashik',
    'areaAcres': 3.0,
    'expectedRentRupees': 45000,
    'irrigated': true,
    'landlordName': 'Tushar Landlord',
    'status': 'open',
  };

  const myRequirement = {
    'id': 'rqm1',
    'areaAcres': 2.5,
    'district': 'Nashik',
    'village': 'Dindori',
    'status': 'open',
    'responses': [
      {
        'id': 'resp1',
        'landlordId': 'ld1',
        'landlordName': 'Suresh Malik',
        'landlordVerified': true,
        'message': '2 acres available near Dindori from January.',
        'chatRoomId': 'room-rsp1',
        'createdAt': '2026-12-20T10:00:00+00:00',
      },
      {
        'id': 'resp2',
        'landlordId': 'ld2',
        'landlordName': 'Anita Deshmukh',
        'landlordVerified': false,
        'message': 'Plot available — contact for visit.',
        'chatRoomId': 'room-rsp2',
        'createdAt': '2026-12-21T10:00:00+00:00',
      },
    ],
  };

  MockClient farmerMock(
      {Future<http.Response?> Function(http.Request request)? intercept}) {
    return MockClient((request) async {
      final hit = await intercept?.call(request);
      if (hit != null) return hit;
      switch (request.url.path) {
        case '/v1/land/listings':
          return jsonRes({'data': const [listing]});
        case '/v1/land/lease-requests/mine':
          // 2026-12-23: lease-request feature removed — the app must never
          // call this endpoint anymore.
          return jsonRes({'error': {'code': 'REMOVED', 'message': 'feature removed'}}, 404);
        case '/v1/land/requirements/mine':
          return jsonRes({'data': const [myRequirement]});
        case '/v1/users/me':
          return jsonRes({
            'id': 'fm1', 'name': 'Ram Kisan', 'kycStatus': 'verified',
            'activeProfile': 'farmer', 'linkedProfiles': ['farmer'],
          });
        default:
          return jsonRes({'data': []});
      }
    });
  }

  Future<void> pumpPage(WidgetTester tester, Widget page, MockClient client,
      [Future<void> Function()? body]) async {
    await seedSession();
    await tester.binding.setSurfaceSize(const Size(900, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await http.runWithClient(
      () async {
        await tester.pumpWidget(MaterialApp(home: page));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        if (body != null) await body();
      },
      () => client,
    );
  }

  testWidgets('four LARGE 2×2 tab blocks render all sections with counts; zero lease-request calls',
      (tester) async {
    final paths = <String>[];
    final client = farmerMock(intercept: (request) async {
      paths.add(request.url.path);
      return null;
    });
    await pumpPage(tester, const RentLandPage(lang: 'en'), client, () async {
      // 2026-12-23: 2×2 grid blocks — full labels, selected = solid teal.
      expect(find.text('Find Farm Land'), findsOneWidget);
      expect(find.text('My Land Requests (1)'), findsOneWidget);
      expect(find.text('From Landlords (2)'), findsOneWidget);
      expect(find.text('Chat (2)'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        expect(find.byKey(ValueKey('rentLandTab_$i')), findsOneWidget);
      }
      final firstBlock = tester.widget<AnimatedContainer>(find.descendant(
          of: find.byKey(const ValueKey('rentLandTab_0')),
          matching: find.byType(AnimatedContainer)).first);
      expect((firstBlock.decoration! as BoxDecoration).color, const Color(0xFF059669));
      // lease-request backend fully removed from the app
      expect(paths.where((p) => p.contains('lease-requests')), isEmpty);
    });
  });

  testWidgets('My Land Requests: 46px decision pills + bottom Create Request + Accept/Decline flow',
      (tester) async {
    await pumpPage(tester, const RentLandPage(lang: 'en'), farmerMock(), () async {
      await tester.tap(find.text('My Land Requests (1)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // Decision filter pills (2026-12-23): All / Pending / Accepted / Declined.
      for (final label in ['All', 'Pending', 'Accepted', 'Declined']) {
        expect(find.text(label), findsOneWidget);
      }
      final cells = tester.widgetList<AnimatedContainer>(
          find.byWidgetPredicate((w) => w is AnimatedContainer && w.constraints?.minHeight == 46));
      expect(cells.length, 4);
      // Create Request lives in the fixed bottom bar.
      expect(find.byKey(const ValueKey('landCreateRequestCta')), findsOneWidget);

      // Accept/Decline connection on the landlord response (device-local).
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Accept').first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Accept').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('ACCEPTED'), findsOneWidget);

      // Decision persisted for the next launch.
      final prefs = await SharedPreferences.getInstance();
      final decisions = jsonDecode(prefs.getString('land_decisions')!) as Map;
      expect(decisions['resp_resp1'], 'accepted');

      // Accepted filter keeps the requirement; Declined hides it.
      await tester.tap(find.text('Accepted'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('2.5 acres needed'), findsOneWidget);
      await tester.tap(find.text('Declined'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('2.5 acres needed'), findsNothing);

      // Bottom-bar Create Request still opens the dialog (clear the accept
      // toast first — SnackBars queue and the floating one eats taps).
      ScaffoldMessenger.of(tester.element(find.byType(RentLandPage))).hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('landCreateRequestCta')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Create Land Request'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('Chat tab lists merged land conversations (deduped by room) and opens the thread',
      (tester) async {
    await pumpPage(tester, const RentLandPage(lang: 'en'), farmerMock(), () async {
      await tester.tap(find.text('Chat (2)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Suresh Malik'), findsOneWidget); // response room
      expect(find.text('Anita Deshmukh'), findsOneWidget);
      expect(find.text('My land requirement'), findsNWidgets(2));
      await tester.tap(find.text('Chat').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(ChatThreadPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('From Landlords tab lists every landlord response newest first, chat opens',
      (tester) async {
    await pumpPage(tester, const RentLandPage(lang: 'en'), farmerMock(), () async {
      await tester.tap(find.text('From Landlords (2)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // newest response (Anita, 12-21) renders before older (Suresh, 12-20)
      final anita = find.text('Anita Deshmukh');
      final suresh = find.text('Suresh Malik');
      expect(anita, findsOneWidget);
      expect(suresh, findsOneWidget);
      expect(tester.getTopLeft(anita).dy, lessThan(tester.getTopLeft(suresh).dy));
      expect(find.textContaining('Plot available — contact for visit.'), findsOneWidget);
      expect(find.textContaining('2 acres available near Dindori'), findsOneWidget);

      // two chat buttons (one per response) — tapping opens the real thread
      await tester.tap(find.text('Chat').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(ChatThreadPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });
  });

}
