import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/my_produce_page.dart';
import 'package:agrovercity_mobile/screens/farmer/vyapari_requirements_page.dart';
import 'package:agrovercity_mobile/screens/vyapari/lot_detail_page.dart';
import 'package:agrovercity_mobile/screens/vyapari/my_offers_page.dart';

/// Farmer ↔ Vyapari produce flows (docs/02 + docs/07, 2026-12-24):
/// - Vyapari Requirements tabs render as three LARGE blocks with full text.
/// - Farmer My Produce: live Offers (N) per open lot from the owner-only
///   offer board, with Accept / Counter acting on the offer.
/// - Vyapari Lot Detail shows MY offers (offers/mine) — the old owner-only
///   board call 403'd and silently rendered an always-empty list.
/// - Vyapari My Offers page lists every placed bid with live status.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  const openLot = {
    'id': 'lot-1',
    'crop': 'Onion',
    'quantityQuintals': 10,
    'expectedRate': 1400,
    'status': 'open',
    'village': 'Nifad',
  };

  final board = {
    'data': [
      {
        'id': 'off_1',
        'targetType': 'lot',
        'targetId': 'lot-1',
        'fromId': 'u-vyap-1',
        'fromName': 'Vijay Vyapari',
        'pricePerUnit': 1450,
        'quantity': 10,
        'unit': 'quintal',
        'status': 'pending',
        'buyer': {'verified': true, 'completedPurchases': 3, 'district': 'Pune'},
      },
    ],
    'analytics': {
      'totalOffers': 1,
      'bestRate': 1450,
      'avgRate': 1450,
      'rateVsExpected': {'expected': 1400, 'bestDeltaPct': 3.57},
    },
  };

  Map<String, dynamic> mineOffer({String status = 'pending', Map<String, dynamic>? counter}) =>
      <String, dynamic>{
        'id': 'off_9',
        'targetType': 'lot',
        'targetId': 'lot-1',
        'pricePerUnit': 1500,
        'quantity': 8,
        'unit': 'quintal',
        'status': status,
        'counter': ?counter,
      };

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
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

  group('Vyapari Requirements tabs', () {
    testWidgets('three large blocks show the full tab text', (tester) async {
      await pumpPage(tester, const VyapariRequirementsPage(lang: 'en'), act: () async {
        expect(find.text('Matches your crops'), findsOneWidget);
        expect(find.text('All requirements'), findsOneWidget);
        expect(find.text('My Applications (0)'), findsOneWidget);
        // Block geometry: three keys + the selected one is the accent fill.
        expect(find.byKey(const ValueKey('vyapariReqTab_0')), findsOneWidget);
        expect(find.byKey(const ValueKey('vyapariReqTab_1')), findsOneWidget);
        expect(find.byKey(const ValueKey('vyapariReqTab_2')), findsOneWidget);
      });
    });
  });

  group('Farmer My Produce offers', () {
    testWidgets('Offers (N) opens the live board; Accept posts to /v1/offers/{id}/accept',
        (tester) async {
      String? acceptPath;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/offers/off_1/accept') {
          acceptPath = req.url.path;
          return jsonRes({'ok': true});
        }
        if (req.url.path == '/v1/market/lots' && req.method == 'GET') {
          return jsonRes({'data': const [openLot]});
        }
        if (req.url.path == '/v1/market/lots/lot-1/offers') {
          return jsonRes(board);
        }
        return jsonRes({'data': []});
      });
      await pumpPage(tester, const MyProducePage(lang: 'en'), mock: mock, act: () async {
        // Live count arrives from the board analytics.
        expect(find.text('Offers (1)'), findsOneWidget);
        await tester.tap(find.text('Offers (1)'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Offers on Onion (1)'), findsOneWidget);
        expect(find.text('Vijay Vyapari'), findsOneWidget);
        expect(find.textContaining('Best ₹1450'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Accept'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 300));
        expect(acceptPath, '/v1/offers/off_1/accept');
      });
    });
  });

  group('Vyapari lot detail', () {
    testWidgets('shows MY offer from /v1/offers/mine (was always empty via the owner-only board)',
        (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/market/lots/lot-1') {
          return jsonRes(openLot);
        }
        if (req.url.path == '/v1/offers/mine') {
          expect(req.url.query, contains('filter=sent'));
          expect(req.url.query, contains('targetType=lot'));
          return jsonRes({'data': [mineOffer(counter: {'pricePerUnit': 1400, 'by': 'farmer'})]});
        }
        return jsonRes({'data': []});
      });
      await pumpPage(tester, const LotDetailPage(lotId: 'lot-1', lang: 'en'), mock: mock,
          act: () async {
        expect(find.text('My offers (1)'), findsOneWidget);
        expect(find.textContaining('Farmer countered: ₹1400'), findsOneWidget);
        expect(find.text('Withdraw'), findsOneWidget);
      });
    });
  });

  group('Vyapari My Offers page', () {
    testWidgets('lists placed bids with lot name and live status', (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/offers/mine') {
          return jsonRes({'data': [mineOffer(status: 'accepted')]});
        }
        if (req.url.path == '/v1/market/lots/lot-1') {
          return jsonRes(openLot);
        }
        return jsonRes({'data': []});
      });
      await pumpPage(tester, const VyapariMyOffersPage(lang: 'en'), mock: mock, act: () async {
        expect(find.text('Onion'), findsOneWidget);
        expect(find.text('₹1500/quintal · 8 quintal'), findsOneWidget);
        expect(find.text('ACCEPTED by farmer'), findsOneWidget);
      });
    });

    testWidgets('a failed /v1/offers/mine read shows the error + Retry instead of a fake empty list',
        (tester) async {
      // 2026-12-25 user report: "offer placed but no bids listed" — the old
      // catch→[] made a broken read indistinguishable from "no offers".
      var mineCalls = 0;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/offers/mine') {
          mineCalls++;
          return jsonRes({'error': {'code': 'X', 'message': 'offers store unavailable'}}, 500);
        }
        return jsonRes({'data': []});
      });
      await pumpPage(tester, const VyapariMyOffersPage(lang: 'en'), mock: mock, act: () async {
        expect(find.text('offers store unavailable'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('No offers placed yet'), findsNothing);
        await tester.tap(find.text('Retry'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(mineCalls, 2);
      });
    });
  });

  group('Farmer My Produce offer-count resilience + withdrawn leads (2026-12-25)', () {
    testWidgets('a failed board count read surfaces an inline error with Retry', (tester) async {
      var boardCalls = 0;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/market/lots' && req.method == 'GET') {
          return jsonRes({'data': const [openLot]});
        }
        if (req.url.path == '/v1/market/lots/lot-1/offers') {
          boardCalls++;
          return jsonRes({'error': {'code': 'X', 'message': 'board unavailable'}}, 500);
        }
        return jsonRes({'data': []});
      });
      await pumpPage(tester, const MyProducePage(lang: 'en'), mock: mock, act: () async {
        expect(find.textContaining('Could not load offer counts'), findsOneWidget);
        expect(find.text('Offers (…)'), findsOneWidget);
        await tester.tap(find.textContaining('Could not load offer counts'));
        await tester.pump(const Duration(milliseconds: 700));
        expect(boardCalls, 2);
      });
    });

    testWidgets('buyer leads fetch sends status=all and withdrawn leads render with their chip',
        (tester) async {
      String? leadsQuery;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/leads/mine') {
          leadsQuery = req.url.query;
          return jsonRes({
            'data': [
              {
                'id': 'lead-w1', 'status': 'withdrawn', 'lotCrop': 'Wheat',
                'buyerContact': {'fullName': 'Vijay Vyapari'},
              },
            ],
          });
        }
        return jsonRes({'data': []});
      });
      await pumpPage(tester, const MyProducePage(lang: 'en'), mock: mock, act: () async {
        expect(leadsQuery, isNotNull);
        expect(leadsQuery!, contains('status=all'));
        // Scroll to the Buyer Leads section.
        await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -1500));
        await tester.pump(const Duration(milliseconds: 400));
        // Under All: the withdrawn lead renders with its status chip.
        expect(find.text('Vijay Vyapari'), findsOneWidget);
        expect(find.text('Withdrawn'), findsOneWidget);
        // The withdrawn chip exists and filters to it.
        expect(find.text('withdrawn'), findsOneWidget);
        await tester.tap(find.text('withdrawn'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Vijay Vyapari'), findsOneWidget);
      });
    });
  });
}
