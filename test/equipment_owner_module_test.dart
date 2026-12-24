import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/equipment/booking_requests_page.dart';
import 'package:agrovercity_mobile/screens/equipment/equipment_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/equipment/equipment_schedule_page.dart';
import 'package:agrovercity_mobile/screens/equipment/my_equipment_page.dart';
import 'package:agrovercity_mobile/screens/equipment/progress_status_page.dart';

/// Equipment Owner module pages (docs/08) against a mocked
/// /v1/equipment/* backend.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> machine() => {
        'id': 'eq-1',
        'name': 'Mahindra 575 DI',
        'type': 'Tractor',
        'hourlyRate': 450,
        'capacity': '45 HP',
        'location': 'Nashik',
        'active': true,
      };

  Map<String, dynamic> pendingRequest() => {
        'id': 'eqb-1',
        'farmerName': 'Ramesh Patil',
        'equipmentName': 'Mahindra 575 DI',
        'date': '2026-12-12',
        'hours': 8,
        'acres': 5,
        'rateRupees': 450,
        'status': 'pending',
      };

  Map<String, dynamic> job() => {
        'id': 'eqb-2',
        'equipmentName': 'John Deere Harvester',
        'farmerName': 'Sunita Kadam',
        'status': 'in_progress',
      };

  Map<String, dynamic> demandPost() => {
        'id': 'dp-1',
        'machineType': 'Rotavator',
        'userName': 'Datta Jadhav',
        'dateFrom': '2026-12-15',
        'dateTo': '2026-12-16',
        'acres': 4,
        'village': 'Ozarkhed',
        'budgetPerHourRupees': 500,
        'notes': 'Need it for two days',
      };

  Map<String, dynamic> completedJob() => {
        'id': 'eqb-3',
        'equipmentName': 'Swaraj Rotavator',
        'farmerName': 'Anita Deshmukh',
        'status': 'completed',
      };

  Future<http.Response> handleEquipment(http.Request req) async {
    switch (req.url.path) {
      case '/v1/equipment/owner/dashboard':
        return jsonResp({
          'machines': {'count': 2, 'todayUtilizationPct': 50.0},
          'pendingApprovals': 1,
          'machinesOutNow': {'count': 1, 'data': []},
          'damageClaimsOpen': 1,
          'weeklyIncomePaisa': 90000,
          'maintenanceEntries': 0,
        }, 200);
      case '/v1/equipment/owner/maintenance':
        return jsonResp({'error': {'code': 'ENTITLEMENT_EXCEEDED'}}, 402);
      case '/v1/equipment/owner/tds-statements':
        return jsonResp({'data': [], 'totalTdsPaisa': 12500, 'tdsRate': 0.01, 'section': '194-O', 'total': 0}, 200);
      case '/v1/equipment/owner/fleet':
        return jsonResp({'data': [machine()]}, 200);
      case '/v1/equipment/eq-1/slots':
        return jsonResp({
          'data': [
            {'date': '2026-12-10', 'fromTime': '09:00', 'toTime': '13:00', 'booked': true, 'bookedBy': 'Ramesh Patil'},
            {'date': '2026-12-11', 'fromTime': '09:00', 'toTime': '17:00', 'booked': false},
          ],
        }, 200);
      case '/v1/equipment/owner/requests':
        if (req.url.queryParameters['status'] == 'completed') {
          return jsonResp({'data': [completedJob()]}, 200);
        }
        return jsonResp({'data': [pendingRequest(), job()], 'total': 2}, 200);
      case '/v1/equipment/bookings/pending':
        return jsonResp({'data': []}, 200);
      case '/v1/equipment/demand-posts':
        return jsonResp({'data': [demandPost()]}, 200);
      case '/v1/equipment/owner/damage-claims':
        return jsonResp({
          'data': [
            {'id': 'cl-1', 'description': 'Broken blade', 'estimatedRepairCostRupees': 2200, 'status': 'open'},
          ],
        }, 200);
      case '/v1/users/me':
        return jsonResp({'id': 'u1', 'name': 'Dev Owner', 'hasMpin': true}, 200);
      case '/v1/chat/rooms':
        return jsonResp({'data': []}, 200);
      default:
        return jsonResp({'error': {'code': 'X'}}, 500);
    }
  }

  MockClient equipmentMock() => MockClient(handleEquipment);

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
    }, () => mock ?? equipmentMock());
  }

  group('EquipmentDashboardPage', () {
    testWidgets('tiles & earnings card — no maintenance/TDS (web parity)', (tester) async {
      await pumpPage(tester, const EquipmentDashboardPage());
      expect(find.text('Machines'), findsOneWidget);
      expect(find.text('Out Now'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Earnings'), findsOneWidget);
      expect(find.text('₹900'), findsOneWidget); // weekly 90000 paisa
      // Web /equipment dashboard has neither a maintenance section nor a TDS row.
      expect(find.text('TDS (194-O)'), findsNothing);
      expect(find.textContaining('Pro feature'), findsNothing);
      expect(find.text('Maintenance'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('web-parity sections: actions, availability summary & pending strip', (tester) async {
      await pumpPage(tester, const EquipmentDashboardPage());
      // /equipment action cards.
      expect(find.text('Add Equipment'), findsOneWidget);
      expect(find.text('View Requests'), findsOneWidget);
      expect(find.textContaining('pending — 2 bookings · 1 equipment requests'), findsOneWidget);
      // Availability Summary + View Calendar link + verification counts.
      expect(find.text('Availability Summary'), findsOneWidget);
      expect(find.text('View Calendar →'), findsOneWidget);
      expect(find.text('Verified machines'), findsOneWidget);
      expect(find.text('Documents under review'), findsOneWidget);
      expect(find.text('0'), findsOneWidget); // no docStatus:verified in fleet
      expect(find.text('1'), findsWidgets); // 1 machine under review
      // Pending strip: demand quote banner + Review rows + View All.
      expect(find.text('Booking Requests'), findsOneWidget);
      expect(find.text('View All →'), findsOneWidget);
      expect(find.text('Quote'), findsOneWidget);
      expect(find.text('Review'), findsWidgets); // one pill per pending row
      expect(find.text('Ramesh Patil · Mahindra 575 DI'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('MyEquipmentPage', () {
    testWidgets('fleet card shows model, rate and actions', (tester) async {
      await pumpPage(tester, const MyEquipmentPage());
      expect(find.text('Mahindra 575 DI'), findsOneWidget);
      expect(find.text('Tractor · Nashik'), findsOneWidget);
      expect(find.textContaining('₹450'), findsOneWidget);
      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('add equipment form validates required fields', (tester) async {
      await pumpPage(tester, const MyEquipmentPage(), act: () async {
        await tester.tap(find.text('Add Equipment'));
        await tester.pump(const Duration(milliseconds: 400));
        // Empty submit → inline required error, no request.
        await tester.tap(find.widgetWithText(ElevatedButton, 'List Equipment'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('required'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('add equipment form shows all web-parity fields and empty Rate (no 600 prefill)', (tester) async {
      await pumpPage(tester, const MyEquipmentPage(), act: () async {
        await tester.tap(find.text('Add Equipment'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Equipment Name *'), findsOneWidget);
        expect(find.text('Type *'), findsOneWidget);
        expect(find.text('District / Operating Area *'), findsOneWidget);
        expect(find.text('Operator Option *'), findsOneWidget);
        expect(find.text('Rate (₹) *'), findsOneWidget);
        final rateField = tester.widget<TextField>(find.widgetWithText(TextField, 'Rate (₹) *'));
        expect(rateField.controller?.text, '');
        expect(find.text('600'), findsNothing);
        expect(find.text('Pricing Unit *'), findsOneWidget);
        expect(find.text('Capacity / Spec'), findsOneWidget);
        expect(find.text('Min Booking Qty'), findsOneWidget);
        expect(find.text('Fuel included'), findsOneWidget);
        expect(find.text('Travel charge (optional)'), findsOneWidget);
        expect(find.text('Upload Photo'), findsOneWidget);
        expect(find.text('Notes'), findsOneWidget);
        expect(find.text('List Equipment'), findsOneWidget);
        // Per-Day Rate appears only when Pricing Unit = Per day.
        expect(find.text('Per-Day Rate (₹)'), findsNothing);
        await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Pricing Unit *'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Per day').last);
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Per-Day Rate (₹)'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('list equipment posts the web payload', (tester) async {
      String? postBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/equipment') {
          postBody = req.body;
          return jsonResp({'id': 'eq-9', 'ok': true}, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const MyEquipmentPage(), mock: mock, act: () async {
        await tester.tap(find.text('Add Equipment'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(
            find.widgetWithText(TextField, 'Equipment Name *'), 'New Holland Baler');
        await tester.enterText(find.widgetWithText(TextField, 'Type *'), 'Baler');
        await tester.enterText(
            find.widgetWithText(TextField, 'District / Operating Area *'), 'Nashik');
        await tester.enterText(find.widgetWithText(TextField, 'Rate (₹) *'), '700');
        await tester.enterText(find.widgetWithText(TextField, 'Notes'), 'Good condition');
        await tester.tap(find.widgetWithText(ElevatedButton, 'List Equipment'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(postBody, isNotNull);
        expect(jsonDecode(postBody!), {
          'name': 'New Holland Baler',
          'type': 'Baler',
          'hourlyRate': 700,
          'location': 'Nashik',
          'operatorOption': 'withoutOperator',
          'capacity': '',
          'pricingUnit': 'perHour',
          'fuelIncluded': false,
          'travelCharge': '',
          'notes': 'Good condition',
          'photos': <String>[],
        });
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('deactivate toggle PUTs active:false preserving machine fields', (tester) async {
      Map<String, dynamic>? putBody;
      final mock = MockClient((req) async {
        if (req.method == 'PUT' && req.url.path == '/v1/equipment/eq-1') {
          putBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const MyEquipmentPage(), mock: mock, act: () async {
        await tester.tap(find.byTooltip('Deactivate'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(putBody, isNotNull);
        expect(putBody!['active'], false);
        expect(putBody!['name'], 'Mahindra 575 DI');
        expect(putBody!['hourlyRate'], 450);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('EquipmentSchedulePage', () {
    testWidgets('7-day schedule queries ?date= per day and renders slot statuses', (tester) async {
      final dateQueries = <String>[];
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment/eq-1/slots') {
          dateQueries.add(req.url.queryParameters['date'] ?? '');
          return jsonResp({
            'data': [
              {'slotName': 'Morning 09:00 – 13:00', 'status': 'booked', 'priceRupees': 900},
              {'slotName': 'Evening 14:00 – 18:00', 'status': 'available', 'priceRupees': 900},
            ],
          }, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentSchedulePage(machineId: 'eq-1', machineName: 'Mahindra 575 DI'),
          mock: mock, act: () async {
        expect(dateQueries.length, 7);
        expect(dateQueries.every((q) => q.length == 10), isTrue);
        expect(find.text('Set Availability'), findsOneWidget);
        expect(find.text('Morning 09:00 – 13:00 · ₹900'), findsWidgets);
        expect(find.text('Accepted'), findsWidgets);
        expect(find.text('Available'), findsWidgets);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('blocked days saved via pricingRules read back and render as Unavailable chips',
        (tester) async {
      final in3 = DateTime.now().add(const Duration(days: 3));
      final iso3 =
          '${in3.year.toString().padLeft(4, '0')}-${in3.month.toString().padLeft(2, '0')}-${in3.day.toString().padLeft(2, '0')}';
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment/owner/fleet') {
          final m = machine();
          // Live-verified 2026-12-23 server read-back shape.
          m['pricingRules'] = {'blockedDates': [iso3], 'discounts': []};
          return jsonResp({'data': [m]}, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentSchedulePage(machineId: 'eq-1'), mock: mock, act: () async {
        expect(find.text('Unavailable'), findsWidgets);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Set Availability saves an Available time batch to slotTemplate', (tester) async {
      Map<String, dynamic>? putBody;
      final mock = MockClient((req) async {
        if (req.method == 'PUT' && req.url.path == '/v1/equipment/eq-1') {
          putBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentSchedulePage(machineId: 'eq-1'), mock: mock, act: () async {
        await tester.tap(find.text('Set Availability'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Batch type *'), findsOneWidget);
        expect(find.text('Start time *'), findsOneWidget);
        expect(find.text('End time *'), findsOneWidget);
        await tester.enterText(find.widgetWithText(TextField, 'Window label (optional)'), 'Morning batch');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save batch'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(putBody, isNotNull);
        expect(putBody!['active'], true);
        final tpl = putBody!['slotTemplate'] as List;
        expect(tpl, hasLength(1));
        expect(tpl.first['slotName'], 'Morning batch');
        expect(tpl.first['startTime'], '06:00');
        expect(tpl.first['endTime'], '18:00');
        expect(tpl.first['status'], 'available');
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Set Availability works with the optional window label left blank (default label)', (tester) async {
      Map<String, dynamic>? putBody;
      final mock = MockClient((req) async {
        if (req.method == 'PUT' && req.url.path == '/v1/equipment/eq-1') {
          putBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentSchedulePage(machineId: 'eq-1'), mock: mock, act: () async {
        await tester.tap(find.text('Set Availability'));
        await tester.pump(const Duration(milliseconds: 400));
        // label left blank — the batch must still save with the default label
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save batch'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(putBody, isNotNull);
        final tpl = putBody!['slotTemplate'] as List;
        expect(tpl.first['slotName'], '06:00 – 18:00');
        expect(tpl.first['status'], 'available');
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Set Availability Unavailable expands the range into per-date YYYY-MM-DD strings (server contract)',
        (tester) async {
      Map<String, dynamic>? rulesBody;
      final mock = MockClient((req) async {
        if (req.method == 'PUT' && req.url.path == '/v1/equipment/eq-1/pricing-rules') {
          rulesBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentSchedulePage(machineId: 'eq-1'), mock: mock, act: () async {
        await tester.tap(find.text('Set Availability'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Batch type *'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Unavailable (block dates)').last);
        await tester.pump(const Duration(milliseconds: 300));
        // The Reason field is gone — the server has no field for it.
        expect(find.text('Reason (optional)'), findsNothing);
        // Extend the To date 4 days out via the date picker (From stays
        // today), producing a 5-day blocked range.
        final now = DateTime.now();
        final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
        final toDay = now.day + 4;
        await tester.tap(find.byKey(const ValueKey('availabilityToDate')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('$toDay').hitTestable());
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('OK'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save batch'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(rulesBody, isNotNull);
        // 2026-12-23 server truth (live-probed): blockedDates is an array of
        // SINGLE YYYY-MM-DD strings — range objects 422 "must be YYYY-MM-DD".
        final blocked = rulesBody!['blockedDates'] as List;
        expect(blocked, hasLength(5));
        expect(blocked.every((e) => e is String), isTrue);
        expect(blocked, [
          for (var i = 0; i < 5; i++) '$ym-${(now.day + i).toString().padLeft(2, '0')}',
        ]);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('EquipmentBookingRequestsPage', () {
    testWidgets('pending request Approve opens terms+MPIN dialog and posts AcceptBookingIn',
        (tester) async {
      Map<String, dynamic>? approveBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/eqb-1/approve') {
          approveBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({
            'id': 'eqb-1',
            'status': 'booked',
            'chatRoomId': 'room-eqb-1',
            'farmerContact': {'phone': '+919876543210'},
          }, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentBookingRequestsPage(), mock: mock, act: () async {
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.text('8 hrs'), findsOneWidget);
        expect(find.text('Approve'), findsOneWidget);
        await tester.tap(find.text('Approve'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Accept & Connect Directly'), findsOneWidget);
        expect(find.text('I have read and accept the direct-connect terms.'), findsOneWidget);
        final acceptBtn = find.widgetWithText(ElevatedButton, 'Accept & Show Contact');
        expect(tester.widget<ElevatedButton>(acceptBtn).onPressed, isNull);

        await tester.tap(find.text('I have read and accept the direct-connect terms.'));
        await tester.enterText(find.byKey(const ValueKey('approveMpinField')), '1234');
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.widget<ElevatedButton>(acceptBtn).onPressed, isNotNull);
        await tester.tap(acceptBtn);
        await tester.pump(const Duration(milliseconds: 600));
        expect(approveBody, {'termsAccepted': true, 'mpin': '1234'});
        expect(find.text('Farmer Contact Unlocked'), findsOneWidget);
        expect(find.text('+919876543210'), findsOneWidget);
        expect(find.text('Chat'), findsWidgets);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('countered row shows Waiting for farmer + Chat and NEVER Approve; booked rows hidden',
        (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment/owner/requests') {
          return jsonResp({
            'data': [
              {...pendingRequest(), 'id': 'eqb-c', 'status': 'countered', 'revisedRateRupees': 500},
              {...pendingRequest(), 'id': 'eqb-b', 'status': 'booked'},
            ],
          }, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentBookingRequestsPage(), mock: mock, act: () async {
        expect(find.text('Countered'), findsOneWidget);
        expect(find.textContaining('Waiting for farmer'), findsOneWidget);
        expect(find.text('Approve'), findsNothing);
        expect(find.text('Reject'), findsNothing);
        expect(find.text('Chat'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('reject dialog requires >=3 char reason and posts it via Confirm Decline', (tester) async {
      String? rejectBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/eqb-1/reject') {
          rejectBody = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentBookingRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Reject'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Confirm Decline'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(rejectBody, isNull);
        await tester.enterText(
            find.widgetWithText(TextField, 'Reason (optional but helpful)'), 'Machine busy');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Confirm Decline'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(rejectBody, isNotNull);
        expect(jsonDecode(rejectBody!), {'reason': 'Machine busy'});
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('demand board "Farmers Looking for Machines" lists posts and quotes post',
        (tester) async {
      String? quoteBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/equipment/demand-posts/dp-1/quotes') {
          quoteBody = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentBookingRequestsPage(), mock: mock, act: () async {
        expect(find.text('Farmers Looking for Machines'), findsOneWidget);
        expect(find.text('1 open'), findsOneWidget);
        expect(find.text('Rotavator'), findsOneWidget);
        expect(find.text('budget ₹500/hr'), findsOneWidget);
        expect(find.text('Datta Jadhav'), findsOneWidget);
        expect(find.text('2026-12-15 → 2026-12-16'), findsOneWidget);
        expect(find.text('4 acres'), findsOneWidget);
        expect(find.text('Ozarkhed'), findsOneWidget);
        expect(find.text('Quote Your Rate'), findsOneWidget);
        // Incoming inbox header below the demand board.
        expect(find.text('Booking Requests'), findsOneWidget);

        await tester.tap(find.text('Quote Your Rate'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Your Rate (₹/hr)'), findsOneWidget);
        expect(find.text('Message'), findsOneWidget);
        expect(find.text('Available From'), findsOneWidget);
        expect(find.text('Available Until'), findsOneWidget);
        await tester.enterText(find.widgetWithText(TextField, 'Your Rate (₹/hr)'), '520');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Send Quote'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(quoteBody, isNotNull);
        expect(jsonDecode(quoteBody!), {
          'message': '',
          'rateRupees': 520,
          'availableFrom': '2026-12-15',
          'availableTo': '2026-12-16',
        });
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('quote POST failure surfaces the verbatim server error inline',
        (tester) async {
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/equipment/demand-posts/dp-1/quotes') {
          return jsonResp({
            'error': {'code': 'VALIDATION_ERROR', 'message': 'rateRupees must be a positive number'}
          }, 422);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentBookingRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Quote Your Rate'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(find.widgetWithText(TextField, 'Your Rate (₹/hr)'), '520');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Send Quote'));
        await tester.pump(const Duration(milliseconds: 500));
        // verbatim server reason, dialog stays open for a retry
        expect(find.text('rateRupees must be a positive number'), findsOneWidget);
        expect(find.text('Send Quote'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('EquipmentProgressStatusPage', () {
    testWidgets('jobs, damage claims and TDS row render', (tester) async {
      await pumpPage(tester, const EquipmentProgressStatusPage());
      expect(find.text('John Deere Harvester'), findsOneWidget);
      expect(find.text('Update status'), findsOneWidget);
      expect(find.text('Damage Claims (1)'), findsOneWidget);
      expect(find.text('Broken blade'), findsOneWidget);
      expect(find.text('Resolve'), findsOneWidget);
      expect(find.textContaining('TDS'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Refresh + Upcoming/Completed tabs with ?status= filter', (tester) async {
      String? upcomingQuery;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment/owner/requests') {
          upcomingQuery = req.url.query;
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentProgressStatusPage(), mock: mock, act: () async {
        expect(find.byTooltip('Refresh'), findsOneWidget);
        expect(find.text('Upcoming'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        // Upcoming tab loads with the status filter; in_progress job renders.
        expect(upcomingQuery, 'status=upcoming');
        expect(find.text('John Deere Harvester'), findsOneWidget);
        expect(find.text('Complete Work'), findsOneWidget); // in_progress quick action

        // Completed tab → server returns the completed job only.
        await tester.tap(find.text('Completed'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Swaraj Rotavator'), findsOneWidget);
        expect(find.text('Rate farmer'), findsOneWidget);
        expect(find.text('Complete Work'), findsNothing);

        // Back to Upcoming.
        await tester.tap(find.text('Upcoming'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('John Deere Harvester'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('File damage claim posts exact DamageClaimIn contract (fixes 422)', (tester) async {
      Map<String, dynamic>? claimBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/equipment/owner/damage-claims') {
          claimBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'id': 'cl-new', 'status': 'open'}, 201);
        }
        if (req.url.path == '/v1/equipment/owner/requests' && req.url.query.isEmpty) {
          return jsonResp({
            'data': [
              {
                'id': 'eqb-9',
                'equipmentId': 'eq-1',
                'equipmentName': 'Mahindra 575 DI',
                'farmerName': 'Ramesh Patil',
                'date': '2026-12-20',
                'status': 'completed',
              },
            ],
          }, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentProgressStatusPage(), mock: mock, act: () async {
        await tester.tap(find.widgetWithText(TextButton, 'Add'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('File damage claim'), findsOneWidget);
        expect(find.text('Booking / Machine *'), findsOneWidget);
        expect(find.text('Incident Date *'), findsOneWidget);
        expect(find.text('Estimated repair cost (₹) *'), findsOneWidget);

        await tester.enterText(find.widgetWithText(TextField, 'What happened? *'), 'Hydraulic hose leaking');
        await tester.enterText(find.widgetWithText(TextField, 'Estimated repair cost (₹) *'), '2500');
        await tester.tap(find.widgetWithText(ElevatedButton, 'File'));
        await tester.pump(const Duration(milliseconds: 600));

        expect(claimBody, isNotNull);
        expect(claimBody!['bookingId'], 'eqb-9');
        expect(claimBody!['equipmentId'], 'eq-1');
        expect(claimBody!['incidentDate'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
        expect(claimBody!['description'], 'Hydraulic hose leaking');
        expect(claimBody!['estimatedRepairCostRupees'], 2500);
        expect(claimBody!['claimPaisa'], 250000);
        expect(claimBody!['photoEvidenceUrls'], <String>[]);
        expect(claimBody!.containsKey('estimatedAmountRupees'), isFalse);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });
}
