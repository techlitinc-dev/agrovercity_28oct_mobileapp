import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/rent_machinery_page.dart';

/// Farmer-side owner quotes (2026-12-17): the server embeds the quotes array
/// in GET /v1/equipment/demand-posts/mine (live-verified:
/// {ownerName, rateRupees, message, availableFrom/To, status}); the request
/// card must surface them via "View quotes (N)" → Owner Quotes sheet.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  final postWithQuotes = {
    'id': 'eqd-1',
    'machineType': 'Harvester',
    'dateFrom': '2026-12-20',
    'dateTo': '2026-12-22',
    'acres': 5.0,
    'village': 'ProbeVillage',
    'budgetPerHourRupees': 1500.0,
    'status': 'open',
    'quotes': [
      {
        'id': 'eqq-1',
        'ownerId': 'owner-1',
        'ownerName': 'Dev equipmentRental',
        'rateRupees': 1400.0,
        'message': 'Available both days',
        'availableFrom': '2026-12-20',
        'availableTo': '2026-12-22',
        'status': 'open',
      },
      {
        'id': 'eqq-2',
        'ownerId': 'owner-2',
        'ownerName': 'Sharma Agro Services',
        'rateRupees': 1550.0,
        'message': '',
        'availableFrom': '2026-12-20',
        'availableTo': '2026-12-21',
        'status': 'open',
      },
    ],
  };

  MockClient mockClient() => MockClient((req) async {
        switch (req.url.path) {
          case '/v1/equipment':
            return jsonResp({'data': []}, 200);
          case '/v1/equipment/my-bookings':
            return jsonResp({'data': []}, 200);
          case '/v1/equipment/demand-posts/mine':
            return jsonResp({'data': [postWithQuotes]}, 200);
          default:
            return jsonResp({'error': {'code': 'X'}}, 500);
        }
      });

  Future<void> pumpPage(WidgetTester tester,
      {Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token':
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: RentMachineryPage(lang: 'en')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, mockClient);
  }

  testWidgets('request card shows View quotes and the sheet lists owner quotes',
      (tester) async {
    await pumpPage(tester, act: () async {
      // Switch to the My Requests tab.
      await tester.tap(find.text('My Requests (0)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('My Equipment Requests'), findsOneWidget);
      expect(find.text('Harvester'), findsOneWidget);
      expect(find.text('View quotes (2)'), findsOneWidget);

      await tester.tap(find.text('View quotes (2)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Owner Quotes'), findsOneWidget);
      expect(find.text('Dev equipmentRental'), findsOneWidget);
      expect(find.text('Sharma Agro Services'), findsOneWidget);
      expect(find.text('₹1400/hr'), findsOneWidget);
      expect(find.text('₹1550/hr'), findsOneWidget);
      expect(find.text('Available both days'), findsOneWidget);
      // Quote without a message still renders its availability.
      expect(find.text('2026-12-20 → 2026-12-21'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('request without quotes shows no quotes action', (tester) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token':
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final noQuotes = Map<String, dynamic>.from(postWithQuotes)..['quotes'] = [];
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: RentMachineryPage(lang: 'en')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('My Requests (0)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('My Equipment Requests'), findsOneWidget);
      expect(find.textContaining('View quotes'), findsNothing);
    }, () => MockClient((req) async {
          switch (req.url.path) {
            case '/v1/equipment':
              return jsonResp({'data': []}, 200);
            case '/v1/equipment/my-bookings':
              return jsonResp({'data': []}, 200);
            case '/v1/equipment/demand-posts/mine':
              return jsonResp({'data': [noQuotes]}, 200);
            default:
              return jsonResp({'error': {'code': 'X'}}, 500);
          }
        }));
    await tester.pumpWidget(const SizedBox());
  });
}
