import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_landing_screen.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_stock_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Agri Market Seller landing (docs/04): the persona home reuses the Farmer
/// landing layout end-to-end — emerald header, banner carousel, All Services
/// grid of the 8 canonical AMS surfaces, live context card, and the sculpted
/// bottom nav (Switch Persona · AI Bot · All Tools).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  UserModel amsUser() => UserModel(
        id: 's1',
        name: 'Amit Seller',
        phone: '9876543210',
        district: 'Baramati',
        agriCoins: 340,
        activeProfile: 'agriMarketSeller',
        linkedProfiles: const ['agriMarketSeller', 'farmer'],
      );

  MockClient landingMock() => MockClient((request) async {
        final path = request.url.path;
        if (path == '/v1/auth/quick-login') {
          return jsonRes({'accessToken': 'eyJams', 'refreshToken': 'eyJamsr'});
        }
        if (path == '/v1/agri-market-seller/dashboard') {
          return jsonRes({
            'revenuePaisa': 125000,
            'ordersReceived': 7,
            'ordersByStatus': {'placed': 2, 'delivered': 5},
            'productStats': {'count': 5, 'lowStock': 1, 'outOfStock': 0},
            'adPerformance': {'campaigns': 2, 'impressions': 1200, 'clicks': 45},
            'alerts': {'lowStock': [], 'openEnquiries': 1, 'pendingQuotations': 0},
          });
        }
        if (path == '/v1/agri-market-seller/stock') {
          return jsonRes({'items': [], 'lowStockAlerts': []});
        }
        if (path == '/v1/agri-market-seller/stock/movements') {
          return jsonRes({'data': []});
        }
        if (path == '/v1/agri-market-seller/products') {
          return jsonRes({'data': []});
        }
        return jsonRes({'data': []});
      });

  Future<void> pumpLanding(WidgetTester tester,
      [Future<void> Function()? body]) async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');
    await StorageService.saveUser(amsUser());
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await http.runWithClient(
      () async {
        await tester.pumpWidget(MaterialApp(
          home: AmsLandingScreen(user: amsUser()),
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

  testWidgets('renders the farmer-layout home with AMS content end-to-end',
      (tester) async {
    await pumpLanding(tester, () async {
      // Header (shared emerald brand header).
      expect(find.text('Agrovercity'), findsOneWidget);
      expect(find.text('Live Data ⚡'), findsOneWidget);
      expect(find.text('EN'), findsOneWidget);

      // All Services section header.
      expect(find.text('All Services'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget);

      // The 8 canonical AMS feature cards (mainfeatures §3.8).
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Shop\nProfile'), findsOneWidget);
      expect(find.text('My\nProducts'), findsOneWidget);
      expect(find.text('Stock\nManagement'), findsOneWidget);
      expect(find.text('Orders\nReceived'), findsOneWidget);
      expect(find.text('Enquiry\nManagement'), findsOneWidget);
      expect(find.text('Quotation\nManagement'), findsOneWidget);
      expect(find.text('Offers &\nDiscounts'), findsOneWidget);
      // Earnings / Reviews / Reports / Insights removed 2026-12-14.
      expect(find.text('Earnings'), findsNothing);
      expect(find.text('Reviews'), findsNothing);
      expect(find.text('Reports'), findsNothing);
      expect(find.text('Insights'), findsNothing);
      // Badges.
      expect(find.text('Live Hub'), findsOneWidget);
      expect(find.text('Dispatch'), findsOneWidget);
      expect(find.text('Coupons'), findsOneWidget);
      expect(find.text('Payout'), findsNothing);

      // Context card with live /v1/agri-market-seller/dashboard values.
      expect(find.text('My Seller Profile'), findsOneWidget);
      expect(find.text('₹1250'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('340 Coins'), findsOneWidget);

      // Bottom nav: Switch Persona · AI Bot · All Tools.
      expect(find.text('Switch Persona'), findsOneWidget);
      expect(find.text('AI Bot'), findsOneWidget);
      expect(find.text('All Tools'), findsOneWidget);
    });
  });

  testWidgets('service card opens the dedicated AMS page', (tester) async {
    await pumpLanding(tester, () async {
      await tester.tap(find.text('Stock\nManagement'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AmsStockPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgets('See all sheet lists the 8 AMS services', (tester) async {
    await pumpLanding(tester, () async {
      await tester.tap(find.text('See all'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Quotation Management'), findsOneWidget);
      expect(find.text('Offers & Discounts'), findsOneWidget);
      expect(find.text('Revenue, orders, alerts & ad performance'),
          findsOneWidget);
      expect(find.text('Coupons & per-product offers'), findsOneWidget);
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
      expect(find.textContaining('shop, products, orders, or offers'),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
