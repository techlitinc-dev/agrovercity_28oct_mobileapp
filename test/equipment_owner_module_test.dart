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
        return jsonResp({'data': [pendingRequest(), job()], 'total': 2}, 200);
      case '/v1/equipment/bookings/pending':
        return jsonResp({'data': []}, 200);
      case '/v1/equipment/owner/damage-claims':
        return jsonResp({
          'data': [
            {'id': 'cl-1', 'description': 'Broken blade', 'amountRupees': 2200, 'status': 'open'},
          ],
        }, 200);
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
    testWidgets('tiles, earnings card, TDS row & Pro maintenance degrade', (tester) async {
      await pumpPage(tester, const EquipmentDashboardPage());
      expect(find.text('Machines'), findsOneWidget);
      expect(find.text('Out Now'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Earnings'), findsOneWidget);
      expect(find.text('₹900'), findsOneWidget); // weekly 90000 paisa
      expect(find.text('TDS (194-O)'), findsOneWidget);
      expect(find.textContaining('Pro feature'), findsOneWidget); // 402 degrade message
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

    testWidgets('add machine form validates required fields', (tester) async {
      await pumpPage(tester, const MyEquipmentPage(), act: () async {
        await tester.tap(find.text('Add Machine'));
        await tester.pump(const Duration(milliseconds: 400));
        // Empty submit → inline required error, no request.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('required'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('EquipmentSchedulePage', () {
    testWidgets('slots render with booked/open states', (tester) async {
      await pumpPage(tester, const EquipmentSchedulePage(machineId: 'eq-1', machineName: 'Mahindra 575 DI'));
      expect(find.text('2026-12-10'), findsOneWidget);
      expect(find.text('09:00 – 13:00'), findsOneWidget);
      expect(find.text('Booked'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Ramesh Patil'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('EquipmentBookingRequestsPage', () {
    testWidgets('pending request shows Approve/Counter/Reject; approve posts', (tester) async {
      String? approvePath;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/eqb-1/approve') {
          approvePath = req.url.path;
          return jsonResp({'ok': true}, 200);
        }
        return handleEquipment(req);
      });
      await pumpPage(tester, const EquipmentBookingRequestsPage(), mock: mock, act: () async {
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.text('8 hrs'), findsOneWidget);
        expect(find.text('5 acres'), findsOneWidget);
        expect(find.text('Approve'), findsOneWidget);
        expect(find.text('Counter'), findsOneWidget);
        expect(find.text('Reject'), findsOneWidget);
        await tester.tap(find.text('Approve'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(approvePath, '/v1/equipment/bookings/eqb-1/approve');
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('reject dialog requires a reason and posts it', (tester) async {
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
        await tester.tap(find.widgetWithText(ElevatedButton, 'Reject'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(rejectBody, isNull);
        await tester.enterText(
            find.widgetWithText(TextField, 'Reason (required)'), 'Machine busy');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Reject'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(rejectBody, isNotNull);
        expect(jsonDecode(rejectBody!), {'reason': 'Machine busy'});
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
  });
}
