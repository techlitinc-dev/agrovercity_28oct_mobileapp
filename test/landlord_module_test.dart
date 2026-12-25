import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/landlord/landlord_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/landlord/my_connections_page.dart';
import 'package:agrovercity_mobile/screens/landlord/post_land_request_page.dart';
import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';
import 'package:agrovercity_mobile/screens/landlord/requirement_requests_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Farm Landlord module (docs/05 — /landlord* parity, mainfeatures.md §3.2):
/// Dashboard, Post Land Request, Requirement Requests,
/// My Connections — rendering + key interactions against mocked /v1/land/*.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  Future<void> seedSession() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');
    await StorageService.saveUser(UserModel(
      id: 'ld1',
      name: 'Tushar Landlord',
      phone: '9876543210',
      activeProfile: 'landlord',
      linkedProfiles: const ['landlord'],
    ));
  }

  const listing = {
    'id': 'lst1',
    'village': 'Dindori',
    'district': 'Nashik',
    'areaAcres': 3.0,
    'expectedRentRupees': 45000,
    'waterSource': 'Borewell',
    'irrigated': true,
    'availableFrom': '2027-01-01',
    'surveyNumber': '312/A',
    'status': 'available',
    'landDocumentsStatus': 'verified',
  };

  MockClient landlordMock({
    Map<String, dynamic>? summary,
    List<Map<String, dynamic>>? listings,
    List<Map<String, dynamic>>? requests,
    List<Map<String, dynamic>>? requirements,
    List<Map<String, dynamic>>? responded,
    Map<String, dynamic>? leads,
    Future<http.Response?> Function(http.Request request)? intercept,
  }) {
    return MockClient((request) async {
      final hit = await intercept?.call(request);
      if (hit != null) return hit;
      final path = request.url.path;
      final q = request.url.query;
      switch (path) {
        case '/v1/land/summary':
          return jsonRes(summary ??
              {
                'acresOwned': 12.5,
                'acresLeased': 8,
                'activeLeases': 2,
                'rentDueThisMonthPaisa': 75000,
                'pendingRequests': 3,
                'expiringLeases': 1,
                'totalListings': 4,
                'plotOccupancy': [],
              });
        case '/v1/land/analytics':
          return jsonRes({'error': {'code': 'PAYMENT_REQUIRED', 'message': 'premium'}}, 402);
        case '/v1/land/rent/dues':
          return jsonRes({'error': {'code': 'FORBIDDEN', 'message': 'no tenancy'}}, 403);
        case '/v1/land/profit-dashboard':
          return jsonRes({
            'income': {'rentCollectedRupees': 90000.0, 'cropShareRupees': 5000.0, 'totalRupees': 95000.0},
            'expensesRupees': 15000.0,
            'netProfitRupees': 80000.0,
            'byLease': [],
            'byMonth': [
              {'month': '2026-11', 'rentRupees': 45000.0, 'shareRupees': 0.0, 'expenseRupees': 5000.0, 'netRupees': 40000.0},
              {'month': '2026-12', 'rentRupees': 45000.0, 'shareRupees': 5000.0, 'expenseRupees': 10000.0, 'netRupees': 40000.0},
            ],
          });
        case '/v1/land/listings/mine':
          return jsonRes({'data': listings ?? [listing]});
        case '/v1/land/lease-requests':
          return jsonRes({'data': requests ?? const []});
        case '/v1/land/requirements/browse':
          return jsonRes({'data': requirements ?? const []});
        case '/v1/land/requirements/responded':
          return jsonRes({'data': responded ?? const []});
        case '/v1/land/leads':
          return jsonRes(leads ??
              {
                'data': [
                  {
                    'id': 'lead1', 'farmerName': 'Ravi Kisan', 'status': 'new',
                    'phone': '9876501234',
                    'listing': {'areaAcres': 3.0, 'village': 'Dindori'},
                    'notes': [
                      {'note': 'Called — wants visit on Friday'}
                    ],
                  }
                ],
                'byStatus': {'new': 1, 'contacted': 0, 'negotiating': 0, 'converted': 0, 'dropped': 0},
              });
        case '/v1/land/price-suggestion':
          if (q.contains('village=Dindori')) {
            return jsonRes({
              'village': 'Dindori', 'areaAcres': 3.0, 'sampleCount': 4,
              'bandMinRupeesPerAcre': 40000, 'bandMaxRupeesPerAcre': 50000,
              'suggestedRentRupees': 45000, 'note': '',
            });
          }
          return jsonRes({
            'village': 'Nowhere', 'areaAcres': 1.0, 'sampleCount': 0,
            'bandMinRupeesPerAcre': null, 'bandMaxRupeesPerAcre': null,
            'suggestedRentRupees': null, 'note': 'not enough leased-listing data for this village yet',
          });
        case '/v1/land-records/search':
          return jsonRes({
            'data': [
              {
                'id': 'rec-312', 'gatNumber': '312', 'village': 'Pimpalgaon Baswant',
                'district': 'Nashik', 'ownerName': 'Tushar Chaudhari',
                'totalAreaHectares': 1.21,
              }
            ]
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

  group('Dashboard', () {
    testWidgets('renders summary tiles + profit card; 402/403 degrade', (tester) async {
      await pumpPage(tester, const LandlordDashboardPage(lang: 'en'),
          landlordMock(), () async {
        expect(find.text('Dashboard'), findsOneWidget);
        expect(find.text('ACRES OWNED'), findsOneWidget);
        expect(find.text('12.5'), findsOneWidget);
        expect(find.text('RENT DUE THIS MONTH'), findsOneWidget);
        expect(find.text('₹750'), findsOneWidget);
        expect(find.text('PENDING REQUESTS'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        // Profit card.
        expect(find.text('PROFIT DASHBOARD'), findsOneWidget);
        expect(find.text('₹95000'), findsOneWidget);
        expect(find.text('₹80000'), findsOneWidget);
        expect(find.text('2026-12'), findsOneWidget);
        // No dues card (403) and no crash (402).
        expect(find.textContaining('Rent dues'), findsNothing);
      });
    });
  });

  group('Post Land Request', () {
    testWidgets('renders listing card with Verified badge', (tester) async {
      await pumpPage(tester, const PostLandRequestPage(lang: 'en'),
          landlordMock(), () async {
        expect(find.text('Post Land Request'), findsOneWidget);
        expect(find.textContaining('3.0 acres · Dindori'), findsOneWidget);
        expect(find.textContaining('₹45000 per acre/year'), findsOneWidget);
        expect(find.text('VERIFIED'), findsOneWidget);
        expect(find.text('Survey 312/A'), findsOneWidget);
        expect(find.text('Edit'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
      });
    });

    testWidgets('Add Land sheet: suggestion fills the rent; List Land posts the payload',
        (tester) async {
      String? createBody;
      final log = <String>[];
      final client = landlordMock(intercept: (request) async {
        log.add('${request.method} ${request.url.path}${request.url.query.isNotEmpty ? '?${request.url.query}' : ''}');
        if (request.method == 'POST' && request.url.path == '/v1/land/listings') {
          createBody = request.body;
          return jsonRes({'id': 'lst-new'}, 201);
        }
        return null;
      });
      await pumpPage(tester, const PostLandRequestPage(lang: 'en'), client, () async {
        await tester.tap(find.text('Add Land'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Add Land'), findsWidgets);
        expect(find.text('Village *'), findsOneWidget);
        expect(find.text('District *'), findsOneWidget);
        expect(find.text('Water Type *'), findsOneWidget);
        expect(find.text('Expected Rent (₹) *'), findsOneWidget);
        expect(find.text('Rent Unit *'), findsOneWidget);
        expect(find.text('Available From *'), findsOneWidget);
        expect(find.text('Survey/Gat No. (private)'), findsOneWidget);
        expect(find.text('Min Duration (months)'), findsOneWidget);
        expect(find.text('Max Duration (months)'), findsOneWidget);
        expect(find.text('Permitted Crops / Restrictions'), findsOneWidget);
        expect(find.text('Upload Farm Land Photo'), findsOneWidget);

        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField && w.decoration?.labelText == 'Village *'),
            'Dindori');
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField && w.decoration?.labelText == 'District *'),
            'Nashik');
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField && w.decoration?.labelText == 'State'),
            'Maharashtra');
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField && w.decoration?.labelText == 'Water Source'),
            'Borewell');
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField && w.decoration?.labelText == 'Area (acres) *'),
            '3');
        await tester.pump();
        await tester.tap(find.text('Suggest rent from market data'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
            log.any((r) => r.contains('/v1/land/price-suggestion') && r.contains('village=Dindori')),
            isTrue);
        expect(find.textContaining('Suggested rent: ₹45000'), findsOneWidget);

        final save = find.widgetWithText(ElevatedButton, 'List Land');
        await tester.ensureVisible(save);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(save);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(log, contains('POST /v1/land/listings'));
        // Web-parity payload (LandListingIn): defaults Water Type=Irrigated,
        // Rent Unit=perAcrePerYear; district/state/waterSource come from the
        // fields the landlord typed (no hardcoded values since 2026-12-17).
        expect(jsonDecode(createBody!), {
          'village': 'Dindori',
          'district': 'Nashik',
          'state': 'Maharashtra',
          'areaAcres': 3.0,
          'irrigated': true,
          'expectedRentRupees': 45000.0,
          'rentUnit': 'perAcrePerYear',
          'waterSource': 'Borewell',
        });
      });
    });

    testWidgets('no-village suggestion shows the not-enough-data note', (tester) async {
      await pumpPage(tester, const PostLandRequestPage(lang: 'en'),
          landlordMock(), () async {
        await tester.tap(find.text('Add Land'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField && w.decoration?.labelText == 'Village *'),
            'Nowhere');
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField && w.decoration?.labelText == 'District *'),
            'Nashik');
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField && w.decoration?.labelText == 'Area (acres) *'),
            '1');
        await tester.tap(find.text('Suggest rent from market data'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Not enough leased-listing data for this village yet.'),
            findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
      });
    });
  });

  group('Requirement Requests', () {
    const requirement = {
      'id': 'rqm1',
      'areaAcres': 2.5,
      'village': 'Dindori',
      'district': 'Nashik',
      'budgetRupees': 50000,
      'notes': 'Wanted before January',
    };

    testWidgets('requirements board responds with a message', (tester) async {
      final log = <String>[];
      Map<String, dynamic>? respondBody;
      final client = landlordMock(
        requirements: const [requirement],
        intercept: (request) async {
          log.add('${request.method} ${request.url.path}');
          if (request.url.path.endsWith('/respond') &&
              request.url.path.contains('requirements')) {
            respondBody = jsonDecode(request.body) as Map<String, dynamic>;
            return jsonRes({
              'response': {'id': 'resp1', 'chatRoomId': 'room-rqm1'},
              'chatRoomId': 'room-rqm1',
            });
          }
          return null;
        },
      );
      await pumpPage(tester, const RequirementRequestsPage(lang: 'en'), client, () async {
        expect(find.textContaining('2.5 acres wanted'), findsOneWidget);

        await tester.tap(find.text('Respond'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField &&
                (w.decoration?.labelText ?? '').contains('Your response')),
            '3 acres available from January.');
        // terms checkbox is required before the response posts
        await tester.tap(find.byType(Checkbox));
        await tester.pump();
        await tester.tap(find.text('Send Response'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(log, contains('POST /v1/land/requirements/rqm1/respond'));
        expect(respondBody!['message'], '3 acres available from January.');
        expect(respondBody!['termsAccepted'], isTrue);
        // the created chat room opens straight away
        expect(find.byType(ChatThreadPage), findsOneWidget);
        Navigator.of(tester.element(find.byType(ChatThreadPage))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        // responded card shows the confirmed state
        expect(find.textContaining('Responded'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('Respond dialog: Send stays disabled until message (4+) AND terms — no silent no-op',
        (tester) async {
      final log = <String>[];
      final client = landlordMock(
        requirements: const [requirement],
        intercept: (request) async {
          log.add('${request.method} ${request.url.path}');
          if (request.url.path.endsWith('/respond') &&
              request.url.path.contains('requirements')) {
            return jsonRes({
              'response': {'id': 'resp1', 'chatRoomId': 'room-rqm1'},
              'chatRoomId': 'room-rqm1',
            });
          }
          return null;
        },
      );
      await pumpPage(tester, const RequirementRequestsPage(lang: 'en'), client, () async {
        await tester.tap(find.text('Respond'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        ElevatedButton send() => tester.widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Send Response'));
        // Empty message → disabled.
        expect(send().onPressed, isNull);
        // Short message → still disabled, amber helper shows the countdown.
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField &&
                (w.decoration?.labelText ?? '').contains('Your response')),
            'hi');
        await tester.pump();
        expect(send().onPressed, isNull);
        expect(find.textContaining('At least 4 characters'), findsOneWidget);
        // Long enough message but terms unticked → still disabled + red hint.
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField &&
                (w.decoration?.labelText ?? '').contains('Your response')),
            '3 acres available from January.');
        await tester.pump();
        expect(send().onPressed, isNull);
        expect(find.textContaining('Required — tick the box'), findsOneWidget);
        // Tick the terms checkbox → enabled, helper turns green.
        await tester.tap(find.byType(Checkbox));
        await tester.pump();
        expect(send().onPressed, isNotNull);
        expect(find.text('Message ready'), findsOneWidget);
        // Tapping the enabled button posts exactly once.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Send Response'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(
            log.where((l) => l == 'POST /v1/land/requirements/rqm1/respond'),
            hasLength(1));
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('Accept & Connect / Decline decision on a requirement card (device-local, persists)',
        (tester) async {
      final client = landlordMock(requirements: const [requirement]);
      await pumpPage(tester, const RequirementRequestsPage(lang: 'en'), client, () async {
        expect(find.textContaining('2.5 acres wanted'), findsOneWidget);
        expect(find.widgetWithText(ElevatedButton, 'Accept & Connect'), findsOneWidget);
        expect(find.widgetWithText(OutlinedButton, 'Decline'), findsOneWidget);

        await tester.tap(find.widgetWithText(ElevatedButton, 'Accept & Connect'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('ACCEPTED'), findsOneWidget);

        final prefs = await SharedPreferences.getInstance();
        final decisions = jsonDecode(prefs.getString('land_decisions')!) as Map;
        expect(decisions['req_rqm1'], 'accepted');

        // Switch the decision to Declined.
        // (chip state only — no second button after deciding)
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('previously-responded requirement (responded list) stays marked with a pre-lease Chat button',
        (tester) async {
      final client = landlordMock(
        requirements: const [requirement],
        responded: const [
          {
            'id': 'resp1',
            'requirementId': 'rqm1',
            'farmerName': 'Ravi Kisan',
            'message': '3 acres available from January.',
            'chatRoomId': 'room-rqm1',
          }
        ],
      );
      await pumpPage(tester, const RequirementRequestsPage(lang: 'en'), client, () async {
        // Reloaded state: Respond is NOT offered again…
        expect(find.text('Respond'), findsNothing);
        expect(find.textContaining('Responded'), findsOneWidget);
        // …and the respond-created room opens the farmer chat pre-lease.
        await tester.tap(find.text('Chat with Farmer'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(ChatThreadPage), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
    });

    // 2026-12-25 regression tests — the "landlord accepts but the farmer
    // never sees it / no chat window / buttons not working" cascade:
    testWidgets('board-embedded OWN response keeps the room when /responded is empty — Accept & Connect posts the token to the existing room without re-responding',
        (tester) async {
      final log = <String>[];
      final client = landlordMock(
        requirements: const [
          {
            ...requirement,
            'responses': [
              {
                'id': 'resp1',
                'landlordId': 'ld1',
                'message': '3 acres available from January.',
                'chatRoomId': 'room-rqm1',
                'createdAt': '2026-12-25T00:00:00Z',
              },
            ],
          },
        ],
        responded: const [],
        intercept: (request) async {
          log.add('${request.method} ${request.url.path}');
          if (request.url.path == '/v1/chat/rooms/room-rqm1/messages') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            log.add('token:${body['text']}');
            return jsonRes({'ok': true}, 201);
          }
          return null;
        },
      );
      await pumpPage(tester, const RequirementRequestsPage(lang: 'en'), client, () async {
        // The card knows it was answered even though /responded was empty.
        expect(find.text('Respond'), findsNothing);
        expect(find.textContaining('Responded'), findsOneWidget);
        expect(find.text('Chat with Farmer'), findsOneWidget);
        // Accept & Connect posts the decision token into the EXISTING room…
        await tester.tap(find.widgetWithText(ElevatedButton, 'Accept & Connect'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(log, contains('POST /v1/chat/rooms/room-rqm1/messages'));
        expect(log, contains('token:agro:decision|ACCEPTED'));
        // …and does NOT re-respond on the server.
        expect(log.where((l) => l.startsWith('POST') && l.contains('/respond')),
            isEmpty);
        // …and opens the negotiation chat.
        expect(find.byType(ChatThreadPage), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('respond returning ONLY the nested response.chatRoomId still posts the token and opens chat',
        (tester) async {
      final log = <String>[];
      final client = landlordMock(
        requirements: const [requirement],
        responded: const [],
        intercept: (request) async {
          log.add('${request.method} ${request.url.path}');
          if (request.url.path.endsWith('/respond') &&
              request.url.path.contains('requirements')) {
            // Old/deployed variant: room id nested under `response` only.
            return jsonRes({
              'response': {'id': 'resp1', 'chatRoomId': 'room-nested'},
            });
          }
          if (request.url.path == '/v1/chat/rooms/room-nested/messages') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            log.add('token:${body['text']}');
            return jsonRes({'ok': true}, 201);
          }
          return null;
        },
      );
      await pumpPage(tester, const RequirementRequestsPage(lang: 'en'), client, () async {
        await tester.tap(find.widgetWithText(ElevatedButton, 'Accept & Connect'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(log, contains('POST /v1/land/requirements/rqm1/respond'));
        expect(log, contains('POST /v1/chat/rooms/room-nested/messages'));
        expect(log, contains('token:agro:decision|ACCEPTED'));
        expect(find.byType(ChatThreadPage), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
    });
  });

  group('My Connections', () {
    testWidgets('renders leads with status chips, note and chat guard', (tester) async {
      final log = <String>[];
      final client = landlordMock(intercept: (request) async {
        log.add('${request.method} ${request.url.path}');
        if (request.url.path.endsWith('/status')) {
          return jsonRes({'ok': true});
        }
        return null;
      });
      await pumpPage(tester, const LandlordConnectionsPage(lang: 'en'), client, () async {
        expect(find.text('My Connections'), findsOneWidget);
        expect(find.text('LEADS BY STATUS'), findsOneWidget);
        expect(find.text('All (1)'), findsOneWidget);
        expect(find.text('new (1)'), findsOneWidget);
        expect(find.textContaining('Ravi Kisan'), findsOneWidget);
        expect(find.textContaining('Called — wants visit on Friday'), findsOneWidget);

        // Move lead to contacted.
        await tester.tap(find.text('contacted'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(log, contains('POST /v1/land/leads/lead1/status'));
        await tester.pump(const Duration(seconds: 5));

        // Chat without a lease or room shows the unlock toast.
        await tester.tap(find.text('Chat'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Chat unlocks once a lease is active with this farmer.'),
            findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('lead with a chat room opens the chat directly', (tester) async {
      final client = landlordMock(
        leads: const {
          'data': [
            {
              'id': 'lead2', 'farmerName': 'Sunita Kisan', 'status': 'contacted',
              'chatRoomId': 'room-lead2',
              'listing': {'areaAcres': 2.0, 'village': 'Pimplas'},
            }
          ],
          'byStatus': {'new': 0, 'contacted': 1, 'negotiating': 0, 'converted': 0, 'dropped': 0},
        },
      );
      await pumpPage(tester, const LandlordConnectionsPage(lang: 'en'), client, () async {
        expect(find.textContaining('Sunita Kisan'), findsOneWidget);
        await tester.tap(find.text('Chat').last); // lead card button (tab pill is 'Chat (1)')
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(ChatThreadPage), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('Chat tab merges conversations from leads and requirement responses (lease requests removed 2026-12-23)',
        (tester) async {
      final client = landlordMock(
        leads: const {
          'data': [
            {
              'id': 'lead2', 'farmerName': 'Sunita Kisan', 'status': 'contacted',
              'chatRoomId': 'room-lead2',
              'listing': {'areaAcres': 2.0, 'village': 'Pimplas'},
            }
          ],
          'byStatus': {'new': 0, 'contacted': 1, 'negotiating': 0, 'converted': 0, 'dropped': 0},
        },
        responded: const [
          {'id': 'resp1', 'requirementId': 'rqm1', 'farmerName': 'Meena Patil', 'chatRoomId': 'room-rsp1'},
        ],
      );
      await pumpPage(tester, const LandlordConnectionsPage(lang: 'en'), client, () async {
        expect(find.text('Connections (1)'), findsOneWidget);
        expect(find.text('Chat (2)'), findsOneWidget);
        await tester.tap(find.text('Chat (2)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Sunita Kisan'), findsOneWidget);
        expect(find.text('Meena Patil'), findsOneWidget);
        expect(find.text('Connection lead'), findsOneWidget);
        expect(find.text('Requirement response'), findsOneWidget);
        expect(find.text('Lease request'), findsNothing);
        await tester.tap(find.text('Chat').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(ChatThreadPage), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
    });
  });


}
