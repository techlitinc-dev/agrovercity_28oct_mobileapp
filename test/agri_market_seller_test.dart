import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_coupons_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_earnings_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_enquiries_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_insights_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_orders_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_products_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_quotations_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_reports_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_reviews_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_shop_profile_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_stock_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Agri Market Seller module (docs/04 — /agriMarketSeller* parity,
/// mainfeatures.md §3.8): rendering + key interactions for all 12 surfaces
/// against mocked /v1/agri-market-seller/* + /v1/my-products.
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
      id: 's1',
      name: 'Amit Seller',
      phone: '9876543210',
      activeProfile: 'agriMarketSeller',
      linkedProfiles: const ['agriMarketSeller'],
    ));
  }

  Map<String, dynamic> dashboard() => {
        'revenuePaisa': 125000,
        'ordersReceived': 7,
        'ordersByStatus': {'placed': 2, 'shipped': 3, 'delivered': 2},
        'productStats': {'count': 5, 'lowStock': 1, 'outOfStock': 1},
        'adPerformance': {'campaigns': 2, 'impressions': 1200, 'clicks': 45},
        'alerts': {'lowStock': [], 'openEnquiries': 1, 'pendingQuotations': 0},
      };

  const products = [
    {'id': 'p1', 'title': 'Vermicompost 5kg', 'mrp': 220, 'price': 180, 'stock': 4, 'lowStockThreshold': 5},
    {'id': 'p2', 'title': 'Neem Oil 1L', 'mrp': 450, 'price': 399, 'stock': 0},
  ];

  MockClient amsMock({
    Map<String, List<Map<String, dynamic>>>? overrides,
    Map<String, dynamic>? salesReport,
    Future<http.Response?> Function(http.Request request)? intercept,
  }) {
    return MockClient((request) async {
      final intercepted = await intercept?.call(request);
      if (intercepted != null) return intercepted;
      final path = request.url.path;
      switch (path) {
        case '/v1/auth/quick-login':
          return jsonRes({'accessToken': 'eyJams', 'refreshToken': 'eyJamsr'});
        case '/v1/agri-market-seller/dashboard':
          return jsonRes(dashboard());
        case '/v1/agri-market-seller/shop':
          return jsonRes({'shopName': 'Amit Agro Shop', 'bankName': 'SBI', 'ownerUid': 'owner-1'});
        case '/v1/agri-market-seller/shops':
          return jsonRes({
            'data': [
              {'id': 's1', 'shopName': 'Amit Agro Shop', 'deliveryArea': 'Baramati', 'ownerUid': 'owner-1', 'createdAt': '2026-12-01T00:00:00Z'},
              {'id': 's2', 'shopName': 'Other Seller', 'deliveryArea': 'Pune', 'createdAt': '2026-11-20T00:00:00Z'},
            ]
          });
        case '/v1/agri-market-seller/products':
          return jsonRes({'data': overrides?['products'] ?? products});
        case '/v1/agri-market-seller/stock':
          return jsonRes({
            'items': [
              {'productId': 'p1', 'title': 'Vermicompost 5kg', 'stock': 4},
              {'productId': 'p2', 'title': 'Neem Oil 1L', 'stock': 0},
            ],
            'lowStockAlerts': [
              {'productId': 'p1', 'title': 'Vermicompost 5kg', 'stock': 4}
            ],
          });
        case '/v1/agri-market-seller/stock/movements':
          return jsonRes({
            'data': [
              {'productId': 'p1', 'title': 'Vermicompost 5kg', 'kind': 'in', 'quantity': 10, 'reason': 'fresh batch'}
            ]
          });
        case '/v1/agri-market-seller/orders':
          return jsonRes({
            'data': overrides?['orders'] ??
                [
                  {
                    'id': 'ord1', 'status': 'placed', 'buyerName': 'Ravi Kisan',
                    'total': 500, 'paymentStatus': 'paid',
                    'items': [{'title': 'Vermicompost 5kg'}],
                    'deliveryAddress': 'Dindori', 'history': [{'status': 'placed'}],
                  },
                  {
                    'id': 'ord2', 'status': 'shipped', 'buyerName': 'Sita Devi',
                    'total': 1500, 'paymentStatus': 'cod',
                    'items': [{'title': 'Neem Oil 1L'}],
                    'deliveryAddress': 'Nashik', 'statusHistory': [{'status': 'placed'}, {'status': 'shipped'}],
                  },
                ]
          });
        case '/v1/agri-market-seller/enquiries':
          return jsonRes({
            'data': overrides?['enquiries'] ??
                [
                  {
                    'id': 'enq1', 'farmerName': 'Ravi Kisan',
                    'message': 'Bulk rate for 50 bags?', 'status': 'open',
                  }
                ]
          });
        case '/v1/agri-market-seller/quotations':
          return jsonRes({
            'data': overrides?['quotations'] ??
                [
                  {
                    'id': 'q1', 'title': 'Vermicompost 5kg', 'number': 'QT-1',
                    'status': 'sent', 'unitPricePaisa': 18000, 'quantity': 10,
                    'discountPaisa': 1000, 'taxesPaisa': 3400, 'validUntil': '2026-12-31',
                    'buyerName': 'Ravi Kisan',
                  }
                ]
          });
        case '/v1/agri-market-seller/coupons':
          return jsonRes({
            'data': overrides?['coupons'] ??
                [
                  {'id': 'c1', 'code': 'HARVEST10', 'percentOff': 10, 'validUntil': '2026-12-31'}
                ]
          });
        case '/v1/agri-market-seller/earnings':
          return jsonRes({
            'salesRevenuePaisa': 125000, 'commissionPct': 2.0,
            'commissionPaisa': 2500, 'netPayoutPaisa': 122500, 'payoutHistory': []
          });
        case '/v1/agri-market-seller/reviews':
          return jsonRes({
            'data': overrides?['reviews'] ??
                [
                  {
                    'id': 'r1', 'reviewerName': 'Ravi Kisan', 'stars': 5,
                    'comment': 'Great quality vermicompost!', 'response': '',
                  }
                ]
          });
        case '/v1/agri-market-seller/reports/sales':
          return jsonRes(salesReport ??
              {
                'revenuePaisa': 125000, 'discountsPaisa': 3000, 'cancellations': 1,
                'returns': 0, 'ordersByStatus': {'delivered': 2}, 'topProducts': [],
                'daily': [], 'monthly': []
              });
        case '/v1/agri-market-seller/insights':
          return jsonRes({'demandForecast': null, 'pricingSuggestions': [], 'salesInsights': null});
        default:
          return jsonRes({'data': []});
      }
    });
  }

  Future<void> pumpPage(WidgetTester tester, Widget page, MockClient client,
      [Future<void> Function()? body]) async {
    await seedSession();
    await tester.binding.setSurfaceSize(const Size(900, 2000));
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
    testWidgets('renders stat tiles, alerts, ad performance, orders by status',
        (tester) async {
      await pumpPage(tester, const AmsDashboardPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Seller Dashboard'), findsOneWidget);
        expect(find.text('₹1250'), findsOneWidget); // revenuePaisa / 100
        expect(find.text('ORDERS RECEIVED'), findsOneWidget);
        expect(find.text('7'), findsOneWidget);
        expect(find.text('Alerts'), findsOneWidget);
        expect(find.text('LOW STOCK'), findsOneWidget);
        expect(find.text('Ad performance'), findsOneWidget);
        expect(find.text('IMPRESSIONS'), findsOneWidget);
        expect(find.text('1200'), findsOneWidget);
        expect(find.text('Orders by status'), findsOneWidget);
        expect(find.text('placed: 2'), findsOneWidget);
        expect(find.text('shipped: 3'), findsOneWidget);
      });
    });
  });

  group('Shop Profile', () {
    testWidgets('renders the form and the seller directory with Your shop',
        (tester) async {
      await pumpPage(tester, const AmsShopProfilePage(lang: 'en'), amsMock(), () async {
        expect(find.text('Shop Profile'), findsOneWidget);
        expect(find.text('Seller Profile & Shop'), findsOneWidget);
        expect(find.text('Shop name *'), findsOneWidget);
        expect(find.text('Added seller profiles (2)'), findsOneWidget);
        expect(find.text('Amit Agro Shop'), findsWidgets);
        expect(find.text('Your shop'), findsOneWidget);
        expect(find.textContaining('Delivers in: Baramati'), findsOneWidget);
      });
    });
  });

  group('My Products', () {
    testWidgets('renders product cards with stock chips; delete confirms',
        (tester) async {
      final log = <String>[];
      final client = amsMock(intercept: (request) async {
        log.add('${request.method} ${request.url.path}');
        if (request.method == 'DELETE') return jsonRes({}, 204);
        return null;
      });
      await pumpPage(tester, const AmsProductsPage(lang: 'en'), client, () async {
        expect(find.text('My Products'), findsOneWidget);
        expect(find.text('Vermicompost 5kg'), findsOneWidget);
        expect(find.text('Neem Oil 1L'), findsOneWidget);
        expect(find.text('Low stock'), findsOneWidget);
        expect(find.text('Out of stock'), findsOneWidget);
        expect(find.textContaining('Selling ₹180'), findsOneWidget);

        await tester.ensureVisible(find.text('Delete').first);
        await tester.tap(find.text('Delete').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('Delete "Vermicompost 5kg"?'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Delete').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(log, contains('DELETE /v1/my-products/p1'));
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('new-product dialog validates selling price ≤ MRP',
        (tester) async {
      await pumpPage(tester, const AmsProductsPage(lang: 'en'), amsMock(), () async {
        await tester.tap(find.text('New product'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Title *'), findsOneWidget);

        await tester.enterText(find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'MRP (₹) *'), '100');
        await tester.enterText(find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'Selling price (₹) *'), '120');
        await tester.pump();
        expect(find.text('Selling price must not exceed MRP.'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
      });
    });
  });

  group('Stock Management', () {
    testWidgets('renders alerts, current stock and movements', (tester) async {
      await pumpPage(tester, const AmsStockPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Stock Management'), findsOneWidget);
        expect(find.text('Low-stock alerts'), findsOneWidget);
        expect(find.text('Current stock (2)'), findsOneWidget);
        expect(find.text('Stock movements (1)'), findsOneWidget);
        expect(find.textContaining('fresh batch'), findsOneWidget);

        await tester.tap(find.text('Stock in / out entry').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Quantity *'), findsOneWidget);
        expect(find.text('Kind'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
      });
    });
  });

  group('Orders Received', () {
    testWidgets('renders status buckets and order cards', (tester) async {
      await pumpPage(tester, const AmsOrdersPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Orders Received'), findsOneWidget);
        expect(find.text('All'), findsOneWidget);
        expect(find.text('out for delivery'), findsOneWidget);
        expect(find.textContaining('Buyer: Ravi Kisan'), findsOneWidget);
        expect(find.textContaining('Total: ₹500'), findsOneWidget);
        expect(find.text('Accept order'), findsOneWidget);
        expect(find.text('Dispatch'), findsWidgets);
      });
    });
  });

  group('Enquiry Management', () {
    testWidgets('renders enquiry card; Respond opens the dialog and posts',
        (tester) async {
      final log = <String>[];
      Map<String, dynamic>? respondBody;
      final client = amsMock(intercept: (request) async {
        log.add('${request.method} ${request.url.path}');
        if (request.url.path == '/v1/agri-market-seller/enquiries/enq1/respond') {
          respondBody = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonRes({'ok': true});
        }
        return null;
      });
      await pumpPage(tester, const AmsEnquiriesPage(lang: 'en'), client, () async {
        expect(find.text('Enquiry Management'), findsOneWidget);
        expect(find.textContaining('Bulk rate for 50 bags?'), findsOneWidget);

        await tester.ensureVisible(find.text('Respond'));
        await tester.tap(find.text('Respond'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Your response to the farmer…'), findsOneWidget);
        await tester.enterText(
            find.byWidgetPredicate((w) =>
                w is TextField &&
                w.decoration?.labelText == 'Your response to the farmer…'),
            '170 per bag for 50 bags.');
        await tester.pump();
        await tester.tap(find.text('Send Response'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(log, contains('POST /v1/agri-market-seller/enquiries/enq1/respond'));
        expect(respondBody!['response'], '170 per bag for 50 bags.');
        await tester.pump(const Duration(seconds: 5));
      });
    });
  });

  group('Quotation Management', () {
    testWidgets('renders quotation card with price math', (tester) async {
      await pumpPage(tester, const AmsQuotationsPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Quotation Management'), findsOneWidget);
        expect(find.text('Vermicompost 5kg'), findsOneWidget);
        expect(find.textContaining('valid until 2026-12-31'), findsOneWidget);
        expect(find.textContaining('+ ₹34 taxes'), findsOneWidget);
        expect(find.text('Buyer: Ravi Kisan'), findsOneWidget);

        await tester.tap(find.text('New quotation'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Item *'), findsOneWidget);
        expect(find.text('Create Quotation'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
      });
    });
  });

  group('Offers & Discounts', () {
    testWidgets('renders coupon card and product offers', (tester) async {
      await pumpPage(tester, const AmsCouponsPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Offers & Discounts'), findsOneWidget);
        expect(find.text('HARVEST10'), findsOneWidget);
        expect(find.textContaining('10% off'), findsOneWidget);
        expect(find.textContaining('valid until 2026-12-31'), findsOneWidget);
        expect(find.text('Product offers'), findsOneWidget);
        expect(find.text('Set offer'), findsWidgets);
      });
    });
  });

  group('Earnings', () {
    testWidgets('renders revenue / commission / net payout tiles', (tester) async {
      await pumpPage(tester, const AmsEarningsPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Earnings'), findsOneWidget);
        expect(find.text('SALES REVENUE'), findsOneWidget);
        expect(find.text('₹1250'), findsOneWidget);
        expect(find.text('COMMISSION (2.0%)'), findsOneWidget);
        expect(find.text('− ₹25'), findsOneWidget);
        expect(find.text('NET PAYOUT'), findsOneWidget);
        expect(find.text('₹1225'), findsOneWidget);
        expect(find.text('Payout history (0)'), findsOneWidget);
        expect(find.text('No payouts yet.'), findsOneWidget);
      });
    });
  });

  group('Reviews', () {
    testWidgets('renders review card with Respond action', (tester) async {
      await pumpPage(tester, const AmsReviewsPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Reviews'), findsOneWidget);
        expect(find.text('Great quality vermicompost!'), findsOneWidget);
        expect(find.text('Respond to review'), findsOneWidget);

        await tester.tap(find.text('Respond to review'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Your public response…'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
      });
    });

    testWidgets('empty state is verbatim', (tester) async {
      await pumpPage(
        tester,
        const AmsReviewsPage(lang: 'en'),
        amsMock(overrides: {'reviews': const []}),
        () async {
          expect(find.text('No verified-purchase reviews yet.'), findsOneWidget);
        },
      );
    });
  });

  group('Reports', () {
    testWidgets('renders the four tiles and empty top-products state',
        (tester) async {
      await pumpPage(
        tester,
        const AmsReportsPage(lang: 'en'),
        amsMock(salesReport: const {
          'revenuePaisa': 0, 'discountsPaisa': 0, 'cancellations': 0,
          'returns': 0, 'ordersByStatus': {}, 'topProducts': [],
          'daily': [], 'monthly': []
        }),
        () async {
          expect(find.text('Reports'), findsOneWidget);
          expect(find.text('REVENUE'), findsOneWidget);
          expect(find.text('DISCOUNTS'), findsOneWidget);
          expect(find.text('CANCELLATIONS'), findsOneWidget);
          expect(find.text('RETURNS'), findsOneWidget);
          expect(find.text('No sales yet.'), findsOneWidget);
        },
      );
    });
  });

  group('Insights', () {
    testWidgets('renders demand forecast unlock text and empty sections',
        (tester) async {
      await pumpPage(tester, const AmsInsightsPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Insights'), findsOneWidget);
        expect(find.text('Demand forecast'), findsOneWidget);
        expect(find.text('Sell for a month to unlock the demand forecast.'),
            findsOneWidget);
        expect(find.text('Pricing suggestions'), findsOneWidget);
        expect(find.text('Sales insights'), findsOneWidget);
        expect(find.text('No sales data yet.'), findsWidgets);
      });
    });
  });
}
