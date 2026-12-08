import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/transporter/transporter_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/transporter/vehicles_drivers_page.dart';

/// Transporter module pages (docs/06, phase 1) — Dashboard cockpit
/// (Load Board / Live Trips / Bilty / Trip P&L) and Vehicles & Drivers,
/// against a mocked /v1/transport/* backend.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> load() => {
        'id': 'load-1',
        'pickup': 'Pimpalgaon',
        'drop': 'Nashik APMC',
        'commodity': 'Onion',
        'weightQuintals': 40,
        'pickupDate': '2026-12-10',
        'distanceKm': 42,
        'targetFareRupees': 3500,
      };

  Map<String, dynamic> acceptedBooking() => {
        'id': 'bk-1',
        'pickup': 'Nashik',
        'drop': 'Mumbai Vashi',
        'status': 'in_transit',
        'farmerName': 'Ramesh Patil',
        'fareRupees': 8200,
        'commodity': 'Grapes',
        'weightQuintals': 55,
        'date': '2026-12-09',
        'driverName': 'Suresh',
      };

  Map<String, dynamic> vehicle() => {
        'id': 'veh-1',
        'vehicleType': 'Tata Ace',
        'registrationNo': 'MH 12 AB 1234',
        'capacityTonnes': 1,
        'perKmRate': 18,
        'availableNow': true,
        'driverName': 'Suresh',
        'driverPhone': '+919812345678',
      };

  Future<http.Response> handleTransport(http.Request req) async {
    switch (req.url.path) {
      case '/v1/transport/loads':
        return jsonResp({'data': [load()], 'total': 1}, 200);
      case '/v1/transport/loads/my-bids':
        return jsonResp({
          'data': [
            {'id': 'bid-1', 'loadId': 'load-1', 'quotedFare': 3400, 'status': 'placed'},
          ],
        }, 200);
      case '/v1/transport/loads/matched':
        return jsonResp({'data': [], 'total': 0}, 200);
      case '/v1/transport/bookings':
        return jsonResp({'data': [acceptedBooking()], 'page': 1, 'pageSize': 20, 'total': 1}, 200);
      case '/v1/transport/vehicles/my':
        return jsonResp({'data': [vehicle()]}, 200);
      case '/v1/transport/drivers':
        return jsonResp({'data': [{'id': 'd1', 'name': 'Suresh', 'phone': '+919812345678'}], 'total': 1}, 200);
      case '/v1/transport/ledger/mine':
        return jsonResp({
          'data': [], 'total': 0,
          'platformDuesPaisa': 125000, 'compensationEarnedPaisa': 40000,
          'penaltiesChargedPaisa': 0,
        }, 200);
      default:
        return jsonResp({'error': {'code': 'X'}}, 500);
    }
  }

  MockClient transportMock() => MockClient(handleTransport);

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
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
    }, transportMock);
  }

  group('TransporterDashboardPage', () {
    testWidgets('Load Board tab lists loads with route, chips and bid action', (tester) async {
      await pumpPage(tester, const TransporterDashboardPage());
      expect(find.text('Pimpalgaon ➔ Nashik APMC'), findsOneWidget);
      expect(find.text('Onion'), findsOneWidget);
      expect(find.text('40 q'), findsOneWidget);
      expect(find.text('₹3500'), findsOneWidget);
      expect(find.text('Bid fare'), findsOneWidget);
      // My-bids strip with withdraw.
      expect(find.textContaining('My bids: 1'), findsOneWidget);
      expect(find.text('Withdraw'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('bid dialog validates and posts quotedFare to /loads/load-1/bid', (tester) async {
      String? bidPath;
      String? bidBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/transport/loads/load-1/bid') {
          bidPath = req.url.path;
          bidBody = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handleTransport(req);
      });
      SharedPreferences.setMockInitialValues({
        'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
      });
      tester.view.physicalSize = const Size(900, 1900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(
            home: Scaffold(body: TransporterDashboardPage())));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Bid fare'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
            find.widgetWithText(TextField, 'Your fare (₹)'), '3300');
        await tester.tap(find.text('Place bid'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(bidPath, '/v1/transport/loads/load-1/bid');
        expect(jsonDecode(bidBody!), {'quotedFare': 3300, 'termsAccepted': true});
      }, () => mock);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Live Trips tab shows active bookings with status timeline', (tester) async {
      await pumpPage(tester, const TransporterDashboardPage());
      await tester.tap(find.text('Live Trips'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Nashik ➔ Mumbai Vashi'), findsOneWidget);
      expect(find.text('Ramesh Patil'), findsOneWidget);
      expect(find.text('In Transit'), findsOneWidget);
      expect(find.text('Open trip detail →'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Bilty tab lists confirmed trips', (tester) async {
      await pumpPage(tester, const TransporterDashboardPage());
      await tester.tap(find.text('Bilty'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Tap to view digital bilty'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Trip P&L tab shows ledger summary and trip rows', (tester) async {
      await pumpPage(tester, const TransporterDashboardPage());
      await tester.tap(find.text('Trip P&L'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Wallet & platform ledger'), findsOneWidget);
      expect(find.text('₹1250'), findsOneWidget); // platform dues 125000 paisa
      expect(find.text('₹400'), findsOneWidget); // compensation
      expect(find.text('Fare: ₹8200 · in_transit'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('TransporterVehiclesPage', () {
    testWidgets('vehicle card shows plate chip, capacity, driver and actions', (tester) async {
      await pumpPage(tester, const TransporterVehiclesPage());
      expect(find.text('MH 12 AB 1234'), findsOneWidget);
      expect(find.text('Tata Ace'), findsOneWidget);
      expect(find.text('Available'), findsOneWidget);
      expect(find.text('Suresh · +919812345678'), findsOneWidget);
      expect(find.text('Availability'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Drivers tab lists fleet drivers', (tester) async {
      await pumpPage(tester, const TransporterVehiclesPage());
      await tester.tap(find.textContaining('Drivers (1)'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Suresh'), findsOneWidget);
      expect(find.text('+919812345678'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
