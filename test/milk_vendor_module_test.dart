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

/// Captures url_launcher calls so WhatsApp-first Send bill can be asserted.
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

  Map<String, dynamic> sellerClient() => {
    'id': 'mcl-1',
    'name': 'Tushar Chaudhari',
    'phone': '+919812345678',
    'address': 'QA Village',
    'deliverySlot': 'Morning',
    'milkType': 'Cow',
    'defaultQuantityLiters': 1,
    'ratePerLiter': 60,
    'startDate': '2026-12-01',
    'status': 'active',
    'notes': '',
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
      case '/v1/milk-seller/clients':
        return jsonResp({
          'data': [sellerClient()],
          'total': 1,
        }, 200);
      case '/v1/milk-seller/deliveries':
        return jsonResp({
          'data': [
            {
              'id': 'mdlv_mcl-1_2026-12-19',
              'clientId': 'mcl-1',
              'clientName': 'Tushar Chaudhari',
              'date': '2026-12-19',
              'status': 'delivered',
              'quantityLiters': 1.5,
              'ratePerLiter': 60,
              'amountRupees': 90.0,
              'note': 'morning drop',
            },
          ],
          'total': 1,
        }, 200);
      case '/v1/milk-seller/bills':
        return jsonResp({
          'data': [
            {
              'id': 'mbill_mcl-1_2026-12',
              'clientId': 'mcl-1',
              'month': '2026-12',
              'status': 'sent',
              'paidAmountRupees': 20,
              'summary': {'totalRupees': 180},
              'totalRupees': 180,
            },
          ],
          'total': 1,
        }, 200);
      case '/v1/milk-seller/clients/mcl-1/calendar':
        return jsonResp({
          'clientId': 'mcl-1',
          'clientName': 'Tushar Chaudhari',
          'month': '2026-12',
          'days': [
            {
              'date': '2026-12-19',
              'status': 'delivered',
              'quantityLiters': 1.5,
              'amountRupees': 90,
              'note': '',
            },
          ],
          'summary': {
            'deliveredDays': 1,
            'missedDays': 1,
            'holidayDays': 0,
            'unmarkedDays': 29,
            'totalLiters': 1.5,
            'totalAmountRupees': 90,
          },
        }, 200);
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
        return jsonResp({
          'data': [
            {'id': 'pr-1', 'name': 'Cow Milk', 'unit': 'litre', 'active': true},
          ],
        }, 200);
      case '/v1/milk-vendor/rates':
        return jsonResp({
          'data': [
            {
              'id': 'rt-1',
              'productId': 'pr-1',
              'clientId': null,
              'ratePaisaPerUnit': 6200,
              'effectiveFrom': '2026-12-01',
            },
          ],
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

  Future<void> dismissMenus(WidgetTester tester) async {
    for (
      var i = 0;
      i < 3 && find.byType(DropdownMenuItem).evaluate().isNotEmpty;
      i++
    ) {
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Finder dialogElevatedButton(String label) => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.widgetWithText(ElevatedButton, label),
  );

  Future<void> tapFilterPill(WidgetTester tester, String filterKey, String label) async {
    await tester.tap(find.descendant(
      of: find.byKey(ValueKey(filterKey)),
      matching: find.text(label),
    ));
    await tester.pump(const Duration(milliseconds: 250));
  }

  bool isBridgeClientRead(http.Request req) =>
      req.method == 'GET' &&
      (req.url.path == '/v1/milk-vendor/clients' ||
          req.url.path == '/v1/milk-vendor/rates');

  Future<void> openEntriesSubView(WidgetTester tester) async {
    final seg = find.byKey(const ValueKey('punchSwitch_entries'));
    if (seg.evaluate().isNotEmpty) {
      await tester.tap(seg);
      await tester.pump(const Duration(milliseconds: 600));
    }
  }

  Future<void> tapClientFilter(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pump(const Duration(milliseconds: 250));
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

  group('MilkClientsPage (unified milk-seller store)', () {
    testWidgets('Archive PUTs status archived after confirm and Reactivate PUTs status active',
        (tester) async {
      final state = <String, dynamic>{...sellerClient()};
      final putBodies = <Map<String, dynamic>>[];
      final mock = MockClient((req) async {
        if (req.method == 'PUT' && req.url.path == '/v1/milk-seller/clients/mcl-1') {
          final b = jsonDecode(req.body) as Map<String, dynamic>;
          putBodies.add(b);
          state.addAll(b);
          return jsonResp(Map<String, dynamic>.from(state), 200);
        }
        if (req.url.path == '/v1/milk-seller/clients') {
          final s = req.url.queryParameters['status'] ?? 'active';
          final list = s == 'all' || state['status'] == s ? [Map<String, dynamic>.from(state)] : <Map<String, dynamic>>[];
          return jsonResp({'data': list, 'total': list.length}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkClientsPage(embedded: true), mock: mock, act: () async {
        expect(find.text('Tushar Chaudhari'), findsOneWidget);
        expect(find.text('Archive'), findsOneWidget);

        await tester.tap(find.text('Archive'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Archive client?'), findsOneWidget);
        await tester.tap(dialogElevatedButton('Archive'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));
        expect(putBodies, [
          {'status': 'archived'}
        ]);

        await tapClientFilter(tester, 'clientFilter_active');
        expect(find.text('Tushar Chaudhari'), findsNothing);
        await tapClientFilter(tester, 'clientFilter_archived');
        expect(find.text('Tushar Chaudhari'), findsOneWidget);
        expect(find.text('Reactivate'), findsOneWidget);

        await tester.tap(find.text('Reactivate'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));
        expect(putBodies.last, {'status': 'active'});
        await tapClientFilter(tester, 'clientFilter_active');
        expect(find.text('Tushar Chaudhari'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Calendar and History blocks have identical size & alignment and open real sheets',
        (tester) async {
      await pumpPage(tester, const MilkClientsPage(embedded: true), act: () async {
        final cal = find.byKey(const ValueKey('clientCalendarBtn_mcl-1'));
        final hist = find.byKey(const ValueKey('clientHistoryBtn_mcl-1'));
        expect(cal, findsOneWidget);
        expect(hist, findsOneWidget);
        final calRect = tester.getRect(cal);
        final histRect = tester.getRect(hist);
        expect(calRect.height, histRect.height);
        expect(calRect.width, histRect.width);
        expect(calRect.top, histRect.top);
        expect(calRect.height, 44);

        await tester.tap(cal);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Delivery calendar — Tushar Chaudhari'), findsOneWidget);
        expect(find.text('1 delivered'), findsOneWidget);
        expect(find.text('1 missed'), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, 'Close'));
        await tester.pump(const Duration(milliseconds: 400));

        await tester.tap(hist);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.textContaining('History — Tushar Chaudhari'), findsOneWidget);
        expect(find.text('Client added'), findsOneWidget);
        expect(find.textContaining('Delivered — 2026-12-19'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkClientsPage All / Active / Archived filter', () {
    testWidgets('loads status=all and filters active vs archived client statuses', (tester) async {
      final seenStatus = <String?>[];
      final all = [
        {...sellerClient(), 'id': 'mcl-a', 'name': 'Active Anand', 'status': 'active'},
        {...sellerClient(), 'id': 'mcl-z', 'name': 'Archived Asha', 'status': 'archived'},
      ];
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/milk-seller/clients') {
          final s = req.url.queryParameters['status'] ?? 'active';
          seenStatus.add(req.url.queryParameters['status']);
          final filtered = s == 'all' ? all : all.where((c) => c['status'] == s).toList();
          return jsonResp({'data': filtered, 'total': filtered.length}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkClientsPage(embedded: true), mock: mock, act: () async {
        expect(seenStatus.first, 'all');
        expect(find.text('Active Anand'), findsOneWidget);
        expect(find.text('Archived Asha'), findsOneWidget);
        expect(find.text('Archive'), findsOneWidget);
        expect(find.text('Reactivate'), findsOneWidget);
        expect(find.text('Paused'), findsNothing);
        expect(find.text('Deactivated'), findsNothing);

        await tapClientFilter(tester, 'clientFilter_active');
        expect(find.text('Active Anand'), findsOneWidget);
        expect(find.text('Archived Asha'), findsNothing);

        await tapClientFilter(tester, 'clientFilter_archived');
        expect(find.text('Active Anand'), findsNothing);
        expect(find.text('Archived Asha'), findsOneWidget);
        expect(find.text('Archived'), findsNWidgets(2)); // filter label + card chip

        await tapClientFilter(tester, 'clientFilter_all');
        expect(find.text('Active Anand'), findsOneWidget);
        expect(find.text('Archived Asha'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkClientsPage History on archived client', () {
    testWidgets('archived client shows Client archived timeline event and label', (tester) async {
      final archivedClient = {
        ...sellerClient(),
        'status': 'archived',
        'archivedAt': '2026-12-20T10:00:00+00:00',
        'createdAt': '2026-12-01T08:00:00+00:00',
      };
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/milk-seller/clients') {
          return jsonResp({'data': [archivedClient], 'total': 1}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkClientsPage(embedded: true), mock: mock, act: () async {
        expect(find.text('Ramesh Patil'), findsNothing);
        expect(find.text('Tushar Chaudhari'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('clientHistoryBtn_mcl-1')));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.textContaining('History — Tushar Chaudhari'), findsOneWidget);
        expect(find.text('Client added'), findsOneWidget);
        expect(find.text('Client archived'), findsOneWidget);
        expect(find.text('Archived clients stay in history'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkPunchSheetPage Deliveries store (milk-seller)', () {
    testWidgets(
      'loads /v1/milk-seller/deliveries only, renders quantityLiters/amount/note + native statuses, fromDate/toDate + Clear',
      (tester) async {
        var vendorHits = 0;
        final delivQueries = <Map<String, String>>[];
        final mock = MockClient((req) async {
          if (req.url.path.startsWith('/v1/milk-vendor/') && !isBridgeClientRead(req)) vendorHits++;
          if (req.url.path == '/v1/milk-seller/deliveries') {
            delivQueries.add(req.url.queryParameters);
            return jsonResp({
              'data': [
                {
                  'id': 'e1',
                  'clientId': 'mcl-1',
                  'clientName': 'Tushar Chaudhari',
                  'date': '2026-12-19',
                  'status': 'delivered',
                  'quantityLiters': 1.5,
                  'amountRupees': 90,
                  'note': 'morning drop',
                },
                {
                  'id': 'e2',
                  'clientId': 'mcl-1',
                  'clientName': 'Tushar Chaudhari',
                  'date': '2026-12-20',
                  'status': 'missed',
                  'quantityLiters': 0,
                  'amountRupees': 0,
                  'note': 'not home',
                },
                {
                  'id': 'e3',
                  'clientId': 'mcl-1',
                  'clientName': 'Tushar Chaudhari',
                  'date': '2026-12-21',
                  'status': 'holiday',
                  'quantityLiters': 0,
                  'amountRupees': 0,
                  'note': 'festival',
                },
              ],
              'total': 3,
            }, 200);
          }
          return handleMilk(req);
        });
        await pumpPage(
          tester,
          const MilkPunchSheetPage(),
          mock: mock,
          act: () async {
            delivQueries.clear();
            await openEntriesSubView(tester);
            expect(vendorHits, 0);
            expect(delivQueries.first.containsKey('from'), isFalse);
            expect(delivQueries.first.containsKey('to'), isFalse);
            expect(delivQueries.first.containsKey('fromDate'), isFalse);
            expect(delivQueries.first.containsKey('toDate'), isFalse);

            expect(find.text('Delivery Entries (3)'), findsOneWidget);
            expect(find.text('Tushar Chaudhari'), findsNWidgets(3));
            expect(find.text('1.5 L'), findsOneWidget);
            expect(find.text('₹90'), findsOneWidget);
            expect(find.text('morning drop'), findsOneWidget);
            expect(find.text('Missed'), findsOneWidget);
            expect(find.text('Holiday'), findsOneWidget);
            expect(find.text('not home'), findsOneWidget);
            expect(find.text('festival'), findsOneWidget);
            expect(find.text('skipped'), findsNothing);

            // Pick From date → query uses fromDate (never from)
            await tester.tap(find.text('MM/DD/YYYY').first);
            await tester.pump(const Duration(milliseconds: 300));
            await tester.tap(find.text('OK'));
            await tester.pump(const Duration(milliseconds: 300));
            await tester.pump(const Duration(milliseconds: 300));
            expect(delivQueries.last['fromDate'], isNotNull);
            expect(delivQueries.last.containsKey('from'), isFalse);
            expect(find.text('Clear'), findsOneWidget);

            await tester.tap(find.text('Clear'));
            await tester.pump(const Duration(milliseconds: 300));
            await tester.pump(const Duration(milliseconds: 300));
            expect(delivQueries.last.containsKey('fromDate'), isFalse);
            expect(find.text('Clear'), findsNothing);
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('MilkBillsPage (unified milk-seller store)', () {
    testWidgets('bills render as cards and payments tab aggregates bill payments/paid totals', (tester) async {
      await pumpPage(tester, const MilkBillsPage(), act: () async {
        expect(find.text('Tushar Chaudhari'), findsWidgets);
        expect(find.text('mbill_mcl-1_2026-12'), findsOneWidget);
        expect(find.text('₹180'), findsOneWidget);
        expect(find.byKey(const ValueKey('billsTabSwitch')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('billsSwitch_payments')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Payments (1)'), findsOneWidget);
        expect(find.text('₹20'), findsOneWidget); // paidAmountRupees fallback row

        // 2026-12-23 Clients-recipe geometry (the user's "perfect fill"
        // reference): GestureDetector + AnimatedContainer, radius 9, no
        // shadow — and NO Material/InkWell anywhere in the switch, so the
        // gold fill stays untouched on tap.
        final pillFinders = find.descendant(
          of: find.byKey(const ValueKey('billsTabSwitch')),
          matching: find.byType(AnimatedContainer),
        );
        expect(pillFinders, findsNWidgets(2));
        for (final f in pillFinders.evaluate()) {
          final deco = (f.widget as AnimatedContainer).decoration! as BoxDecoration;
          expect((deco.borderRadius as BorderRadius).topLeft.x, 9);
          expect(deco.boxShadow, isNull);
        }
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('billsTabSwitch')),
            matching: find.byType(Material),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('billsTabSwitch')),
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );
        // The selected pill carries the solid gold directly on its
        // AnimatedContainer; the unselected pill stays transparent.
        final selectedDeco =
            (tester.widget<AnimatedContainer>(pillFinders.last).decoration!) as BoxDecoration;
        expect(selectedDeco.color, const Color(0xFFC68A00));
        final unselectedDeco =
            (tester.widget<AnimatedContainer>(pillFinders.first).decoration!) as BoxDecoration;
        expect(unselectedDeco.color, Colors.transparent);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkBillsPage WhatsApp-first send + exact-due Record Payment (2026-12-23)', () {
    testWidgets('Send bill on a card posts /send then opens WhatsApp on the client number',
        (tester) async {
      final fake = FakeUrlLauncher();
      final orig = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = fake;
      addTearDown(() => UrlLauncherPlatform.instance = orig);
      var sendPath = '';
      final mock = MockClient((req) async {
        if (req.method == 'POST' &&
            req.url.path == '/v1/milk-seller/bills/mbill_mcl-1_2026-12/send') {
          sendPath = req.url.path;
          return jsonResp({'ok': true}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/milk-vendor/rates') return jsonResp({'data': []}, 200);
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        await tester.tap(find.widgetWithText(OutlinedButton, 'Send bill'));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
        expect(sendPath, '/v1/milk-seller/bills/mbill_mcl-1_2026-12/send');
        expect(fake.launched, hasLength(1));
        expect(fake.launched.single, startsWith('https://wa.me/919812345678?text='));
        expect(Uri.decodeComponent(fake.launched.single), contains('Tushar Chaudhari'));
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Record Payment picker prefills exact due (180.50-20=160.5, not 161) and blocks over-due client-side',
        (tester) async {
      Map<String, dynamic>? body;
      final mock = MockClient((req) async {
        if (req.method == 'POST' &&
            req.url.path == '/v1/milk-seller/bills/mbill_mcl-1_2026-12/payments') {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 201);
        }
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/milk-vendor/rates') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/milk-seller/bills') {
          return jsonResp({
            'data': [
              {
                'id': 'mbill_mcl-1_2026-12',
                'clientId': 'mcl-1',
                'clientName': 'Tushar Chaudhari',
                'month': '2026-12',
                'status': 'sent',
                'paidAmountRupees': 20,
                'summary': {'totalRupees': 180.50},
              }
            ],
            'total': 1,
          }, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        await tester.tap(find.byKey(const ValueKey('billsSwitch_payments')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Record Payment'));
        await tester.pump(const Duration(milliseconds: 400));
        // Exact due prefill — 160.5, never rounded up to 101-style 161.
        expect(
          tester.widget<TextField>(find.widgetWithText(TextField, 'Amount (₹) *')).controller?.text,
          '160.5',
        );
        // Over-due amount blocked client-side with the exact due — no POST.
        await tester.enterText(find.widgetWithText(TextField, 'Amount (₹) *'), '161');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Record payment'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('Amount exceeds the outstanding due of ₹160.5'), findsOneWidget);
        expect(body, isNull);
        // Exact due goes through.
        await tester.enterText(find.widgetWithText(TextField, 'Amount (₹) *'), '160.5');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Record payment'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));
        expect(body, {'amount': 160.5, 'method': 'cash', 'note': ''});
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkBillsPage bill detail open', () {
    testWidgets('tapping a bill card fetches GET /bills/{id} and opens shared detail sheet', (tester) async {
      var detailHits = 0;
      final mock = MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/v1/milk-seller/bills/mbill_mcl-1_2026-12') {
          detailHits++;
          return jsonResp({
            'id': 'mbill_mcl-1_2026-12',
            'clientId': 'mcl-1',
            'clientName': 'Tushar Chaudhari',
            'month': '2026-12',
            'status': 'sent',
            'paidAmountRupees': 20,
            'summary': {'totalRupees': 180, 'subtotalRupees': 180},
            'lineItems': [
              {'date': '2026-12-19', 'quantityLiters': 3, 'ratePerLiter': 60, 'amountRupees': 180},
            ],
            'payments': [],
          }, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        await tester.tap(find.text('mbill_mcl-1_2026-12'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 600));
        expect(detailHits, greaterThanOrEqualTo(1));
        expect(find.text('Customer full name'), findsOneWidget);
        expect(find.text('Bill ID'), findsOneWidget);
        expect(find.text('Line items (1)'), findsOneWidget);
        expect(find.text('Download PDF'), findsOneWidget);
        expect(find.text('Share link'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkPunchSheetPage standalone (no outer desk tabs)', () {
    testWidgets('renders Day punch & Entries switch only, no outer Clients/Deliveries/Bills/Analytics tabs',
        (tester) async {
      await pumpPage(tester, const MilkPunchSheetPage(), act: () async {
        expect(find.text('Punch Sheet'), findsOneWidget);
        expect(find.text('Day punch'), findsOneWidget);
        expect(find.text('Entries'), findsOneWidget);
        expect(find.text('Clients'), findsNothing);
        expect(find.text('Bills'), findsNothing);
        expect(find.text('Analytics'), findsNothing);
        expect(find.text('Deliveries'), findsNothing);
        expect(find.text('Tushar Chaudhari'), findsOneWidget);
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

  group('Punch Sheet Record Delivery Entry & Bulk Mark Day (milk-seller)', () {
    testWidgets(
      'record entry posts /v1/milk-seller/deliveries with note + quantityLiters, MM/DD/YYYY date, blank omits qty',
      (tester) async {
        final bodies = <Map<String, dynamic>>[];
        var vendorHits = 0;
        final mock = MockClient((req) async {
          if (req.url.path.startsWith('/v1/milk-vendor/') && !isBridgeClientRead(req)) vendorHits++;
          if (req.method == 'POST' &&
              req.url.path == '/v1/milk-seller/deliveries') {
            bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
            return jsonResp({'id': 'mdlv_new'}, 201);
          }
          return handleMilk(req);
        });
        final now = DateTime.now();
        final today =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        await pumpPage(
          tester,
          const MilkPunchSheetPage(),
          mock: mock,
          act: () async {
            await openEntriesSubView(tester);
            // Dialog 1: website default Liters "1", typed Note
            await tester.tap(
              find.widgetWithText(ElevatedButton, 'Record Delivery Entry'),
            );
            await tester.pump(const Duration(milliseconds: 400));
            expect(dialogElevatedButton('Save Entry'), findsOneWidget);
            expect(
              find.textContaining(RegExp(r'^\d{2}/\d{2}/\d{4}$')),
              findsWidgets,
            );
            expect(
              tester
                  .widget<TextField>(
                    find.widgetWithText(TextField, 'Liters (blank = default)'),
                  )
                  .controller
                  ?.text,
              '1',
            );
            await tester.enterText(
              find.widgetWithText(TextField, 'Note'),
              'late delivery',
            );
            await tester.tap(dialogElevatedButton('Save Entry'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));

            expect(bodies, hasLength(1));
            final b1 = bodies.first;
            expect(b1['clientId'], 'mcl-1');
            expect(b1['date'], today);
            expect(b1['status'], 'delivered');
            expect(b1['quantityLiters'], 1);
            expect(b1['note'], 'late delivery');
            expect(b1.containsKey('notes'), isFalse);
            expect(b1.containsKey('quantityMilliLitres'), isFalse);
            expect(b1.containsKey('productId'), isFalse);
            expect(b1.containsKey('ratePaisaPerUnit'), isFalse);

            // Dialog 2: blank Liters → omit quantityLiters so server uses client default
            await tester.tap(
              find.widgetWithText(ElevatedButton, 'Record Delivery Entry'),
            );
            await tester.pump(const Duration(milliseconds: 400));
            await tester.enterText(
              find.widgetWithText(TextField, 'Liters (blank = default)'),
              '',
            );
            await tester.tap(dialogElevatedButton('Save Entry'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));
            expect(bodies, hasLength(2));
            expect(bodies.last.containsKey('quantityLiters'), isFalse);
            expect(vendorHits, 0);
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'record entry stores native missed and holiday statuses (never skipped)',
      (tester) async {
        final bodies = <Map<String, dynamic>>[];
        final mock = MockClient((req) async {
          if (req.method == 'POST' &&
              req.url.path == '/v1/milk-seller/deliveries') {
            bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
            return jsonResp({'id': 'mdlv_s'}, 201);
          }
          if (req.url.path == '/v1/milk-seller/deliveries') {
            return jsonResp({'data': <dynamic>[], 'total': 0}, 200);
          }
          return handleMilk(req);
        });
        await pumpPage(
          tester,
          const MilkPunchSheetPage(),
          mock: mock,
          act: () async {
            await openEntriesSubView(tester);
            for (final statusLabel in ['Missed', 'Holiday']) {
              await tester.tap(
                find.widgetWithText(ElevatedButton, 'Record Delivery Entry'),
              );
              await tester.pump(const Duration(milliseconds: 400));
              await selectDropdownItem(
                tester,
                DropdownButtonFormField<String>,
                'Status',
                statusLabel,
              );
              await tester.enterText(
                find.widgetWithText(TextField, 'Note'),
                'status note',
              );
              await tester.tap(dialogElevatedButton('Save Entry'));
              await tester.pumpAndSettle();
              await tester.pump(const Duration(milliseconds: 300));
            }
            expect(bodies.length, 2);
            expect(bodies[0]['status'], 'missed');
            expect(bodies[0]['note'], 'status note');
            expect(bodies[0].containsKey('quantityLiters'), isFalse);
            expect(bodies[1]['status'], 'holiday');
            expect(bodies[1].containsKey('quantityLiters'), isFalse);
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'record entry keeps dialog open with typed input on invalid liters or 422 response',
      (tester) async {
        var posts = 0;
        final mock = MockClient((req) async {
          if (req.method == 'POST' &&
              req.url.path == '/v1/milk-seller/deliveries') {
            posts++;
            return jsonResp({
              'error': {
                'code': 'VALIDATION_ERROR',
                'message': 'server rejected entry',
              },
            }, 422);
          }
          return handleMilk(req);
        });
        await pumpPage(
          tester,
          const MilkPunchSheetPage(),
          mock: mock,
          act: () async {
            await openEntriesSubView(tester);
            await tester.tap(
              find.widgetWithText(ElevatedButton, 'Record Delivery Entry'),
            );
            await tester.pump(const Duration(milliseconds: 400));
            await tester.enterText(
              find.widgetWithText(TextField, 'Liters (blank = default)'),
              '0',
            );
            await tester.enterText(
              find.widgetWithText(TextField, 'Note'),
              'keep me',
            );
            await tester.tap(dialogElevatedButton('Save Entry'));
            await tester.pump(const Duration(milliseconds: 300));
            expect(posts, 0); // local validation blocks 0 L
            expect(
              find.textContaining('Liters must be more than 0'),
              findsOneWidget,
            );
            expect(dialogElevatedButton('Save Entry'), findsOneWidget);

            await tester.enterText(
              find.widgetWithText(TextField, 'Liters (blank = default)'),
              '1',
            );
            await tester.tap(dialogElevatedButton('Save Entry'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));
            expect(posts, 1);
            // Dialog still open and Note input preserved after 422
            expect(dialogElevatedButton('Save Entry'), findsOneWidget);
            expect(
              tester
                  .widget<TextField>(find.widgetWithText(TextField, 'Note'))
                  .controller
                  ?.text,
              'keep me',
            );
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'Bulk Mark Day (1 client): exact subtitle, liters box + L, checkbox → markUnlistedMissed, Save 1 Entries',
      (tester) async {
        final bodies = <Map<String, dynamic>>[];
        var vendorHits = 0;
        final mock = MockClient((req) async {
          if (req.url.path.startsWith('/v1/milk-vendor/') && !isBridgeClientRead(req)) vendorHits++;
          if (req.method == 'POST' &&
              req.url.path == '/v1/milk-seller/deliveries/bulk') {
            bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
            return jsonResp({
              'data': <dynamic>[],
              'created': 1,
              'updated': 0,
            }, 200);
          }
          return handleMilk(req);
        });
        final now = DateTime.now();
        final today =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        await pumpPage(
          tester,
          const MilkPunchSheetPage(),
          mock: mock,
          act: () async {
            await openEntriesSubView(tester);
            await tester.tap(
              find.widgetWithText(OutlinedButton, 'Bulk Mark Day'),
            );
            await tester.pump(const Duration(milliseconds: 400));
            expect(
              find.text(
                "Mark today's (or any day's) deliveries for all active clients at once",
              ),
              findsOneWidget,
            );
            expect(
              find.text('Mark unlisted clients as missed'),
              findsOneWidget,
            );
            expect(find.text('Tushar Chaudhari'), findsWidgets);
            expect(find.text('L'), findsOneWidget);
            expect(find.text('Save Day'), findsNothing);
            expect(find.text('Save 1 Entries'), findsOneWidget);
            expect(
              tester
                  .widget<TextField>(find.widgetWithText(TextField, '1'))
                  .controller
                  ?.text,
              '1',
            );

            await tester.tap(find.byType(Checkbox));
            await tester.pump(const Duration(milliseconds: 200));
            expect(
              tester.widget<Checkbox>(find.byType(Checkbox)).value,
              isTrue,
            );
            await tester.enterText(find.widgetWithText(TextField, '1'), '1.25');
            await tester.tap(dialogElevatedButton('Save 1 Entries'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));

            expect(bodies, hasLength(1));
            expect(bodies[0]['date'], today);
            expect(bodies[0]['markUnlistedMissed'], true);
            expect(bodies[0]['entries'], [
              {
                'clientId': 'mcl-1',
                'status': 'delivered',
                'quantityLiters': 1.25,
                'note': '',
              },
            ]);
            expect(vendorHits, 0);

            // Second pass: blank liters omits quantityLiters; unchecked → markUnlistedMissed false
            await tester.tap(
              find.widgetWithText(OutlinedButton, 'Bulk Mark Day'),
            );
            await tester.pump(const Duration(milliseconds: 400));
            await tester.enterText(find.widgetWithText(TextField, '1'), '');
            await tester.tap(dialogElevatedButton('Save 1 Entries'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));
            expect(bodies, hasLength(2));
            expect(bodies[1]['markUnlistedMissed'], false);
            expect(bodies[1]['entries'], [
              {'clientId': 'mcl-1', 'status': 'delivered', 'note': ''},
            ]);
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'Bulk Mark Day (2 clients): per-row Liters edit, Missed disables litres, dynamic Save 2 Entries',
      (tester) async {
        Map<String, dynamic>? body;
        final mock = MockClient((req) async {
          if (req.url.path == '/v1/milk-seller/clients' &&
              req.method == 'GET') {
            return jsonResp({
              'data': [
                sellerClient(),
                {
                  'id': 'mcl-2',
                  'name': 'Sonali Kathe',
                  'defaultQuantityLiters': 2,
                  'ratePerLiter': 60,
                  'status': 'active',
                },
              ],
              'total': 2,
            }, 200);
          }
          if (req.method == 'POST' &&
              req.url.path == '/v1/milk-seller/deliveries/bulk') {
            body = jsonDecode(req.body) as Map<String, dynamic>;
            return jsonResp({
              'data': <dynamic>[],
              'created': 2,
              'updated': 0,
            }, 200);
          }
          return handleMilk(req);
        });
        await pumpPage(
          tester,
          const MilkPunchSheetPage(),
          mock: mock,
          act: () async {
            await openEntriesSubView(tester);
            await tester.tap(
              find.widgetWithText(OutlinedButton, 'Bulk Mark Day'),
            );
            await tester.pump(const Duration(milliseconds: 400));
            expect(find.text('Save 2 Entries'), findsOneWidget);
            expect(find.text('L'), findsNWidgets(2));

            // Row 2 status dropdown → Missed
            await tester.tap(
              find
                  .widgetWithText(DropdownButtonFormField<String>, 'Delivered')
                  .at(1),
            );
            await tester.pump(const Duration(milliseconds: 300));
            await tester.tap(find.text('Missed').last);
            await tester.pump(const Duration(milliseconds: 300));
            await dismissMenus(tester);

            final boxes = find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            );
            expect(boxes, findsNWidgets(2));
            expect(tester.widget<TextField>(boxes.at(0)).enabled, isTrue);
            expect(tester.widget<TextField>(boxes.at(1)).enabled, isFalse);
            await tester.enterText(boxes.at(0), '2.5');
            await tester.tap(dialogElevatedButton('Save 2 Entries'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));

            expect(body, isNotNull);
            expect(body!['entries'], [
              {
                'clientId': 'mcl-1',
                'status': 'delivered',
                'quantityLiters': 2.5,
                'note': '',
              },
              {'clientId': 'mcl-2', 'status': 'missed', 'note': ''},
            ]);
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('Punch Sheet Monthly Billing (milk-seller bills)', () {
    testWidgets(
      'Monthly Bills header + Generate Bill button opens Generate Monthly Bill modal, month picker, pre-check + BillGenerateIn',
      (tester) async {
        Map<String, dynamic>? genBody;
        Map<String, String>? preCheckQuery;
        var vendorHits = 0;
        final mock = MockClient((req) async {
          if (req.url.path.startsWith('/v1/milk-vendor/') && !isBridgeClientRead(req)) vendorHits++;
          if (req.method == 'POST' &&
              req.url.path == '/v1/milk-seller/bills/generate') {
            genBody = jsonDecode(req.body) as Map<String, dynamic>;
            return jsonResp({'id': 'mb-9'}, 201);
          }
          if (req.method == 'GET' &&
              req.url.path == '/v1/milk-seller/deliveries') {
            preCheckQuery = req.url.queryParameters;
            return jsonResp({
              'data': [
                {'clientId': 'mcl-1', 'date': '2026-03-05', 'status': 'delivered', 'quantityLiters': 2},
              ],
              'total': 1,
            }, 200);
          }
          return handleMilk(req);
        });
        const names = [
          'January', 'February', 'March', 'April', 'May', 'June',
          'July', 'August', 'September', 'October', 'November', 'December',
        ];
        final now = DateTime.now();
        final initialLabel = '${names[now.month - 1]} ${now.year}';
        await pumpPage(
          tester,
          const MonthlyBillingPage(embedded: true),
          mock: mock,
          act: () async {
            // Website Bills body: Monthly Bills (N) + its own Generate Bill button,
            // form lives inside the modal (not inline).
            expect(find.text('Monthly Bills (1)'), findsOneWidget);
            expect(find.text('Generate Monthly Bill'), findsNothing);
            expect(find.widgetWithText(ElevatedButton, 'Generate Bill'), findsOneWidget);
            expect(find.text('BILL'), findsNothing); // 7-column table removed -> aligned cards
            expect(find.text('Bills'), findsNothing);
            expect(find.text('mbill_mcl-1_2026-12'), findsOneWidget); // Bill = id
            expect(find.text('2026-12'), findsOneWidget); // Month
            expect(find.text('₹180'), findsOneWidget); // summary.totalRupees
            expect(find.text('₹20'), findsOneWidget); // paidAmountRupees
            expect(find.text('sent'), findsOneWidget); // status chip

            // Open modal from header button
            await tester.tap(find.widgetWithText(ElevatedButton, 'Generate Bill'));
            await tester.pump(const Duration(milliseconds: 400));
            expect(find.text('Generate Monthly Bill'), findsOneWidget);
            expect(find.text(initialLabel), findsOneWidget);
            expect(
              tester.widget<TextField>(find.widgetWithText(TextField, 'Adjustment ₹ (+/-)')).controller?.text,
              '0',
            );

            await tester.tap(find.text(initialLabel));
            await tester.pump(const Duration(milliseconds: 400));
            expect(find.text('${now.year}'), findsOneWidget);
            await tester.tap(find.text('Mar'));
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.text('March 2026'), findsOneWidget);

            await tester.enterText(
              find.widgetWithText(TextField, 'Adjustment ₹ (+/-)'),
              '-50',
            );
            await tester.enterText(
              find.descendant(
                of: find.byType(AlertDialog),
                matching: find.widgetWithText(TextField, 'Note'),
              ),
              'monthly note',
            );
            await tester.tap(dialogElevatedButton('Generate Bill'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));

            // Pre-check deliveries called with the month's date bounds
            expect(preCheckQuery, isNotNull);
            expect(preCheckQuery!['clientId'], 'mcl-1');
            expect(preCheckQuery!['fromDate'], '2026-03-01');
            expect(preCheckQuery!['toDate'], '2026-03-31');

            expect(genBody, isNotNull);
            expect(genBody!['clientId'], 'mcl-1');
            expect(genBody!['month'], '2026-03');
            expect(genBody!['adjustmentsRupees'], -50);
            expect(genBody!['note'], 'monthly note');
            expect(genBody!.containsKey('periodStart'), isFalse);
            expect(genBody!.containsKey('periodEnd'), isFalse);
            expect(genBody!.containsKey('adjustmentsPaisa'), isFalse);
            expect(genBody!.containsKey('notes'), isFalse);
            // Modal closed after successful generate
            expect(find.text('Generate Monthly Bill'), findsNothing);
            expect(vendorHits, 0);
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets('duplicate-month guard: existing client+month bill disables Generate Bill with notice',
        (tester) async {
      final now = DateTime.now();
      final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      var genPosts = 0;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-seller/bills/generate') {
          genPosts++;
          return jsonResp({'id': 'mb-x'}, 201);
        }
        if (req.url.path == '/v1/milk-seller/bills') {
          // Mirrors the real user bill row: ₹0, status sent, id mbill_mcl_…
          return jsonResp({
            'data': [
              {
                'id': 'mbill_mcl-1_$ym',
                'clientId': 'mcl-1',
                'clientName': 'Tushar Chaudhari',
                'month': ym,
                'status': 'sent',
                'summary': {'totalRupees': 0.0},
                'paidAmountRupees': 0.0,
              },
            ],
            'total': 1,
          }, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MonthlyBillingPage(embedded: true), mock: mock, act: () async {
        expect(find.text('Monthly Bills (1)'), findsOneWidget);
        expect(find.text('mbill_mcl-1_$ym'), findsOneWidget);
        expect(find.text('₹0'), findsNWidgets(3)); // Amount, Paid and Balance mini metrics

        await tester.tap(find.widgetWithText(ElevatedButton, 'Generate Bill'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.textContaining('A bill already exists for this client'), findsOneWidget);
        final submit = tester.widget<ElevatedButton>(dialogElevatedButton('Generate Bill'));
        expect(submit.onPressed, isNull);

        // Changing month to one without a bill re-enables the form.
        const mNames = [
          'January', 'February', 'March', 'April', 'May', 'June',
          'July', 'August', 'September', 'October', 'November', 'December',
        ];
        final otherMonthNum = now.month == 3 ? 4 : 3;
        final otherLabel = '${mNames[otherMonthNum - 1]} ${now.year}';
        await tester.tap(find.text('${mNames[now.month - 1]} ${now.year}'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text(mNames[otherMonthNum - 1].substring(0, 3)));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text(otherLabel), findsOneWidget);
        expect(find.textContaining('A bill already exists for this client'), findsNothing);
        expect(
          tester.widget<ElevatedButton>(dialogElevatedButton('Generate Bill')).onPressed,
          isNotNull,
        );
        expect(genPosts, 0);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('₹0 pre-check: 0 delivered entries asks confirmation; Cancel posts nothing; Generate anyway posts & refreshes',
        (tester) async {
      final now = DateTime.now();
      final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      var generated = false;
      var genPosts = 0;
      Map<String, dynamic>? genBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-seller/bills/generate') {
          genPosts++;
          genBody = jsonDecode(req.body) as Map<String, dynamic>;
          generated = true;
          return jsonResp({'id': 'mbill_new_1'}, 201);
        }
        if (req.url.path == '/v1/milk-seller/bills') {
          return jsonResp({
            'data': generated
                ? [
                    {
                      'id': 'mbill_new_1',
                      'clientId': 'mcl-1',
                      'month': ym,
                      'status': 'draft',
                      'summary': {'totalRupees': 0},
                      'paidAmountRupees': 0,
                    },
                  ]
                : <dynamic>[],
            'total': generated ? 1 : 0,
          }, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/milk-seller/deliveries') {
          // Non-delivered rows must NOT count as delivered entries.
          return jsonResp({
            'data': [
              {'clientId': 'mcl-1', 'status': 'missed', 'quantityLiters': 0},
            ],
            'total': 1,
          }, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MonthlyBillingPage(embedded: true), mock: mock, act: () async {
        expect(find.text('Monthly Bills (0)'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Generate Bill'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(TextField, 'Note'),
          ),
          'zero note',
        );

        // First Save → ₹0 confirm → Cancel (no POST, modal stays open)
        await tester.tap(dialogElevatedButton('Generate Bill'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 300));
        expect(genPosts, 0);
        expect(find.text('Generate a ₹0 bill?'), findsOneWidget);
        await tester.tap(find.descendant(
          of: find.widgetWithText(AlertDialog, 'Generate a ₹0 bill?'),
          matching: find.widgetWithText(TextButton, 'Cancel'),
        ));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 300));
        expect(genPosts, 0);
        expect(find.text('Generate a ₹0 bill?'), findsNothing);
        final afterCancel = tester.widget<ElevatedButton>(dialogElevatedButton('Generate Bill'));
        expect(afterCancel.onPressed, isNotNull);

        // Second Save → Generate anyway → POSTs BillGenerateIn and updates table
        await tester.tap(dialogElevatedButton('Generate Bill'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Generate a ₹0 bill?'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Generate anyway'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 300));
        expect(genPosts, 1);
        expect(genBody, {
          'clientId': 'mcl-1',
          'month': ym,
          'adjustmentsRupees': 0,
          'note': 'zero note',
        });
        expect(find.text('Generate Monthly Bill'), findsNothing);
        expect(find.text('Monthly Bills (1)'), findsOneWidget);
        expect(find.text('mbill_new_1'), findsOneWidget);
        expect(find.text('draft'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'Send bill and Record payment actions post milk-seller endpoints and BillPaymentIn',
      (tester) async {
        var sendHit = false;
        Map<String, dynamic>? payBody;
        final mock = MockClient((req) async {
          if (req.method == 'POST' &&
              req.url.path ==
                  '/v1/milk-seller/bills/mbill_mcl-1_2026-12/send') {
            sendHit = true;
            return jsonResp({'ok': true}, 200);
          }
          if (req.method == 'POST' &&
              req.url.path ==
                  '/v1/milk-seller/bills/mbill_mcl-1_2026-12/payments') {
            payBody = jsonDecode(req.body) as Map<String, dynamic>;
            return jsonResp({'ok': true}, 201);
          }
          return handleMilk(req);
        });
        await pumpPage(
          tester,
          const MonthlyBillingPage(embedded: true),
          mock: mock,
          act: () async {
            await tester.tap(find.byTooltip('Send bill'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));
            expect(sendHit, isTrue);
            // let the guarded WhatsApp launch (5 s timeout) + toast clear so
            // they don't cover the row buttons
            await tester.pump(const Duration(seconds: 6));

            final btn = find.descendant(
              of: find.byTooltip('Record payment'),
              matching: find.byType(OutlinedButton),
            );
            debugPrint('BTN found=${btn.evaluate().length} rect=${tester.getRect(btn)}');
            debugPrint('ONPRESSED_NULL=${tester.widget<OutlinedButton>(btn).onPressed == null}');
            await tester.tap(btn, warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 400));
            expect(
              find.text('Record Payment — mbill_mcl-1_2026-12'),
              findsOneWidget,
            );
            expect(
              tester
                  .widget<TextField>(
                    find.widgetWithText(TextField, 'Amount ₹ *'),
                  )
                  .controller
                  ?.text,
              '160',
            );
            await tester.enterText(
              find.widgetWithText(TextField, 'Amount ₹ *'),
              '100',
            );
            await selectDropdownItem(
              tester,
              DropdownButtonFormField<String>,
              'Method',
              'UPI',
            );
            await tester.enterText(
              find.descendant(
                of: find.byType(AlertDialog),
                matching: find.widgetWithText(TextField, 'Note'),
              ),
              'paid via upi',
            );
            await tester.tap(dialogElevatedButton('Record payment'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));
            expect(payBody, isNotNull);
            expect(payBody!['amount'], 100);
            expect(payBody!['method'], 'upi');
            expect(payBody!['note'], 'paid via upi');
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('Punch Sheet Clients unified with MilkClientsPage (milk-seller clients)', () {
    testWidgets(
      'Add Client posts ClientCreateIn to /v1/milk-seller/clients, validates, shows new client card',
      (tester) async {
        var clientsList = <Map<String, dynamic>>[sellerClient()];
        final postBodies = <Map<String, dynamic>>[];
        var vendorClientPosts = 0;
        final mock = MockClient((req) async {
          if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/clients') {
            vendorClientPosts++;
          }
          if (req.url.path == '/v1/milk-vendor/clients') {
            return jsonResp({'data': []}, 200);
          }
          if (req.url.path == '/v1/milk-seller/clients') {
            if (req.method == 'POST') {
              final b = jsonDecode(req.body) as Map<String, dynamic>;
              postBodies.add(b);
              final created = {...b, 'id': 'mcl-2', 'status': 'active'};
              clientsList = [...clientsList, created];
              return jsonResp(created, 201);
            }
            final st = req.url.queryParameters['status'] ?? 'active';
            final filtered = st == 'all' ? clientsList : clientsList.where((c) => c['status'] == st).toList();
            return jsonResp({'data': filtered, 'total': filtered.length}, 200);
          }
          return handleMilk(req);
        });
        await pumpPage(
          tester,
          const MilkClientsPage(embedded: true),
          mock: mock,
          act: () async {
            expect(find.text('Tushar Chaudhari'), findsOneWidget);
            expect(find.text('Ramesh Patil'), findsNothing);

            await tester.tap(find.widgetWithText(ElevatedButton, 'Add Client'));
            await tester.pump(const Duration(milliseconds: 400));
            expect(find.text('Add Client'), findsWidgets);
            expect(find.text('Save Client'), findsOneWidget);
            expect(
              tester.widget<TextField>(find.widgetWithText(TextField, 'Name *')).controller?.text,
              '',
            );
            expect(
              tester.widget<TextField>(find.widgetWithText(TextField, 'Default Qty (L) *')).controller?.text,
              '',
            );

            await tester.enterText(find.widgetWithText(TextField, 'Name *'), 'New Client');
            await tester.tap(dialogElevatedButton('Save Client'));
            await tester.pump(const Duration(milliseconds: 250));
            expect(postBodies, isEmpty);
            expect(find.text('Save Client'), findsOneWidget);

            await tester.enterText(find.widgetWithText(TextField, 'Default Qty (L) *'), '2');
            await tester.enterText(find.widgetWithText(TextField, 'Rate ₹/L *'), '65');
            await tester.enterText(find.widgetWithText(TextField, 'Notes'), 'note1');
            await tester.tap(dialogElevatedButton('Save Client'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 400));

            expect(postBodies, hasLength(1));
            final postBody = postBodies.first;
            expect(postBody['name'], 'New Client');
            expect(postBody['defaultQuantityLiters'], 2);
            expect(postBody['ratePerLiter'], 65);
            expect(postBody['deliverySlot'], 'Morning');
            expect(postBody['milkType'], 'Cow');
            expect(postBody['notes'], 'note1');
            expect(postBody.containsKey('defaultQuantityMilliLitres'), isFalse);
            expect(postBody.containsKey('defaultProductId'), isFalse);
            expect(find.text('New Client'), findsOneWidget);
            expect(find.text('Tushar Chaudhari'), findsOneWidget);
            expect(vendorClientPosts, 0);
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'Edit PUTs, Calendar loads milk-seller month data, Archive PUTs status archived',
      (tester) async {
        var clientsList = <Map<String, dynamic>>[sellerClient()];
        Map<String, dynamic>? putBody;
        String? calMonth;
        final mock = MockClient((req) async {
          if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
          if (req.url.path == '/v1/milk-seller/clients/mcl-1' && req.method == 'PUT') {
            putBody = jsonDecode(req.body) as Map<String, dynamic>;
            clientsList = [
              {...clientsList.first, ...putBody!},
            ];
            return jsonResp(clientsList.first, 200);
          }
          if (req.url.path == '/v1/milk-seller/clients') {
            final st = req.url.queryParameters['status'] ?? 'active';
            final filtered = st == 'all'
                ? clientsList
                : clientsList.where((c) => c['status'] == st).toList();
            return jsonResp({'data': filtered, 'total': filtered.length}, 200);
          }
          if (req.url.path == '/v1/milk-seller/clients/mcl-1/calendar') {
            calMonth = req.url.queryParameters['month'];
            return handleMilk(req);
          }
          return handleMilk(req);
        });
        await pumpPage(
          tester,
          const MilkClientsPage(embedded: true),
          mock: mock,
          act: () async {
            await tester.tap(find.text('Edit'));
            await tester.pump(const Duration(milliseconds: 400));
            expect(find.text('Edit Client'), findsOneWidget);
            expect(
              tester.widget<TextField>(find.widgetWithText(TextField, 'Rate ₹/L *')).controller?.text,
              '60',
            );
            await tester.enterText(find.widgetWithText(TextField, 'Rate ₹/L *'), '70');
            await tester.tap(dialogElevatedButton('Save Client'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 400));
            expect(putBody!['ratePerLiter'], 70);

            await tester.tap(find.byKey(const ValueKey('clientCalendarBtn_mcl-1')));
            await tester.pump(const Duration(milliseconds: 300));
            await tester.pump(const Duration(milliseconds: 500));
            expect(find.text('Delivery calendar — Tushar Chaudhari'), findsOneWidget);
            expect(calMonth, isNotNull);
            expect(RegExp(r'^\d{4}-\d{2}$').hasMatch(calMonth!), isTrue);
            expect(find.text('1 delivered'), findsOneWidget);
            expect(find.text('1 missed'), findsOneWidget);
            await tester.tap(find.widgetWithText(TextButton, 'Close'));
            await tester.pump(const Duration(milliseconds: 400));

            await tester.tap(find.text('Archive'));
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.text('Archive client?'), findsOneWidget);
            await tester.tap(dialogElevatedButton('Archive'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 400));
            expect(putBody, {'status': 'archived'});
            await tapClientFilter(tester, 'clientFilter_archived');
            expect(find.text('Tushar Chaudhari'), findsOneWidget);
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group(
    'Milk & Rates website parity (three cards, Set default rate, Add override)',
    () {
      testWidgets(
        'Set default rate form posts productId + ratePaisaPerUnit + effectiveFrom, omits clientId',
        (tester) async {
          Map<String, dynamic>? body;
          final mock = MockClient((req) async {
            if (req.method == 'POST' &&
                req.url.path == '/v1/milk-vendor/rates') {
              body = jsonDecode(req.body) as Map<String, dynamic>;
              return jsonResp({'id': 'mrt-new'}, 201);
            }
            return handleMilk(req);
          });
          await pumpPage(
            tester,
            const MilkAndRatesPage(),
            mock: mock,
            act: () async {
              expect(find.text('Products'), findsOneWidget);
              expect(find.text('Default rates (per litre)'), findsOneWidget);
              expect(find.text('Client-specific overrides'), findsOneWidget);
              expect(find.textContaining('Rates ('), findsNothing);
              expect(find.text('Add Rate'), findsNothing);

              await tester.tap(
                find.widgetWithText(ElevatedButton, 'Set default rate'),
              );
              await tester.pump(const Duration(milliseconds: 400));
              expect(find.text('Set rate'), findsOneWidget);
              // Product preselected (Cow Milk), Client = — Vendor default —, Rate empty.
              expect(
                find.widgetWithText(
                  DropdownButtonFormField<String>,
                  'Cow Milk',
                ),
                findsOneWidget,
              );
              expect(
                find.widgetWithText(
                  DropdownButtonFormField<String>,
                  '— Vendor default —',
                ),
                findsOneWidget,
              );
              final rateField = find.widgetWithText(TextField, 'Rate (₹/L) *');
              expect(
                tester.widget<TextField>(rateField).controller?.text ?? '',
                isEmpty,
              );
              // Effective from renders MM/DD/YYYY like the reference form.
              expect(
                find.textContaining(RegExp(r'^\d{2}/\d{2}/\d{4}$')),
                findsWidgets,
              );

              // Invalid empty rate → inline validation, no POST.
              await tester.tap(
                find.widgetWithText(ElevatedButton, 'Save rate'),
              );
              await tester.pump(const Duration(milliseconds: 300));
              expect(find.text('Rate must be more than zero'), findsOneWidget);
              expect(body, isNull);

              await tester.enterText(rateField, '66');
              await tester.tap(
                find.widgetWithText(ElevatedButton, 'Save rate'),
              );
              await tester.pumpAndSettle();
              await tester.pump(const Duration(milliseconds: 300));
              expect(body, isNotNull);
              expect(body!['productId'], 'pr-1');
              expect(body!['ratePaisaPerUnit'], 6600);
              expect(body!.containsKey('clientId'), isFalse);
              expect(
                RegExp(r'^\d{4}-\d{2}-\d{2}$')
                    .hasMatch(body!['effectiveFrom'] as String),
                isTrue,
              );
              expect(body!['productName'], isNull);
              expect(body!['ratePerLiterRupees'], isNull);
            },
          );
          await tester.pumpWidget(const SizedBox());
        },
      );

      testWidgets(
        'Add override preselects client, posts clientId, and can switch back to vendor default',
        (tester) async {
          final bodies = <Map<String, dynamic>>[];
          final mock = MockClient((req) async {
            if (req.method == 'POST' &&
                req.url.path == '/v1/milk-vendor/rates') {
              bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
              return jsonResp({'id': 'mrt-${bodies.length}'}, 201);
            }
            return handleMilk(req);
          });
          await pumpPage(
            tester,
            const MilkAndRatesPage(),
            mock: mock,
            act: () async {
              await tester.tap(
                find.widgetWithText(OutlinedButton, 'Add override'),
              );
              await tester.pump(const Duration(milliseconds: 400));
              // First client preselected on Add override.
              expect(
                find.widgetWithText(
                  DropdownButtonFormField<String>,
                  'Ramesh Patil',
                ),
                findsOneWidget,
              );
              await tester.enterText(
                find.widgetWithText(TextField, 'Rate (₹/L) *'),
                '75',
              );
              await tester.tap(
                find.widgetWithText(ElevatedButton, 'Save rate'),
              );
              await tester.pumpAndSettle();
              await tester.pump(const Duration(milliseconds: 300));
              expect(bodies, hasLength(1));
              expect(bodies.first['clientId'], 'cl-1');
              expect(bodies.first['ratePaisaPerUnit'], 7500);
              expect(bodies.first['productId'], 'pr-1');

              // Second round: override form → change Client to — Vendor default —.
              await tester.tap(
                find.widgetWithText(OutlinedButton, 'Add override'),
              );
              await tester.pump(const Duration(milliseconds: 400));
              await selectDropdownItem(
                tester,
                DropdownButtonFormField<String>,
                'Client (leave empty for vendor default)',
                '— Vendor default —',
              );
              await tester.enterText(
                find.widgetWithText(TextField, 'Rate (₹/L) *'),
                '60',
              );
              await tester.tap(
                find.widgetWithText(ElevatedButton, 'Save rate'),
              );
              await tester.pumpAndSettle();
              await tester.pump(const Duration(milliseconds: 300));
              expect(bodies, hasLength(2));
              expect(bodies.last.containsKey('clientId'), isFalse);
              expect(bodies.last['ratePaisaPerUnit'], 6000);
            },
          );
          await tester.pumpWidget(const SizedBox());
        },
      );

      testWidgets(
        'client dropdown change to another client posts that clientId',
        (tester) async {
          Map<String, dynamic>? body;
          final mock = MockClient((req) async {
            if (req.method == 'POST' &&
                req.url.path == '/v1/milk-vendor/rates') {
              body = jsonDecode(req.body) as Map<String, dynamic>;
              return jsonResp({'id': 'mrt-x'}, 201);
            }
            if (req.url.path == '/v1/milk-vendor/clients') {
              return jsonResp({
                'data': [
                  client(),
                  {'id': 'cl-2', 'name': 'tom', 'status': 'active'},
                ],
              }, 200);
            }
            return handleMilk(req);
          });
          await pumpPage(
            tester,
            const MilkAndRatesPage(),
            mock: mock,
            act: () async {
              await tester.tap(
                find.widgetWithText(OutlinedButton, 'Add override'),
              );
              await tester.pump(const Duration(milliseconds: 400));
              await selectDropdownItem(
                tester,
                DropdownButtonFormField<String>,
                'Client (leave empty for vendor default)',
                'tom',
              );
              await tester.enterText(
                find.widgetWithText(TextField, 'Rate (₹/L) *'),
                '60',
              );
              await tester.tap(
                find.widgetWithText(ElevatedButton, 'Save rate'),
              );
              await tester.pumpAndSettle();
              await tester.pump(const Duration(milliseconds: 300));
              expect(body, isNotNull);
              expect(body!['clientId'], 'cl-2');
              expect(body!['ratePaisaPerUnit'], 6000);
            },
          );
          await tester.pumpWidget(const SizedBox());
        },
      );

      testWidgets(
        'product edit sends {name, unit} (no ratePerLiterRupees), deactivate/activate PATCH active',
        (tester) async {
          final patchBodies = <Map<String, dynamic>>[];
          var name = 'Milk';
          var unit = 'litre';
          var active = true;
          final mock = MockClient((req) async {
            if (req.method == 'PATCH' &&
                req.url.path == '/v1/milk-vendor/products/pr-1') {
              final b = jsonDecode(req.body) as Map<String, dynamic>;
              patchBodies.add(b);
              if (b.containsKey('name')) name = b['name'] as String;
              if (b.containsKey('unit')) unit = b['unit'] as String;
              if (b.containsKey('active')) active = b['active'] as bool;
              return jsonResp({
                'id': 'pr-1',
                'name': name,
                'unit': unit,
                'active': active,
              }, 200);
            }
            if (req.url.path == '/v1/milk-vendor/products') {
              return jsonResp({
                'data': [
                  {'id': 'pr-1', 'name': name, 'unit': unit, 'active': active},
                ],
              }, 200);
            }
            return handleMilk(req);
          });
          await pumpPage(
            tester,
            const MilkAndRatesPage(),
            mock: mock,
            act: () async {
              expect(find.text('Milk (litre)'), findsOneWidget);
              await tester.tap(find.byTooltip('Edit product'));
              await tester.pump(const Duration(milliseconds: 400));
              expect(find.text('Edit product'), findsWidgets);
              expect(find.widgetWithText(TextField, 'Milk'), findsOneWidget);
              final unitField = find.widgetWithText(TextField, 'Unit');
              expect(
                tester.widget<TextField>(unitField).controller?.text,
                'litre',
              );
              await tester.enterText(
                find.widgetWithText(TextField, 'Name *'),
                'Buffalo Milk',
              );
              await tester.enterText(
                find.widgetWithText(TextField, 'Unit'),
                '',
              );
              await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
              await tester.pumpAndSettle();
              await tester.pump(const Duration(milliseconds: 300));
              expect(patchBodies.first, {
                'name': 'Buffalo Milk',
                'unit': 'litre',
              });
              expect(
                patchBodies.first.containsKey('ratePerLiterRupees'),
                isFalse,
              );
              expect(find.text('Buffalo Milk (litre)'), findsOneWidget);

              // Deactivate (confirm dialog) → PATCH {active: false}
              await tester.tap(find.widgetWithText(TextButton, 'Deactivate'));
              await tester.pump(const Duration(milliseconds: 400));
              expect(find.text('Deactivate product?'), findsOneWidget);
              await tester.tap(
                find.widgetWithText(ElevatedButton, 'Deactivate'),
              );
              await tester.pumpAndSettle();
              await tester.pump(const Duration(milliseconds: 300));
              expect(patchBodies.last, {'active': false});
              expect(find.text('Deactivated'), findsOneWidget);

              // Activate → PATCH {active: true}
              await tester.tap(find.widgetWithText(TextButton, 'Activate'));
              await tester.pumpAndSettle();
              await tester.pump(const Duration(milliseconds: 300));
              expect(patchBodies.last, {'active': true});
              expect(find.text('Deactivated'), findsNothing);
            },
          );
          await tester.pumpWidget(const SizedBox());
        },
      );
    },
  );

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

    testWidgets('Create bill previews real milk-seller deliveries and posts BillGenerateIn', (tester) async {
      Map<String, dynamic>? body;
      var vendorBillCalls = 0;
      final now = DateTime.now();
      final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      final mock = MockClient((req) async {
        if (req.url.path.startsWith('/v1/milk-vendor/bills')) vendorBillCalls++;
        if (req.url.path == '/v1/milk-seller/bills' && req.method == 'GET') {
          return jsonResp({'data': <dynamic>[], 'total': 0}, 200);
        }
        if (req.url.path == '/v1/milk-seller/deliveries' && req.method == 'GET') {
          return jsonResp({
            'data': [
              {'id': 'd1', 'clientId': 'mcl-1', 'date': '$ym-03', 'status': 'delivered', 'quantityLiters': 1.5, 'ratePerLiter': 60, 'amountRupees': 90},
              {'id': 'd2', 'clientId': 'mcl-1', 'date': '$ym-04', 'status': 'delivered', 'quantityLiters': 1, 'ratePerLiter': 60, 'amountRupees': 60},
              {'id': 'd3', 'clientId': 'mcl-1', 'date': '$ym-05', 'status': 'missed', 'quantityLiters': 0, 'ratePerLiter': 60, 'amountRupees': 0},
            ],
            'total': 3,
          }, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/milk-seller/bills/generate') {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'id': 'mb-1'}, 201);
        }
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        expect(find.widgetWithText(ElevatedButton, 'Create bill'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create bill'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Create bill'), findsWidgets);
        expect(find.text('Preview'), findsOneWidget);
        expect(find.text('Monthly'), findsOneWidget); // Cycle
        expect(find.text('2 entries'), findsOneWidget);
        expect(find.text('₹150'), findsWidgets); // delivery total & balance

        await tester.enterText(
          find.widgetWithText(TextField, 'Adjustment / discount (₹, − for discount)'),
          '-10',
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('₹140'), findsOneWidget);

        await tester.enterText(find.widgetWithText(TextField, 'Notes (shown on bill)'), 'bill note');
        await tester.tap(dialogElevatedButton('Generate'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));

        expect(body, isNotNull);
        expect(body, {
          'clientId': 'mcl-1',
          'month': ym,
          'adjustmentsRupees': -10,
          'note': 'bill note',
        });
        expect(vendorBillCalls, 0);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Create bill Cycle presets auto-fill from-to; Custom guards cross-month spans and notes partial months',
        (tester) async {
      final now = DateTime.now();
      String mmddyyyy(DateTime dt) =>
          '${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')}/${dt.year}';
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/milk-seller/bills' && req.method == 'GET') {
          return jsonResp({'data': <dynamic>[], 'total': 0}, 200);
        }
        if (req.url.path == '/v1/milk-seller/deliveries' && req.method == 'GET') {
          return jsonResp({'data': [], 'total': 0}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create bill'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 600));

        // Cycle dropdown offers the website presets + Custom (2026-12-23).
        await tester.tap(find.byKey(const ValueKey('createBillCycle')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        for (final label in ['Monthly', 'Weekly', 'Fifteen days', 'Custom (pick from – to)']) {
          expect(find.text(label), findsWidgets);
        }

        // Weekly preset → from-to set to this week (Mon–Sun — always a
        // partial month) and the honest partial-month note appears.
        await tester.tap(find.text('Weekly').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final monday = now.subtract(Duration(days: now.weekday - 1));
        final sunday = monday.add(const Duration(days: 6));
        expect(find.text(mmddyyyy(monday)), findsOneWidget);
        expect(find.text(mmddyyyy(sunday)), findsOneWidget);
        expect(find.byKey(const ValueKey('createBillPartialMonthNote')), findsOneWidget);

        // Fifteen days preset → 1st–15th or 16th–end of month.
        await tester.tap(find.byKey(const ValueKey('createBillCycle')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Fifteen days').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        if (now.day <= 15) {
          expect(find.text(mmddyyyy(DateTime(now.year, now.month, 1))), findsOneWidget);
          expect(find.text(mmddyyyy(DateTime(now.year, now.month, 15))), findsOneWidget);
        } else {
          expect(find.text(mmddyyyy(DateTime(now.year, now.month, 16))), findsOneWidget);
          expect(find.text(mmddyyyy(DateTime(now.year, now.month + 1, 0))), findsOneWidget);
        }

        // Manual From pick (previous month's 1st) → the cycle flips to
        // Custom (manual picks override presets) and the cross-month span
        // becomes a DEVICE custom bill — allowed, Generate stays enabled
        // (gapmodule0 #58).
        await tester.tap(find.byKey(const ValueKey('createBillPeriodStart')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byIcon(Icons.chevron_left));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
        await tester.tap(find.text('1').hitTestable());
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('OK'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Custom (pick from – to)'), findsOneWidget); // cycle flipped
        expect(find.byKey(const ValueKey('createBillSpanError')), findsNothing);
        expect(find.byKey(const ValueKey('createBillCustomNote')), findsOneWidget);
        expect(tester.widget<ElevatedButton>(dialogElevatedButton('Generate')).onPressed, isNotNull);

        // Pull To back into the same month → still a partial CUSTOM device
        // bill (custom note, not the monthly partial-month note).
        await tester.tap(find.byKey(const ValueKey('createBillPeriodEnd')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byIcon(Icons.chevron_left));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
        await tester.tap(find.text('15').hitTestable());
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('OK'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const ValueKey('createBillSpanError')), findsNothing);
        expect(find.byKey(const ValueKey('createBillPartialMonthNote')), findsNothing);
        expect(find.byKey(const ValueKey('createBillCustomNote')), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Custom cycle creates device-local bills (many times) with local payments — no server generate',
        (tester) async {
      final now = DateTime.now();
      final ym =
          '${now.year}-${now.month.toString().padLeft(2, '0')}';
      final paths = <String>[];
      Map<String, String>? customRangeQuery;
      final mock = MockClient((req) async {
        paths.add('${req.method} ${req.url.path}');
        if (req.url.path == '/v1/milk-seller/deliveries' && req.method == 'GET') {
          final from = req.url.queryParameters['fromDate'] ?? '';
          final to = req.url.queryParameters['toDate'] ?? '';
          if (from == '$ym-01' && to == '$ym-15') {
            customRangeQuery = req.url.queryParameters;
            return jsonResp({
              'data': [
                {'id': 'cd1', 'clientId': 'mcl-1', 'date': '$ym-03', 'status': 'delivered', 'quantityLiters': 1.5, 'ratePerLiter': 60, 'amountRupees': 90.0, 'note': ''},
                {'id': 'cd2', 'clientId': 'mcl-1', 'date': '$ym-10', 'status': 'delivered', 'quantityLiters': 1, 'ratePerLiter': 60, 'amountRupees': 60.0, 'note': ''},
                {'id': 'cd3', 'clientId': 'mcl-1', 'date': '$ym-12', 'status': 'missed', 'quantityLiters': 0, 'ratePerLiter': 60, 'amountRupees': 0.0, 'note': ''},
              ],
              'total': 3,
            }, 200);
          }
          if (from == '$ym-16' && to == '$ym-${DateTime(now.year, now.month + 1, 0).day.toString().padLeft(2, '0')}') {
            return jsonResp({
              'data': [
                {'id': 'cd4', 'clientId': 'mcl-1', 'date': '$ym-20', 'status': 'delivered', 'quantityLiters': 1.5, 'ratePerLiter': 60, 'amountRupees': 90.0, 'note': ''},
              ],
              'total': 1,
            }, 200);
          }
          return jsonResp({'data': [], 'total': 0}, 200);
        }
        if (req.url.path == '/v1/milk-seller/bills' && req.method == 'GET') {
          return jsonResp({'data': <dynamic>[], 'total': 0}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        return handleMilk(req);
      });

      Future<void> pickDay(String fieldKey, String day) async {
        await tester.tap(find.byKey(ValueKey(fieldKey)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text(day).hitTestable());
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('OK'));
        await tester.pump(const Duration(milliseconds: 400));
      }

      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        // First custom bill: Dec 1–15 (partial month → device bill).
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create bill'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.tap(find.byKey(const ValueKey('createBillCycle')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Custom (pick from – to)').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await pickDay('createBillPeriodEnd', '15');
        // The honest custom-bill note appears.
        expect(find.byKey(const ValueKey('createBillCustomNote')), findsOneWidget);
        await tester.tap(dialogElevatedButton('Generate'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 400));

        // Device bill created: deliveries fetched for the EXACT range and
        // NO server generate call.
        expect(customRangeQuery?['fromDate'], '$ym-01');
        expect(customRangeQuery?['toDate'], '$ym-15');
        expect(paths.where((p) => p.contains('bills/generate')), isEmpty);
        // Card on the Bills list: local id, CUSTOM chip, period line, ₹150.
        expect(find.text('local_mcl-1_$ym-01_$ym-15'), findsOneWidget);
        expect(find.text('CUSTOM'), findsOneWidget);
        expect(find.textContaining('$ym-01 → $ym-15'), findsOneWidget);
        expect(find.text('₹150'), findsWidgets);

        // Record a payment — device ledger, NO server /payments POST.
        await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Record payment'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.widgetWithText(OutlinedButton, 'Record payment'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          tester.widget<TextField>(find.widgetWithText(TextField, 'Amount ₹ *')).controller?.text,
          '150',
        );
        await tester.tap(find.widgetWithText(ElevatedButton, 'Record payment'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(paths.where((p) => p.contains('/payments')), isEmpty);
        final prefs = await SharedPreferences.getInstance();
        final stored = jsonDecode(prefs.getString('milk_custom_bills')!) as List;
        expect(stored.length, 1);
        expect((stored.first as Map)['paidAmountRupees'], 150);
        expect(((stored.first as Map)['payments'] as List).length, 1);

        // Many times: a second custom bill for Dec 16–end coexists.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create bill'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.tap(find.byKey(const ValueKey('createBillCycle')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Custom (pick from – to)').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await pickDay('createBillPeriodStart', '16');
        await tester.tap(dialogElevatedButton('Generate'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('local_mcl-1_$ym-01_$ym-15'), findsOneWidget);
        expect(find.text('local_mcl-1_$ym-16_$ym-${DateTime(now.year, now.month + 1, 0).day.toString().padLeft(2, '0')}'), findsOneWidget);
        final stored2 = jsonDecode(prefs.getString('milk_custom_bills')!) as List;
        expect(stored2.length, 2);
        await tester.pump(const Duration(seconds: 5));
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Record payment on Payments tab posts BillPaymentIn rupees to bill payments endpoint',
        (tester) async {
      Map<String, dynamic>? body;
      var payPath = '';
      final mock = MockClient((req) async {
        if (req.method == 'POST' &&
            req.url.path == '/v1/milk-seller/bills/mbill_mcl-1_2026-12/payments') {
          payPath = req.url.path;
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 201);
        }
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkBillsPage(), mock: mock, act: () async {
        await tester.tap(find.byKey(const ValueKey('billsSwitch_payments')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Record Payment'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.textContaining('outside Agrovercity'), findsOneWidget);
        expect(
          tester.widget<TextField>(find.widgetWithText(TextField, 'Amount (₹) *')).controller?.text,
          '160',
        );
        await tester.enterText(find.widgetWithText(TextField, 'Amount (₹) *'), '50');
        await selectDropdownItem(tester, DropdownButtonFormField<String>, 'Method', 'UPI');
        await tester.enterText(find.widgetWithText(TextField, 'Notes'), 'note-1');
        await tester.tap(dialogElevatedButton('Record payment'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));

        expect(payPath, '/v1/milk-seller/bills/mbill_mcl-1_2026-12/payments');
        expect(body, {'amount': 50, 'method': 'upi', 'note': 'note-1'});
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('today tab status filter: All / Active / Paused / Deactivated (status=all + server inactive + active-only Save Day)',
        (tester) async {
      final clientStatusParams = <String?>[];
      Map<String, dynamic>? bulkBody;
      final all = [
        {'id': 'cl-1', 'name': 'Ramesh Patil', 'status': 'active', 'defaultLiters': 3, 'defaultProductId': 'pr-1', 'ratePaisaPerUnit': 6000},
        {'id': 'cl-2', 'name': 'Sunita Kadam', 'status': 'paused', 'defaultLiters': 2, 'defaultProductId': 'pr-1', 'ratePaisaPerUnit': 6000},
        {'id': 'cl-3', 'name': 'Tom D', 'status': 'inactive', 'defaultLiters': 1, 'defaultProductId': 'pr-1', 'ratePaisaPerUnit': 6000},
      ];
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/milk-vendor/clients') {
          // Simulate the REAL server default: missing status → active only!
          final s = req.url.queryParameters['status'] ?? 'active';
          clientStatusParams.add(req.url.queryParameters['status']);
          final filtered = s == 'all'
              ? all
              : all.where((c) => c['status'] == s).toList();
          return jsonResp({'data': filtered}, 200);
        }
        if (req.url.path == '/v1/milk-vendor/today') {
          return jsonResp({'date': '2026-12-09', 'summary': {'requiredCount': 1}, 'rows': []}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/milk-vendor/deliveries/bulk') {
          bulkBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const TodaysSchedulePage(), mock: mock, act: () async {
        expect(clientStatusParams.first, 'all'); // proves ?status=all requested
        // All (default): every client visible, Save Day denominator counts ACTIVE only.
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.text('Sunita Kadam'), findsOneWidget);
        expect(find.text('Tom D'), findsOneWidget);
        expect(find.text('Save Day → (0/1)'), findsOneWidget);

        // Paused: only Sunita, rendered read-only
        await tapFilterPill(tester, 'todayStatusFilter', 'Paused');
        expect(find.text('Ramesh Patil'), findsNothing);
        expect(find.text('Sunita Kadam'), findsOneWidget);
        expect(find.text('Tom D'), findsNothing);

        // Deactivated: only Tom (status 'inactive')
        await tapFilterPill(tester, 'todayStatusFilter', 'Deactivated');
        expect(find.text('Sunita Kadam'), findsNothing);
        expect(find.text('Tom D'), findsOneWidget);

        // Active: only Ramesh (the saveable working list)
        await tapFilterPill(tester, 'todayStatusFilter', 'Active');
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.text('Tom D'), findsNothing);
        expect(find.text('Save'), findsOneWidget); // active row is punchable

        // Bulk Save Day posts ONLY the active client and updates (1/1)
        await tapFilterPill(tester, 'todayStatusFilter', 'All');
        await tester.tap(find.text('Save Day → (0/1)'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 300));
        expect(bulkBody, isNotNull);
        final entries = bulkBody!['entries'] as List;
        expect(entries.length, 1);
        expect(entries.single['clientId'], 'cl-1');
        expect(find.text('Save Day → (1/1)'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Client history on unified milk-seller Clients', () {
    testWidgets('History sheet shows real client/delivery/bill/payment timeline with clientId queries',
        (tester) async {
      final queries = <String>[];
      final mock = MockClient((req) async {
        queries.add('${req.method} ${req.url.path}?${req.url.query}');
        if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkClientsPage(embedded: true), mock: mock, act: () async {
        await tester.tap(find.byKey(const ValueKey('clientHistoryBtn_mcl-1')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.textContaining('History — Tushar Chaudhari'), findsOneWidget);
        expect(find.text('Client added'), findsOneWidget);
        expect(find.textContaining('Delivered — 2026-12-19'), findsOneWidget);
        expect(find.text('Bill — 2026-12'), findsOneWidget);
        expect(queries.any((q) => q.startsWith('GET /v1/milk-seller/deliveries?clientId=mcl-1')), isTrue);
        expect(queries.any((q) => q.startsWith('GET /v1/milk-seller/bills?clientId=mcl-1')), isTrue);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Add Client on fresh milk-seller account with zero clients and zero products', () {
    testWidgets('adds first client directly on milk-seller store without products or KYC vendor calls', (tester) async {
      final clientsList = <Map<String, dynamic>>[];
      Map<String, dynamic>? clientBody;
      var vendorCalls = 0;
      final mock = MockClient((req) async {
        if (req.url.path.startsWith('/v1/milk-vendor/')) {
          if (req.method != 'GET') vendorCalls++;
          if (req.url.path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
          if (req.url.path == '/v1/milk-vendor/rates') return jsonResp({'data': []}, 200);
          vendorCalls++;
        }
        if (req.url.path == '/v1/milk-seller/clients') {
          if (req.method == 'POST') {
            clientBody = jsonDecode(req.body) as Map<String, dynamic>;
            final created = {...clientBody!, 'id': 'mcl_new1', 'status': 'active'};
            clientsList.add(created);
            return jsonResp(created, 201);
          }
          return jsonResp({'data': clientsList, 'total': clientsList.length}, 200);
        }
        return handleMilk(req);
      });
      await pumpPage(tester, const MilkClientsPage(), mock: mock, act: () async {
        expect(find.text('No clients yet'), findsOneWidget);
        await tester.tap(find.widgetWithText(FloatingActionButton, 'Add Client'));
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextField, 'Name *'), 'LiveTest Kadam');
        await tester.enterText(find.widgetWithText(TextField, 'Default Qty (L) *'), '2');
        await tester.enterText(find.widgetWithText(TextField, 'Rate ₹/L *'), '64');
        await tester.tap(dialogElevatedButton('Save Client'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));

        expect(clientBody, isNotNull);
        expect(clientBody!['name'], 'LiveTest Kadam');
        expect(clientBody!['ratePerLiter'], 64);
        expect(find.text('LiveTest Kadam'), findsOneWidget);
        expect(vendorCalls, 0); // zero non-bridge reads or writes on milk-vendor
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkAndRatesPage', () {
    testWidgets(
      'default rates and overrides render separately with real keys and — fallbacks',
      (tester) async {
        String? clientStatusQuery;
        final mock = MockClient((req) async {
          if (req.url.path == '/v1/milk-vendor/clients') {
            clientStatusQuery = req.url.queryParameters['status'];
            return jsonResp({
              'data': [
                client(),
                {
                  'id': 'cl-paused',
                  'name': 'Sunita Paused',
                  'status': 'paused',
                },
              ],
            }, 200);
          }
          if (req.url.path == '/v1/milk-vendor/products') {
            return jsonResp({
              'data': [
                {'id': 'pr-1', 'name': 'Milk', 'unit': 'litre', 'active': true},
              ],
            }, 200);
          }
          if (req.url.path == '/v1/milk-vendor/rates') {
            return jsonResp({
              'data': [
                {
                  'id': 'r1',
                  'productId': 'pr-1',
                  'clientId': null,
                  'ratePaisaPerUnit': 5500,
                  'effectiveFrom': '2026-12-19',
                },
                {
                  'id': 'r2',
                  'productId': 'pr-1',
                  'clientId': 'cl-1',
                  'ratePaisaPerUnit': 5000,
                  'effectiveFrom': '2026-12-19',
                },
                {
                  'id': 'r3',
                  'productId': 'pr-1',
                  'clientId': 'cl-1',
                  'ratePaisaPerUnit': 7500,
                  'effectiveFrom': '2026-12-19',
                },
                {
                  'id': 'r4',
                  'productId': 'pr-1',
                  'clientId': 'cl-missing',
                  'ratePaisaPerUnit': 5000,
                  'effectiveFrom': '2026-12-20',
                },
                {
                  'id': 'r5',
                  'productId': 'pr-1',
                  'clientId': 'cl-paused',
                  'ratePaisaPerUnit': 7550,
                  'effectiveFrom': '2026-12-21',
                },
                {
                  'id': 'r6',
                  'productId': 'pr-unknown',
                  'clientId': null,
                  'ratePaisaPerUnit': 4000,
                  'effectiveFrom': '2026-12-18',
                },
              ],
            }, 200);
          }
          return handleMilk(req);
        });
        await pumpPage(
          tester,
          const MilkAndRatesPage(),
          mock: mock,
          act: () async {
            expect(clientStatusQuery, 'all');
            expect(
              find.text('Milk (litre)'),
              findsOneWidget,
            ); // product row shows unit

            // Default rates section: two default rules (no clientId), names resolved by productId.
            expect(find.text('Milk'), findsOneWidget);
            expect(find.text('₹55/L · from 2026-12-19'), findsOneWidget);
            expect(
              find.text('—'),
              findsOneWidget,
            ); // unknown productId fallback
            expect(find.text('₹40/L · from 2026-12-18'), findsOneWidget);

            // Client-specific overrides: client · product, duplicates kept, — and decimal formatting.
            expect(find.text('Ramesh Patil · Milk'), findsNWidgets(2));
            expect(find.text('₹50/L · from 2026-12-19'), findsOneWidget);
            expect(find.text('₹75/L · from 2026-12-19'), findsOneWidget);
            expect(find.text('— · Milk'), findsOneWidget);
            expect(find.text('₹50/L · from 2026-12-20'), findsOneWidget);
            expect(find.text('Sunita Paused · Milk'), findsOneWidget);
            expect(find.text('₹75.50/L · from 2026-12-21'), findsOneWidget);

            expect(
              find.textContaining('Rate changes never rewrite history'),
              findsOneWidget,
            );
            expect(
              find.text(
                'No default rates yet. Rates are required before deliveries can be billed.',
              ),
              findsNothing,
            );
            expect(
              find.text(
                'No overrides — every client pays the default product rate.',
              ),
              findsNothing,
            );
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'empty states + disabled rate buttons when products/clients missing; Add product flow',
      (tester) async {
        Map<String, dynamic>? createBody;
        var products = <Map<String, dynamic>>[];
        final mock = MockClient((req) async {
          if (req.method == 'POST' &&
              req.url.path == '/v1/milk-vendor/products') {
            createBody = jsonDecode(req.body) as Map<String, dynamic>;
            final p = {
              'id': 'pr-new',
              'name': createBody!['name'],
              'unit': createBody!['unit'],
              'active': true,
            };
            products = [p];
            return jsonResp(p, 201);
          }
          if (req.url.path == '/v1/milk-vendor/products') {
            return jsonResp({'data': products}, 200);
          }
          if (req.url.path == '/v1/milk-vendor/rates') {
            return jsonResp({'data': <dynamic>[]}, 200);
          }
          if (req.url.path == '/v1/milk-vendor/clients') {
            return jsonResp({'data': <dynamic>[]}, 200);
          }
          return handleMilk(req);
        });
        await pumpPage(
          tester,
          const MilkAndRatesPage(),
          mock: mock,
          act: () async {
            expect(
              find.text('No products yet — add Milk, Buffalo Milk, Curd, etc.'),
              findsOneWidget,
            );
            expect(
              find.text(
                'No default rates yet. Rates are required before deliveries can be billed.',
              ),
              findsOneWidget,
            );
            expect(
              find.text(
                'No overrides — every client pays the default product rate.',
              ),
              findsOneWidget,
            );
            expect(
              tester
                  .widget<ElevatedButton>(
                    find.widgetWithText(ElevatedButton, 'Set default rate'),
                  )
                  .onPressed,
              isNull,
            );
            expect(
              tester
                  .widget<OutlinedButton>(
                    find.widgetWithText(OutlinedButton, 'Add override'),
                  )
                  .onPressed,
              isNull,
            );

            await tester.tap(
              find.widgetWithText(OutlinedButton, 'Add product'),
            );
            await tester.pump(const Duration(milliseconds: 400));
            expect(
              tester
                  .widget<TextField>(find.widgetWithText(TextField, 'Unit'))
                  .controller
                  ?.text,
              'litre',
            ); // Unit default
            await tester.enterText(
              find.widgetWithText(TextField, 'Name *'),
              'Milk',
            );
            await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
            await tester.pumpAndSettle();
            await tester.pump(const Duration(milliseconds: 300));
            expect(createBody, {'name': 'Milk', 'unit': 'litre'});
            expect(find.text('Milk (litre)'), findsOneWidget);
            // Products now exist, but still no clients → Add override stays disabled.
            expect(
              tester
                  .widget<ElevatedButton>(
                    find.widgetWithText(ElevatedButton, 'Set default rate'),
                  )
                  .onPressed,
              isNotNull,
            );
            expect(
              tester
                  .widget<OutlinedButton>(
                    find.widgetWithText(OutlinedButton, 'Add override'),
                  )
                  .onPressed,
              isNull,
            );
          },
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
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
