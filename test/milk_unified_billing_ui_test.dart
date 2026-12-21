import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/milk_vendor/customer_passbook_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_analytics_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_bills_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_clients_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_route_observer.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/monthly_billing_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/punch_sheet_page.dart';
import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/utils/bill_share_url.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Object body, int status) => http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  String todayIso() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String currentYm() => todayIso().substring(0, 7);

  Map<String, dynamic> sellerClient({
    String id = 'mcl-1',
    String name = 'Tushar Chaudhari',
    String status = 'active',
    num qty = 1,
    num rate = 60,
    String phone = '+919812345678',
  }) =>
      {
        'id': id,
        'name': name,
        'phone': phone,
        'address': 'Niphad village',
        'deliverySlot': 'Morning',
        'milkType': 'Cow',
        'defaultQuantityLiters': qty,
        'ratePerLiter': rate,
        'startDate': '${currentYm()}-01',
        'status': status,
        'notes': '',
        'createdAt': '${currentYm()}-01T08:00:00+00:00',
      };

  Map<String, dynamic> sampleBill({num total = 180, num paid = 20, String status = 'sent'}) => {
        'id': 'mbill_mcl-1_${currentYm()}',
        'billNumber': 'MB-202612-9760',
        'clientId': 'mcl-1',
        'clientName': 'Tushar Chaudhari',
        'month': currentYm(),
        'periodStart': '${currentYm()}-01',
        'periodEnd': '${currentYm()}-28',
        'status': status,
        'paidAmountRupees': paid,
        'adjustmentsRupees': 0,
        'note': '',
        'generatedAt': '${todayIso()}T09:00:00+00:00',
        'summary': {
          'subtotalRupees': total,
          'totalRupees': total,
          'previousBalanceRupees': 0,
          'adjustmentsRupees': 0,
          'totalLiters': 3,
          'billedDays': 1,
          'missedDays': 0,
        },
        'lineItems': [
          {'date': '${currentYm()}-10', 'quantityLiters': 3, 'ratePerLiter': 60, 'amountRupees': total},
        ],
        'payments': [
          if (paid > 0) {'amount': paid, 'method': 'cash', 'note': 'part pay', 'paidAt': '${currentYm()}-11'},
        ],
      };

  MockClient baseMock(Future<Map<String, dynamic>> Function(http.Request req)? override) {
    return MockClient((req) async {
      if (override != null) {
        final r = await override(req);
        // Sentinel empty map with '_handled' handled below via helper wrapper.
        if (r.containsKey('_unhandled') != true) return jsonResp(r, r['_status'] as int? ?? 200);
      }
      if (req.url.path == '/v1/milk-vendor/clients') {
        return jsonResp({'data': <dynamic>[]}, 200);
      }
      if (req.url.path == '/v1/milk-vendor/rates') {
        return jsonResp({'data': <dynamic>[]}, 200);
      }
      if (req.url.path == '/v1/milk-seller/clients') {
        return jsonResp({'data': [sellerClient()], 'total': 1}, 200);
      }
      if (req.url.path == '/v1/milk-seller/deliveries') {
        return jsonResp({'data': <dynamic>[], 'total': 0}, 200);
      }
      if (req.url.path == '/v1/milk-seller/bills') {
        final b = sampleBill();
        return jsonResp({'data': [b], 'total': 1}, 200);
      }
      if (req.url.path == '/v1/milk-seller/bills/mbill_mcl-1_${currentYm()}' && req.method == 'GET') {
        return jsonResp(sampleBill(), 200);
      }
      if (req.url.path == '/v1/milk-seller/analytics') {
        return jsonResp({'monthToDate': {'liters': 30, 'deliveredDays': 5}}, 200);
      }
      if (req.url.path.startsWith('/v1/milk-seller/clients/') && req.url.path.endsWith('/calendar')) {
        return jsonResp({'days': [], 'summary': {'deliveredDays': 0, 'missedDays': 0}}, 200);
      }
      return jsonResp({'data': <dynamic>[]}, 200);
    });
  }

  Future<void> pumpPage(
    WidgetTester tester,
    Widget page,
    MockClient mock, {
    Size size = const Size(900, 2000),
    bool withObserver = true,
  }) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': fakeAccess});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        navigatorObservers: withObserver ? [milkRouteObserver] : const [],
        home: Scaffold(body: page),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 300));
    }, () => mock);
  }

  Future<void> pumpMore(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> clearSnack(WidgetTester tester) async {
    final scaffolds = find.byType(Scaffold);
    if (scaffolds.evaluate().isNotEmpty) {
      ScaffoldMessenger.of(tester.element(scaffolds.first)).hideCurrentSnackBar();
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  group('Standalone milk pages — removed outer tabs and alignment', () {
    testWidgets('Punch Sheet Day punch / Entries switch equal size & aligned, no outer tabs', (tester) async {
      await pumpPage(tester, const MilkPunchSheetPage(), baseMock(null));
      await http.runWithClient(() async {
        final d = find.byKey(const ValueKey('punchSwitch_day'));
        final e = find.byKey(const ValueKey('punchSwitch_entries'));
        expect(d, findsOneWidget);
        expect(e, findsOneWidget);
        final dr = tester.getRect(d);
        final er = tester.getRect(e);
        expect(dr.width, closeTo(er.width, 0.5));
        expect(dr.height, closeTo(er.height, 0.5));
        expect(dr.top, closeTo(er.top, 0.5));
        expect(find.text('Clients'), findsNothing);
        expect(find.text('Bills'), findsNothing);
        expect(find.text('Analytics'), findsNothing);
        expect(find.text('Deliveries'), findsNothing);
      }, () => baseMock(null));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Monthly Billing and Pay standalone has header + Monthly Bills body and NO outer tab names',
        (tester) async {
      await pumpPage(tester, const MonthlyBillingPage(), baseMock(null));
      expect(find.text('Monthly Billing and Pay'), findsOneWidget);
      expect(find.text('Monthly Bills (1)'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Generate Bill'), findsOneWidget);
      expect(find.text('Bills'), findsNothing);
      expect(find.text('Clients'), findsNothing);
      expect(find.text('Deliveries'), findsNothing);
      expect(find.text('Analytics'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Delivery Analytics standalone shows analytics content and NONE of Clients/Deliveries/Bills/Analytics texts',
        (tester) async {
      await pumpPage(tester, const MilkAnalyticsPage(), baseMock(null));
      expect(find.text('Delivery Analytics'), findsOneWidget);
      expect(find.text('Month Liters'), findsOneWidget);
      expect(find.text('Analytics'), findsNothing);
      expect(find.text('Clients'), findsNothing);
      expect(find.text('Deliveries'), findsNothing);
      expect(find.text('Bills'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Customer Passbook 2x2 tabs and summary tiles have exact aligned geometry',
        (tester) async {
      await pumpPage(tester, const CustomerPassbookPage(), baseMock(null));
      final r0 = tester.getRect(find.byKey(const ValueKey('passbookTab_0')));
      final r1 = tester.getRect(find.byKey(const ValueKey('passbookTab_1')));
      final r2 = tester.getRect(find.byKey(const ValueKey('passbookTab_2')));
      final r3 = tester.getRect(find.byKey(const ValueKey('passbookTab_3')));
      expect(r0.width, closeTo(r1.width, 0.5));
      expect(r0.width, closeTo(r2.width, 0.5));
      expect(r0.height, closeTo(r2.height, 0.5));
      expect(r0.top, closeTo(r1.top, 0.5));
      expect(r2.top, closeTo(r3.top, 0.5));
      expect(r0.left, closeTo(r2.left, 0.5));
      expect(r1.left, closeTo(r3.left, 0.5));
      expect(r2.top, greaterThan(r0.bottom));

      final s3 = tester.getRect(find.byKey(const ValueKey('passbookStat_3')));
      final s0 = tester.getRect(find.byKey(const ValueKey('passbookStat_0')));
      final s5 = tester.getRect(find.byKey(const ValueKey('passbookStat_5')));
      final s7 = tester.getRect(find.byKey(const ValueKey('passbookStat_7')));
      expect(s3.width, closeTo(s0.width, 0.5));
      expect(s5.width, closeTo(s7.width, 0.5));
      expect(s3.height, closeTo(s5.height, 0.5));
      expect(s3.top, closeTo(s0.top, 0.5));
      expect(s5.top, closeTo(s7.top, 0.5));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('syncMilkVendorClientsToSeller bridge (unit with mocked HTTP)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({'agrovercity_access_token': fakeAccess});
    });

    test('mirrors vendor client once with real rate rule, source tag and ml->L conversion; second run creates 0', () async {
      final sellerClients = <Map<String, dynamic>>[];
      final posts = <Map<String, dynamic>>[];
      var targetGets = 0;
      final mock = MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/v1/milk-seller/clients') {
          targetGets++;
          return jsonResp({'data': sellerClients}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/milk-seller/clients') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          posts.add(body);
          final created = {...body, 'id': 'mcl_mirror_1', 'status': 'active'};
          sellerClients.add(created);
          return jsonResp(created, 201);
        }
        if (req.method == 'GET' && req.url.path == '/v1/milk-vendor/clients') {
          return jsonResp({
            'data': [
              {
                'id': 'mvc_1',
                'name': 'shubhangi',
                'whatsappNumber': '+919876543210',
                'defaultQuantityMilliLitres': 1500,
                'defaultProductId': 'mpr_1',
                'status': 'active',
                'defaultShift': 'evening',
              },
            ],
          }, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/milk-vendor/rates') {
          return jsonResp({
            'data': [
              {'id': 'r1', 'productId': 'mpr_1', 'clientId': null, 'ratePaisaPerUnit': 4800},
              {'id': 'r2', 'productId': 'mpr_1', 'clientId': 'mvc_1', 'ratePaisaPerUnit': 5000},
            ],
          }, 200);
        }
        return jsonResp({'error': 'unexpected ${req.method} ${req.url.path}'}, 500);
      });

      await http.runWithClient(() async {
        final first = await ApiService.syncMilkVendorClientsToSeller();
        expect(first, 1);
        expect(posts, hasLength(1));
        expect(posts.first['name'], 'shubhangi');
        expect(posts.first['ratePerLiter'], 50.0); // client-specific 5000 paisa wins over 4800 default
        expect(posts.first['defaultQuantityLiters'], 1.5);
        expect(posts.first['deliverySlot'], 'Evening');
        expect(posts.first['phone'], '+919876543210');
        expect(posts.first['notes'], contains('[src:mvc_1]'));

        final second = await ApiService.syncMilkVendorClientsToSeller();
        expect(second, 0);
        expect(posts, hasLength(1)); // no duplicate on subsequent load
        expect(targetGets, 2); // re-verified server state each load
      }, () => mock);
    });

    test('aborts with 0 creates when vendor clients GET fails (403 KYC) or target GET fails', () async {
      var posts = 0;
      final kycMock = MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/v1/milk-seller/clients') {
          return jsonResp({'data': <dynamic>[]}, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/milk-vendor/clients') {
          return jsonResp({'error': {'code': 'KYC_REQUIRED', 'message': 'KYC required'}}, 403);
        }
        if (req.method == 'POST') {
          posts++;
          return jsonResp({'id': 'should-not-happen'}, 201);
        }
        return jsonResp({'data': []}, 200);
      });
      await http.runWithClient(() async {
        expect(await ApiService.syncMilkVendorClientsToSeller(), 0);
        expect(posts, 0);
      }, () => kycMock);

      final failTargetMock = MockClient((req) async {
        if (req.url.path == '/v1/milk-seller/clients' && req.method == 'GET') {
          return jsonResp({'error': 'server down'}, 500);
        }
        if (req.url.path == '/v1/milk-vendor/clients') {
          return jsonResp({'data': [{'id': 'mvc_9', 'name': 'Rate Ready', 'ratePerLiter': 50}]}, 200);
        }
        if (req.method == 'POST') {
          posts++;
          return jsonResp({'id': 'x'}, 201);
        }
        return jsonResp({'data': []}, 200);
      });
      await http.runWithClient(() async {
        expect(await ApiService.syncMilkVendorClientsToSeller(), 0);
        expect(posts, 0);
      }, () => failTargetMock);
    });

    test('concurrent calls share one in-flight bridge; clients without a real rate are skipped; non-active archived',
        () async {
      var vendorGets = 0;
      var posts = 0;
      final archivedPuts = <Map<String, dynamic>>[];
      final mock = MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/v1/milk-seller/clients') {
          return jsonResp({'data': <dynamic>[]}, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/milk-vendor/clients') {
          vendorGets++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return jsonResp({
            'data': [
              {'id': 'mvc_a', 'name': 'Has Rate', 'defaultLiters': 2, 'ratePerLiter': 52, 'status': 'paused'},
              {'id': 'mvc_b', 'name': 'No Rate', 'defaultLiters': 1, 'status': 'active'},
            ],
          }, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/milk-vendor/rates') {
          return jsonResp({'data': []}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/milk-seller/clients') {
          posts++;
          return jsonResp({'id': 'mcl_new_a'}, 201);
        }
        if (req.method == 'PUT' && req.url.path == '/v1/milk-seller/clients/mcl_new_a') {
          archivedPuts.add(jsonDecode(req.body) as Map<String, dynamic>);
          return jsonResp({'id': 'mcl_new_a', 'status': 'archived'}, 200);
        }
        return jsonResp({}, 200);
      });
      await http.runWithClient(() async {
        final results = await Future.wait([
          ApiService.syncMilkVendorClientsToSeller(),
          ApiService.syncMilkVendorClientsToSeller(),
          ApiService.syncMilkVendorClientsToSeller(),
        ]);
        expect(results, [1, 1, 1]); // all three callers shared one future
        expect(vendorGets, 1);
        expect(posts, 1); // only 'Has Rate' (No Rate skipped, no invented rate)
        expect(archivedPuts, [{'status': 'archived'}]); // paused mapped to archived
      }, () => mock);
    });
  });

  group('Unified cross-feature client & billing flow (shared mock store)', () {
    testWidgets(
        'client added in Clients appears in Punch Sheet Day punch, Monthly Billing & Bills & Payments; bill opens on tap',
        (tester) async {
      final storeClients = <Map<String, dynamic>>[];
      final storeDeliveries = <Map<String, dynamic>>[];
      final storeBills = <Map<String, dynamic>>[];

      final mock = MockClient((req) async {
        final path = req.url.path;
        final q = req.url.queryParameters;
        if (path == '/v1/milk-vendor/clients') return jsonResp({'data': []}, 200);
        if (path == '/v1/milk-seller/clients' && req.method == 'POST') {
          final b = jsonDecode(req.body) as Map<String, dynamic>;
          final created = {...b, 'id': 'mcl_flow_1', 'status': 'active', 'createdAt': '${todayIso()}T08:00:00+00:00'};
          storeClients.add(created);
          return jsonResp(created, 201);
        }
        if (path == '/v1/milk-seller/clients' && req.method == 'GET') {
          final s = q['status'] ?? 'active';
          final list = s == 'all' ? storeClients : storeClients.where((c) => c['status'] == s).toList();
          return jsonResp({'data': list, 'total': list.length}, 200);
        }
        if (path == '/v1/milk-seller/deliveries' && req.method == 'POST') {
          final b = jsonDecode(req.body) as Map<String, dynamic>;
          final cid = b['clientId'] as String;
          final c = storeClients.firstWhere((x) => x['id'] == cid);
          final status = b['status'] ?? 'delivered';
          final qty = (b['quantityLiters'] as num?) ?? (c['defaultQuantityLiters'] as num);
          final row = {
            ...b,
            'id': 'mdlv_${cid}_${b['date']}',
            'clientName': c['name'],
            'quantityLiters': status == 'delivered' ? qty : 0,
            'ratePerLiter': c['ratePerLiter'],
            'amountRupees': status == 'delivered' ? qty * (c['ratePerLiter'] as num) : 0,
          };
          storeDeliveries.removeWhere((r) => r['clientId'] == cid && r['date'] == b['date']);
          storeDeliveries.add(Map<String, dynamic>.from(row));
          return jsonResp(row, 201);
        }
        if (path == '/v1/milk-seller/deliveries' && req.method == 'GET') {
          var list = storeDeliveries.toList();
          if (q['clientId'] != null) list = list.where((d) => d['clientId'] == q['clientId']).toList();
          if (q['fromDate'] != null) list = list.where((d) => (d['date'] as String).compareTo(q['fromDate']!) >= 0).toList();
          if (q['toDate'] != null) list = list.where((d) => (d['date'] as String).compareTo(q['toDate']!) <= 0).toList();
          return jsonResp({'data': list, 'total': list.length}, 200);
        }
        if (path == '/v1/milk-seller/bills' && req.method == 'GET') {
          return jsonResp({'data': storeBills, 'total': storeBills.length}, 200);
        }
        if (path == '/v1/milk-seller/bills/generate' && req.method == 'POST') {
          final b = jsonDecode(req.body) as Map<String, dynamic>;
          final cid = b['clientId'] as String;
          final month = b['month'] as String;
          final c = storeClients.firstWhere((x) => x['id'] == cid);
          final lines = storeDeliveries
              .where((d) => d['clientId'] == cid && (d['date'] as String).startsWith(month) && d['status'] == 'delivered')
              .toList();
          num subtotal = 0;
          num liters = 0;
          for (final l in lines) {
            subtotal += l['amountRupees'] as num;
            liters += l['quantityLiters'] as num;
          }
          final adj = (b['adjustmentsRupees'] as num?) ?? 0;
          final bill = {
            'id': 'mbill_${cid}_$month',
            'billNumber': 'MB-${month.replaceAll('-', '')}-0001',
            'clientId': cid,
            'clientName': c['name'],
            'month': month,
            'periodStart': '$month-01',
            'periodEnd': '$month-28',
            'status': 'draft',
            'paidAmountRupees': 0,
            'adjustmentsRupees': adj,
            'note': b['note'] ?? '',
            'generatedAt': '${todayIso()}T09:00:00+00:00',
            'summary': {
              'subtotalRupees': subtotal,
              'totalRupees': subtotal + adj,
              'previousBalanceRupees': 0,
              'adjustmentsRupees': adj,
              'totalLiters': liters,
              'billedDays': lines.length,
              'missedDays': 0,
            },
            'lineItems': lines,
            'payments': [],
          };
          storeBills.add(Map<String, dynamic>.from(bill));
          return jsonResp(bill, 201);
        }
        if (path.startsWith('/v1/milk-seller/bills/') && req.method == 'GET') {
          final id = path.split('/')[4];
          final b = storeBills.firstWhere((x) => x['id'] == id);
          return jsonResp(b, 200);
        }
        return jsonResp({'data': []}, 200);
      });

      await http.runWithClient(() async {
        SharedPreferences.setMockInitialValues({'agrovercity_access_token': fakeAccess});
        tester.view.physicalSize = const Size(900, 2000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // 1. Add client in All Services Clients
        await tester.pumpWidget(MaterialApp(
          navigatorObservers: [milkRouteObserver],
          home: Scaffold(body: const MilkClientsPage(embedded: true)),
        ));
        await tester.pump();
        await pumpMore(tester);
        expect(find.text('No clients yet'), findsOneWidget);

        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Client'));
        await pumpMore(tester);
        await tester.enterText(find.widgetWithText(TextField, 'Name *'), 'Flow Test Kumar');
        await tester.enterText(find.widgetWithText(TextField, 'Default Qty (L) *'), '2');
        await tester.enterText(find.widgetWithText(TextField, 'Rate ₹/L *'), '55');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save Client'));
        await pumpMore(tester);
        expect(find.text('Flow Test Kumar'), findsOneWidget);
        expect(storeClients, hasLength(1));

        // 2. Punch Sheet shows the new client on Day punch — save delivery
        await tester.pumpWidget(MaterialApp(
          navigatorObservers: [milkRouteObserver],
          home: const MilkPunchSheetPage(),
        ));
        await tester.pump();
        await pumpMore(tester);
        expect(find.byKey(const ValueKey('dayRow_mcl_flow_1')), findsOneWidget);
        expect(find.text('Flow Test Kumar'), findsOneWidget);

        await tester.tap(find.descendant(
          of: find.byKey(const ValueKey('dayRow_mcl_flow_1')),
          matching: find.widgetWithText(ElevatedButton, 'Save'),
        ));
        await pumpMore(tester);
        expect(storeDeliveries, hasLength(1));
        expect(storeDeliveries.first['amountRupees'], 110); // 2 L * Rs. 55

        // 3. Monthly Billing generates bill from those deliveries and opens on tap
        await tester.pumpWidget(MaterialApp(
          navigatorObservers: [milkRouteObserver],
          home: const MonthlyBillingPage(),
        ));
        await tester.pump();
        await pumpMore(tester);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Generate Bill'));
        await pumpMore(tester);
        expect(find.text('Generate Monthly Bill'), findsOneWidget);
        await tester.tap(find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(ElevatedButton, 'Generate Bill'),
        ));
        await pumpMore(tester);
        await clearSnack(tester);
        expect(storeBills, hasLength(1));
        expect(find.text('Monthly Bills (1)'), findsOneWidget);

        // Bill opens on tap (info area)
        final billNo = 'MB-${currentYm().replaceAll('-', '')}-0001';
        await tester.tap(find.text(billNo));
        await pumpMore(tester);
        expect(find.text('Customer full name'), findsOneWidget);
        expect(find.text('Total amount'), findsOneWidget);
        expect(find.text('₹110'), findsWidgets);

        // Close bill sheet route
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();

        // Duplicate guard in Generate form with Open existing bill button
        await tester.tap(find.widgetWithText(ElevatedButton, 'Generate Bill'));
        await pumpMore(tester);
        expect(find.textContaining('A bill already exists for this client'), findsOneWidget);
        expect(find.widgetWithText(OutlinedButton, 'Open existing bill'), findsOneWidget);
        await tester.tap(find.widgetWithText(OutlinedButton, 'Open existing bill'));
        await pumpMore(tester);
        expect(find.text('Customer full name'), findsOneWidget);
        expect(storeBills, hasLength(1)); // still only one bill — no duplicate created

        // Pop open detail sheet + Generate dialog routes back to home
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        nav.popUntil((r) => r.isFirst);
        await tester.pumpAndSettle();

        // 4. Bills & Payments in All Services sees the same client and bill
        await tester.pumpWidget(MaterialApp(
          navigatorObservers: [milkRouteObserver],
          home: const MilkBillsPage(),
        ));
        await tester.pump();
        await pumpMore(tester);
        expect(find.text('Flow Test Kumar'), findsWidgets);
        expect(find.text('Monthly Bills ('), findsNothing); // different page
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create bill'));
        await pumpMore(tester);
        expect(find.text('Client *'), findsOneWidget);
        expect(find.text('Flow Test Kumar'), findsWidgets);
      }, () => mock);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MilkBillsPage Create bill preview error surfaces inline (never swallowed)', () {
    testWidgets('deliveries fetch failure shows inline preview error + Retry and keeps dialog open', (tester) async {
      var failDeliveries = true;
      final mock = baseMock((req) async {
        if (req.url.path == '/v1/milk-seller/bills' && req.method == 'GET') {
          return <String, dynamic>{'data': [], 'total': 0};
        }
        if (req.url.path == '/v1/milk-seller/deliveries' && req.method == 'GET') {
          if (failDeliveries) return <String, dynamic>{'error': 'boom', '_status': 500};
          return <String, dynamic>{
            'data': [
              {'id': 'd1', 'clientId': 'mcl-1', 'date': '${currentYm()}-02', 'status': 'delivered', 'quantityLiters': 2, 'amountRupees': 120},
            ],
            'total': 1,
          };
        }
        return <String, dynamic>{'_unhandled': true};
      });
      await pumpPage(tester, const MilkBillsPage(), mock);
      await http.runWithClient(() async {
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create bill'));
        await pumpMore(tester);
        expect(find.byKey(const ValueKey('createBillPreviewBox')), findsOneWidget);
        expect(find.text('Retry preview'), findsOneWidget);

        failDeliveries = false;
        await tester.tap(find.text('Retry preview'));
        await pumpMore(tester);
        expect(find.text('Retry preview'), findsNothing);
        expect(find.text('1 entries'), findsOneWidget);
        expect(find.text('₹120'), findsWidgets);
      }, () => mock);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Bill detail PDF download + Share URL (name and today)', () {
    testWidgets('Download PDF saves milk_bill_<slugFullName>_<today>.pdf with customer & totals inside; Share link URL carries name & date',
        (tester) async {
      final tmpDir = Directory.systemTemp.createTempSync('milk_bill_pdf_test_');
      addTearDown(() {
        if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      });
      String? savedFileName;
      List<int>? savedBytes;
      String? clipboardText;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => tmpDir.path,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('flutter_file_dialog'),
        (call) async {
          if (call.method == 'saveFile') {
            final args = call.arguments as Map;
            final srcPath = args['sourceFilePath'] as String;
            savedFileName = (args['fileName'] as String?) ?? srcPath.split('/').last;
            final src = File(srcPath);
            if (src.existsSync()) savedBytes = src.readAsBytesSync();
            return 'content://downloads/$savedFileName';
          }
          return null;
        },
      );
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null);
        messenger.setMockMethodCallHandler(const MethodChannel('flutter_file_dialog'), null);
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final mock = baseMock((req) async {
        if (req.url.path == '/v1/milk-seller/bills/mbill_mcl-1_${currentYm()}' && req.method == 'GET') {
          return sampleBill();
        }
        return <String, dynamic>{'_unhandled': true};
      });

      await pumpPage(tester, const MonthlyBillingPage(), mock, size: const Size(1000, 2200));
      await http.runWithClient(() async {
        await tester.tap(find.text('MB-202612-9760'));
        await pumpMore(tester);
        expect(find.text('Customer full name'), findsOneWidget);

        await tester.runAsync(() async {
          await tester.tap(find.widgetWithText(OutlinedButton, 'Download PDF'));
          await tester.pump();
          await Future<void>.delayed(const Duration(milliseconds: 500));
          await tester.pump();
        });
        await tester.pumpAndSettle();

        expect(savedFileName, 'milk_bill_Tushar_Chaudhari_${todayIso()}.pdf');
        expect(savedBytes, isNotNull);
        expect(utf8.decode(savedBytes!.take(8).toList()), '%PDF-1.4');

        final hasPoppler = Process.runSync('which', ['pdftotext']).exitCode == 0;
        if (hasPoppler) {
          final f = File('${tmpDir.path}/verify_bill.pdf')..writeAsBytesSync(savedBytes!);
          final txt = Process.runSync('pdftotext', [f.path, '-']);
          expect(txt.exitCode, 0, reason: txt.stderr.toString());
          final out = txt.stdout.toString();
          expect(out, contains('Tushar Chaudhari'));
          expect(out, contains('Rs. 180'));
          expect(out, contains('Rs. 160')); // balance = 180 - 20
        }

        await clearSnack(tester);
        await tester.tap(find.widgetWithText(OutlinedButton, 'Share link'));
        await pumpMore(tester);
        expect(find.text('Copy link'), findsOneWidget);
        expect(find.text('Copy details'), findsOneWidget);
        expect(find.widgetWithText(ElevatedButton, 'WhatsApp'), findsOneWidget);

        final sel = tester.widget<SelectableText>(find.byType(SelectableText).first);
        final waUrl = sel.data!;
        final uri = Uri.parse(waUrl);
        expect(uri.scheme, 'https');
        expect(uri.host, 'wa.me');
        final textParam = uri.queryParameters['text'] ?? '';
        expect(textParam, contains('Tushar Chaudhari'));
        expect(textParam, contains(todayIso()));
        expect(textParam, contains('Rs. 180'));

        await clearSnack(tester);
        await tester.tap(find.text('Copy link'));
        await pumpMore(tester);
        expect(clipboardText, waUrl);
        expect(find.text('Bill link copied.'), findsOneWidget);
      }, () => mock);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('bill_share_url pure helpers', () {
    test('appendCustomerAndDateToBillUrl encodes full name and date and preserves path/existing query', () {
      final u1 = appendCustomerAndDateToBillUrl(
        'https://example.com/public/bill/tok123',
        customerFullName: 'Sonali Kathe',
        dateIso: '2026-12-21',
      );
      final p1 = Uri.parse(u1);
      expect(p1.path, '/public/bill/tok123');
      expect(p1.queryParameters['customer'], 'Sonali Kathe');
      expect(p1.queryParameters['date'], '2026-12-21');

      final u2 = appendCustomerAndDateToBillUrl(
        'https://example.com/public/bill/tok123?src=app',
        customerFullName: 'A B',
        dateIso: '2026-12-21',
      );
      expect(Uri.parse(u2).queryParameters, {'src': 'app', 'customer': 'A B', 'date': '2026-12-21'});
      expect(appendCustomerAndDateToBillUrl('', customerFullName: 'X', dateIso: '2026-12-21'), '');
    });

    test('buildMilkBillWhatsAppUrl normalizes Indian 10-digit numbers and handles empty phone', () {
      final u = buildMilkBillWhatsAppUrl(phone: '98817 12113', message: 'Hi Sonali');
      expect(u.startsWith('https://wa.me/919881712113?text='), isTrue);
      expect(Uri.parse(u).queryParameters['text'], 'Hi Sonali');
      final emptyPhone = buildMilkBillWhatsAppUrl(phone: '', message: 'Hello');
      expect(emptyPhone.startsWith('https://wa.me/?text='), isTrue);
    });
  });
}
