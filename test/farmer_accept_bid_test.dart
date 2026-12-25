import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/book_vehicle_page.dart';

/// Accept-application dialog (docs/02, 2026-12-25 user report: "Accept &
/// unlock contact is not clickable"): two root causes fixed —
/// (1) the MPIN field never rebuilt the dialog, so the enable condition was
/// never re-evaluated while typing (stale button);
/// (2) the MPIN was hard-required even though the server enforces it on
/// accept-bid ONLY when the farmer has an MPIN on file (hasMpin), so
/// no-MPIN farmers had a permanently dead button.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> loadWithBid() => {
        'id': 'load-1',
        'crop': 'Onion',
        'quantityQuintals': 10,
        'packaging': 'Gunny Bags',
        'preferredVehicleType': 'Any',
        'pickupLocation': 'Nifad',
        'dropLocation': 'Vashi',
        'pickupDate': '2026-12-30',
        'status': 'open',
        'applications': [
          {'id': 'bid-1', 'transporterName': 'Ganesh Transport', 'quotedFare': 4500},
        ],
      };

  Future<http.Response> base(http.Request req, {required bool hasMpin}) async {
    switch (req.url.path) {
      case '/v1/users/me':
        return jsonResp({'id': 'fm1', 'hasMpin': hasMpin}, 200);
      case '/v1/transport/loads/mine':
        return jsonResp({'data': [loadWithBid()]}, 200);
      case '/v1/transport/bookings':
      case '/v1/transport/load-templates':
      case '/v1/addresses':
      case '/v1/transport/vehicles':
        return jsonResp({'data': []}, 200);
      default:
        return jsonResp({'data': []}, 200);
    }
  }

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token':
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LWZhcm1lciIsInR5cGUiOiJhY2Nlc3MiLCJleHAiOjQwMDAwMDAwMDAsImlhdCI6MTcwMDAwMDAwMH0.testsig',
    });
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await act?.call();
    }, () => mock ?? MockClient((req) async => base(req, hasMpin: true)));
  }

  Future<void> openAcceptDialog(WidgetTester tester) async {
    await tester.tap(find.text('Accept'));
    await tester.pump(const Duration(milliseconds: 500)); // hasMpin fetch + dialog
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Accept application'), findsOneWidget);
  }

  testWidgets('hasMpin: button enables only at terms + 4-digit MPIN, live while typing',
      (tester) async {
    Map<String, dynamic>? acceptBody;
    final mock = MockClient((req) async {
      if (req.method == 'POST' && req.url.path == '/v1/transport/loads/load-1/accept-bid') {
        acceptBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'contactReveal': {'farmer': {}, 'transporter': {}}}, 200);
      }
      return base(req, hasMpin: true);
    });
    await pumpPage(tester, const BookVehiclePage(lang: 'en'), mock: mock, act: () async {
      await openAcceptDialog(tester);
      final acceptBtn = find.widgetWithText(ElevatedButton, 'Accept & unlock contact');
      expect(acceptBtn, findsOneWidget);
      // Disabled before anything.
      expect(tester.widget<ElevatedButton>(acceptBtn).onPressed, isNull);
      // Terms alone: still disabled (MPIN missing).
      await tester.tap(find.byType(Checkbox));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.widget<ElevatedButton>(acceptBtn).onPressed, isNull);
      // Typing the MPIN must re-evaluate the button (the stale-state bug).
      await tester.enterText(find.widgetWithText(TextField, 'MPIN'), '1234');
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.widget<ElevatedButton>(acceptBtn).onPressed, isNotNull);
      await tester.tap(acceptBtn);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 300));
      expect(acceptBody, isNotNull);
      expect(acceptBody!['bidId'], 'bid-1');
      expect(acceptBody!['termsAccepted'], isTrue);
      expect(acceptBody!['mpin'], '1234');
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no MPIN on file: no MPIN field; terms alone enable the button and no mpin is sent',
      (tester) async {
    Map<String, dynamic>? acceptBody;
    final mock = MockClient((req) async {
      if (req.method == 'POST' && req.url.path == '/v1/transport/loads/load-1/accept-bid') {
        acceptBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'contactReveal': {'farmer': {}, 'transporter': {}}}, 200);
      }
      return base(req, hasMpin: false);
    });
    await pumpPage(tester, const BookVehiclePage(lang: 'en'), mock: mock, act: () async {
      await openAcceptDialog(tester);
      expect(find.widgetWithText(TextField, 'MPIN'), findsNothing);
      final acceptBtn = find.widgetWithText(ElevatedButton, 'Accept & unlock contact');
      expect(tester.widget<ElevatedButton>(acceptBtn).onPressed, isNull);
      await tester.tap(find.byType(Checkbox));
      await tester.pump(const Duration(milliseconds: 200));
      // Terms alone suffice when the account has no MPIN.
      expect(tester.widget<ElevatedButton>(acceptBtn).onPressed, isNotNull);
      await tester.tap(acceptBtn);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 300));
      expect(acceptBody, isNotNull);
      expect(acceptBody!.containsKey('mpin'), isFalse);
    });
    await tester.pumpWidget(const SizedBox());
  });
}
