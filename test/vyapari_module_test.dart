import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/vyapari/find_produce_page.dart';
import 'package:agrovercity_mobile/screens/vyapari/lot_detail_page.dart';
import 'package:agrovercity_mobile/screens/vyapari/my_connections_page.dart';
import 'package:agrovercity_mobile/screens/vyapari/post_requirement_page.dart';
import 'package:agrovercity_mobile/screens/vyapari/vyapari_dashboard_page.dart';
import 'package:agrovercity_mobile/services/api_service.dart';

/// Vyapari module pages (docs/07) against a mocked
/// /v1/demands + /v1/leads + /v1/broker/* + /v1/market/* + /v1/mandi/*
/// backend.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> lot() => {
        'id': 'lot-1',
        'crop': 'Onion',
        'variety': 'Nashik Red',
        'quantityQuintals': 120,
        'reservePricePerUnit': 1450,
        'highestBid': 1520,
        'village': 'Pimpalgaon',
        'escrow': true,
      };

  /// Web DemandCreate row (GET /v1/demands?status=all).
  Map<String, dynamic> demand() => {
        'id': 'req-1',
        'crop': 'Wheat',
        'variety': 'Lokwan',
        'quantity': 200,
        'unit': 'quintal',
        'qualityGrade': 'A',
        'maxPrice': 2400,
        'deliveryLocation': 'Nashik',
        'neededBy': '2026-12-31',
        'notes': 'Clean, dry lot',
        'status': 'open',
      };

  /// Web lead row (GET /v1/leads/mine?filter=sent); `name` keeps the broker
  /// leads rendering on My Connections working.
  Map<String, dynamic> lead() => {
        'id': 'lead-1',
        'name': 'Ramesh Patil',
        'source': 'demand',
        'status': 'submitted',
        'farmerContact': {'fullName': 'Ramesh Patil'},
        'lotCrop': 'Onion',
      };

  Map<String, dynamic> deal() => {
        'id': 'deal-1',
        'buyerName': 'Sharma Traders',
        'sellerName': 'Ramesh Patil',
        'commodity': 'Soybean',
        'quantityQuintals': 80,
        'agreedRate': 4600,
        'brokerCommissionPct': 2,
        'status': 'open',
      };

  Future<http.Response> handleVyapari(http.Request req) async {
    switch (req.url.path) {
      case '/v1/demands':
        return jsonResp({'data': [demand()], 'total': 1}, 200);
      case '/v1/leads/mine':
        return jsonResp({'data': [lead()], 'total': 1}, 200);
      case '/v1/broker/dashboard':
        return jsonResp({
          'activeDeals': 2, 'newLeads': 4, 'dealsNeedingEvidence': 0,
          'commission': {'earnedPaisa': 90000, 'pendingPaisa': 30000, 'paidPaisa': 60000},
          'network': {'farmers': 8, 'buyers': 3},
          'offersAwaiting': {'count': 0, 'data': []},
        }, 200);
      case '/v1/broker/trust-tier':
        return jsonResp({'caseStatus': 'missing', 'slaHours': 72, 'proven': false}, 200);
      case '/v1/broker/commissions':
        return jsonResp({'totalEarned': 900, 'pendingPayout': 300, 'completedDealsCount': 3, 'activeDealsCount': 2}, 200);
      case '/v1/broker/settlements':
        return jsonResp({'data': [], 'total': 0}, 200);
      case '/v1/market/lots/browse':
        return jsonResp({'data': [lot()], 'total': 1}, 200);
      case '/v1/market/lots/lot-1':
        return jsonResp({'data': lot()}, 200);
      case '/v1/offers/mine':
        // 2026-12-24: the buyer-side list is /v1/offers/mine (the lot board
        // is farmer-owner-only).
        return jsonResp({
          'data': [
            {
              'id': 'off-1', 'targetType': 'lot', 'targetId': 'lot-1',
              'pricePerUnit': 1500, 'quantity': 100, 'unit': 'quintal',
              'status': 'pending',
            },
          ],
        }, 200);
      case '/v1/broker/leads':
        return jsonResp({'data': [lead()], 'total': 1}, 200);
      case '/v1/broker/deals':
        return jsonResp({'data': [deal()], 'total': 1}, 200);
      case '/v1/broker/deals/deal-1':
        return jsonResp({'data': deal()}, 200);
      case '/v1/broker/deals/deal-1/milestones':
        return jsonResp({'data': [{'title': 'Advance received', 'completed': true}]}, 200);
      case '/v1/mandi/vyapari-rates':
        return jsonResp({'data': [{'commodity': 'Onion', 'rate': 1520}]}, 200);
      default:
        return jsonResp({'error': {'code': 'X'}}, 500);
    }
  }

  MockClient vyapariMock() => MockClient(handleVyapari);

  /// Non-expired JWT-shaped token so ensureAuth() short-circuits.
  const testToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock,
      Future<void> Function()? act,
      Map<String, Object> extraPrefs = const {}}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': testToken,
      ...extraPrefs,
    });
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, () => mock ?? vyapariMock());
  }

  group('VyapariDashboardPage', () {
    testWidgets('shows New Applications, Active Requirements & Recent Connections',
        (tester) async {
      await pumpPage(tester, const VyapariDashboardPage());
      expect(find.text('New Applications'), findsOneWidget);
      expect(find.text('Active Requirements'), findsOneWidget);
      expect(find.text('Recent Connections'), findsOneWidget);
      expect(find.text('View All →'), findsOneWidget);
      expect(find.text('1'), findsWidgets); // 1 new application + 1 active requirement
      expect(find.text('Ramesh Patil · Onion'), findsOneWidget);
      // Broker widgets are gone (docs/07 — web "Vyapari Trade" parity).
      expect(find.text('Active Deals'), findsNothing);
      expect(find.text('Commission'), findsNothing);
      expect(find.text('Trust & Verification'), findsNothing);
      expect(find.text('My Network'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('FindProducePage + LotDetailPage', () {
    testWidgets('dynamic produce chips from the feed, District / state filter & lot card render', (tester) async {
      await pumpPage(tester, const FindProducePage());
      // Dynamic filter row (2026-12-17): All + one chip per produce name
      // actually in the feed — the hardcoded Soybean/Onion/…/Chilli/Other
      // row is gone. The base mock feed has a single Onion lot.
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Onion'), findsWidgets); // chip + lot card title
      for (final dead in ['Soybean', 'Wheat', 'Cotton', 'Maize', 'Tomato', 'Turmeric', 'Chilli', 'Other']) {
        expect(find.text(dead), findsNothing);
      }
      expect(find.text('District / state'), findsOneWidget);
      expect(find.text('Onion · Nashik Red'), findsOneWidget);
      expect(find.text('120 q'), findsOneWidget);
      expect(find.textContaining('₹1450/q'), findsOneWidget);
      expect(find.text('Escrow'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets("caller's own open lots merge in with a Yours badge (server feed hides them)",
        (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/market/lots/browse') {
          return jsonResp({'data': [lot()], 'total': 1}, 200);
        }
        if (req.url.path == '/v1/market/lots') {
          // The owner\'s own open lot — browse would never return it.
          return jsonResp({
            'data': [
              {
                'id': 'lot-own',
                'crop': 'Brinjal',
                'quantityQuintals': 7,
                'expectedRate': 1500,
                'village': 'ProbeVillage',
                'status': 'open',
              },
              // pending_review / taken_down own lots must NOT merge in.
              {'id': 'lot-pending', 'crop': 'Hidden Pending', 'status': 'pending_review'},
            ],
            'total': 2,
          }, 200);
        }
        return handleVyapari(req);
      });
      await pumpPage(tester, const FindProducePage(), mock: mock, act: () async {
        expect(find.text('Onion · Nashik Red'), findsOneWidget); // browse feed lot
        expect(find.text('Brinjal'), findsWidgets); // own open lot merged: chip + card
        expect(find.text('Yours'), findsOneWidget); // badge
        expect(find.text('Hidden Pending'), findsNothing); // non-open not merged
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
        'own lots fall back to the on-device cache when the server refuses the list endpoint (gap #28)',
        (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/market/lots/browse') {
          return jsonResp({'data': [lot()], 'total': 1}, 200);
        }
        if (req.url.path == '/v1/market/lots') {
          // Seller/vyapari active profile on a combined account: the server
          // gates this endpoint to the farmer role (live-verified 2026-12-18).
          return jsonResp({
            'error': {
              'code': 'FORBIDDEN_ROLE',
              'message': 'insufficient role for this action',
            },
          }, 403);
        }
        return handleVyapari(req);
      });
      await pumpPage(tester, const FindProducePage(),
          mock: mock,
          extraPrefs: {
            'agrovercity_own_lots_cache': jsonEncode([
              {
                'id': 'lot-own',
                'crop': 'Brinjal',
                'quantityQuintals': 7,
                'expectedRate': 1500,
                'village': 'ProbeVillage',
                'status': 'open',
              },
            ]),
          }, act: () async {
        expect(find.text('Onion · Nashik Red'), findsOneWidget); // browse feed lot
        expect(find.text('Brinjal'), findsWidgets); // cached own lot merged: chip + card
        expect(find.text('Yours'), findsOneWidget); // badge
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a successful own-lot merge refreshes the on-device fallback cache',
        (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/market/lots/browse') {
          return jsonResp({'data': [lot()], 'total': 1}, 200);
        }
        if (req.url.path == '/v1/market/lots') {
          return jsonResp({
            'data': [
              {'id': 'lot-own', 'crop': 'Brinjal', 'quantityQuintals': 7, 'status': 'open'},
              // Non-open own lots must not pollute the fallback cache.
              {'id': 'lot-pending', 'crop': 'Hidden Pending', 'status': 'pending_review'},
            ],
            'total': 2,
          }, 200);
        }
        return handleVyapari(req);
      });
      await pumpPage(tester, const FindProducePage(), mock: mock, act: () async {
        expect(find.text('Yours'), findsOneWidget);
      });
      await tester.pump(const Duration(milliseconds: 100));
      final prefs = await SharedPreferences.getInstance();
      final cached =
          jsonDecode(prefs.getString('agrovercity_own_lots_cache')!) as List;
      expect(cached.map((e) => e['id']).toList(), ['lot-own']); // open only
      await tester.pumpWidget(const SizedBox());
    });

    test('getSellProduceLots seeds the fallback cache with open lots only', () async {
      SharedPreferences.setMockInitialValues({
        'agrovercity_access_token': testToken,
      });
      final mock = MockClient((req) async {
        expect(req.url.path, '/v1/market/lots');
        return jsonResp({
          'data': [
            {'id': 'lot-open', 'crop': 'Onion', 'status': 'open'},
            {'id': 'lot-old', 'crop': 'Old', 'status': 'withdrawn'},
          ],
        }, 200);
      });
      final lots = await http
          .runWithClient(() => ApiService.getSellProduceLots(), () => mock);
      expect(lots.map((e) => e['id']).toList(), ['lot-open']); // withdrawn hidden
      final prefs = await SharedPreferences.getInstance();
      final cached =
          jsonDecode(prefs.getString('agrovercity_own_lots_cache')!) as List;
      expect(cached.map((e) => e['id']).toList(), ['lot-open']);
    });

    testWidgets('produce chip filters client-side by the actual produce name (no ?crop= round-trip)', (tester) async {
      final seen = <String>[];
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/market/lots/browse') {
          seen.add(req.url.query);
          return jsonResp({
            'data': [
              lot(),
              {'id': 'lot-2', 'crop': 'Brinjal', 'quantityQuintals': 40},
            ],
            'total': 2,
          }, 200);
        }
        return handleVyapari(req);
      });
      await pumpPage(tester, const FindProducePage(), mock: mock, act: () async {
        // Both produce names become chips.
        expect(find.text('Brinjal'), findsWidgets); // chip + card
        // Client-side filter: tap the Brinjal chip — the Onion card drops.
        await tester.tap(find.widgetWithText(ChoiceChip, 'Brinjal'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Onion · Nashik Red'), findsNothing);
        expect(find.text('Brinjal'), findsWidgets);
        // No server ?crop= round-trip for chip filtering (2026-12-17).
        expect(seen.every((q) => !q.contains('crop=')), isTrue);
        // Back to All restores both cards.
        await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Onion · Nashik Red'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('tapping a lot opens detail; Place Offer posts /v1/offers', (tester) async {
      String? offerBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/offers') {
          offerBody = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handleVyapari(req);
      });
      await pumpPage(tester, const FindProducePage(), mock: mock, act: () async {
        await tester.tap(find.text('Onion · Nashik Red'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(LotDetailPage), findsOneWidget);
        expect(find.text('My offers (1)'), findsOneWidget);
        expect(find.text('Place Offer'), findsOneWidget);
        // Open the offer dialog and submit.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Place Offer'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(
            find.widgetWithText(TextField, 'Price per quintal (₹)'), '1550');
        await tester.enterText(find.widgetWithText(TextField, 'Quantity (q)'), '100');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Place offer').last);
        await tester.pump(const Duration(milliseconds: 500));
        expect(offerBody, isNotNull);
        expect(jsonDecode(offerBody!), {
          'targetType': 'lot',
          'targetId': 'lot-1',
          'pricePerUnit': 1550,
          'quantity': 100,
        });
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('PostRequirementPage', () {
    testWidgets('open requirements list shows demand card with web fields', (tester) async {
      await pumpPage(tester, const PostRequirementPage());
      expect(find.text('Open Requirements (1)'), findsOneWidget);
      expect(find.text('Wheat · 200 q'), findsOneWidget);
      expect(find.text('Lokwan'), findsOneWidget);
      expect(find.text('Grade A'), findsOneWidget);
      expect(find.textContaining('₹2400/q'), findsOneWidget);
      expect(find.text('Nashik'), findsOneWidget);
      expect(find.text('Close Requirement'), findsOneWidget);
      // Broker board tab is gone (docs/07 — web /seller/demands parity).
      expect(find.text('Market Board'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('close button posts /v1/demands/{id}/close', (tester) async {
      String? closedPath;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path.startsWith('/v1/demands/')) {
          closedPath = req.url.path;
          return jsonResp({'ok': true}, 200);
        }
        return handleVyapari(req);
      });
      await pumpPage(tester, const PostRequirementPage(), mock: mock, act: () async {
        await tester.tap(find.text('Close Requirement'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(closedPath, '/v1/demands/req-1/close');
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Post a Requirement form submits the web payload to /v1/demands',
        (tester) async {
      String? postBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/demands') {
          postBody = req.body;
          return jsonResp({'data': {'id': 'req-2'}}, 200);
        }
        return handleVyapari(req);
      });
      await pumpPage(tester, const PostRequirementPage(), mock: mock, act: () async {
        await tester.tap(find.widgetWithText(FloatingActionButton, 'Post Requirement'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Post a Requirement'), findsOneWidget);
        expect(
          find.text(
              'Farmers near your delivery area see it and apply with their quantity and price.'),
          findsOneWidget,
        );
        expect(
          find.text(
              'No advance, no escrow, no platform payment — you and the farmer settle everything directly.'),
          findsOneWidget,
        );

        Future<void> fill(String label, String value) async {
          final field = find.widgetWithText(TextField, label);
          await tester.ensureVisible(field);
          await tester.enterText(field, value);
          await tester.pump(const Duration(milliseconds: 100));
        }

        await fill('Crop *', 'Soybean');
        await fill('Quantity (q) *', '20');
        await fill('Max Price (₹/q)', '4600');
        await fill('Delivery / Pickup Area *', 'Nashik APMC');

        final submit = find.widgetWithText(ElevatedButton, 'Post Requirement');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pump(const Duration(milliseconds: 500));

        expect(postBody, isNotNull);
        expect(jsonDecode(postBody!), {
          'crop': 'Soybean',
          'variety': '',
          'quantity': 20,
          'unit': 'quintal',
          'qualityGrade': 'A',
          'maxPrice': 4600,
          'deliveryLocation': 'Nashik APMC',
          'neededBy': '',
          'notes': '',
        });
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('VyapariConnectionsPage', () {
    testWidgets('leads tab lists lead; deals tab opens deal detail', (tester) async {
      await pumpPage(tester, const VyapariConnectionsPage(), act: () async {
        // 2026-12-24: tab 0 is the cross-persona All connections view; the
        // leads live on the second pill.
        expect(find.textContaining('All connections'), findsOneWidget);
        await tester.tap(find.textContaining('Leads (1)'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Ramesh Patil'), findsOneWidget);
        await tester.tap(find.textContaining('Deals (1)'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Soybean · Sharma Traders'), findsOneWidget);
        await tester.tap(find.text('Deal detail'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Milestones'), findsOneWidget);
        expect(find.text('Advance received'), findsOneWidget);
        expect(find.text('₹368000'), findsOneWidget); // 4600 × 80
      });
      await tester.pumpWidget(const SizedBox());
    });
  });
}
