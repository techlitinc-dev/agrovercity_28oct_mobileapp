import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/my_crops_page.dart';

/// My Crops add flow (docs/02): the add must POST /v1/advisory/crop-plan/confirm
/// (POST /v1/farmer/crops is GET-only upstream — 405), fall back to the
/// profile district when the sheet leaves it blank, and surface the server's
/// verbatim error instead of faking success.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  const token =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwianRpIjoidGVzdCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig';

  Map<String, dynamic> mePayload() => {
        'id': 'dev-persona-farmer',
        'district': 'Nashik',
        'state': 'Maharashtra',
      };

  Future<void> pumpPage(WidgetTester tester,
      {required MockClient mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': token});
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: MyCropsPage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, () => mock);
  }

  testWidgets('add crop posts crop-plan/confirm with profile district fallback',
      (tester) async {
    String? confirmBody;
    final mock = MockClient((req) async {
      switch (req.url.path) {
        case '/v1/farmer/crops':
          return jsonResp({'data': []}, 200);
        case '/v1/users/me':
          return jsonResp(mePayload(), 200);
        case '/v1/advisory/crop-plan/confirm':
          confirmBody = req.body;
          return jsonResp(
              {'cropCycleId': 'dev-persona-farmer_Onion_rabi', 'created': true, 'taskIds': []},
              200);
        default:
          return jsonResp({'error': {'code': 'X'}}, 500);
      }
    });

    await pumpPage(tester, mock: mock, act: () async {
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Crop'));
      await tester.pump(const Duration(milliseconds: 300));
      // District pre-filled from the profile → leave it; pick Rabi.
      await tester.tap(find.text('Season (optional)'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Rabi').last);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Crop'));
      await tester.pump(const Duration(milliseconds: 500));
    });

    expect(confirmBody, isNotNull);
    expect(jsonDecode(confirmBody!), {
      'crop': 'Pomegranate (डाळिंब - भगवा)',
      'district': 'Nashik',
      'season': 'rabi',
      'planDetails': {'variety': 'Bhagwa Super', 'acres': 1.5},
    });
    expect(find.text('Crop cycle added successfully!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('add crop failure surfaces the verbatim server error', (tester) async {
    final mock = MockClient((req) async {
      switch (req.url.path) {
        case '/v1/farmer/crops':
          return jsonResp({'data': []}, 200);
        case '/v1/users/me':
          return jsonResp(mePayload(), 200);
        case '/v1/advisory/crop-plan/confirm':
          return jsonResp(
              {'error': {'code': 'KYC_REQUIRED', 'message': 'complete identity verification (KYC) to add a crop'}},
              403);
        default:
          return jsonResp({'error': {'code': 'X'}}, 500);
      }
    });

    await pumpPage(tester, mock: mock, act: () async {
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Crop'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Crop'));
      await tester.pump(const Duration(milliseconds: 500));
    });

    expect(find.text('complete identity verification (KYC) to add a crop'), findsOneWidget);
    expect(find.text('Crop cycle added successfully!'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  Map<String, dynamic> cycle(String id, String crop, {String? status}) => {
        'id': id,
        'crop': crop,
        'name': crop,
        'status': status,
        'colorHex': 0xFF2E7D32,
        'variety': 'Bhagwa',
        'acres': 1.5,
        'stage': 'Vegetative',
        'progress': 0.4,
        'healthScore': 90,
      };

  testWidgets('deleted/removed cycles are hidden from the list', (tester) async {
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/farmer/crops') {
        return jsonResp({
          'data': [
            cycle('c-active', 'Pomegranate'),
            cycle('c-deleted', 'Old Onion', status: 'deleted'),
            cycle('c-removed', 'Old Wheat', status: 'removed'),
          ],
        }, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 500);
    });

    await pumpPage(tester, mock: mock);

    expect(find.text('Pomegranate'), findsOneWidget);
    expect(find.text('Old Onion'), findsNothing);
    expect(find.text('Old Wheat'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('case-split duplicates render as one card (Onion Rabi + Onion rabi)',
      (tester) async {
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/farmer/crops') {
        return jsonResp({
          'data': [
            // The server id is a case-sensitive userId_crop_season composite;
            // auto-detect capitalizes ("Rabi") while explicit adds use
            // "rabi" — one physical crop becomes two rows (docs/02).
            {
              ...cycle('dev-farmer_Onion_Rabi', 'Onion'),
              'season': 'Rabi',
              'updatedAt': '2026-12-10T08:00:00',
            },
            {
              ...cycle('dev-farmer_Onion_rabi', 'Onion'),
              'season': 'rabi',
              'updatedAt': '2026-12-14T09:00:00',
            },
            cycle('c-other', 'Tomato'),
          ],
        }, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 500);
    });

    await pumpPage(tester, mock: mock);

    expect(find.text('Onion'), findsOneWidget); // newest row kept, one card
    expect(find.text('Tomato'), findsOneWidget);
    expect(find.text('2 Active Crops Standing'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('delete crop confirms then PATCHes status=deleted', (tester) async {
    String? patchBody;
    String? patchPath;
    final mock = MockClient((req) async {
      switch (req.url.path) {
        case '/v1/farmer/crops':
          return jsonResp({'data': [cycle('c-1', 'Pomegranate')]}, 200);
        case '/v1/farmer/crops/c-1':
          if (req.method == 'PATCH') {
            patchPath = req.url.path;
            patchBody = req.body;
            return jsonResp({'id': 'c-1', 'status': 'deleted'}, 200);
          }
          return jsonResp({'error': {'code': 'X'}}, 500);
        default:
          return jsonResp({'error': {'code': 'X'}}, 500);
      }
    });

    await pumpPage(tester, mock: mock, act: () async {
      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.pump(const Duration(milliseconds: 500));
    });

    expect(patchPath, '/v1/farmer/crops/c-1');
    expect(jsonDecode(patchBody!), {'status': 'deleted'});
    expect(find.text('Crop deleted.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('403 FORBIDDEN_ROLE on add shows the switch-persona hint',
      (tester) async {
    final mock = MockClient((req) async {
      switch (req.url.path) {
        case '/v1/farmer/crops':
          return jsonResp({'data': []}, 200);
        case '/v1/users/me':
          return jsonResp(mePayload(), 200);
        case '/v1/advisory/crop-plan/confirm':
          return jsonResp(
              {'error': {'code': 'FORBIDDEN_ROLE', 'message': 'insufficient role for this action'}},
              403);
        default:
          return jsonResp({'error': {'code': 'X'}}, 500);
      }
    });

    await pumpPage(tester, mock: mock, act: () async {
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Crop'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Crop'));
      await tester.pump(const Duration(milliseconds: 500));
    });

    expect(
      find.text(
          'My Crops is a Farmer feature — switch to your Farmer profile (Switch Persona) and try again.'),
      findsOneWidget,
    );
    expect(find.text('Crop cycle added successfully!'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
