import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/vyapari_requirements_page.dart';

void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  const token =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwianRpIjoidGVzdCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig';

  testWidgets('probe apply sheet', (tester) async {
    final posted = <Map<String, dynamic>>[];
    final mock = MockClient((req) async {
      debugPrint('REQ ${req.method} ${req.url.path}');
      if (req.url.path == '/v1/demands/browse') {
        return jsonResp({
          'data': [
            {
              'id': 'dem_probe1',
              'crop': 'mango',
              'quantity': 10.0,
              'targetPrice': 2500,
              'neededBy': '2026-12-22',
              'status': 'open',
            }
          ]
        }, 200);
      }
      if (req.url.path == '/v1/demands/matches') {
        return jsonResp({'data': []}, 200);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({'data': []}, 200);
      }
      if (req.url.path == '/v1/leads' && req.method == 'POST') {
        posted.add(jsonDecode(req.body) as Map<String, dynamic>);
        debugPrint('POSTED ${req.body}');
        return jsonResp({'data': {'id': 'lead_probe1'}}, 201);
      }
      return jsonResp({'error': {'code': 'X'}}, 404);
    });

    SharedPreferences.setMockInitialValues({'agrovercity_access_token': token});
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: VyapariRequirementsPage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }, () => mock);

    await tester.tap(find.text('All requirements'));
    await tester.pumpAndSettle();

    debugPrint('DROPDOWNS visible: ${find.byType(DropdownButtonFormField<String>).evaluate().length}');
    debugPrint('DROPDOWNS hitTestable: ${find.byType(DropdownButtonFormField<String>).hitTestable().evaluate().length}');

    await tester.tap(find.text('Apply to Supply'));
    await tester.pumpAndSettle();

    debugPrint('IN SHEET: send=${find.text('Send Application').evaluate().length} date=${find.text('12/22/2026').evaluate().length}');
    debugPrint('DROPDOWNS in sheet: total=${find.byType(DropdownButtonFormField<String>).evaluate().length} hitTestable=${find.byType(DropdownButtonFormField<String>).hitTestable().evaluate().length}');

    await tester.tap(find.text('Send Application'));
    await tester.pump(const Duration(milliseconds: 300));
    debugPrint('AFTER TAP sendingLabel=${find.text('Sending…').evaluate().length} errBanner=${find.textContaining('Enter your rate').evaluate().length}${find.textContaining('Pick the date').evaluate().length}');
    debugPrint('AFTER TAP all texts:');
    for (final e in find.byType(Text).evaluate()) {
      final t = e.widget as Text;
      final s = t.data ?? t.textSpan?.toPlainText() ?? '';
      if (s.trim().isNotEmpty) debugPrint('  TXT: $s');
    }
    await tester.pumpAndSettle();
    debugPrint('POSTED COUNT=${posted.length}');
    debugPrint('EXC=${tester.takeException()}');
  });
}
