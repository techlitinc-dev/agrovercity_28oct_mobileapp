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
import 'package:agrovercity_mobile/screens/vyapari/profile_verification_page.dart';
import 'package:agrovercity_mobile/screens/vyapari/vyapari_dashboard_page.dart';

/// Agri Vyapari module pages (docs/07) against a mocked
/// /v1/broker/* + /v1/market/* + /v1/mandi/* backend.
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

  Map<String, dynamic> requirement() => {
        'id': 'req-1',
        'commodity': 'Wheat',
        'quantityQuintals': 200,
        'targetRate': 2400,
        'location': 'Nashik',
        'status': 'open',
        'mine': true,
      };

  Map<String, dynamic> lead() => {
        'id': 'lead-1',
        'name': 'Ramesh Patil',
        'phone': '+919812345678',
        'role': 'farmer',
        'status': 'new',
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
      case '/v1/market/lots/lot-1/offers':
        return jsonResp({
          'data': [
            {'id': 'off-1', 'pricePerUnit': 1500, 'quantity': 100, 'buyerName': 'Dev Vyapari', 'status': 'open', 'mine': true},
          ],
        }, 200);
      case '/v1/broker/buyer-requirements':
        return jsonResp({'data': [requirement()], 'total': 1}, 200);
      case '/v1/broker/leads':
        return jsonResp({'data': [lead()], 'total': 1}, 200);
      case '/v1/broker/deals':
        return jsonResp({'data': [deal()], 'total': 1}, 200);
      case '/v1/broker/deals/deal-1':
        return jsonResp({'data': deal()}, 200);
      case '/v1/broker/deals/deal-1/milestones':
        return jsonResp({'data': [{'title': 'Advance received', 'completed': true}]}, 200);
      case '/v1/seller/profile':
        return jsonResp({'businessName': 'Sharma Vyapari', 'contactPhone': '+919999999999'}, 200);
      case '/v1/mandi/vyapari-rates':
        return jsonResp({'data': [{'commodity': 'Onion', 'rate': 1520}]}, 200);
      default:
        return jsonResp({'error': {'code': 'X'}}, 500);
    }
  }

  MockClient vyapariMock() => MockClient(handleVyapari);

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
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
    testWidgets('pipeline, commission card, trust card & network render', (tester) async {
      await pumpPage(tester, const VyapariDashboardPage());
      expect(find.text('Active Deals'), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(find.text('Commission'), findsOneWidget);
      expect(find.text('₹900'), findsOneWidget); // earned 90000 paisa
      expect(find.text('Trust & Verification'), findsOneWidget);
      expect(find.text('My Network'), findsOneWidget);
      expect(find.text('Farmers'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('FindProducePage + LotDetailPage', () {
    testWidgets('lot card shows crop, qty, reserve, top bid, escrow', (tester) async {
      await pumpPage(tester, const FindProducePage());
      expect(find.text('Onion · Nashik Red'), findsOneWidget);
      expect(find.text('120 q'), findsOneWidget);
      expect(find.textContaining('₹1450/q'), findsOneWidget);
      expect(find.textContaining('₹1520/q'), findsOneWidget);
      expect(find.text('Escrow'), findsOneWidget);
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
        expect(find.text('Offers (1)'), findsOneWidget);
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
    testWidgets('mine tab shows my requirement with mine flag', (tester) async {
      await pumpPage(tester, const PostRequirementPage());
      expect(find.text('Wheat · 200 q'), findsOneWidget);
      expect(find.textContaining('₹2400/q'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('board tab shows Respond for open requirements', (tester) async {
      await pumpPage(tester, const PostRequirementPage(), act: () async {
        await tester.tap(find.text('Market Board'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Respond'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('VyapariConnectionsPage', () {
    testWidgets('leads tab lists lead; deals tab opens deal detail', (tester) async {
      await pumpPage(tester, const VyapariConnectionsPage(), act: () async {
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

  group('ProfileVerificationPage', () {
    testWidgets('verification card + seller profile form render', (tester) async {
      await pumpPage(tester, const ProfileVerificationPage());
      expect(find.text('Verification'), findsOneWidget);
      expect(find.text('Seller profile'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Business name'), findsOneWidget);
      expect(find.text('Sharma Vyapari'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
