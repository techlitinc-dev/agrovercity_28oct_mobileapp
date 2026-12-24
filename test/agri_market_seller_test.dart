import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/link.dart';
// ignore: depend_on_referenced_packages
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_coupons_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_enquiries_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_orders_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_products_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_quotations_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_shop_profile_page.dart';
import 'package:agrovercity_mobile/screens/agri_market_seller/ams_stock_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Agri Market Seller module (docs/04 — /agriMarketSeller* parity,
/// mainfeatures.md §3.8): rendering + key interactions for all 12 surfaces
/// against mocked /v1/agri-market-seller/* + /v1/my-products.
/// Captures url_launcher calls so Send-via-WhatsApp can be asserted.
class FakeUrlLauncher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final List<String> launched = [];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launch(
    String url, {
    required bool useSafariVC,
    required bool useWebView,
    required bool enableJavaScript,
    required bool enableDomStorage,
    required bool universalLinksOnly,
    required Map<String, String> headers,
    String? webOnlyWindowName,
  }) async {
    launched.add(url);
    return true;
  }
}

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
                    'message': 'Bulk rate for 50 bags?', 'status': 'pending',
                  }
                ]
          });
        case '/v1/agri-market-seller/quotations':
          if (overrides?.containsKey('quotations') ?? false) {
            return jsonRes({'data': overrides!['quotations']});
          }
          return jsonRes({
            'data': [
              {
                'id': 'q1', 'number': 'QT-1', 'status': 'sent',
                'items': [{'title': 'Vermicompost 5kg', 'unitPricePaisa': 18000, 'quantity': 10}],
                'subtotalPaisa': 180000, 'discountPaisa': 1000, 'taxesPaisa': 3400, 'totalPaisa': 182400,
                'validUntil': '2026-12-31', 'buyerUid': 'buyer-9', 'buyerName': 'Ravi Kisan',
                'createdAt': '2026-12-20T10:00:00Z',
              }
            ]
          });
        case '/v1/agri-market-seller/coupons':
          if (overrides?.containsKey('coupons') ?? false) {
            return jsonRes({'data': overrides!['coupons']});
          }
          return jsonRes({
            'data': [
              {'id': 'c1', 'code': 'HARVEST10', 'percentOff': 10, 'discountPaisa': 0, 'validUntil': '2026-12-31', 'active': true, 'usedCount': 2},
              {'id': 'c2', 'code': 'OLD20', 'percentOff': 20, 'discountPaisa': 0, 'validUntil': '2020-01-01', 'active': false, 'usedCount': 0},
            ]
          });
        default:
          return jsonRes({'data': []});
      }
    });
  }

  Future<void> pumpPage(WidgetTester tester, Widget page, MockClient client,
      [Future<void> Function()? body, Map<String, String>? prefill]) async {
    await seedSession();
    if (prefill != null) {
      final prefs = await SharedPreferences.getInstance();
      for (final e in prefill.entries) {
        await prefs.setString(e.key, e.value);
      }
    }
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
    testWidgets('2026-12-23: Coming Soon placeholder — no backend calls, name highlighted', (tester) async {
      final paths = <String>[];
      final client = amsMock(intercept: (request) async {
        paths.add(request.url.path);
        return null;
      });
      await pumpPage(tester, const AmsOrdersPage(lang: 'en'), client, () async {
        expect(find.text('Orders Received'), findsOneWidget);
        expect(find.text('Coming Soon'), findsOneWidget);
        expect(find.textContaining('once the marketplace launches'), findsOneWidget);
        // zero backend traffic from this page
        expect(paths.where((p) => p.startsWith('/v1/')), isEmpty);
      });
    });
  });

  group('Enquiry Management', () {
    testWidgets('2026-12-23: Coming Soon placeholder — no backend calls, name highlighted', (tester) async {
      final paths = <String>[];
      final client = amsMock(intercept: (request) async {
        paths.add(request.url.path);
        return null;
      });
      await pumpPage(tester, const AmsEnquiriesPage(lang: 'en'), client, () async {
        expect(find.text('Enquiry Management'), findsOneWidget);
        expect(find.text('Coming Soon'), findsOneWidget);
        expect(find.textContaining('once the marketplace launches'), findsOneWidget);
        expect(paths.where((p) => p.startsWith('/v1/')), isEmpty);
      });
    });
  });

  group('Quotation Management', () {
    testWidgets('two tabs; Saved Quotations lists server rows with WhatsApp share',
        (tester) async {
      final fake = FakeUrlLauncher();
      final orig = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = fake;
      addTearDown(() => UrlLauncherPlatform.instance = orig);
      await pumpPage(tester, const AmsQuotationsPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Quotation Management'), findsOneWidget);
        // 2026-12-23 tabbed view.
        expect(find.text('New quotation'), findsWidgets);
        expect(find.text('Saved Quotations (1)'), findsOneWidget);

        await tester.tap(find.text('Saved Quotations (1)'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Vermicompost 5kg'), findsOneWidget);
        expect(find.textContaining('valid until 2026-12-31'), findsOneWidget);
        expect(find.textContaining('+ ₹34 taxes'), findsOneWidget);
        expect(find.text('Buyer: Ravi Kisan'), findsOneWidget);

        // Send via WhatsApp → share dialog → wa.me launch.
        await tester.tap(find.text('Send via WhatsApp'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('Buyer WhatsApp number'), findsOneWidget);
        await tester.enterText(
            find.byWidgetPredicate(
                (w) => w is TextField && w.decoration?.labelText == 'Buyer WhatsApp number'),
            '9876501234');
        await tester.pump();
        await tester.tap(find.text('WhatsApp'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(fake.launched, hasLength(1));
        expect(fake.launched.single, startsWith('https://wa.me/919876501234?text='));
        expect(Uri.decodeComponent(fake.launched.single), contains('Quotation QT-1'));
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('Saved Quotations survive the server list 500 via per-id fetch + local copy',
        (tester) async {
      const savedKey = 'ams_saved_quotations';
      final localQuotation = jsonEncode([
        {
          'id': 'qt-local', 'number': 'QS-LOCAL-1', 'status': 'sent',
          'items': [{'title': 'Neem Oil 1L', 'unitPricePaisa': 39900, 'quantity': 3}],
          'subtotalPaisa': 119700, 'discountPaisa': 0, 'taxesPaisa': 0, 'totalPaisa': 119700,
          'validUntil': '2027-01-31', 'createdAt': '2026-12-23T06:00:00Z',
        }
      ]);
      final client = amsMock(intercept: (request) async {
        if (request.url.path == '/v1/agri-market-seller/quotations') {
          // The live server list endpoint 500s (gapmodule0 #57).
          return http.Response.bytes(utf8.encode('Internal Server Error'), 500,
              headers: {'content-type': 'application/json; charset=utf-8'});
        }
        if (request.url.path == '/v1/agri-market-seller/quotations/qt-local') {
          return jsonRes({
            'id': 'qt-local', 'number': 'QS-LOCAL-1', 'status': 'sent',
            'items': [{'title': 'Neem Oil 1L', 'unitPricePaisa': 39900, 'quantity': 3}],
            'subtotalPaisa': 119700, 'discountPaisa': 0, 'taxesPaisa': 0, 'totalPaisa': 119700,
            'validUntil': '2027-01-31', 'createdAt': '2026-12-23T06:00:00Z',
          });
        }
        return null;
      });
      await pumpPage(tester, const AmsQuotationsPage(lang: 'en'), client, () async {
        // The error banner + fallback list live on the Saved tab.
        await tester.tap(find.text('Saved Quotations (1)'));
        await tester.pump(const Duration(milliseconds: 500));
        // Honest error banner instead of a fake empty list…
        expect(find.textContaining('The quotations list is unavailable'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        // …and the locally saved quotation still renders.
        expect(find.text('Neem Oil 1L'), findsOneWidget);
        expect(find.textContaining('= ₹1197'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      }, {savedKey: localQuotation});
    });

    testWidgets('New quotation create saves locally and lands on the Saved tab',
        (tester) async {
      Map<String, dynamic>? postBody;
      final client = amsMock(intercept: (request) async {
        if (request.method == 'POST' && request.url.path == '/v1/agri-market-seller/quotations') {
          postBody = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonRes({
            'id': 'qt-new', 'number': 'QS-202612-0009', 'status': 'sent',
            'items': postBody!['items'], 'subtotalPaisa': 45000, 'discountPaisa': 0,
            'taxesPaisa': 0, 'totalPaisa': 45000, 'validUntil': postBody!['validUntil'],
            'createdAt': '2026-12-23T07:00:00Z',
          }, 201);
        }
        return null;
      });
      await pumpPage(tester, const AmsQuotationsPage(lang: 'en'), client, () async {
        await tester.tap(find.text('New quotation').last); // tab pill
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('New quotation').last); // card button
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Item *'),
            'Seed Tray');
        await tester.enterText(
            find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Unit price (₹) *'), '45');
        await tester.enterText(
            find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Quantity *'), '10');
        await tester.pump();
        await tester.tap(find.text('Create Quotation'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(postBody!['items'], [
          {'title': 'Seed Tray', 'unitPricePaisa': 4500, 'quantity': 10}
        ]);
        // Lands on the Saved tab with the new quotation visible…
        expect(find.text('Saved Quotations (2)'), findsOneWidget);
        expect(find.text('Seed Tray'), findsOneWidget);
        // …and persisted locally for when the server list is down.
        final prefs = await SharedPreferences.getInstance();
        final saved = jsonDecode(prefs.getString('ams_saved_quotations')!) as List;
        expect(saved.any((q) => (q as Map)['id'] == 'qt-new'), isTrue);
        await tester.pump(const Duration(seconds: 5));
      });
    });
  });

  group('Offers & Discounts', () {
    testWidgets('2026-12-23: All/Active/Expired filters, expired grouping, deactivate, offers under All only',
        (tester) async {
      await pumpPage(tester, const AmsCouponsPage(lang: 'en'), amsMock(), () async {
        expect(find.text('Offers & Discounts'), findsOneWidget);
        // Only All / Active / Expired pills — the %-off / ₹-off pills are gone.
        expect(find.text('All (2)'), findsOneWidget);
        expect(find.text('Active (1)'), findsOneWidget);
        expect(find.text('Expired (1)'), findsOneWidget);
        expect(find.text('%-off'), findsNothing);
        expect(find.text('₹-off'), findsNothing);
        // Default All shows both coupons + the Product offers section.
        expect(find.text('HARVEST10'), findsOneWidget);
        expect(find.text('OLD20'), findsOneWidget);
        expect(find.text('EXPIRED'), findsOneWidget);
        expect(find.text('ACTIVE'), findsOneWidget);
        expect(find.text('Product offers'), findsOneWidget);

        // Active filter: only the live coupon, no product offers section.
        await tester.tap(find.text('Active (1)'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('HARVEST10'), findsOneWidget);
        expect(find.text('OLD20'), findsNothing);
        expect(find.text('Product offers'), findsNothing);

        // Expired filter: only the date-expired coupon.
        await tester.tap(find.text('Expired (1)'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('OLD20'), findsOneWidget);
        expect(find.text('HARVEST10'), findsNothing);
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('deactivate moves a live coupon out of Active into Expired with a DEACTIVATED chip',
        (tester) async {
      await pumpPage(tester, const AmsCouponsPage(lang: 'en'), amsMock(), () async {
        // Deactivate HARVEST10 via its card action + confirm dialog.
        await tester.tap(find.byKey(const ValueKey('deactivate_HARVEST10')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Deactivate coupon?'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Deactivate'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('DEACTIVATED'), findsOneWidget);

        // Counts flipped: Active 0, Expired 2.
        expect(find.text('Active (0)'), findsOneWidget);
        expect(find.text('Expired (2)'), findsOneWidget);

        // Expired view now carries both coupons; Active is empty.
        await tester.tap(find.text('Expired (2)'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('HARVEST10'), findsOneWidget);
        expect(find.text('OLD20'), findsOneWidget);

        // Binding persisted for the next launch.
        final prefs = await SharedPreferences.getInstance();
        final deactivated = jsonDecode(prefs.getString('ams_deactivated_coupons')!) as List;
        expect(deactivated, contains('HARVEST10'));
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('product offer form: MRP read-only, percent auto-calculates the offer price', (tester) async {
      Map<String, dynamic>? pricingBody;
      final client = amsMock(intercept: (request) async {
        if (request.method == 'PUT' && request.url.path == '/v1/agri-market-seller/products/p1/pricing') {
          pricingBody = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonRes({'ok': true});
        }
        return null;
      });
      await pumpPage(tester, const AmsCouponsPage(lang: 'en'), client, () async {
        expect(find.textContaining('Real price ₹220'), findsOneWidget); // p1 MRP
        expect(find.textContaining('No offer'), findsWidgets);
        await tester.tap(find.text('Set offer').first); // p1 (220 MRP)
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // MRP row is shown; the live preview computes the offer price.
        expect(find.textContaining('Real price (MRP): ₹220'), findsOneWidget);
        expect(find.textContaining('No offer — the product sells at MRP.'), findsOneWidget);
        await tester.enterText(
            find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Discount (%)'), '10');
        await tester.pump();
        expect(find.textContaining('Offer price: ₹198'), findsOneWidget); // 220 * 0.9
        await tester.tap(find.text('Save Offer'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(pricingBody, {'offerPrice': 198, 'discountPercent': 10.0});
        // Card now shows MRP + offer + percent from the device binding.
        expect(find.textContaining('MRP ₹220 · offer ₹198 · 10% off'), findsOneWidget);
        // Binding persisted.
        final prefs = await SharedPreferences.getInstance();
        final offers = jsonDecode(prefs.getString('ams_product_offers')!) as Map;
        expect(offers['p1'], {'percent': 10.0, 'offerPrice': 198});
        await tester.pump(const Duration(seconds: 5));
      });
    });

    testWidgets('create coupon with Applies-to product sends productId and records the binding',
        (tester) async {
      Map<String, dynamic>? postBody;
      Map<String, dynamic>? created;
      final client = amsMock(intercept: (request) async {
        if (request.method == 'POST' && request.url.path == '/v1/agri-market-seller/coupons') {
          postBody = jsonDecode(request.body) as Map<String, dynamic>;
          created = {'id': 'c9', 'code': postBody!['code'], 'percentOff': postBody!['percentOff'], 'validUntil': postBody!['validUntil'], 'discountPaisa': 0, 'active': true, 'usedCount': 0};
          return jsonRes(created!, 201);
        }
        if (request.url.path == '/v1/agri-market-seller/coupons' && created != null) {
          return jsonRes({
            'data': [
              {'id': 'c1', 'code': 'HARVEST10', 'percentOff': 10, 'discountPaisa': 0, 'validUntil': '2026-12-31', 'active': true, 'usedCount': 2},
              created!,
            ]
          });
        }
        return null;
      });
      await pumpPage(tester, const AmsCouponsPage(lang: 'en'), client, () async {
        await tester.tap(find.text('Create coupon'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'CODE *'),
            'PATATO5');
        await tester.enterText(
            find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Discount (%) *'), '5');
        await tester.pump();
        // Applies to → pick a specific product.
        await tester.tap(find.byKey(const ValueKey('couponAppliesTo')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Vermicompost 5kg').last);
        await tester.pump();
        await tester.tap(find.text('Create Coupon'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(postBody!['code'], 'PATATO5');
        expect(postBody!['percentOff'], 5);
        expect(postBody!['productId'], 'p1'); // forward-compatible extra
        // Binding persisted + shown on the card.
        final prefs = await SharedPreferences.getInstance();
        final bindings = jsonDecode(prefs.getString('ams_coupon_products')!) as Map;
        expect(bindings['PATATO5'], 'p1');
        expect(find.text('Applies to: Vermicompost 5kg'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
    });
  });

}
