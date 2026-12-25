import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/my_connections_page.dart';

/// All Connections (2026-12-24 user requirement): the farmer's My
/// Connections opens on a cross-persona "All connections" tab fed by
/// GET /v1/chat/rooms — every counterparty badged by persona — followed by
/// the Trade leads and Farm land silos. Same widget is used by the vyapari
/// page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LWZhcm1lciIsInR5cGUiOiJhY2Nlc3MiLCJleHAiOjQwMDAwMDAwMDAsImlhdCI6MTcwMDAwMDAwMH0.testsig',
    });
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await act?.call();
    }, () => mock ?? MockClient((req) async => jsonRes({'data': []})));
  }

  testWidgets('All connections tab lists every chat counterparty badged by persona',
      (tester) async {
    final mock = MockClient((req) async {
      switch (req.url.path) {
        case '/v1/chat/rooms':
          return jsonRes({
            'data': [
              {
                'id': 'room-t1',
                'counterpartyName': 'Suresh Transporter',
                'counterpartyPersona': 'transporter',
                'lastMessageText': 'Truck reaches by 6 pm',
                'unreadCount': 2,
                'lastMessageAt': '2026-12-24T09:00:00+00:00',
              },
              {
                'id': 'room-l1',
                'counterpartyName': 'Malik Landlord',
                'counterpartyPersona': 'farmLandlord',
                'lastMessageText': '2 acres available',
                'unreadCount': 0,
                'lastMessageAt': '2026-12-23T09:00:00+00:00',
              },
            ],
          });
        case '/v1/users/me':
          return jsonRes({
            'id': 'fm1', 'name': 'Ram Kisan', 'kycStatus': 'verified',
            'activeProfile': 'farmer', 'linkedProfiles': ['farmer'],
          });
        default:
          return jsonRes({'data': []});
      }
    });
    await pumpPage(tester, const MyConnectionsPage(lang: 'en'), mock: mock, act: () async {
      // Three LARGE tab blocks, full text.
      expect(find.text('All connections (2)'), findsOneWidget);
      expect(find.text('Trade leads (0)'), findsOneWidget);
      expect(find.text('Farm land'), findsOneWidget);
      // Cross-persona rows with persona badges and last messages.
      expect(find.text('Suresh Transporter'), findsOneWidget);
      expect(find.text('Malik Landlord'), findsOneWidget);
      expect(find.text('Transporter'), findsOneWidget);
      expect(find.text('Landlord'), findsOneWidget);
      expect(find.text('Truck reaches by 6 pm'), findsOneWidget);
      expect(find.text('2 acres available'), findsOneWidget);
      expect(find.text('2'), findsWidgets); // unread badge
      // The Trade leads silo is one tap away.
      await tester.tap(find.text('Trade leads (0)'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('No trade connections yet'), findsOneWidget);
    });
  });

  // 2026-12-25 fixes: real chat opening, Accepted/Declined chips, error +
  // Retry, and land-room merge into All Connections.

  Map<String, dynamic> landRequirementFixture() => {
        'id': 'lrq1',
        'areaAcres': 2,
        'district': 'Pune',
        'durationMonths': 12,
        'responses': [
          {
            'id': 'resp1',
            'landlordName': 'Malik Landlord',
            'landlordVerified': true,
            'chatRoomId': 'dm_land1',
            'message': '2 acres ready near the canal',
          }
        ],
      };

  http.Response serverError() => http.Response.bytes(
      utf8.encode(jsonEncode({'error': {'code': 'X', 'message': 'boom'}})), 500,
      headers: {'content-type': 'application/json; charset=utf-8'});

  testWidgets('Farm land tab shows the accepted request with an Accepted chip and Chat opens the thread',
      (tester) async {
    final mock = MockClient((req) async {
      switch (req.url.path) {
        case '/v1/land/requirements/mine':
          return jsonRes({'data': [landRequirementFixture()]});
        case '/v1/chat/rooms/dm_land1/messages':
          // The landlord's Accept & Connect decision arrives as a hidden
          // token message — the page scans it into an Accepted chip.
          return jsonRes({
            'data': [
              {'text': 'agro:decision|ACCEPTED', 'senderId': 'user_landlord'}
            ]
          });
        case '/v1/users/me':
          return jsonRes({'id': 'fm1', 'kycStatus': 'verified', 'activeProfile': 'farmer'});
        default:
          return jsonRes({'data': []});
      }
    });
    await pumpPage(tester, const MyConnectionsPage(lang: 'en'), mock: mock, act: () async {
      await tester.pump(const Duration(milliseconds: 800)); // decision token scan
      await tester.tap(find.text('Farm land'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Malik Landlord'), findsOneWidget);
      expect(find.text('Accepted'), findsOneWidget);
      expect(find.text('Responded to your request'), findsNothing);
      // Chat opens the shared thread page (was a "coming soon" stub toast);
      // the room's decision token renders as the banner inside the thread.
      await tester.tap(find.text('Chat'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Connection accepted'), findsOneWidget);
    });
  });

  testWidgets('All connections tab merges a land room missing from the rooms feed', (tester) async {
    final mock = MockClient((req) async {
      switch (req.url.path) {
        case '/v1/chat/rooms':
          return jsonRes({
            'data': [
              {
                'id': 'room-t1',
                'counterpartyName': 'Suresh Transporter',
                'counterpartyPersona': 'transporter',
                'lastMessageText': 'Truck reaches by 6 pm',
              }
            ]
          });
        case '/v1/land/requirements/mine':
          return jsonRes({'data': [landRequirementFixture()]});
        case '/v1/users/me':
          return jsonRes({'id': 'fm1', 'kycStatus': 'verified', 'activeProfile': 'farmer'});
        default:
          return jsonRes({'data': []});
      }
    });
    await pumpPage(tester, const MyConnectionsPage(lang: 'en'), mock: mock, act: () async {
      // Both the transporter room AND the landlord land connection show
      // even though /v1/chat/rooms only returned the transporter.
      expect(find.text('Suresh Transporter'), findsOneWidget);
      expect(find.text('Malik Landlord'), findsOneWidget);
      expect(find.text('Landlord'), findsOneWidget);
    });
  });

  testWidgets('Land room present in the rooms feed is not duplicated', (tester) async {
    final mock = MockClient((req) async {
      switch (req.url.path) {
        case '/v1/chat/rooms':
          return jsonRes({
            'data': [
              {
                'id': 'dm_land1',
                'counterpartyName': 'Malik Landlord',
                'counterpartyPersona': 'farmLandlord',
                'lastMessageText': '2 acres available',
              }
            ]
          });
        case '/v1/land/requirements/mine':
          return jsonRes({'data': [landRequirementFixture()]});
        case '/v1/users/me':
          return jsonRes({'id': 'fm1', 'kycStatus': 'verified', 'activeProfile': 'farmer'});
        default:
          return jsonRes({'data': []});
      }
    });
    await pumpPage(tester, const MyConnectionsPage(lang: 'en'), mock: mock, act: () async {
      expect(find.text('Malik Landlord'), findsOneWidget);
    });
  });

  testWidgets('Farm land tab shows an empty state when there are no land connections',
      (tester) async {
    await pumpPage(tester, const MyConnectionsPage(lang: 'en'), act: () async {
      await tester.tap(find.text('Farm land'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('No farm-land connections yet.'), findsOneWidget);
    });
  });

  testWidgets('Farm land tab surfaces fetch failures with Retry instead of a blank tab',
      (tester) async {
    var mineCalls = 0;
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/land/requirements/mine') {
        mineCalls++;
        return mineCalls == 1 ? serverError() : jsonRes({'data': [landRequirementFixture()]});
      }
      if (req.url.path == '/v1/users/me') {
        return jsonRes({'id': 'fm1', 'kycStatus': 'verified', 'activeProfile': 'farmer'});
      }
      return jsonRes({'data': []});
    });
    await pumpPage(tester, const MyConnectionsPage(lang: 'en'), mock: mock, act: () async {
      await tester.tap(find.text('Farm land'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Could not load your land connections'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('Malik Landlord'), findsOneWidget);
    });
  });
}
