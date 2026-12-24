import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/book_vehicle_page.dart';

/// Farmer · Book Vehicle — post transport requirement (docs/02,
/// 2026-12-24): the server's load vehicle-type registry is broken (POST
/// /v1/transport/loads accepts ONLY "Any"/"" and 400s
/// UNKNOWN_VEHICLE_TYPE for every real type). The app posts the farmer's
/// chosen type first, retries as "Any" on that exact refusal, and keeps
/// the true preference on the device keyed by the load id.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Future<http.Response> handle(http.Request req) async {
    switch (req.url.path) {
      case '/v1/transport/vehicles':
        return jsonResp({
          'data': [
            {'id': 'veh-c1', 'type': 'Tata Ace', 'capacityTonnes': 0.75},
            {'id': 'veh-c2', 'type': 'Truck 10T', 'capacityTonnes': 10},
          ],
        }, 200);
      case '/v1/transport/loads/mine':
        return jsonResp({
          'data': [
            {
              'id': 'load-1',
              'crop': 'Onion',
              'quantityQuintals': 10,
              'packaging': 'Gunny Bags',
              'preferredVehicleType': 'Any',
              'pickupLocation': 'Nifad',
              'dropLocation': 'Vashi',
              'pickupDate': '2026-12-30',
              'status': 'open',
            },
          ],
        }, 200);
      case '/v1/transport/bookings':
      case '/v1/transport/load-templates':
      case '/v1/addresses':
        return jsonResp({'data': []}, 200);
      default:
        return jsonResp({'data': []}, 200);
    }
  }

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LWZhcm1lciIsInR5cGUiOiJhY2Nlc3MiLCJleHAiOjQwMDAwMDAwMDAsImlhdCI6MTcwMDAwMDAwMH0.testsig',
    });
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await act?.call();
    }, () => mock ?? MockClient(handle));
  }

  testWidgets(
      'chosen vehicle type refused by the server → auto-retry as Any + preference kept on device',
      (tester) async {
    final posts = <Map<String, dynamic>>[];
    final mock = MockClient((req) async {
      if (req.method == 'POST' && req.url.path == '/v1/transport/loads') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        posts.add(body);
        if (body['preferredVehicleType'] == 'Tata Ace') {
          return jsonResp({
            'error': {
              'code': 'UNKNOWN_VEHICLE_TYPE',
              'message': 'unknown vehicle type',
              'fieldErrors': {'preferredVehicleType': 'unknown type'},
            },
          }, 400);
        }
        return jsonResp({'id': 'load-new', ...body}, 201);
      }
      return handle(req);
    });
    await pumpPage(
      tester,
      const BookVehiclePage(
          lang: 'en', sourceLot: {'id': 'lot-1', 'crop': 'Onion', 'qty': 10, 'pickup': 'Nifad'}),
      mock: mock,
      act: () async {
        // Demand modal opened automatically (sourceLot prefill).
        expect(find.text('Post Requirement to Transporters'), findsOneWidget);
        await tester.enterText(find.widgetWithText(TextField, 'Drop Location *'), 'Vashi');
        await tester.pump(const Duration(milliseconds: 200));
        // Pick the preferred vehicle type (the 'Preferred Vehicle' dropdown —
        // the modal also has a saved-address and a packaging dropdown).
        final vehicleDrop = find.ancestor(
            of: find.text('Preferred Vehicle'),
            matching: find.byType(DropdownButtonFormField<String>));
        await tester.tap(vehicleDrop);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.textContaining('Tata Ace').last, warnIfMissed: true);
        await tester.pump(const Duration(milliseconds: 300));
        // Accept the direct-connect terms (modal checkbox is on top).
        await tester.tap(find.byType(Checkbox).last);
        await tester.pump(const Duration(milliseconds: 200));
        final post = find.text('Post Requirement to Transporters');
        await tester.ensureVisible(post);
        await tester.tap(post);
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 400));
        // Two posts: the real type (refused) then the retry with the field
        // omitted (the API layer sends no preferredVehicleType for "Any" —
        // which the broken server accepts as no-preference).
        expect(posts, hasLength(2));
        expect(posts[0]['preferredVehicleType'], 'Tata Ace');
        expect(posts[1].containsKey('preferredVehicleType'), isFalse);
        // The farmer's true preference is stored on the device…
        final prefs = await SharedPreferences.getInstance();
        final stored = jsonDecode(prefs.getString('transport_load_vehicle_prefs')!) as Map;
        expect(stored['load-new'], 'Tata Ace');
      },
    );
    await tester.pumpWidget(const SizedBox());
  });
}
