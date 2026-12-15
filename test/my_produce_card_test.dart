import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/my_produce_page.dart';

/// My Produce lot card (docs/02, 2026-12-15): the card must render the
/// server-shaped lot fully — photo (photos[0]), quantityQuintal(s),
/// expectedRate formatted ₹/q, location pickup, variety + harvest date —
/// and the loader reads the farmer's OWN lots (GET /v1/market/lots, not the
/// buyer-discovery browse feed), dedupes rows by lot id, and hides
/// withdrawn lots.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  const token =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwianRpIjoidGVzdCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig';

  Map<String, dynamic> serverLot() => {
        'id': 'lot_probe1',
        'crop': 'carrot',
        'variety': 'white',
        'grade': 'A',
        'quantityQuintals': 10.0,
        'expectedRate': 58585,
        'village': 'Satpur',
        'location': 'Gate 2',
        'harvestDate': '2026-12-17',
        'status': 'open',
        'photos': ['/local-uploads/uploads/user_x/probe.jpg'],
      };

  Future<void> pumpPage(WidgetTester tester, MockClient mock) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': token});
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: MyProducePage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }, () => mock);
  }

  testWidgets('lot card renders photo + all server fields', (tester) async {
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/market/lots') {
        return jsonResp({'data': [serverLot()]}, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      // photo fetch (and anything else) -> 404 so errorBuilder engages
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    await pumpPage(tester, mock);

    expect(find.text('carrot'), findsOneWidget);
    expect(find.text('A • 10 q'), findsOneWidget);
    expect(find.text('₹58585/q'), findsOneWidget);
    expect(find.textContaining('Variety: white'), findsOneWidget);
    expect(find.textContaining('Harvest: 2026-12-17'), findsOneWidget);
    // Village + pickup location joined
    expect(find.textContaining('Satpur'), findsOneWidget);
    expect(find.textContaining('Gate 2'), findsOneWidget);
    // The photo is requested as an absolute network image
    final img = find.byWidgetPredicate((w) =>
        w is Image && w.image is NetworkImage &&
        (w.image as NetworkImage).url ==
            'http://65.20.92.22:8000/local-uploads/uploads/user_x/probe.jpg');
    expect(img, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('duplicate rows for the same lot id render once', (tester) async {
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/market/lots') {
        // Same physical lot returned twice (create-then-refresh shape)
        return jsonResp({
          'data': [serverLot(), serverLot()],
        }, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    await pumpPage(tester, mock);

    expect(find.text('carrot'), findsOneWidget);
    expect(find.text('1 Active Produce Lots'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('own-lots endpoint is used and withdrawn lots are hidden',
      (tester) async {
    final requestedPaths = <String>[];
    final mock = MockClient((req) async {
      requestedPaths.add(req.url.path);
      if (req.url.path == '/v1/market/lots') {
        final w = serverLot()..['id'] = 'lot_w'..['status'] = 'withdrawn';
        return jsonResp({
          'data': [serverLot(), w],
        }, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    await pumpPage(tester, mock);

    // The buyer-discovery feed must NOT back the farmer's own list.
    expect(requestedPaths.contains('/v1/market/lots/browse'), isFalse);
    expect(requestedPaths.contains('/v1/market/lots'), isTrue);
    // Only the open lot renders — the withdrawn one is filtered out.
    expect(find.text('carrot'), findsOneWidget);
    expect(find.text('1 Active Produce Lots'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
