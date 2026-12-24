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
}
