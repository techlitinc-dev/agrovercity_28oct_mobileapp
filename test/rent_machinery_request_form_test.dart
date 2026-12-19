import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/rent_machinery_page.dart';

/// Farmer "Request `<machine>`" sheet (2026-12-17) — website form parity:
/// indicative-rate note, Required Date picker driving GET /slots?date=,
/// server time windows (slotName + ₹price + availability), Work Type,
/// Work Quantity + Unit, Farm Location, Notes, verbatim disclaimer terms,
/// Send Request → POST /slots/{slotId}/book with workQuantity/workUnit.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  final jcb = {
    'id': 'eq-jcb-1',
    'name': 'JCB',
    'type': 'Excavator',
    'location': 'Nashik',
    'hourlyRate': 800,
    'ownerName': 'Test Owner',
  };

  final slots = [
    {'id': 'eq-jcb-1_2026-12-20_0', 'slotName': '6:00 AM – 10:00 AM', 'priceRupees': 800, 'status': 'available', 'recommendedTask': 'Ploughing, tilling'},
    {'id': 'eq-jcb-1_2026-12-20_1', 'slotName': '10:00 AM – 2:00 PM', 'priceRupees': 800, 'status': 'available', 'recommendedTask': 'Sowing, spraying'},
    {'id': 'eq-jcb-1_2026-12-20_2', 'slotName': '2:00 PM – 6:00 PM', 'priceRupees': 800, 'status': 'pending', 'recommendedTask': 'Harvesting, transport'},
  ];

  testWidgets('Request form renders website fields and posts the slot booking',
      (tester) async {
    final slotQueries = <String>[];
    Map<String, dynamic>? bookBody;
    String? bookPath;

    final mock = MockClient((req) async {
      switch (req.url.path) {
        case '/v1/equipment':
          return jsonResp({'data': [jcb]}, 200);
        case '/v1/equipment/my-bookings':
          return jsonResp({'data': []}, 200);
        case '/v1/equipment/demand-posts/mine':
          return jsonResp({'data': []}, 200);
        case '/v1/equipment/eq-jcb-1/slots':
          slotQueries.add(req.url.query);
          return jsonResp({'data': slots}, 200);
      }
      if (req.method == 'POST' && req.url.path.endsWith('/book')) {
        bookPath = req.url.path;
        bookBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'booking': {'id': 'eqb-test-1'}}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 500);
    });

    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token':
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: RentMachineryPage(lang: 'en')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final cardButton = find.widgetWithText(ElevatedButton, 'Request Equipment').last;
      await tester.ensureVisible(cardButton);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(cardButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Website form surface.
      expect(find.text('Request JCB'), findsOneWidget);
      expect(
        find.textContaining('The listed rate is indicative'),
        findsOneWidget,
      );
      expect(find.text('Required Date *'), findsOneWidget);
      expect(find.text('Preferred Time Window *'), findsOneWidget);
      // Server slots render with name, price, availability; the pending
      // window is shown but not selectable.
      expect(find.text('6:00 AM – 10:00 AM'), findsOneWidget);
      expect(find.text('10:00 AM – 2:00 PM'), findsOneWidget);
      expect(find.text('₹800'), findsNWidgets(3));
      expect(find.text('Available'), findsNWidgets(2));
      expect(find.text('Pending'), findsOneWidget); // the booked slot's chip
      expect(find.text('Work Type *'), findsOneWidget);
      expect(find.text('Work Quantity *'), findsOneWidget);
      expect(find.text('Unit *'), findsOneWidget);
      expect(find.text('Farm Location *'), findsOneWidget);
      expect(find.text('Notes (optional)'), findsOneWidget);
      expect(find.textContaining('Agrovercity only connects farmers and equipment owners'),
          findsOneWidget);
      // Slots were fetched with a date param.
      expect(slotQueries.every((q) => q.contains('date=')), isTrue);

      // Send Request starts disabled (nothing valid yet).
      var send = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Send Request'));
      expect(send.onPressed, isNull);

      // Fill the form.
      await tester.enterText(
          find.widgetWithText(TextField, 'Work Type *'), 'Ploughing');
      await tester.enterText(
          find.widgetWithText(TextField, 'Work Quantity *'), '2');
      await tester.enterText(
          find.widgetWithText(TextField, 'Farm Location *'), 'ProbeVillage, Niphad');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('6:00 AM – 10:00 AM'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.textContaining('Agrovercity only connects farmers'));
      await tester.pump(const Duration(milliseconds: 200));

      send = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Send Request'));
      expect(send.onPressed, isNotNull);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Send Request'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(bookPath, '/v1/equipment/slots/eq-jcb-1_2026-12-20_0/book');
      expect(bookBody, isNotNull);
      expect(bookBody!['workType'], 'Ploughing');
      expect(bookBody!['workQuantity'], 2.0);
      expect(bookBody!['workUnit'], 'acres');
      expect(bookBody!['workLocation'], 'ProbeVillage, Niphad');
      expect(bookBody!['termsAccepted'], isTrue);
    }, () => mock);
    await tester.pumpWidget(const SizedBox());
  });
}
