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
import 'package:agrovercity_mobile/screens/milk_vendor/monthly_billing_page.dart';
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
        'defaultProductId': 'pr-1',
        'ratePaisaPerUnit': 6000,
        'createdAt': '2026-12-01T10:00:00+00:00',
        'updatedAt': '2026-12-09T10:00:00+00:00',
        'scheduleType': 'daily',
        'defaultShift': 'morning',
        'pauseRanges': [
          {'startDate': '2026-12-05', 'endDate': '2026-12-08', 'reason': 'gone to village'}
        ],
      };

  Map<String, dynamic> analytics() => {
        'month': '2026-12',
        'clients': {'total': 6, 'active': 5, 'newThisMonth': 1},
        'monthToDate': {'deliveredDays': 8, 'missedDays': 1, 'liters': 180},
        'money': {'billedRupees': 6400, 'collectedRupees': 5000, 'outstandingRupees': 1400},
        'topClients': [{'name': 'Ramesh Patil', 'billedRupees': 5580}],
        'monthlyTrend': [
          {'month': '2026-12', 'liters': 180},
          {'month': '2026-11', 'liters': 165},
        ],
      };

  Future<http.Response> handleMilk(http.Request req) async {
    switch (req.url.path) {
      case '/v1/milk-vendor/today':
        return jsonResp({
          'date': '2026-12-09',
          'summary': {
            'requiredCount': 5,
            'deliveredCount': 3,
            'totalQuantityMilliLitres': 14500,
            'collectionValuePaisa': 87000,
          },
          'rows': [
            {'clientId': 'cl-1', 'name': 'Ramesh Patil', 'entryId': 'dl-1', 'quantityMilliLitres': 3000},
            {'clientId': 'cl-2', 'name': 'Sunita Kadam', 'quantityMilliLitres': 2000},
          ],
        }, 200);
      case '/v1/milk-seller/analytics':
        return jsonResp(analytics(), 200);
      case '/v1/milk-vendor/clients':
        return jsonResp({'data': [client()]}, 200);
      case '/v1/milk-vendor/deliveries':
        return jsonResp({
          'data': [
            {
              'id': 'dl-1', 'clientId': 'cl-1', 'date': '2026-12-09', 'liters': 3,
              'corrected': true, 'appliedRatePaisaPerUnit': 6000, 'productId': 'pr-1',
            },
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
            {'id': 'bl-1', 'clientName': 'Ramesh Patil', 'month': '2026-12', 'totalLiters': 90, 'amountRupees': 5580, 'status': 'open', 'balancePaisa': 5800, 'grossTotalPaisa': 558000, 'periodEnd': '2026-12-31'},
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


  /// Dropdown selections can leave the menu's barrier route alive in the
  /// test environment (the item's onChanged fires but the menu pop is
  /// consumed oddly) — tapping the top-left corner dismisses it exactly like
  /// a user tapping outside.
  Future<void> selectDropdownItem(WidgetTester tester, Type fieldType, String fieldLabel, String itemText) async {
    await tester.tap(find.widgetWithText(fieldType, fieldLabel));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text(itemText).last);
    await tester.pump(const Duration(milliseconds: 300));
    // In the test environment the menu can stay open after the item tap
    // (onChanged fires but the menu route lingers) — tap outside to close
    // it, exactly like a user would.
    for (var i = 0; i < 3 && find.byType(DropdownMenuItem).evaluate().isNotEmpty; i++) {
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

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
    testWidgets('eight stat cards + due today + go-to render', (tester) async {
      await pumpPage(tester, const MilkDashboardPage(), act: () async {
        // First row: today's run
        expect(find.text('Scheduled today'), findsOneWidget);
        expect(find.text('5'), findsWidgets); // requiredCount
        expect(find.text('Delivered'), findsWidgets);
        expect(find.text('3'), findsWidgets); // deliveredCount
        expect(find.text('Milk delivered'), findsOneWidget);
        expect(find.text('14.5L'), findsOneWidget);
        expect(find.text('Collection value'), findsOneWidget);
        expect(find.text('₹870'), findsOneWidget);
        // Second row: money
        expect(find.text('Active clients'), findsOneWidget);
        expect(find.text('Open bills'), findsOneWidget);
        expect(find.text('Outstanding'), findsWidgets);
        expect(find.text('₹58'), findsOneWidget); // 5800 paisa
        expect(find.text('Billed this month'), findsOneWidget);
        // Due today: Sunita Kadam has no entryId → pending
        expect(find.text('Due today'), findsOneWidget);
        expect(find.text('Sunita Kadam'), findsOneWidget);
        // Go-to grid
        expect(find.text('Go to'), findsOneWidget);
        expect(find.text('Todays Schedule'), findsOneWidget);
        expect(find.text('Punch Sheet'), findsOneWidget);
        expect(find.text('Delivery Analytics'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('TodaysSchedulePage', () {
    testWidgets('run rows with saved state + Save Day bulk CTA', (tester) async {
      await pumpPage(tester, const TodaysSchedulePage());
      expect(find.text('Ramesh Patil'), findsOneWidget);
      expect(find.text('Save Day → (1/1)'), findsOneWidget);
      // saved rows stay editable — the button reads Update (2026-12-19 fix)
      expect(find.text('Update'), findsOneWidget);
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
          {
            'clientId': 'cl-1',
            'productId': 'pr-1',
            'quantityMilliLitres': 3000,
            'ratePaisaPerUnit': 6000,
          },
        ]);
        expect(decoded['shift'], isNotNull);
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
        // Corrections live in the Deliveries tab of the desk.
        await tester.tap(find.text('Deliveries'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Delivery Entries (1)'), findsOneWidget);
        expect(find.text('Corrected'), findsOneWidget);
        await tester.tap(find.byTooltip('Correct'));
        await tester.pump(const Duration(milliseconds: 400));

        await tester.tap(find.widgetWithText(ElevatedButton, 'Correct'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(patchBody, isNull); // reason mandatory
        await tester.enterText(find.widgetWithText(TextField, 'Reason (required) *'), 'Remeasured');
        await tester.enterText(find.widgetWithText(TextField, 'Litres *'), '3.5');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Correct'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(patchPath, '/v1/milk-vendor/deliveries/dl-1');
        expect(jsonDecode(patchBody!), {
          'quantityMilliLitres': 3500,
          'ratePaisaPerUnit': 6000,
          'correctionReason': 'Remeasured',
        });
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkBillsPage', () {
    testWidgets('bills + payments tabs render', (tester) async {
      await pumpPage(tester, const MilkBillsPage(), act: () async {
        expect(find.text('Ramesh Patil · 2026-12'), findsOneWidget);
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
    testWidgets('website parity: renders the Milk Seller Desk titled Customer Passbook on Clients tab',
        (tester) async {
      await pumpPage(tester, const CustomerPassbookPage(), act: () async {
        expect(find.text('Customer Passbook'), findsOneWidget);
        expect(find.text('Delivery Clients (1)'), findsOneWidget);
        expect(find.text('Deliveries'), findsOneWidget);
        expect(find.text('Bills'), findsOneWidget);
        expect(find.text('Analytics'), findsOneWidget);
        // Clients tab shows the delivery client + Add client action.
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.text('Add client'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('TodaysSchedulePage — trimmed desk (2026-12-19 user decision)', () {
    testWidgets('keeps only Today + Settings tabs', (tester) async {
      await pumpPage(tester, const TodaysSchedulePage(), act: () async {
        expect(find.text('Today'), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Clients'), findsNothing);
        expect(find.text('Bills'), findsNothing);
        expect(find.text('Milk & Rates'), findsNothing);
        // Today tab content still renders
        expect(find.text('Save Day'), findsNothing); // full label has counts
        expect(find.textContaining('Save Day'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Punch Sheet — Record Delivery Entry & Monthly Bills (2026-12-19)', () {
    testWidgets('record entry posts the verified contract with default liters + note',
        (tester) async {
      Map<String, dynamic>? body;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/deliveries') {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'dl-new'}}, 201);
        }
        return handleMilk(req);
      });
      final today = DateTime.now().toIso8601String().substring(0, 10);
      await pumpPage(tester, const MilkPunchSheetPage(), mock: mock, act: () async {
        await tester.tap(find.text('Deliveries'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Record Delivery Entry'));
        await tester.pump(const Duration(milliseconds: 400));
        await selectDropdownItem(
            tester, DropdownButtonFormField<String>, 'Client *', 'Ramesh Patil');
        // liters left blank → client default (3 L)
        await tester.enterText(find.widgetWithText(TextField, 'Note'), 'late delivery');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save Entry'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(body, isNotNull);
        expect(body!['clientId'], 'cl-1');
        expect(body!['date'], today);
        expect(body!['status'], 'delivered');
        expect(body!['productId'], 'pr-1');
        expect(body!['ratePaisaPerUnit'], 6000);
        expect(body!['quantityMilliLitres'], 3000); // default 3 L
        expect(body!['notes'], 'late delivery');
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('record entry maps Missed/Holiday to the server skipped status',
        (tester) async {
      final bodies = <Map<String, dynamic>>[];
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/deliveries') {
          bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
          return jsonResp({'data': {'id': 'dl-skip'}}, 201);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkPunchSheetPage(), mock: mock, act: () async {
        await tester.tap(find.text('Deliveries'));
        await tester.pump(const Duration(milliseconds: 400));
        for (final statusLabel in ['Missed', 'Holiday']) {
          await tester.tap(find.text('Record Delivery Entry'));
          await tester.pump(const Duration(milliseconds: 400));
          await selectDropdownItem(
              tester, DropdownButtonFormField<String>, 'Client *', 'Ramesh Patil');
          await selectDropdownItem(
              tester, DropdownButtonFormField<String>, 'Status', statusLabel);
          await tester.tap(find.widgetWithText(ElevatedButton, 'Save Entry'));
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpAndSettle();
        }
        expect(bodies.length, 2);
        for (final b in bodies) {
          expect(b['status'], 'skipped'); // server enum — missed/holiday 422
          expect(b['quantityMilliLitres'], 0);
        }
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('monthly billing: month picker, generate payload + bills table',
        (tester) async {
      Map<String, dynamic>? genBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/bills') {
          genBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'mb-9'}}, 201);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MonthlyBillingPage(embedded: true), mock: mock, act: () async {
        expect(find.text('Generate Monthly Bill'), findsOneWidget);
        // website month picker shows "December 2026"
        expect(find.text('December 2026'), findsOneWidget);
        // table with the exact website columns
        for (final col in ['BILL', 'CLIENT', 'MONTH', 'AMOUNT', 'PAID', 'STATUS', 'ACTIONS']) {
          expect(find.text(col), findsOneWidget);
        }
        expect(find.text('bl-1'), findsOneWidget); // Bill column (id fallback)
        expect(find.text('2026-12'), findsOneWidget); // Month column
        expect(find.text('₹5580'), findsOneWidget); // grossTotalPaisa ÷ 100
        // pick a different month via the picker
        await tester.tap(find.text('December 2026'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('2026'), findsOneWidget); // year nav
        await tester.tap(find.text('Mar'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('March 2026'), findsOneWidget);
        // generate with the picked month
        await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Client *'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Ramesh Patil').last);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
            find.widgetWithText(TextField, 'Adjustment ₹ (+/-)'), '-50');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Generate Bill'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(genBody, isNotNull);
        expect(genBody!['month'], '2026-03');
        expect(genBody!['periodStart'], '2026-03-01');
        expect(genBody!['periodEnd'], '2026-03-31');
        expect(genBody!['adjustmentsPaisa'], -5000);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Milk & Rates (2026-12-19 contract fixes)', () {
    testWidgets('add rate rule posts productId + ratePaisaPerUnit + effectiveFrom + clientId',
        (tester) async {
      Map<String, dynamic>? body;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/rates') {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'mrt-new'}}, 201);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkAndRatesPage(), mock: mock, act: () async {
        await tester.tap(find.textContaining('Rates (1)'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Add Rate'));
        await tester.pump(const Duration(milliseconds: 400));
        // Product *
        await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Product *'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Cow Milk').last);
        await tester.pump(const Duration(milliseconds: 300));
        // Client (leave empty for vendor default) → pick a client
        await tester.tap(find.widgetWithText(DropdownButtonFormField<String>,
            'Client (leave empty for vendor default)'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Ramesh Patil').last);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
            find.widgetWithText(TextField, 'Rate (₹/L) *'), '66');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save rate'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(body, isNotNull);
        expect(body!['productId'], 'pr-1');
        expect(body!['ratePaisaPerUnit'], 6600);
        expect(body!['clientId'], 'cl-1');
        expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(body!['effectiveFrom'] as String), isTrue);
        // the old crashing keys are gone
        expect(body!['productName'], isNull);
        expect(body!['ratePerLiterRupees'], isNull);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('vendor-default client omits clientId entirely', (tester) async {
      Map<String, dynamic>? body;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/rates') {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'mrt-new2'}}, 201);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkAndRatesPage(), mock: mock, act: () async {
        await tester.tap(find.textContaining('Rates (1)'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Add Rate'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Product *'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Cow Milk').last);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
            find.widgetWithText(TextField, 'Rate (₹/L) *'), '64');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save rate'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(body, isNotNull);
        expect(body!.containsKey('clientId'), isFalse);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('product deactivate and reactivate patch the active flag',
        (tester) async {
      final patchBodies = <Map<String, dynamic>>[];
      var productActive = true;
      final mock = MockClient((req) async {
        if (req.method == 'PATCH' && req.url.path == '/v1/milk-vendor/products/pr-1') {
          patchBodies.add(jsonDecode(req.body) as Map<String, dynamic>);
          productActive = !(patchBodies.last['active'] == false);
          return jsonResp({'ok': true}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/products') {
          return jsonResp({
            'data': [
              {
                'id': 'pr-1',
                'name': 'Cow Milk',
                'ratePerLiterRupees': 60,
                'active': productActive,
              }
            ]
          }, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkAndRatesPage(), mock: mock, act: () async {
        await tester.tap(find.byTooltip('Deactivate'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Deactivate product?'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Deactivate'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(patchBodies.last, {'active': false});
        expect(find.text('Deactivated'), findsOneWidget);
        // reactivate round-trip
        await tester.tap(find.byTooltip('Reactivate'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(patchBodies.last, {'active': true});
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Today tab contract fixes (2026-12-19)', () {
    testWidgets('per-row save posts quantityMilliLitres + productId + rate',
        (tester) async {
      Map<String, dynamic>? body;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/deliveries') {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'dl-new'}}, 201);
        }
        if (req.url.path == '/v1/milk-vendor/today') {
          return jsonResp({'date': '2026-12-09', 'summary': {}, 'rows': []}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const TodaysSchedulePage(), mock: mock, act: () async {
        expect(find.text('Save Day → (0/1)'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(body, isNotNull);
        expect(body!['quantityMilliLitres'], 3000);
        expect(body!['productId'], 'pr-1');
        expect(body!['ratePaisaPerUnit'], 6000);
        expect(body!['liters'], isNull); // old ignored key is gone
        // saved row now stays editable
        expect(find.text('Update'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('update after save PATCHes the correction contract',
        (tester) async {
      Map<String, dynamic>? patchBody;
      final mock = MockClient((req) async {
        if (req.method == 'PATCH' && req.url.path == '/v1/milk-vendor/deliveries/dl-1') {
          patchBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const TodaysSchedulePage(), mock: mock, act: () async {
        expect(find.text('Update'), findsOneWidget); // cl-1 already saved today
        await tester.tap(find.text('Update'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(patchBody, {
          'quantityMilliLitres': 3000,
          'ratePaisaPerUnit': 6000,
          'correctionReason': 'quantity updated',
        });
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('skip posts a skipped delivery and locks the row', (tester) async {
      Map<String, dynamic>? body;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/deliveries') {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'dl-skip'}}, 201);
        }
        if (req.url.path == '/v1/milk-vendor/today') {
          return jsonResp({'date': '2026-12-09', 'summary': {}, 'rows': []}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const TodaysSchedulePage(), mock: mock, act: () async {
        await tester.tap(find.text('Skip'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(body!['status'], 'skipped');
        expect(body!['quantityMilliLitres'], 0);
        expect(find.text('Skipped today'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('shift pick sticks instead of being reset by the profile',
        (tester) async {
      String? todayQuery;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/milk-vendor/today') {
          todayQuery = req.url.query;
          return jsonResp({'date': '2026-12-09', 'summary': {}, 'rows': []}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/profile') {
          // profile defaults to morning — the user's evening pick must survive
          return jsonResp({'defaultShift': 'morning'}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const TodaysSchedulePage(), mock: mock, act: () async {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Morning')); // opens the shift dropdown
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Evening').last);
        await tester.pump(const Duration(milliseconds: 600));
        expect(todayQuery, contains('shift=evening'));
        expect(find.text('Evening'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('create bill sends the required period fields (website form defaults)',
        (tester) async {
      Map<String, dynamic>? body;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/bills') {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'mb-1'}}, 201);
        }
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/bills/preview') {
          return jsonResp({
            'lineItems': [], 'deliveryTotalPaisa': 0, 'adjustmentsPaisa': 0,
            'openingBalancePaisa': 0, 'paymentsAppliedPaisa': 0, 'balancePaisa': 0,
            'client': {'id': 'cl-1', 'name': 'Ramesh Patil', 'billingCycle': 'monthly'},
          }, 200);
        }
        return handleMilk(req);
      });
      final today = DateTime.now().toIso8601String().substring(0, 10);
      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Generate Bill'));
        await tester.pump(const Duration(milliseconds: 400));
        // pick the client — the live preview block should render
        await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Client *'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Ramesh Patil').last);
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('PREVIEW'), findsOneWidget);
        expect(find.text('Monthly'), findsOneWidget); // Cycle read-only
        await tester.tap(find.widgetWithText(ElevatedButton, 'Generate'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(body, isNotNull);
        // website defaults: 1st of the month → today
        expect(body!['periodStart'], '${today.substring(0, 8)}01');
        expect(body!['periodEnd'], today);
        expect(body!['adjustmentsPaisa'], 0);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('record payment posts amountPaisa + paymentDate + method + reference + notes',
        (tester) async {
      Map<String, dynamic>? body;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/payments') {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'mpay-1'}}, 201);
        }
        return handleMilk(req);
      });
      final today = DateTime.now().toIso8601String().substring(0, 10);
      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        await tester.tap(find.textContaining('Payments (1)'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Record Payment'));
        await tester.pump(const Duration(milliseconds: 400));
        // website disclaimer
        expect(find.textContaining('never marked'), findsOneWidget);
        await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Client *'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Ramesh Patil').last);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
            find.widgetWithText(TextField, 'Amount (₹) *'), '500');
        await tester.enterText(
            find.widgetWithText(TextField, 'External reference (optional)'), 'ref-1');
        await tester.enterText(find.widgetWithText(TextField, 'Notes'), 'note-1');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Record payment'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(body, isNotNull);
        expect(body!['amountPaisa'], 50000); // ₹ → paisa contract
        expect(body!['paymentDate'], today);
        expect(body!['method'], 'cash');
        expect(body!['externalReference'], 'ref-1');
        expect(body!['notes'], 'note-1');
        expect(body!['amountRupees'], isNull); // old failing key is gone
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('today tab status filter: All / Active / Paused / Deactivated',
        (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/milk-vendor/clients') {
          return jsonResp({
            'data': [
              {'id': 'cl-1', 'name': 'Ramesh Patil', 'status': 'active', 'defaultLiters': 3},
              {'id': 'cl-2', 'name': 'Sunita Kadam', 'status': 'paused', 'defaultLiters': 2},
              {'id': 'cl-3', 'name': 'Tom D', 'status': 'deactivated', 'defaultLiters': 1},
            ]
          }, 200);
        }
        if (req.url.path == '/v1/milk-vendor/today') {
          return jsonResp({'date': '2026-12-09', 'summary': {}, 'rows': []}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const TodaysSchedulePage(), mock: mock, act: () async {
        // All (default): every client visible
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.text('Sunita Kadam'), findsOneWidget);
        expect(find.text('Tom D'), findsOneWidget);
        // Paused: only Sunita, rendered read-only
        await tester.tap(find.text('Paused').first);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Ramesh Patil'), findsNothing);
        expect(find.text('Sunita Kadam'), findsOneWidget);
        expect(find.text('Tom D'), findsNothing);
        // Deactivated: only Tom
        await tester.tap(find.text('Deactivated').first);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Sunita Kadam'), findsNothing);
        expect(find.text('Tom D'), findsOneWidget);
        // Active: only Ramesh (the saveable working list)
        await tester.tap(find.text('Active').first);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.text('Tom D'), findsNothing);
        expect(find.text('Save'), findsOneWidget); // active row is punchable
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Client history (2026-12-19 user request)', () {
    testWidgets('History sheet renders the lifecycle timeline + activity',
        (tester) async {
      final queries = <String>[];
      final mock = MockClient((req) async {
        queries.add('${req.method} ${req.url.path}?${req.url.query}');
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkClientsPage(), mock: mock, act: () async {
        await tester.tap(find.text('History'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.textContaining('Client history'), findsOneWidget);
        // timeline from createdAt + pauseRanges (server-stored)
        expect(find.text('Client added'), findsOneWidget);
        expect(find.text('Paused'), findsOneWidget);
        expect(find.textContaining('gone to village'), findsOneWidget);
        expect(find.text('Resumed'), findsOneWidget);
        // activity summary from the clientId-filtered feeds
        expect(find.textContaining('1 deliveries'), findsOneWidget);
        expect(find.textContaining('3.0 L'), findsOneWidget);
        expect(find.text('Bills'), findsWidgets);
        expect(find.textContaining('1 bills'), findsOneWidget);
        expect(find.textContaining('1 payments'), findsOneWidget);
        // every feed was queried with the clientId filter
        expect(queries.where((q) => q.contains('clientId=cl-1')).length,
            greaterThanOrEqualTo(3));
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('pause captures an optional reason into pauseRanges',
        (tester) async {
      Map<String, dynamic>? pauseBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/clients/cl-1/pause') {
          pauseBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkClientsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Pause'));
        await tester.pumpAndSettle();
        await tester.enterText(
            find.widgetWithText(TextField, 'Reason (optional — shown in history)'),
            'gone to village');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Pause'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(pauseBody, {'reason': 'gone to village'});
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Add Client — fresh vendor with no products (2026-12-19 fix)', () {
    testWidgets('creates the first product inline, then the client', (tester) async {
      final calls = <String>[];
      Map<String, dynamic>? productBody;
      Map<String, dynamic>? clientBody;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/milk-vendor/products') {
          calls.add('${req.method} /v1/milk-vendor/products');
          if (req.method == 'GET') {
            // fresh vendor — no products yet
            return jsonResp({'data': []}, 200);
          }
          productBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'pr-new', 'name': productBody!['name']}}, 201);
        }
        if (req.url.path == '/v1/milk-vendor/clients' && req.method == 'POST') {
          calls.add('POST /v1/milk-vendor/clients');
          clientBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'data': {'id': 'cl-new'}}, 201);
        }
        if (req.url.path == '/v1/milk-vendor/clients') {
          return jsonResp({'data': []}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkClientsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Add Client'));
        await tester.pumpAndSettle();
        // inline first-product block replaces the product dropdown
        expect(find.textContaining('No milk products yet'), findsOneWidget);
        await tester.enterText(find.widgetWithText(TextField, 'Name *'), 'LiveTest Kadam');
        await tester.enterText(
            find.widgetWithText(TextField, 'WhatsApp / mobile (with country code) *'), '9812345678');
        final qty = find.widgetWithText(TextField, 'Default quantity (litres) *');
        await tester.ensureVisible(qty);
        await tester.enterText(qty, '2');
        final rate = find.widgetWithText(TextField, 'Rate ₹/L *');
        await tester.ensureVisible(rate);
        await tester.enterText(rate, '64');
        final pname = find.widgetWithText(TextField, 'Product name *');
        await tester.ensureVisible(pname);
        await tester.enterText(pname, 'Cow Milk');
        final start = find.widgetWithText(InputDecorator, 'Start date *');
        await tester.ensureVisible(start);
        await tester.tap(start);
        await tester.pumpAndSettle();
        await tester
            .tap(find.descendant(of: find.byType(Dialog), matching: find.text('20')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'OK'));
        await tester.pumpAndSettle();
        final submit = find.widgetWithText(FilledButton, 'Add Client');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pump(const Duration(milliseconds: 600));
        // product is created BEFORE the client; the client references it
        expect(calls.indexOf('POST /v1/milk-vendor/products'),
            lessThan(calls.indexOf('POST /v1/milk-vendor/clients')));
        expect(productBody!['name'], 'Cow Milk');
        expect(productBody!['ratePerLiterRupees'], 64);
        expect(clientBody!['defaultProductId'], 'pr-new');
        expect(clientBody!['whatsappNumber'], '+919812345678'); // E.164-normalized
        expect(clientBody!['ratePaisaPerUnit'], 6400);
      });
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
    testWidgets('month liters + money + top clients + trend render', (tester) async {
      await pumpPage(tester, const MilkAnalyticsPage(), act: () async {
        expect(find.text('Month Liters'), findsOneWidget);
        expect(find.text('180L'), findsWidgets); // month liters + trend bar
        expect(find.text('8 delivered days'), findsOneWidget);
        expect(find.text('Billed'), findsOneWidget);
        expect(find.text('₹6400'), findsOneWidget);
        expect(find.text('Collected'), findsOneWidget);
        expect(find.text('₹5000'), findsOneWidget);
        expect(find.text('Outstanding'), findsOneWidget);
        expect(find.text('₹1400'), findsOneWidget);
        expect(find.text('Top clients (billed)'), findsOneWidget);
        expect(find.text('6-month liters trend'), findsOneWidget);
        expect(find.text('2026-11'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });
}
