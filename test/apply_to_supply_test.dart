import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/vyapari_requirements_page.dart';

/// Apply-to-Supply sheet (docs/02, 2026-12-15): POST /v1/leads payload must
/// satisfy the live server contract — `supplyBasis` is one of
/// farmGate | buyerCollection | deliveryToBuyer (the old one_time/recurring
/// values got 422 "request validation failed") and `availableDate`
/// (yyyy-mm-dd) is required. The recurring toggle is sent as `canRecur`.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  const token =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwianRpIjoidGVzdCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig';

  // A FUTURE supply date — the sheet (correctly) blocks Send when the
  // neededBy prefill is in the past, so a pinned date rots this fixture
  // (2026-12: the original '2026-12-22' fixture went stale and both payload
  // tests started failing for the right app behavior).
  final futureNeededBy =
      DateTime.now().add(const Duration(days: 5)).toIso8601String().substring(0, 10);
  final futureNeededByDisplay = () {
    final d = DateTime.now().add(const Duration(days: 5));
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$m/$day/${d.year}';
  }();

  Map<String, dynamic> demand() => {
        'id': 'dem_probe1',
        'crop': 'mango',
        'quantity': 10.0,
        'targetPrice': 2500,
        'neededBy': futureNeededBy,
        'deliveryLocation': 'pune',
        'status': 'open',
      };

  MockClient boardMock(List<Map<String, dynamic>> posted) => MockClient((req) async {
        if (req.url.path == '/v1/demands/browse') {
          return jsonResp({'data': [demand()]}, 200);
        }
        if (req.url.path == '/v1/demands/matches') {
          return jsonResp({'data': []}, 200);
        }
        if (req.url.path == '/v1/leads/mine') {
          return jsonResp({'data': []}, 200);
        }
        if (req.url.path == '/v1/leads' && req.method == 'POST') {
          posted.add(jsonDecode(req.body) as Map<String, dynamic>);
          return jsonResp({'data': {'id': 'lead_probe1'}}, 201);
        }
        return jsonResp({'error': {'code': 'X'}}, 404);
      });

  /// Every interaction must stay inside [http.runWithClient]'s zone — the
  /// mock only applies there; taps that trigger requests after the zone
  /// closes would hit the real network.
  Future<void> runInZone(WidgetTester tester, MockClient mock, Future<void> Function() body) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': token});
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: VyapariRequirementsPage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await body();
    }, () => mock);
  }

  Future<void> openAllRequirements(WidgetTester tester) async {
    await tester.tap(find.text('All requirements'));
    await tester.pumpAndSettle();
  }

  Future<void> openApplySheet(WidgetTester tester) async {
    await tester.tap(find.text('Apply to Supply'));
    await tester.pumpAndSettle();
  }

  testWidgets('card reads server fields and apply posts a valid payload',
      (tester) async {
    final posted = <Map<String, dynamic>>[];
    await runInZone(tester, boardMock(posted), () async {
      await openAllRequirements(tester);

      // Real server field names render (targetPrice/quantity/crop).
      expect(find.text('mango'), findsOneWidget);
      expect(find.text('₹2500 / Qtl'), findsOneWidget);
      expect(find.text('10 Quintals'), findsOneWidget);

      await openApplySheet(tester);
      // neededBy prefills the required supply date.
      expect(find.text(futureNeededByDisplay), findsOneWidget);

      await tester.tap(find.text('Send Application'));
      await tester.pumpAndSettle();

      expect(posted, hasLength(1));
      final body = posted.first;
      expect(body['demandId'], 'dem_probe1');
      expect(body['pricePerUnit'], 2500.0);
      expect(body['quantity'], 10.0);
      expect(body['supplyBasis'], 'farmGate');
      expect(body['availableDate'], futureNeededBy);
      expect(body['canRecur'], isFalse);
      expect(body['termsAccepted'], isTrue);
      // The rejected legacy values must never be sent again.
      expect(
          body['supplyBasis'] == 'one_time' || body['supplyBasis'] == 'recurring',
          isFalse);
    });
  });

  testWidgets('supply-basis dropdown and recurring toggle map to canRecur',
      (tester) async {
    final posted = <Map<String, dynamic>>[];
    await runInZone(tester, boardMock(posted), () async {
      await openAllRequirements(tester);
      await openApplySheet(tester);

      await tester.tap(find.byType(DropdownButtonFormField<String>).hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buyer collects from me').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('I can supply regularly'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Send Application'));
      await tester.pumpAndSettle();

      expect(posted, hasLength(1));
      expect(posted.first['supplyBasis'], 'buyerCollection');
      expect(posted.first['canRecur'], isTrue);
    });
  });

  testWidgets('missing supply date blocks the send with an inline error',
      (tester) async {
    final posted = <Map<String, dynamic>>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/demands/browse') {
        final d = demand()..remove('neededBy');
        return jsonResp({'data': [d]}, 200);
      }
      if (req.url.path == '/v1/demands/matches') {
        return jsonResp({'data': []}, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      if (req.url.path == '/v1/leads' && req.method == 'POST') {
        posted.add(jsonDecode(req.body) as Map<String, dynamic>);
        return jsonResp({'data': {'id': 'x'}}, 201);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });
    await runInZone(tester, mock, () async {
      await openAllRequirements(tester);
      await openApplySheet(tester);

      // The sheet's empty date label (the filter toolbar has its own
      // "mm/dd/yyyy", so scope the lookup to the bottom sheet).
      final sheetDateLabel = find.descendant(
          of: find.byType(BottomSheet), matching: find.text('mm/dd/yyyy'));
      expect(sheetDateLabel, findsOneWidget);
      await tester.tap(find.text('Send Application'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Pick the date'), findsOneWidget);
      expect(posted, isEmpty);
    });
  });
}
