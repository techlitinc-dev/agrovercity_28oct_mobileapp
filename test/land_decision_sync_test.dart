import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';
import 'package:agrovercity_mobile/screens/farmer/rent_land_page.dart';
import 'package:agrovercity_mobile/screens/landlord/requirement_requests_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';
import 'package:agrovercity_mobile/utils/land_decisions.dart';

/// Land requirement accept/decline sync (docs/02 + docs/05, 2026-12-24):
/// the decision has NO server endpoint, so both apps pass it through the
/// requirement's 1:1 chat room as a hidden `agro:decision|…` token message.
/// - Landlord Accept & Connect creates the room (via Respond) when missing,
///   posts the token and opens the chat.
/// - Farmer Accept / Decline posts the token into the response's room.
/// - Both sides scan room messages on load and merge the latest token into
///   the local LandDecisions cache → the chip shows on BOTH devices.
/// - ChatThreadPage renders a token as a Connection accepted/declined
///   banner instead of a raw bubble.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  Future<void> seedSession(String persona) async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken:
            'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
        refreshToken:
            'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');
    await StorageService.saveUser(UserModel(
      id: 'u1',
      name: 'Test User',
      phone: '9876500001',
      activeProfile: persona,
      linkedProfiles: [persona],
    ));
  }

  Future<void> pumpPage(WidgetTester tester, Widget page, MockClient client,
      [Future<void> Function()? body]) async {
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
        'message': '2 acres available near Dindori from January.',
        'chatRoomId': 'room-rsp1',
        'createdAt': '2026-12-20T10:00:00+00:00',
      },
    ],
  };

  group('LandDecisions token helpers', () {
    test('token / parseToken round-trip', () {
      expect(LandDecisions.token('accepted'), 'agro:decision|ACCEPTED');
      expect(LandDecisions.token('declined'), 'agro:decision|DECLINED');
      expect(LandDecisions.parseToken('agro:decision|ACCEPTED'), 'accepted');
      expect(LandDecisions.parseToken('agro:decision|DECLINED'), 'declined');
      expect(LandDecisions.parseToken('hello landlord'), isNull);
      expect(LandDecisions.parseToken(null), isNull);
    });

    test('latestDecisionFromMessages picks the newest token', () {
      final msgs = [
        {'text': 'hi, plot available'},
        {'text': 'agro:decision|ACCEPTED'},
        {'text': 'great, see you Friday'},
        {'text': 'agro:decision|DECLINED'},
      ];
      expect(LandDecisions.latestDecisionFromMessages(msgs), 'declined');
      expect(LandDecisions.latestDecisionFromMessages(const [
        {'text': 'plain chat only'},
      ]), isNull);
    });
  });

  group('Farmer — landlord decision arrives via room token', () {
    testWidgets('token in room messages marks the response ACCEPTED (chip + cache)',
        (tester) async {
      await seedSession('farmer');
      final client = MockClient((request) async {
        switch (request.url.path) {
          case '/v1/land/requirements/mine':
            return jsonRes({'data': const [myRequirement]});
          case '/v1/chat/rooms/room-rsp1/messages':
            return jsonRes({
              'data': const [
                {'text': '2 acres available near Dindori from January.'},
                {'text': 'agro:decision|ACCEPTED'},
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
      await pumpPage(tester, const RentLandPage(lang: 'en'), client, () async {
        // Open My Land Requests and filter by Accepted — the landlord's
        // decision (sent from the other device) must group the card here.
        await tester.tap(find.text('My Land Requests (1)'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text('Accepted'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.textContaining('2.5 acres'), findsWidgets);
        final prefs = await SharedPreferences.getInstance();
        final decisions = jsonDecode(prefs.getString('land_decisions')!) as Map;
        expect(decisions['resp_resp1'], 'accepted');
      });
    });

    testWidgets('farmer Accept posts the token into the response room', (tester) async {
      await seedSession('farmer');
      final sent = <String>[];
      final client = MockClient((request) async {
        if (request.url.path == '/v1/chat/rooms/room-rsp1/messages' &&
            request.method == 'POST') {
          sent.add(request.body);
          return jsonRes({'data': {}});
        }
        switch (request.url.path) {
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
      await pumpPage(tester, const RentLandPage(lang: 'en'), client, () async {
        // From Landlords tab → Accept on Suresh Malik's response.
        await tester.tap(find.text('From Landlords (1)'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Accept').first);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Accept').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(sent, hasLength(1));
        expect(jsonDecode(sent.single)['text'], 'agro:decision|ACCEPTED');
        final prefs = await SharedPreferences.getInstance();
        final decisions = jsonDecode(prefs.getString('land_decisions')!) as Map;
        expect(decisions['resp_resp1'], 'accepted');
        expect(find.text('ACCEPTED'), findsOneWidget);
      });
    });
  });

  group('Landlord — Accept & Connect is server-backed', () {
    const requirement = {
      'id': 'rqm1',
      'areaAcres': 2.5,
      'district': 'Nashik',
      'village': 'Dindori',
      'crop': 'cotton',
      'notes': '2.5 acres wanted',
      'status': 'open',
      'farmerName': 'Ravi Kisan',
      'createdAt': '2026-12-20T10:00:00+00:00',
    };

    testWidgets('Accept & Connect responds (creates room), posts token, opens chat',
        (tester) async {
      await seedSession('farmLandlord');
      final log = <String>[];
      final client = MockClient((request) async {
        if (request.url.path == '/v1/land/requirements/rqm1/respond' &&
            request.method == 'POST') {
          log.add('respond:${request.body}');
          return jsonRes({
            'response': {'id': 'resp9', 'chatRoomId': 'room-new'},
            'chatRoomId': 'room-new',
          }, 201);
        }
        if (request.url.path == '/v1/chat/rooms/room-new/messages' &&
            request.method == 'POST') {
          log.add('token:${request.body}');
          return jsonRes({'data': {}});
        }
        switch (request.url.path) {
          case '/v1/land/requirements/browse':
            return jsonRes({'data': const [requirement]});
          case '/v1/land/requirements/responded':
            return jsonRes({'data': const []});
          default:
            return jsonRes({'data': []});
        }
      });
      await pumpPage(
          tester, const RequirementRequestsPage(lang: 'en'), client, () async {
        await tester.tap(find.widgetWithText(ElevatedButton, 'Accept & Connect'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        // Room created via Respond with terms accepted…
        expect(log.any((l) => l.startsWith('respond:') &&
            jsonDecode(l.substring(8))['termsAccepted'] == true), isTrue);
        // …the decision token posted into the new room…
        expect(log.any((l) => l == 'token:{"text":"agro:decision|ACCEPTED"}'),
            isTrue);
        // …and the negotiation chat opened straight away.
        expect(find.byType(ChatThreadPage), findsOneWidget);
        Navigator.of(tester.element(find.byType(ChatThreadPage))).pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('ACCEPTED'), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        final decisions = jsonDecode(prefs.getString('land_decisions')!) as Map;
        expect(decisions['req_rqm1'], 'accepted');
      });
    });
  });

  group('ChatThreadPage decision banner', () {
    testWidgets('token message renders a banner; raw token never shown',
        (tester) async {
      await seedSession('farmer');
      final client = MockClient((request) async {
        if (request.url.path == '/v1/chat/rooms/room-x/messages' &&
            request.method == 'GET') {
          return jsonRes({
            'data': const [
              {'text': 'agro:decision|ACCEPTED', 'senderName': 'Suresh Malik'},
              {'text': 'When can you visit the plot?', 'senderName': 'Suresh Malik'},
            ],
          });
        }
        return jsonRes({'data': []});
      });
      await pumpPage(
        tester,
        const ChatThreadPage(
            roomId: 'room-x', title: 'Suresh Malik', lang: 'en',
            accent: Color(0xFF059669)),
        client,
        () async {
          expect(find.text('Connection accepted'), findsOneWidget);
          expect(find.textContaining('agro:decision'), findsNothing);
          expect(find.text('When can you visit the plot?'), findsOneWidget);
        },
      );
    });
  });
}
