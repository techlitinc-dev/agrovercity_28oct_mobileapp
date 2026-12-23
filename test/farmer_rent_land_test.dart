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

  const myRequest = {
    'id': 'req1',
    'listingVillage': 'Dindori',
    'listingAreaAcres': 3.0,
    'status': 'contacted',
    'landlordName': 'Tushar Landlord',
    'chatRoomId': 'room-req1',
    'landlordContact': {'phone': '+919876543210'},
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

  MockClient farmerMock() {
    return MockClient((request) async {
      switch (request.url.path) {
        case '/v1/land/listings':
          return jsonRes({'data': const [listing]});
        case '/v1/land/lease-requests/mine':
          return jsonRes({'data': const [myRequest]});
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

  testWidgets('outer segmented tabs render all three sections with counts',
      (tester) async {
    await pumpPage(tester, const RentLandPage(lang: 'en'), farmerMock(), () async {
      expect(find.text('Find Farm Land'), findsOneWidget);
      expect(find.text('My Land Requests (1)'), findsOneWidget);
      expect(find.text('From Landlords (2)'), findsOneWidget);
    });
  });

  testWidgets('My Land Requests filter grid: five equal pills + Create Request, all 36px',
      (tester) async {
    await pumpPage(tester, const RentLandPage(lang: 'en'), farmerMock(), () async {
      await tester.tap(find.text('My Land Requests (1)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (final label in ['All', 'Pending', 'Contacted', 'Deal Completed', 'Declined / Withdrawn']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Create Request'), findsOneWidget);
      // geometry: every filter cell uses the same 36 px height
      final cells = tester.widgetList<AnimatedContainer>(
          find.byWidgetPredicate((w) => w is AnimatedContainer && w.constraints?.minHeight == 36));
      expect(cells.length, 5);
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

  testWidgets('contacted lease request card exposes the landlord chat thread',
      (tester) async {
    await pumpPage(tester, const RentLandPage(lang: 'en'), farmerMock(), () async {
      await tester.tap(find.text('My Land Requests (1)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('3 acres · Dindori'), findsOneWidget);
      // the contacted request surfaces contact actions incl. the chat icon
      final chatIcon = find.byWidgetPredicate(
          (w) => w is Icon && w.icon == Icons.forum_outlined);
      expect(chatIcon, findsOneWidget);
      await tester.tap(chatIcon);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(ChatThreadPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
