import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/my_produce_page.dart';

/// My Produce lot card (docs/02, 2026-12-15/16): the card must render the
/// server-shaped lot fully — photo (photos[0]), quantityQuintal(s),
/// expectedRate formatted ₹/q, location pickup, variety + harvest date —
/// and the loader reads the farmer's OWN lots (GET /v1/market/lots, not the
/// buyer-discovery browse feed), dedupes rows by lot id, and hides
/// withdrawn lots. Posting a lot auto-submits it for review (draft lots are
/// invisible to buyers until moderated "open") and the card shows the real
/// lifecycle status with a Submit Review action for drafts.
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

  Finder fieldByLabel(String label) => find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.labelText == label);

  /// Every interaction must stay inside [http.runWithClient]'s zone — the
  /// mock only applies there; taps that trigger requests after the zone
  /// closes would hit the real network.
  Future<void> runInZone(
      WidgetTester tester, MockClient mock, Future<void> Function() body) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': token});
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: MyProducePage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await body();
    }, () => mock);
  }

  MockClient listMock(List<Map<String, dynamic>> lots) => MockClient((req) async {
        if (req.url.path == '/v1/market/lots') {
          return jsonResp({'data': lots}, 200);
        }
        if (req.url.path == '/v1/leads/mine') {
          return jsonResp({'data': []}, 200);
        }
        // photo fetch (and anything else) -> 404 so errorBuilder engages
        return jsonResp({'error': {'code': 'X'}}, 404);
      });

  testWidgets('lot card renders photo + all server fields', (tester) async {
    await runInZone(tester, listMock([serverLot()]), () async {
      expect(find.text('carrot'), findsOneWidget);
      expect(find.text('A • 10 q'), findsOneWidget);
      expect(find.text('₹58585/q'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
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
    });
  });

  testWidgets('duplicate rows for the same lot id render once', (tester) async {
    await runInZone(tester, listMock([serverLot(), serverLot()]), () async {
      expect(find.text('carrot'), findsOneWidget);
      expect(find.text('1 Active Produce Lots'), findsOneWidget);
    });
  });

  testWidgets('own-lots endpoint is used and withdrawn lots are hidden',
      (tester) async {
    final requestedPaths = <String>[];
    final mock = MockClient((req) async {
      requestedPaths.add(req.url.path);
      if (req.url.path == '/v1/market/lots') {
        final w = serverLot()
          ..['id'] = 'lot_w'
          ..['status'] = 'withdrawn';
        return jsonResp({'data': [serverLot(), w]}, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });
    await runInZone(tester, mock, () async {
      // The buyer-discovery feed must NOT back the farmer's own list.
      expect(requestedPaths.contains('/v1/market/lots/browse'), isFalse);
      expect(requestedPaths.contains('/v1/market/lots'), isTrue);
      // Only the open lot renders — the withdrawn one is filtered out.
      expect(find.text('carrot'), findsOneWidget);
      expect(find.text('1 Active Produce Lots'), findsOneWidget);
    });
  });

  testWidgets('posting a lot publishes it immediately (no review gate)',
      (tester) async {
    final board = <Map<String, dynamic>>[];
    final calls = <String>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/market/lots' && req.method == 'POST') {
        calls.add('create');
        return jsonResp({
          'lot': {'id': 'lot_new', 'crop': 'QA Onion', 'status': 'draft'}
        }, 201);
      }
      if (req.url.path == '/v1/market/lots' && req.method == 'GET') {
        return jsonResp({'data': board}, 200);
      }
      if (req.url.path == '/v1/market/lots/lot_new/submit-for-review') {
        calls.add('submit');
        return jsonResp({
          'lot': {'id': 'lot_new', 'status': 'pending_review'}
        }, 200);
      }
      if (req.url.path == '/v1/market/lots/lot_new/relist') {
        calls.add('relist');
        board
          ..clear()
          ..add({
            'id': 'lot_new',
            'crop': 'QA Onion',
            'quantityQuintals': 5.0,
            'expectedRate': 1200,
            'status': 'open',
          });
        return jsonResp({
          'lot': {'id': 'lot_new', 'status': 'open'}
        }, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      if (req.url.path == '/v1/reference/crops-suggest') {
        return jsonResp({'items': []}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    await runInZone(tester, mock, () async {
      await tester.tap(find.text('Sell New Lot'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldByLabel('Crop'), 'QA Onion');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(fieldByLabel('Quantity (q)'), '5');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Post Produce Lot'));
      await tester.pumpAndSettle();

      // create → submit-for-review → relist(publish) all fired…
      expect(calls, ['create', 'submit', 'relist']);
      // …the list reloaded with the OPEN lot…
      expect(find.text('QA Onion'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Publish'), findsNothing);
      // …and the toast says it is visible to buyers.
      expect(find.textContaining('published'), findsOneWidget);
      expect(find.textContaining('visible to buyers'), findsOneWidget);
    });
  });

  testWidgets('backend-created OPEN lot skips the publish chain (no un-publish)',
      (tester) async {
    // Live-verified 2026-12-17: the current backend returns create() lots
    // OPEN. The app must NOT submit-for-review (that flips open →
    // pending_review, UN-publishing) nor relist.
    final board = <Map<String, dynamic>>[];
    final calls = <String>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/market/lots' && req.method == 'POST') {
        calls.add('create');
        board
          ..clear()
          ..add({
            'id': 'lot_new',
            'crop': 'QA Cotton',
            'quantityQuintals': 8.0,
            'expectedRate': 1800,
            'status': 'open',
          });
        return jsonResp({
          'lot': {'id': 'lot_new', 'crop': 'QA Cotton', 'status': 'open'}
        }, 201);
      }
      if (req.url.path == '/v1/market/lots' && req.method == 'GET') {
        return jsonResp({'data': board}, 200);
      }
      if (req.url.path == '/v1/market/lots/lot_new/submit-for-review') {
        calls.add('submit');
        return jsonResp({'lot': {'id': 'lot_new', 'status': 'pending_review'}}, 200);
      }
      if (req.url.path == '/v1/market/lots/lot_new/relist') {
        calls.add('relist');
        return jsonResp({'lot': {'id': 'lot_new', 'status': 'open'}}, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      if (req.url.path == '/v1/reference/crops-suggest') {
        return jsonResp({'items': []}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    await runInZone(tester, mock, () async {
      await tester.tap(find.text('Sell New Lot'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldByLabel('Crop'), 'QA Cotton');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(fieldByLabel('Quantity (q)'), '8');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Post Produce Lot'));
      await tester.pumpAndSettle();

      // create alone published the lot — the chain must not fire.
      expect(calls, ['create']);
      expect(find.text('Open'), findsOneWidget);
      expect(find.textContaining('published'), findsOneWidget);
      expect(find.textContaining('visible to buyers'), findsOneWidget);
    });
  });

  testWidgets('publish failure surfaces the server error (no silent "saved")',
      (tester) async {
    final board = <Map<String, dynamic>>[];
    final calls = <String>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/market/lots' && req.method == 'POST') {
        calls.add('create');
        board
          ..clear()
          ..add({
            'id': 'lot_new',
            'crop': 'QA Onion',
            'quantityQuintals': 5.0,
            'expectedRate': 1200,
            'status': 'draft',
          });
        return jsonResp({
          'lot': {'id': 'lot_new', 'crop': 'QA Onion', 'status': 'draft'}
        }, 201);
      }
      if (req.url.path == '/v1/market/lots' && req.method == 'GET') {
        return jsonResp({'data': board}, 200);
      }
      if (req.url.path == '/v1/market/lots/lot_new/submit-for-review') {
        calls.add('submit');
        return jsonResp({'error': {'code': 'SUBMIT_BOOM'}}, 500);
      }
      if (req.url.path == '/v1/market/lots/lot_new/relist') {
        calls.add('relist');
        return jsonResp({'lot': {'id': 'lot_new', 'status': 'open'}}, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      if (req.url.path == '/v1/reference/crops-suggest') {
        return jsonResp({'items': []}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    await runInZone(tester, mock, () async {
      await tester.tap(find.text('Sell New Lot'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldByLabel('Crop'), 'QA Onion');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(fieldByLabel('Quantity (q)'), '5');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Post Produce Lot'));
      await tester.pumpAndSettle();

      // The chain stopped at the failing step and the toast names the
      // failure — it must not claim "saved — tap Publish" silently.
      expect(calls, ['create', 'submit']);
      expect(find.textContaining('Could not publish the lot'), findsOneWidget);
      expect(find.textContaining('Publish'), findsWidgets); // card retry action
    });
  });

  testWidgets('pending_review card offers Publish', (tester) async {
    final board = <Map<String, dynamic>>[
      serverLot()
        ..['id'] = 'lot_pend'
        ..['status'] = 'pending_review'
    ];
    final calls = <String>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/market/lots' && req.method == 'GET') {
        return jsonResp({'data': board}, 200);
      }
      if (req.url.path == '/v1/market/lots/lot_pend/relist') {
        calls.add('relist');
        board
          ..clear()
          ..add(serverLot()
            ..['id'] = 'lot_pend'
            ..['status'] = 'open');
        return jsonResp({
          'lot': {'id': 'lot_pend', 'status': 'open'}
        }, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    await runInZone(tester, mock, () async {
      expect(find.text('In review'), findsOneWidget);
      expect(find.text('Publish'), findsOneWidget);

      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();

      expect(calls, ['relist']);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Publish'), findsNothing);
    });
  });

  testWidgets('rejected lot gets no Publish action (moderation stands)',
      (tester) async {
    final mock = listMock([
      serverLot()
        ..['id'] = 'lot_rej'
        ..['status'] = 'rejected'
    ]);
    await runInZone(tester, mock, () async {
      expect(find.text('Rejected'), findsOneWidget);
      expect(find.text('Submit Review'), findsOneWidget);
      expect(find.text('Publish'), findsNothing);
    });
  });

  testWidgets('draft lot card offers Submit Review', (tester) async {
    final board = <Map<String, dynamic>>[
      serverLot()
        ..['id'] = 'lot_draft'
        ..['status'] = 'draft'
    ];
    final submitCalls = <String>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/market/lots' && req.method == 'GET') {
        return jsonResp({'data': board}, 200);
      }
      if (req.url.path == '/v1/market/lots/lot_draft/submit-for-review') {
        submitCalls.add(req.url.path);
        board
          ..clear()
          ..add(serverLot()
            ..['id'] = 'lot_draft'
            ..['status'] = 'pending_review');
        return jsonResp({
          'lot': {'id': 'lot_draft', 'status': 'pending_review'}
        }, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    await runInZone(tester, mock, () async {
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Submit Review'), findsOneWidget);

      await tester.tap(find.text('Submit Review'));
      await tester.pumpAndSettle();

      expect(submitCalls, hasLength(1));
      expect(find.text('In review'), findsOneWidget);
    });
  });

  testWidgets('taken_down lot shows Taken down chip and Relist action',
      (tester) async {
    final board = <Map<String, dynamic>>[
      serverLot()
        ..['id'] = 'lot_td'
        ..['status'] = 'taken_down'
    ];
    final relistCalls = <String>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/market/lots' && req.method == 'GET') {
        return jsonResp({'data': board}, 200);
      }
      if (req.url.path == '/v1/market/lots/lot_td/relist') {
        relistCalls.add(req.url.path);
        board
          ..clear()
          ..add(serverLot()
            ..['id'] = 'lot_td'
            ..['status'] = 'pending_review');
        return jsonResp({
          'lot': {'id': 'lot_td', 'status': 'pending_review'}
        }, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    await runInZone(tester, mock, () async {
      expect(find.text('Taken down'), findsOneWidget);
      expect(find.text('Relist'), findsOneWidget);

      await tester.tap(find.text('Relist'));
      await tester.pumpAndSettle();

      expect(relistCalls, hasLength(1));
      expect(find.text('In review'), findsOneWidget);
      expect(find.text('Taken down'), findsNothing);
    });
  });
}
