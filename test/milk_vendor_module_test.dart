import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/milk_vendor/customer_passbook_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_analytics_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_bills_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_clients_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_and_rates_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/punch_sheet_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/todays_schedule_page.dart';

/// Milk Vendor module pages (docs/09) against a mocked /v1/milk-vendor/*
/// (+ /v1/milk-seller/analytics) backend.
void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> client() => {
        'id': 'cl-1',
        'name': 'Ramesh Patil',
        'phone': '+919812345678',
        'milkType': 'Cow',
        'defaultLiters': 3,
        'status': 'active',
      };

  Map<String, dynamic> analytics() => {
        'month': '2026-12',
        'clients': {'total': 6, 'active': 5, 'newThisMonth': 1},
        'today': {'expectedDeliveries': 5, 'deliveredCount': 3, 'missedCount': 1, 'liters': 14.5, 'expectedLiters': 22},
        'monthToDate': {'deliveredDays': 8, 'missedDays': 1, 'liters': 180},
      };

  Future<http.Response> handleMilk(http.Request req) async {
    switch (req.url.path) {
      case '/v1/milk-vendor/today':
        return jsonResp({
          'date': '2026-12-09',
          'expectedDeliveries': 1,
          'deliveries': [
            {'clientId': 'cl-1', 'liters': 3, 'id': 'dl-1'},
          ],
        }, 200);
      case '/v1/milk-seller/analytics':
        return jsonResp(analytics(), 200);
      case '/v1/milk-vendor/clients':
        return jsonResp({'data': [client()]}, 200);
      case '/v1/milk-vendor/deliveries':
        return jsonResp({
          'data': [
            {'id': 'dl-1', 'clientId': 'cl-1', 'date': '2026-12-09', 'liters': 3, 'corrected': true},
          ],
        }, 200);
      case '/v1/milk-vendor/products':
        return jsonResp({'data': [{'id': 'pr-1', 'name': 'Cow Milk', 'ratePerLiterRupees': 60}]}, 200);
      case '/v1/milk-vendor/rates':
        return jsonResp({
          'data': [{'productName': 'Cow Milk', 'ratePerLiterRupees': 62, 'effectiveFrom': '2026-12-01'}],
        }, 200);
      case '/v1/milk-vendor/bills':
        return jsonResp({
          'data': [
            {'id': 'bl-1', 'clientName': 'Ramesh Patil', 'month': '2026-11', 'totalLiters': 90, 'amountRupees': 5580, 'status': 'open'},
          ],
        }, 200);
      case '/v1/milk-vendor/payments':
        return jsonResp({
          'data': [
            {'id': 'pay-1', 'clientName': 'Ramesh Patil', 'date': '2026-11-30', 'amountRupees': 5000},
          ],
        }, 200);
      case '/v1/milk-vendor/clients/cl-1/calendar':
        return jsonResp({
          'data': [
            {'date': '2026-12-08', 'delivered': true},
            {'date': '2026-12-07', 'delivered': false},
          ],
        }, 200);
      default:
        return jsonResp({'error': {'code': 'X'}}, 500);
    }
  }

  MockClient milkMock() => MockClient(handleMilk);

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': fakeAccess});
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, () => mock ?? milkMock());
  }

  group('MilkDashboardPage', () {
    testWidgets('today + month tiles render from analytics', (tester) async {
      await pumpPage(tester, const MilkDashboardPage());
      expect(find.text('Expected'), findsOneWidget);
      expect(find.text('14.5L'), findsOneWidget);
      expect(find.text('Month to date'), findsOneWidget);
      expect(find.text('180'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('TodaysSchedulePage', () {
    testWidgets('run rows with saved state + Save Day bulk CTA', (tester) async {
      await pumpPage(tester, const TodaysSchedulePage());
      expect(find.text('Ramesh Patil'), findsOneWidget);
      expect(find.text('Save Day → (1/1)'), findsOneWidget);
      expect(find.text('✓'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('bulk save posts entries to /deliveries/bulk', (tester) async {
      String? body;
      final mockFresh = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/deliveries/bulk') {
          body = req.body;
          return jsonResp({'ok': true}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/today') {
          return jsonResp({'date': '2026-12-09', 'expectedDeliveries': 1, 'deliveries': []}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const TodaysSchedulePage(), mock: mockFresh, act: () async {
        expect(find.text('Save Day → (0/1)'), findsOneWidget);
        await tester.tap(find.textContaining('Save Day'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(body, isNotNull);
        final decoded = jsonDecode(body!) as Map<String, dynamic>;
        expect(decoded['entries'], [
          {'clientId': 'cl-1', 'liters': 3},
        ]);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkClientsPage', () {
    testWidgets('deactivate posts to clients/{id}/deactivate', (tester) async {
      String? path;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/clients/cl-1/deactivate') {
          path = req.url.path;
          return jsonResp({'ok': true}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkClientsPage(), mock: mock, act: () async {
        await tester.tap(find.byTooltip('Deactivate'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Deactivate'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(path, '/v1/milk-vendor/clients/cl-1/deactivate');
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('client row + calendar sheet with dots', (tester) async {
      await pumpPage(tester, const MilkClientsPage(), act: () async {
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.textContaining('Cow · 3L'), findsOneWidget);
        await tester.tap(find.text('Calendar'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Delivery calendar — Ramesh Patil'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkPunchSheetPage', () {
    testWidgets('correction pill + Correct opens reason-mandatory dialog', (tester) async {
      String? patchBody;
      String? patchPath;
      final mock = MockClient((req) async {
        if (req.method == 'PATCH' && req.url.path.startsWith('/v1/milk-vendor/deliveries/')) {
          patchPath = req.url.path;
          patchBody = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkPunchSheetPage(), mock: mock, act: () async {
        expect(find.text('Corrected'), findsOneWidget);
        await tester.tap(find.text('Correct'));
        await tester.pump(const Duration(milliseconds: 400));

        await tester.tap(find.widgetWithText(ElevatedButton, 'Correct'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(patchBody, isNull); // reason mandatory
        await tester.enterText(find.widgetWithText(TextField, 'Reason (required) *'), 'Remeasured');
        await tester.enterText(find.widgetWithText(TextField, 'Litres *'), '3.5');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Correct'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(patchPath, '/v1/milk-vendor/deliveries/dl-1');
        expect(jsonDecode(patchBody!), {'liters': 3.5, 'reason': 'Remeasured'});
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkBillsPage', () {
    testWidgets('bills + payments tabs render', (tester) async {
      await pumpPage(tester, const MilkBillsPage(), act: () async {
        expect(find.text('Ramesh Patil · 2026-11'), findsOneWidget);
        expect(find.text('₹5580'), findsOneWidget);
        await tester.tap(find.textContaining('Payments (1)'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('₹5000'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkBillsPage share actions', () {
    testWidgets('share-event posts the chosen channel', (tester) async {
      String? body;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/bills/bl-1/share-event') {
          body = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        await tester.tap(find.byTooltip('Share Event'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('WhatsApp').first);
        await tester.pump(const Duration(milliseconds: 500));
        expect(body, isNotNull);
        expect(jsonDecode(body!), {'channel': 'whatsapp'});
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('CustomerPassbookPage', () {
    testWidgets('merged deliveries + payments ledger, newest first', (tester) async {
      await pumpPage(tester, const CustomerPassbookPage());
      expect(find.text('Milk delivery'), findsOneWidget);
      expect(find.text('Payment received'), findsOneWidget);
      expect(find.text('+3.0L'), findsOneWidget);
      expect(find.text('₹5000'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkAndRatesPage', () {
    testWidgets('products + append-only rates render', (tester) async {
      await pumpPage(tester, const MilkAndRatesPage(), act: () async {
        expect(find.text('Cow Milk'), findsWidgets);
        expect(find.text('₹60/L'), findsOneWidget);
        await tester.tap(find.textContaining('Rates (1)'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('₹62/L'), findsOneWidget);
        expect(find.textContaining('Effective 2026-12-01'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkAnalyticsPage', () {
    testWidgets('collection vs payment tiles render', (tester) async {
      await pumpPage(tester, const MilkAnalyticsPage());
      expect(find.text('Collections vs payments'), findsOneWidget);
      expect(find.textContaining('Delivery analytics · 2026-12'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
