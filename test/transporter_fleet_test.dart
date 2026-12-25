import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/transporter/vehicles_drivers_page.dart';

/// Transporter Vehicles & Drivers (docs/06, 2026-12-24 user requests):
/// - Add Vehicle → "Add a driver for this vehicle?" prompt → driver form
///   (name, mobile, driving-licence no. + photo upload) → auto-assign.
/// - Driver card tap → View-details sheet (name, mobile, licence, vehicle).
/// - Assign / Unassign drivers on a vehicle (vehicle PUT driver fields).
/// - Availability chips show the WEEKDAY and the FULL date.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> vehicle({bool withDriver = false}) => {
        'id': 'veh-1',
        'vehicleType': 'Tata Ace',
        'registrationNo': 'MH 12 AB 1234',
        'capacityTonnes': 1.5,
        'availableNow': true,
        if (withDriver) 'driverName': 'Suresh Yadav',
        if (withDriver) 'driverPhone': '9876501234',
      };

  Map<String, dynamic> driver() => {
        'id': 'drv-1',
        'name': 'Suresh Yadav',
        'phone': '9876501234',
      };

  Future<http.Response> handleFleet(http.Request req) async {
    switch (req.url.path) {
      case '/v1/transport/vehicles/my':
        return jsonResp({'data': [vehicle()]}, 200);
      case '/v1/transport/drivers':
        return jsonResp({'data': [driver()]}, 200);
      default:
        return jsonResp({'data': []}, 200);
    }
  }

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, () => mock ?? MockClient(handleFleet));
  }

  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  testWidgets('availability chips show the weekday and the full date', (tester) async {
    await pumpPage(tester, const TransporterVehiclesPage(), act: () async {
      await tester.tap(find.text('Availability'));
      await tester.pump(const Duration(milliseconds: 300));
      final now = DateTime.now();
      // Seven chips, each with weekday + DD-MM-YYYY of the next 7 days.
      for (var i = 0; i < 7; i++) {
        final d = now.add(Duration(days: i));
        expect(find.text(weekdays[d.weekday - 1]), findsWidgets);
        expect(
            find.text(
                '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}'),
            findsOneWidget);
      }
    });
  });

  testWidgets('unassigned vehicle → Assign driver sheet → vehicle PUT with driver fields',
      (tester) async {
    String? putPath;
    Map<String, dynamic>? putBody;
    final mock = MockClient((req) async {
      if (req.method == 'PUT' && req.url.path == '/v1/transport/vehicles/veh-1') {
        putPath = req.url.path;
        putBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'ok': true}, 200);
      }
      return handleFleet(req);
    });
    await pumpPage(tester, const TransporterVehiclesPage(), mock: mock, act: () async {
      expect(find.text('Assign driver'), findsOneWidget);
      await tester.tap(find.text('Assign driver'), warnIfMissed: true);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Suresh Yadav'), findsWidgets);
      await tester.ensureVisible(find.text('Suresh Yadav').last);
      await tester.tap(find.text('Suresh Yadav').last);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));
      expect(putPath, '/v1/transport/vehicles/veh-1');
      expect(putBody!['driverName'], 'Suresh Yadav');
      expect(putBody!['driverPhone'], '9876501234');
    });
  });

  testWidgets('assigned vehicle shows the driver and Unassign clears it', (tester) async {
    String? putPath;
    Map<String, dynamic>? putBody;
    final mock = MockClient((req) async {
      if (req.method == 'PUT' && req.url.path == '/v1/transport/vehicles/veh-1') {
        putPath = req.url.path;
        putBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'ok': true}, 200);
      }
      if (req.url.path == '/v1/transport/vehicles/my') {
        return jsonResp({'data': [vehicle(withDriver: true)]}, 200);
      }
      return handleFleet(req);
    });
    await pumpPage(tester, const TransporterVehiclesPage(), mock: mock, act: () async {
      expect(find.text('Suresh Yadav · 9876501234'), findsOneWidget);
      expect(find.text('Unassign'), findsOneWidget);
      await tester.tap(find.text('Unassign'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(putPath, '/v1/transport/vehicles/veh-1');
      expect(putBody!['driverName'], '');
      expect(putBody!['driverPhone'], '');
    });
  });

  testWidgets('add vehicle prompts to add a driver, which creates and auto-assigns the driver',
      (tester) async {
    String? driverPath;
    Map<String, dynamic>? driverBody;
    Map<String, dynamic>? assignBody;
    final mock = MockClient((req) async {
      if (req.method == 'POST' && req.url.path == '/v1/transport/vehicles') {
        return jsonResp(vehicle(), 201);
      }
      if (req.method == 'POST' && req.url.path == '/v1/transport/drivers') {
        driverPath = req.url.path;
        driverBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp(driver(), 201);
      }
      if (req.method == 'PUT' && req.url.path == '/v1/transport/vehicles/veh-1') {
        assignBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'ok': true}, 200);
      }
      return handleFleet(req);
    });
    await pumpPage(tester, const TransporterVehiclesPage(), mock: mock, act: () async {
      await tester.tap(find.text('Add vehicle'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Tata Ace').last, warnIfMissed: true);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tata Ace'), findsWidgets);
      await tester.enterText(
          find.widgetWithText(TextField, 'Registration no. (RC)'), 'mh 12 ab 1234');
      await tester.enterText(find.widgetWithText(TextField, 'Capacity (tonnes)'), '1.5');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add'), warnIfMissed: true);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));
      // Post-add prompt offers to add a driver for the new vehicle.
      expect(find.text('Vehicle added'), findsOneWidget);
      expect(find.text('Add driver'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add driver'));
      await tester.pump(const Duration(milliseconds: 300));
      // Driver form: name, mobile phone, licence no., licence photo upload.
      expect(find.text('Add driver for MH 12 AB 1234'), findsOneWidget);
      expect(find.text('Mobile phone'), findsOneWidget);
      expect(find.text('Driving licence no. (optional)'), findsOneWidget);
      expect(find.textContaining('Upload driving licence photo'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Driver name'), 'Suresh Yadav');
      await tester.enterText(find.widgetWithText(TextField, 'Mobile phone'), '9876501234');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(driverPath, '/v1/transport/drivers');
      expect(driverBody!['name'], 'Suresh Yadav');
      expect(driverBody!['phone'], '9876501234');
      // Auto-assigned to the new vehicle.
      expect(assignBody?['driverName'], 'Suresh Yadav');
      expect(assignBody?['driverPhone'], '9876501234');
      // Licence binding kept on the device.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('transport_driver_licences'), isNull);
    });
  });

  testWidgets('vehicle form "Other" lets the transporter type their own vehicle type',
      (tester) async {
    Map<String, dynamic>? postBody;
    final mock = MockClient((req) async {
      if (req.method == 'POST' && req.url.path == '/v1/transport/vehicles') {
        postBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp(vehicle(), 201);
      }
      return handleFleet(req);
    });
    await pumpPage(tester, const TransporterVehiclesPage(), mock: mock, act: () async {
      await tester.tap(find.text('Add vehicle'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Other (type your own)').last, warnIfMissed: true);
      await tester.pump(const Duration(milliseconds: 300));
      // The free-text box appears and is required.
      expect(find.text('Your vehicle type *'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add'), warnIfMissed: true);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Enter your vehicle type.'), findsOneWidget);
      expect(postBody, isNull);
      await tester.enterText(find.widgetWithText(TextField, 'Your vehicle type *'), 'Tempo Traveller');
      await tester.enterText(
          find.widgetWithText(TextField, 'Registration no. (RC)'), 'mh 12 ab 1234');
      await tester.enterText(find.widgetWithText(TextField, 'Capacity (tonnes)'), '1.5');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add'), warnIfMissed: true);
      await tester.pump(const Duration(milliseconds: 600));
      // The custom string is sent verbatim as vehicleType (server accepts
      // free text — live-verified 2026-12-25).
      expect(postBody?['vehicleType'], 'Tempo Traveller');
      expect(postBody?['registrationNo'], 'MH 12 AB 1234');
    });
  });

  testWidgets('editing a vehicle with a custom saved type pre-selects Other with the value',
      (tester) async {
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/transport/vehicles/my') {
        return jsonResp({
          'data': [
            {...vehicle(), 'vehicleType': 'Tempo Traveller'},
          ],
        }, 200);
      }
      return handleFleet(req);
    });
    await pumpPage(tester, const TransporterVehiclesPage(), mock: mock, act: () async {
      await tester.tap(find.text('Edit'));
      await tester.pump(const Duration(milliseconds: 400));
      // The free-text box is shown pre-filled with the stored custom type.
      expect(find.text('Your vehicle type *'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Tempo Traveller'), findsOneWidget);
    });
  });

  testWidgets('driver card opens the View-details sheet (name, mobile, licence, assignment)',
      (tester) async {
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/transport/vehicles/my') {
        return jsonResp({'data': [vehicle(withDriver: true)]}, 200);
      }
      return handleFleet(req);
    });
    await pumpPage(tester, const TransporterVehiclesPage(), mock: mock, act: () async {
      await tester.tap(find.text('Drivers (1)'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Suresh Yadav').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Driving licence'), findsOneWidget);
      expect(find.text('No licence uploaded yet.'), findsOneWidget);
      expect(find.text('Assigned vehicle'), findsOneWidget);
      expect(find.textContaining('Tata Ace · MH 12 AB 1234'), findsOneWidget);
    });
  });
}
