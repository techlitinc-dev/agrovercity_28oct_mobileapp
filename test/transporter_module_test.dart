import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/transporter/transporter_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/transporter/vehicles_drivers_page.dart';

/// Transporter module pages (docs/06) — Dashboard cockpit (web
/// /transporter parity 2026-12-14: Load Board (Auction) with stats row,
/// Trip Calendar — Next 7 Days, Fare Estimate, Fare Trends; Active Trips =
/// My Trips & Bookings; Bilty Generator; Trip P&L) and Vehicles & Drivers,
/// against a mocked /v1/transport/* backend.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  String inDays(int n) {
    final d = DateTime.now().add(Duration(days: n));
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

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
        'date': inDays(3),
        'driverName': 'Suresh',
      };

  Map<String, dynamic> deliveredBooking() => {
        'id': 'bk-2',
        'pickup': 'Nifad',
        'drop': 'Pune Market Yard',
        'status': 'delivered',
        'farmerName': 'Sunita Kadam',
        'fareRupees': 5200,
        'date': inDays(2),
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
        return jsonResp({
          'data': [acceptedBooking(), deliveredBooking()],
          'page': 1, 'pageSize': 20, 'total': 2,
        }, 200);
      case '/v1/transport/vehicles/my':
        return jsonResp({'data': [vehicle()]}, 200);
      case '/v1/transport/vehicles':
        return jsonResp({
          'data': [
            {'type': 'Tata Ace', 'baseFare': 500.0, 'perKmRate': 35.0, 'capacityTonnes': 0.75},
            {'type': 'Bolero Pickup', 'baseFare': 700.0, 'perKmRate': 42.0, 'capacityTonnes': 1.5},
          ],
        }, 200);
      case '/v1/transport/fare-trends':
        return jsonResp({
          'sampleSize': 0,
          'overall': {'count': 0, 'avgPerKmPaisa': null, 'minPerKmPaisa': null, 'maxPerKmPaisa': null},
        }, 200);
      case '/v1/transport/load-templates':
        return jsonResp({'data': [], 'total': 0}, 200);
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
    testWidgets('Load Board (Auction) tab: stats, calendar, fare estimate, trends, loads', (tester) async {
      await pumpPage(tester, const TransporterDashboardPage());
      // Stats row (client-side from bookings: 1 delivered, gross ₹5200).
      expect(find.text('Trips Completed'), findsWidgets);
      expect(find.text('Gross Revenue'), findsWidgets);
      expect(find.text('Platform Commission'), findsWidgets);
      expect(find.text('Est. Net Profit'), findsWidgets);
      // Trip Calendar — Next 7 Days.
      expect(find.text('Trip Calendar — Next 7 Days'), findsOneWidget);
      expect(find.text('Renew in Fleet →'), findsOneWidget);
      expect(find.text('Nashik ➔ Mumbai Vashi'), findsWidgets);
      expect(find.text('No trips scheduled'), findsNothing);
      // Fare Estimate + Fare Trends.
      expect(find.text('Fare Estimate'), findsOneWidget);
      expect(find.text('No fare trend data for your routes yet.'), findsOneWidget);
      // Live Freight Load Board.
      expect(find.text('Live Freight Load Board (Auction Bids)'), findsOneWidget);
      expect(find.text('Pimpalgaon ➔ Nashik APMC'), findsOneWidget);
      expect(find.text('Bid Now'), findsOneWidget);
      expect(find.text('Bid placed'), findsOneWidget); // my-bid chip on the load card
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Fare Estimate posts vehicleType+distanceKm and shows the Total', (tester) async {
      String? estBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/transport/fare-estimate') {
          estBody = req.body;
          return jsonResp({
            'baseFare': 1000.0, 'distanceFare': 3500.0, 'totalFare': 4500.0,
            'loadingLabor': 300.0, 'perishableSurcharge': 0.0, 'tollEstimate': 170.0,
          }, 200);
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
        await tester.tap(find.text('Vehicle type'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Tata Ace').last);
        await tester.pump(const Duration(milliseconds: 200));
        // 2026-12-15: distance starts empty — type it (web shows 100 as a hint).
        await tester.enterText(find.byType(TextField).first, '100');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text('Estimate Fare'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(estBody, isNotNull);
        expect(jsonDecode(estBody!), {'vehicleType': 'Tata Ace', 'distanceKm': 100});
        expect(find.text('Total: ₹4500'), findsOneWidget);
      }, () => mock);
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
        await tester.tap(find.text('Bid Now'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
            find.widgetWithText(TextField, 'Your Quoted Fare (₹)'), '3300');
        await tester.tap(find.text('Place bid'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(bidPath, '/v1/transport/loads/load-1/bid');
        expect(jsonDecode(bidBody!), {'quotedFare': 3300, 'termsAccepted': true});
      }, () => mock);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Active Trips tab shows My Trips & Bookings with status timeline', (tester) async {
      await pumpPage(tester, const TransporterDashboardPage());
      await tester.tap(find.text('Active Trips'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('My Trips & Bookings'), findsOneWidget);
      expect(find.text('Nashik ➔ Mumbai Vashi'), findsOneWidget);
      expect(find.text('Ramesh Patil'), findsOneWidget);
      expect(find.text('In Transit'), findsOneWidget);
      expect(find.text('Open Trip'), findsOneWidget);
      // Delivered trips are not "active".
      expect(find.text('Nifad ➔ Pune Market Yard'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Bilty Generator tab lists delivered trips only', (tester) async {
      await pumpPage(tester, const TransporterDashboardPage());
      await tester.tap(find.text('Bilty Generator'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Nifad ➔ Pune Market Yard'), findsOneWidget);
      expect(find.textContaining('Generate Bilty (Consignment Note)'), findsOneWidget);
      // In-transit trip is not delivered → no bilty row for it.
      expect(find.text('Nashik ➔ Mumbai Vashi'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Trip P&L tab shows stat cards and the Completed Trips fare record', (tester) async {
      await pumpPage(tester, const TransporterDashboardPage());
      await tester.tap(find.text('Trip P&L'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Trips Completed'), findsOneWidget);
      expect(find.text('Gross Revenue'), findsOneWidget);
      expect(find.text('Platform Commission'), findsOneWidget);
      expect(find.text('Est. Net Profit'), findsOneWidget);
      expect(find.text('Completed Trips — Fare Record'), findsOneWidget);
      expect(find.text('Fare collected directly from the farmer · platform fee ₹0'), findsOneWidget);
      expect(find.text('₹5200'), findsWidgets);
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
