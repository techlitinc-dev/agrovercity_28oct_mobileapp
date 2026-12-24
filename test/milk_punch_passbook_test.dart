import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/milk_vendor/customer_passbook_page.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/day_punch_view.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/punch_sheet_page.dart';
import 'package:agrovercity_mobile/utils/passbook_pdf.dart';

void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXAiOiJhY2Nlc3MiLCJleHAiOjQwMDAwMDAwMDAsImlhdCI6MTcwMDAwMDAwMH0.testsig';

  http.Response jsonResp(Object body, int status) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  String isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String mmddyyyy(String iso) {
    final p = iso.substring(0, 10).split('-');
    return '${p[1]}/${p[2]}/${p[0]}';
  }

  Future<void> dismissMenus(WidgetTester tester) async {
    for (
      var i = 0;
      i < 4 && find.byType(DropdownMenuItem).evaluate().isNotEmpty;
      i++
    ) {
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> selectDropdown(
    WidgetTester tester,
    String fieldLabel,
    String itemText,
  ) async {
    await tester.ensureVisible(
      find.widgetWithText(DropdownButtonFormField<String>, fieldLabel).first,
    );
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, fieldLabel).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text(itemText).last);
    await tester.pump(const Duration(milliseconds: 300));
    await dismissMenus(tester);
  }

  Future<void> tapVis(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(f);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> selectRowStatus(
    WidgetTester tester,
    String rowId,
    String itemText,
  ) async {
    final dd = find.descendant(
      of: find.byKey(ValueKey('dayRow_$rowId')),
      matching: find.widgetWithText(DropdownButtonFormField<String>, 'Status'),
    );
    await tapVis(tester, dd);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text(itemText).last);
    await tester.pump(const Duration(milliseconds: 300));
    await dismissMenus(tester);
  }

  Future<void> pumpWidgetWithMock(
    WidgetTester tester,
    Widget page,
    MockClient mock, {
    Size size = const Size(1100, 2400),
  }) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': fakeAccess,
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Map<String, dynamic> dayClient(
    String id,
    String name,
    String slot,
    String milk,
    num qty,
    num rate,
  ) => {
    'id': id,
    'name': name,
    'phone': '+919111100001',
    'address': 'Village',
    'deliverySlot': slot,
    'milkType': milk,
    'defaultQuantityLiters': qty,
    'ratePerLiter': rate,
    'status': 'active',
  };

  group('DayPunchView daily customer register (milk-seller)', () {
    testWidgets(
      'Deliveries tab defaults to Day punch, shows server-saved badges, switches to Entries and Go to Bills',
      (tester) async {
        final today = isoDay(DateTime.now());
        var serverRows = <Map<String, dynamic>>[
          {
            'id': 'mdlv_mcl-1_$today',
            'clientId': 'mcl-1',
            'clientName': 'Tushar Chaudhari',
            'date': today,
            'status': 'delivered',
            'quantityLiters': 1.5,
            'ratePerLiter': 60.0,
            'amountRupees': 90.0,
            'note': 'saved morning',
          },
        ];
        final clients = [
          dayClient('mcl-1', 'Tushar Chaudhari', 'Morning', 'Cow', 1, 60),
          dayClient('mcl-2', 'Sona Kathe', 'Evening', 'Buffalo', 2, 50),
        ];
        final delivQueries = <Map<String, String>>[];
        final mock = MockClient((req) async {
          if (req.url.path == '/v1/milk-seller/clients') {
            return jsonResp({'data': clients, 'total': clients.length}, 200);
          }
          if (req.url.path == '/v1/milk-seller/deliveries' &&
              req.method == 'GET') {
            delivQueries.add(req.url.queryParameters);
            return jsonResp({
              'data': serverRows,
              'total': serverRows.length,
            }, 200);
          }
          if (req.url.path == '/v1/milk-seller/bills') {
            return jsonResp({'data': <dynamic>[], 'total': 0}, 200);
          }
          return jsonResp({'error': 'unmocked ${req.url.path}'}, 500);
        });

        await http.runWithClient(() async {
          await pumpWidgetWithMock(tester, const MilkPunchSheetPage(), mock);
          expect(find.byKey(const ValueKey('punchViewSwitch')), findsOneWidget);
          expect(find.text('Day punch'), findsOneWidget);
          expect(find.text('Entries'), findsOneWidget);

          // 2026-12-23 Clients-recipe fill (the user's "perfect fill"
          // reference): GestureDetector + AnimatedContainer — NO Material or
          // InkWell in the switch, so the gold fill stays untouched on tap.
          final dayPill = find.byKey(const ValueKey('punchSwitch_day'));
          final dayDeco = (tester
                  .widget<AnimatedContainer>(find.descendant(of: dayPill, matching: find.byType(AnimatedContainer)).first)
                  .decoration!
              as BoxDecoration);
          expect(dayDeco.color, const Color(0xFFC68A00));
          expect(
            find.descendant(of: find.byKey(const ValueKey('punchViewSwitch')), matching: find.byType(Material)),
            findsNothing,
          );
          expect(
            find.descendant(of: find.byKey(const ValueKey('punchViewSwitch')), matching: find.byType(InkWell)),
            findsNothing,
          );

          expect(find.byKey(const ValueKey('dayRow_mcl-1')), findsOneWidget);
          expect(find.byKey(const ValueKey('dayRow_mcl-2')), findsOneWidget);
          expect(find.text('Saved'), findsOneWidget);
          expect(find.text('Not saved'), findsOneWidget);
          expect(find.text('Server: delivered · 1.5 L · ₹90'), findsOneWidget);
          expect(find.text('Save 2 Entries'), findsOneWidget);
          // Server summary chips reflect saved data
          expect(find.text('1/2'), findsOneWidget);
          expect(find.text('1.5 L'), findsOneWidget);
          expect(find.text('₹90'), findsWidgets);

          // Untick second customer → bulk label updates to Save 1 Entries
          final row2Cb = find.descendant(
            of: find.byKey(const ValueKey('dayRow_mcl-2')),
            matching: find.byType(Checkbox),
          );
          await tapVis(tester, row2Cb);
          expect(find.text('Save 1 Entries'), findsOneWidget);

          // Switch to Entries inner view
          await tapVis(tester, find.byKey(const ValueKey('punchSwitch_entries')));
          await tester.pump(const Duration(milliseconds: 400));
          expect(delivQueries.any((q) => !q.containsKey('fromDate')), isTrue);
          expect(find.text('Delivery Entries (1)'), findsOneWidget);
          expect(find.text('Record Delivery Entry'), findsOneWidget);
          expect(find.text('Bulk Mark Day'), findsOneWidget);
          // Selected pill fill rides the switch (gold now on Entries).
          final entriesPill = find.byKey(const ValueKey('punchSwitch_entries'));
          final entriesDeco = (tester
                  .widget<AnimatedContainer>(find.descendant(of: entriesPill, matching: find.byType(AnimatedContainer)).first)
                  .decoration!
              as BoxDecoration);
          expect(entriesDeco.color, const Color(0xFFC68A00));

          // Back to Day punch
          await tapVis(tester, find.byKey(const ValueKey('punchSwitch_day')));
          await tester.pump(const Duration(milliseconds: 600));
          expect(find.byKey(const ValueKey('dayRow_mcl-1')), findsOneWidget);

          // Go to Bills switches desk tab to Bills
          await tapVis(tester, find.text('Go to Bills'));
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.textContaining('Monthly Bills ('), findsWidgets);
        }, () => mock);
      },
    );

    testWidgets(
      'per-row Save posts exact single upsert body (blank omits quantityLiters), refreshes Saved badge, preserves other unsaved edits',
      (tester) async {
        final today = isoDay(DateTime.now());
        final savedMap = <String, Map<String, dynamic>>{};
        final postBodies = <Map<String, dynamic>>[];
        final clients = [
          dayClient('mcl-1', 'Tushar Chaudhari', 'Morning', 'Cow', 1, 60),
          dayClient('mcl-2', 'Sona Kathe', 'Evening', 'Buffalo', 2, 50),
        ];
        final mock = MockClient((req) async {
          if (req.url.path == '/v1/milk-seller/clients') {
            return jsonResp({'data': clients}, 200);
          }
          if (req.url.path == '/v1/milk-seller/deliveries') {
            if (req.method == 'POST') {
              final b = jsonDecode(req.body) as Map<String, dynamic>;
              postBodies.add(b);
              final cid = b['clientId'] as String;
              final client = clients.firstWhere((c) => c['id'] == cid);
              final qty =
                  (b['quantityLiters'] as num?) ??
                  (client['defaultQuantityLiters'] as num);
              final row = {
                ...b,
                'id': 'mdlv_${cid}_${b['date']}',
                'clientName': client['name'],
                'quantityLiters': qty.toDouble(),
                'ratePerLiter': client['ratePerLiter'],
                'amountRupees': b['status'] == 'delivered'
                    ? qty * (client['ratePerLiter'] as num)
                    : 0,
              };
              savedMap[cid] = row;
              return jsonResp(row, 201);
            }
            return jsonResp({
              'data': savedMap.values.toList(),
              'total': savedMap.length,
            }, 200);
          }
          return jsonResp({'data': <dynamic>[]}, 200);
        });
        await http.runWithClient(() async {
          await pumpWidgetWithMock(
            tester,
            const DayPunchView(lang: 'en'),
            mock,
          );

          final row1 = find.byKey(const ValueKey('dayRow_mcl-1'));
          final row2 = find.byKey(const ValueKey('dayRow_mcl-2'));

          // Open per-row Note fields (collapsible in minimal layout)
          await tapVis(tester, find.byKey(const ValueKey('dayNoteToggle_mcl-2')));
          await tapVis(tester, find.byKey(const ValueKey('dayNoteToggle_mcl-1')));

          // Edit row 2 (leave unsaved) — must survive row 1 save
          await tester.enterText(
            find.descendant(
              of: row2,
              matching: find.widgetWithText(TextField, 'Liters'),
            ),
            '2.5',
          );
          await tester.enterText(
            find.descendant(
              of: row2,
              matching: find.widgetWithText(TextField, 'Note'),
            ),
            'evening extra',
          );
          await tester.pump(const Duration(milliseconds: 150));

          // Row 1: blank liters + note → Save row
          await tester.enterText(
            find.descendant(
              of: row1,
              matching: find.widgetWithText(TextField, 'Liters'),
            ),
            '',
          );
          await tester.enterText(
            find.descendant(
              of: row1,
              matching: find.widgetWithText(TextField, 'Note'),
            ),
            'first note',
          );
          await tester.pump(const Duration(milliseconds: 100));
          await tapVis(
            tester,
            find.descendant(
              of: row1,
              matching: find.widgetWithText(ElevatedButton, 'Save'),
            ),
          );
          await tester.pump(const Duration(milliseconds: 600));

          expect(postBodies, hasLength(1));
          expect(postBodies[0], {
            'clientId': 'mcl-1',
            'date': today,
            'status': 'delivered',
            'note': 'first note',
          });
          expect(
            find.descendant(of: row1, matching: find.text('Saved')),
            findsOneWidget,
          );
          expect(find.text('Server: delivered · 1 L · ₹60'), findsOneWidget);

          // Row 2 unsaved text preserved
          final qty2 = tester
              .widget<TextField>(
                find.descendant(
                  of: row2,
                  matching: find.widgetWithText(TextField, 'Liters'),
                ),
              )
              .controller
              ?.text;
          final note2 = tester
              .widget<TextField>(
                find.descendant(
                  of: row2,
                  matching: find.widgetWithText(TextField, 'Note'),
                ),
              )
              .controller
              ?.text;
          expect(qty2, '2.5');
          expect(note2, 'evening extra');

          // Save row 2 → explicit quantityLiters sent
          await tapVis(
            tester,
            find.descendant(
              of: row2,
              matching: find.widgetWithText(ElevatedButton, 'Save'),
            ),
          );
          await tester.pump(const Duration(milliseconds: 600));
          expect(postBodies, hasLength(2));
          expect(postBodies[1]['quantityLiters'], 2.5);
          expect(postBodies[1]['note'], 'evening extra');
          expect(
            find.descendant(of: row2, matching: find.text('Saved')),
            findsOneWidget,
          );
        }, () => mock);
      },
    );

    testWidgets(
      'native Missed/Holiday omit quantityLiters; 0 L blocks locally with inline row error',
      (tester) async {
        final postBodies = <Map<String, dynamic>>[];
        final clients = [
          dayClient('mcl-1', 'Tushar Chaudhari', 'Morning', 'Cow', 1, 60),
          dayClient('mcl-2', 'Sona Kathe', 'Evening', 'Buffalo', 2, 50),
        ];
        final mock = MockClient((req) async {
          if (req.url.path == '/v1/milk-seller/clients') {
            return jsonResp({'data': clients}, 200);
          }
          if (req.url.path == '/v1/milk-seller/deliveries') {
            if (req.method == 'POST') {
              postBodies.add(jsonDecode(req.body) as Map<String, dynamic>);
              return jsonResp({'id': 'mdlv_x'}, 201);
            }
            return jsonResp({'data': <dynamic>[]}, 200);
          }
          return jsonResp({'data': <dynamic>[]}, 200);
        });
        await http.runWithClient(() async {
          await pumpWidgetWithMock(
            tester,
            const DayPunchView(lang: 'en'),
            mock,
          );

          final row1 = find.byKey(const ValueKey('dayRow_mcl-1'));
          final row2 = find.byKey(const ValueKey('dayRow_mcl-2'));

          await selectRowStatus(tester, 'mcl-1', 'Missed');
          expect(postBodies, isEmpty);
          await tapVis(tester, find.byKey(const ValueKey('dayNoteToggle_mcl-1')));
          await tester.enterText(
            find.descendant(
              of: row1,
              matching: find.widgetWithText(TextField, 'Note'),
            ),
            'away today',
          );
          await tapVis(
            tester,
            find.descendant(
              of: row1,
              matching: find.widgetWithText(ElevatedButton, 'Save'),
            ),
          );
          await tester.pump(const Duration(milliseconds: 500));
          expect(postBodies, hasLength(1));
          expect(postBodies[0]['status'], 'missed');
          expect(postBodies[0]['note'], 'away today');
          expect(postBodies[0].containsKey('quantityLiters'), isFalse);

          // Invalid 0 L on row 2 → inline error, no POST
          await tester.enterText(
            find.descendant(
              of: row2,
              matching: find.widgetWithText(TextField, 'Liters'),
            ),
            '0',
          );
          await tapVis(
            tester,
            find.descendant(
              of: row2,
              matching: find.widgetWithText(ElevatedButton, 'Save'),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(postBodies, hasLength(1));
          expect(
            find.text(
              'Liters must be more than 0 (max 100) — or leave blank for default.',
            ),
            findsOneWidget,
          );

          // Holiday disables Liters and sends status holiday without quantityLiters
          await selectRowStatus(tester, 'mcl-2', 'Holiday');
          final lit2 = find.descendant(
            of: row2,
            matching: find.widgetWithText(TextField, 'Liters'),
          );
          expect(tester.widget<TextField>(lit2).enabled, isFalse);
          await tapVis(
            tester,
            find.descendant(
              of: row2,
              matching: find.widgetWithText(ElevatedButton, 'Save'),
            ),
          );
          await tester.pump(const Duration(milliseconds: 500));
          expect(postBodies, hasLength(2));
          expect(postBodies[1]['status'], 'holiday');
          expect(postBodies[1].containsKey('quantityLiters'), isFalse);
        }, () => mock);
      },
    );

    testWidgets(
      'Bulk Save N Entries sends ticked rows with per-row note and markUnlistedMissed; 0 ticked guard; Mark all/Reset local',
      (tester) async {
        final today = isoDay(DateTime.now());
        final savedMap = <String, Map<String, dynamic>>{
          'mcl-1': {
            'id': 'mdlv_mcl-1_$today',
            'clientId': 'mcl-1',
            'clientName': 'Tushar Chaudhari',
            'date': today,
            'status': 'delivered',
            'quantityLiters': 1.5,
            'ratePerLiter': 60.0,
            'amountRupees': 90.0,
            'note': 'old note',
          },
        };
        final bulkBodies = <Map<String, dynamic>>[];
        var singlePosts = 0;
        final clients = [
          dayClient('mcl-1', 'Tushar Chaudhari', 'Morning', 'Cow', 1, 60),
          dayClient('mcl-2', 'Sona Kathe', 'Evening', 'Buffalo', 2, 50),
        ];
        final mock = MockClient((req) async {
          if (req.url.path == '/v1/milk-seller/clients') {
            return jsonResp({'data': clients}, 200);
          }
          if (req.url.path == '/v1/milk-seller/deliveries/bulk') {
            final b = jsonDecode(req.body) as Map<String, dynamic>;
            bulkBodies.add(b);
            final date = b['date'] as String;
            final entries = (b['entries'] as List).cast<Map<String, dynamic>>();
            final inListIds = entries.map((e) => e['clientId']).toSet();
            var created = 0, updated = 0;
            for (final e in entries) {
              final cid = e['clientId'] as String;
              if (savedMap.containsKey(cid)) {
                updated++;
              } else {
                created++;
              }
              savedMap[cid] = {
                'id': 'mdlv_${cid}_$date',
                'clientId': cid,
                'clientName': 'X',
                'date': date,
                'status': e['status'],
                'quantityLiters':
                    e['quantityLiters'] ??
                    (e['status'] == 'delivered' ? 1.0 : 0.0),
                'ratePerLiter': 60,
                'amountRupees': 0,
                'note': e['note'] ?? '',
              };
            }
            if (b['markUnlistedMissed'] == true) {
              for (final c in clients) {
                final cid = c['id'] as String;
                if (!inListIds.contains(cid)) {
                  savedMap[cid] = {
                    'id': 'mdlv_${cid}_$date',
                    'clientId': cid,
                    'clientName': c['name'],
                    'date': date,
                    'status': 'missed',
                    'quantityLiters': 0.0,
                    'ratePerLiter': null,
                    'amountRupees': 0.0,
                    'note': '',
                  };
                }
              }
            }
            return jsonResp({
              'data': savedMap.values.toList(),
              'created': created,
              'updated': updated,
              'date': date,
            }, 200);
          }
          if (req.url.path == '/v1/milk-seller/deliveries') {
            if (req.method == 'POST') {
              singlePosts++;
              return jsonResp({'id': 'x'}, 201);
            }
            return jsonResp({
              'data': savedMap.values.toList(),
              'total': savedMap.length,
            }, 200);
          }
          return jsonResp({'data': <dynamic>[]}, 200);
        });
        await http.runWithClient(() async {
          await pumpWidgetWithMock(
            tester,
            const DayPunchView(lang: 'en'),
            mock,
          );

          // Untick mcl-2 → only mcl-1 included
          final cb2 = find.descendant(
            of: find.byKey(const ValueKey('dayRow_mcl-2')),
            matching: find.byType(Checkbox),
          );
          await tapVis(tester, cb2);
          expect(find.text('Save 1 Entries'), findsOneWidget);

          // Open More options (filters / Mark all / Mark unlisted)
          await tapVis(tester, find.byKey(const ValueKey('dayPunchMoreOptions')));

          // Edit row 1 note (already shown because saved note is non-empty)
          final noteField1 = find.descendant(
            of: find.byKey(const ValueKey('dayRow_mcl-1')),
            matching: find.widgetWithText(TextField, 'Note'),
          );
          await tester.ensureVisible(noteField1);
          await tester.enterText(noteField1, 'bulk note 1');
          await tester.pump(const Duration(milliseconds: 100));

          final unlistedRow = find.widgetWithText(InkWell, 'Mark unlisted clients as missed');
          await tester.ensureVisible(unlistedRow);
          await tester.pump(const Duration(milliseconds: 100));
          final topCb = find.descendant(of: unlistedRow, matching: find.byType(Checkbox));
          await tapVis(tester, topCb);
          expect(tester.widget<Checkbox>(topCb).value, isTrue);

          await tapVis(
            tester,
            find.widgetWithText(ElevatedButton, 'Save 1 Entries'),
          );
          await tester.pump(const Duration(milliseconds: 600));

          expect(bulkBodies, hasLength(1));
          expect(bulkBodies[0]['date'], today);
          expect(bulkBodies[0]['markUnlistedMissed'], true);
          expect(bulkBodies[0]['entries'], [
            {
              'clientId': 'mcl-1',
              'status': 'delivered',
              'quantityLiters': 1.5,
              'note': 'bulk note 1',
            },
          ]);
          // Server also marked unlisted mcl-2 as missed → summary shows 2/2 saved & Missed 1
          expect(find.text('2/2'), findsOneWidget);
          expect(find.textContaining('Missed 1'), findsOneWidget);

          // Untick both rows → Save 0 Entries guard (no POST)
          for (final cid in ['mcl-1', 'mcl-2']) {
            final f = find.descendant(
              of: find.byKey(ValueKey('dayRow_$cid')),
              matching: find.byType(Checkbox),
            );
            await tester.ensureVisible(f);
            await tester.pump(const Duration(milliseconds: 120));
            if (tester.widget<Checkbox>(f).value == true) {
              await tester.tap(f);
              await tester.pump(const Duration(milliseconds: 180));
            }
          }
          expect(find.text('Save 0 Entries'), findsOneWidget);
          await tapVis(
            tester,
            find.widgetWithText(ElevatedButton, 'Save 0 Entries'),
          );
          await tester.pump(const Duration(milliseconds: 200));
          expect(bulkBodies, hasLength(1));
          expect(
            find.textContaining('Tick at least one customer'),
            findsOneWidget,
          );

          // Mark all Delivered + Reset edits are local only (no POST)
          if (find.widgetWithText(OutlinedButton, 'Mark all Delivered').evaluate().isEmpty) {
            await tapVis(tester, find.byKey(const ValueKey('dayPunchMoreOptions')));
          }
          await tapVis(
            tester,
            find.widgetWithText(OutlinedButton, 'Mark all Delivered'),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(bulkBodies, hasLength(1));
          expect(singlePosts, 0);
          await tapVis(tester, find.text('Reset edits'));
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Save 2 Entries'), findsOneWidget);
        }, () => mock);
      },
    );

    testWidgets(
      'date switch prompts on unsaved edits: Stay keeps date; Discard switches and queries fromDate==toDate',
      (tester) async {
        final now = DateTime.now();
        final today = isoDay(now);
        final yesterday = isoDay(now.subtract(const Duration(days: 1)));
        final queriedRanges = <List<String>>[];
        final clients = [
          dayClient('mcl-1', 'Tushar Chaudhari', 'Morning', 'Cow', 1, 60),
        ];
        final mock = MockClient((req) async {
          if (req.url.path == '/v1/milk-seller/clients') {
            return jsonResp({'data': clients}, 200);
          }
          if (req.url.path == '/v1/milk-seller/deliveries') {
            final q = req.url.queryParameters;
            queriedRanges.add([q['fromDate'] ?? '', q['toDate'] ?? '']);
            return jsonResp({'data': <dynamic>[]}, 200);
          }
          return jsonResp({'data': <dynamic>[]}, 200);
        });
        await http.runWithClient(() async {
          await pumpWidgetWithMock(
            tester,
            const DayPunchView(lang: 'en'),
            mock,
          );
          expect(queriedRanges.last, [today, today]);

          // Make local edit (dirty)
          final qtyField = find.descendant(
            of: find.byKey(const ValueKey('dayRow_mcl-1')),
            matching: find.widgetWithText(TextField, 'Liters'),
          );
          await tester.enterText(qtyField, '3');
          await tester.pump(const Duration(milliseconds: 100));

          await tapVis(tester, find.byTooltip('Previous day'));
          expect(find.text('Discard unsaved changes?'), findsOneWidget);
          await tapVis(tester, find.widgetWithText(TextButton, 'Stay'));
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text(mmddyyyy(today)), findsOneWidget); // date unchanged
          expect(
            tester.widget<TextField>(qtyField).controller?.text,
            '3',
          ); // edit preserved

          // Discard & switch
          await tapVis(tester, find.byTooltip('Previous day'));
          await tapVis(
            tester,
            find.widgetWithText(ElevatedButton, 'Discard & switch'),
          );
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.text(mmddyyyy(yesterday)), findsOneWidget);
          expect(queriedRanges.last, [yesterday, yesterday]);

          // Next day with clean rows switches without prompt
          await tapVis(tester, find.byTooltip('Next day'));
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.text('Discard unsaved changes?'), findsNothing);
          expect(find.text(mmddyyyy(today)), findsOneWidget);
        }, () => mock);
      },
    );
  });

  // -------------------------------------------------------------------------
  // CustomerPassbookPage tests
  // -------------------------------------------------------------------------
  group('CustomerPassbookPage dedicated passbook', () {
    final now = DateTime.now();
    final curYm = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final lastMonthDt = DateTime(now.year, now.month - 1, 15);
    final lastYm =
        '${lastMonthDt.year}-${lastMonthDt.month.toString().padLeft(2, '0')}';
    final cur10 = isoDay(DateTime(now.year, now.month, 10));
    final cur11 = isoDay(DateTime(now.year, now.month, 11));
    final cur12 = isoDay(DateTime(now.year, now.month, 12));
    final cur13 = isoDay(DateTime(now.year, now.month, 13));
    final cur14 = isoDay(DateTime(now.year, now.month, 14));
    final last15 = isoDay(lastMonthDt);

    Map<String, dynamic> cloneMap(Map<String, dynamic> m) =>
        Map<String, dynamic>.from(jsonDecode(jsonEncode(m)));

    Map<String, dynamic> billBase({
      required String id,
      required String billNo,
      required String cid,
      required String month,
      required String pStart,
      required String pEnd,
      required String status,
      required num total,
      required num paid,
      required String note,
    }) => {
      'id': id,
      'billNumber': billNo,
      'clientId': cid,
      'month': month,
      'periodStart': pStart,
      'periodEnd': pEnd,
      'status': status,
      'summary': {
        'subtotalRupees': total,
        'totalRupees': total,
        'previousBalanceRupees': 0.0,
        'adjustmentsRupees': 0.0,
        'totalLiters': 1.0,
        'billedDays': 1,
        'missedDays': 0,
      },
      'adjustmentsRupees': 0.0,
      'paidAmountRupees': paid,
      'note': note,
      'lineItems': [
        {
          'date': pStart,
          'quantityLiters': 1,
          'ratePerLiter': 60,
          'amountRupees': total,
          'status': 'delivered',
          'note': '',
        },
      ],
      'payments': <dynamic>[],
      'updatedAt': '${pEnd}T10:00:00+00:00',
    };

    Map<String, dynamic> buildState() {
      final b1 = billBase(
        id: 'mbill_mcl-1_$curYm',
        billNo: 'MB-CUR-0001',
        cid: 'mcl-1',
        month: curYm,
        pStart: '$curYm-01',
        pEnd: '$curYm-28',
        status: 'sent',
        total: 60,
        paid: 20,
        note: 'part paid note',
      );
      b1['payments'] = [
        {'amount': 20, 'method': 'upi', 'note': 'upi part', 'paidAt': cur11},
      ];
      b1['lineItems'] = [
        {
          'date': cur10,
          'quantityLiters': 1,
          'ratePerLiter': 60,
          'amountRupees': 60,
          'status': 'delivered',
          'note': '',
        },
      ];
      final b2 = billBase(
        id: 'mbill_mcl-1_$lastYm',
        billNo: 'MB-LAST-0002',
        cid: 'mcl-1',
        month: lastYm,
        pStart: '$lastYm-01',
        pEnd: '$lastYm-28',
        status: 'paid',
        total: 120,
        paid: 120,
        note: '',
      );
      final b3 = billBase(
        id: 'mbill_mcl-2_$curYm',
        billNo: 'MB-CUR-0003',
        cid: 'mcl-2',
        month: curYm,
        pStart: '$curYm-01',
        pEnd: '$curYm-28',
        status: 'draft',
        total: 100,
        paid: 0,
        note: 'draft bill note',
      );

      final rawState = <String, dynamic>{
        'clients': [
          {
            'id': 'mcl-1',
            'name': 'Tushar Chaudhari',
            'phone': '7822841698',
            'address': 'Niphad village',
            'deliverySlot': 'Morning',
            'milkType': 'Cow',
            'defaultQuantityLiters': 1.0,
            'ratePerLiter': 60.0,
            'startDate': '$curYm-01',
            'status': 'active',
            'notes': 'morning customer',
            'createdAt': '$curYm-01T08:00:00+00:00',
            'currentMonth': {
              'deliveredDays': 2,
              'missedDays': 1,
              'liters': 2.5,
              'amountRupees': 150,
              'month': curYm,
            },
          },
          {
            'id': 'mcl-2',
            'name': 'Sona Kathe',
            'phone': '9999900002',
            'address': 'Pune camp',
            'deliverySlot': 'Evening',
            'milkType': 'Buffalo',
            'defaultQuantityLiters': 2.0,
            'ratePerLiter': 50.0,
            'startDate': '$curYm-05',
            'status': 'active',
            'notes': '',
            'createdAt': '$curYm-05T08:00:00+00:00',
          },
          {
            'id': 'mcl-3',
            'name': 'Old Ravi',
            'phone': '8888800003',
            'address': 'Igatpuri',
            'deliverySlot': 'Morning',
            'milkType': 'Mixed',
            'defaultQuantityLiters': 1.5,
            'ratePerLiter': 55.0,
            'startDate': '$lastYm-01',
            'status': 'archived',
            'notes': 'archived note field',
            'archivedAt': '${cur14}T09:00:00+00:00',
            'createdAt': '$lastYm-01T08:00:00+00:00',
          },
        ],
        'deliveries': [
          {
            'id': 'mdlv_1',
            'clientId': 'mcl-1',
            'clientName': 'Tushar Chaudhari',
            'date': cur10,
            'status': 'delivered',
            'quantityLiters': 1.0,
            'ratePerLiter': 60.0,
            'amountRupees': 60.0,
            'note': 'd1 current note',
          },
          {
            'id': 'mdlv_2',
            'clientId': 'mcl-1',
            'clientName': 'Tushar Chaudhari',
            'date': cur11,
            'status': 'missed',
            'quantityLiters': 0.0,
            'ratePerLiter': null,
            'amountRupees': 0.0,
            'note': 'd2 missed note',
          },
          {
            'id': 'mdlv_3',
            'clientId': 'mcl-1',
            'clientName': 'Tushar Chaudhari',
            'date': last15,
            'status': 'delivered',
            'quantityLiters': 2.0,
            'ratePerLiter': 60.0,
            'amountRupees': 120.0,
            'note': 'd3 lastmonth note',
          },
          {
            'id': 'mdlv_4',
            'clientId': 'mcl-2',
            'clientName': 'Sona Kathe',
            'date': cur12,
            'status': 'delivered',
            'quantityLiters': 2.0,
            'ratePerLiter': 50.0,
            'amountRupees': 100.0,
            'note': 'd4 sona note',
          },
          {
            'id': 'mdlv_5',
            'clientId': 'mcl-2',
            'clientName': 'Sona Kathe',
            'date': cur13,
            'status': 'holiday',
            'quantityLiters': 0.0,
            'ratePerLiter': null,
            'amountRupees': 0.0,
            'note': 'd5 holiday note',
          },
          {
            'id': 'mdlv_6',
            'clientId': 'mcl-3',
            'clientName': 'Old Ravi',
            'date': cur14,
            'status': 'delivered',
            'quantityLiters': 1.5,
            'ratePerLiter': 55.0,
            'amountRupees': 82.5,
            'note': 'd6 archived note',
          },
        ],
        'bills': [cloneMap(b1), cloneMap(b2), cloneMap(b3)],
      };
      return Map<String, dynamic>.from(jsonDecode(jsonEncode(rawState)) as Map);
    }

    MockClient makeMock(
      Map<String, dynamic> state, {
      List<Map<String, String>>? delivQueries,
      List<String?>? clientStatuses,
      List<String>? calMonths,
      List<Map<String, dynamic>>? deliveryPosts,
      List<Map<String, dynamic>>? paymentPosts,
      List<Map<String, dynamic>>? clientPutBodies,
      List<String>? httpLog,
    }) {
      return MockClient((req) async {
        httpLog?.add('${req.method} ${req.url.path}');
        final path = req.url.path;
        if (path == '/v1/milk-seller/clients') {
          final q = req.url.queryParameters;
          clientStatuses?.add(q['status']);
          final s = q['status'] ?? 'active';
          final all = (state['clients'] as List).cast<Map<String, dynamic>>();
          final list = s == 'all'
              ? all
              : all.where((c) => c['status'] == s).toList();
          return jsonResp({'data': list, 'total': list.length}, 200);
        }
        if (path == '/v1/milk-seller/deliveries') {
          final list = (state['deliveries'] as List)
              .cast<Map<String, dynamic>>();
          if (req.method == 'POST') {
            final b = jsonDecode(req.body) as Map<String, dynamic>;
            deliveryPosts?.add(b);
            final clients = (state['clients'] as List)
                .cast<Map<String, dynamic>>();
            final client = clients.firstWhere((c) => c['id'] == b['clientId']);
            final qty =
                (b['quantityLiters'] as num?) ??
                (client['defaultQuantityLiters'] as num);
            final rate = client['ratePerLiter'] as num;
            final row = <String, dynamic>{
              ...b,
              'id': 'mdlv_${b['clientId']}_${b['date']}',
              'clientName': client['name'],
              'quantityLiters': (b['status'] == 'delivered' ? qty : 0)
                  .toDouble(),
              'ratePerLiter': b['status'] == 'delivered' ? rate : null,
              'amountRupees': b['status'] == 'delivered' ? qty * rate : 0,
            };
            list.removeWhere(
              (r) => r['clientId'] == b['clientId'] && r['date'] == b['date'],
            );
            list.add(row);
            return jsonResp(row, 201);
          }
          delivQueries?.add(req.url.queryParameters);
          final q = req.url.queryParameters;
          var filtered = list.where((r) {
            if (q['clientId'] != null && r['clientId'] != q['clientId']) {
              return false;
            }
            if (q['status'] != null && r['status'] != q['status']) return false;
            if (q['fromDate'] != null &&
                (r['date'] as String).compareTo(q['fromDate']!) < 0) {
              return false;
            }
            if (q['toDate'] != null &&
                (r['date'] as String).compareTo(q['toDate']!) > 0) {
              return false;
            }
            return true;
          }).toList();
          return jsonResp({'data': filtered, 'total': filtered.length}, 200);
        }
        if (path == '/v1/milk-seller/bills' && req.method == 'GET') {
          return jsonResp({
            'data': state['bills'],
            'total': (state['bills'] as List).length,
          }, 200);
        }
        if (path.startsWith('/v1/milk-seller/bills/') && req.method == 'GET') {
          final billId = path.split('/')[4];
          final bills = (state['bills'] as List).cast<Map<String, dynamic>>();
          final found = bills.where((x) => x['id'] == billId).toList();
          if (found.isNotEmpty) return jsonResp(found.first, 200);
          return jsonResp({'error': 'not found'}, 404);
        }
        if (path.startsWith('/v1/milk-seller/bills/') && req.method == 'POST') {
          final parts = path.split('/');
          final billId = parts[4];
          final action = parts.length > 5 ? parts[5] : '';
          final bills = (state['bills'] as List).cast<Map<String, dynamic>>();
          final b = bills.firstWhere((x) => x['id'] == billId);
          if (action == 'send') {
            b['status'] = 'sent';
            b['sentAt'] = '${cur14}T11:00:00+00:00';
            return jsonResp({'ok': true}, 200);
          }
          if (action == 'payments') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            paymentPosts?.add(body);
            final amt = (body['amount'] as num);
            b['paidAmountRupees'] = ((b['paidAmountRupees'] as num) + amt);
            final plist = (b['payments'] as List);
            plist.add({
              'amount': amt,
              'method': body['method'],
              'note': body['note'],
              'paidAt': cur14,
            });
            if ((b['paidAmountRupees'] as num) <
                ((b['summary'] as Map)['totalRupees'] as num)) {
              b['status'] = 'partial';
            } else {
              b['status'] = 'paid';
            }
            return jsonResp({'ok': true}, 201);
          }
        }
        if (path.startsWith('/v1/milk-seller/clients/') &&
            req.method == 'PUT') {
          final cid = path.split('/').last;
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          clientPutBodies?.add(body);
          final clients = (state['clients'] as List)
              .cast<Map<String, dynamic>>();
          final c = clients.firstWhere((x) => x['id'] == cid);
          c.addAll(body);
          return jsonResp(c, 200);
        }
        if (path.contains('/calendar')) {
          final month = req.url.queryParameters['month'] ?? curYm;
          calMonths?.add(month);
          return jsonResp({
            'clientId': path.split('/')[4],
            'month': month,
            'days': [
              {
                'date': '$month-10',
                'status': 'delivered',
                'quantityLiters': 1.5,
                'amountRupees': 90.0,
                'note': 'cal day note',
              },
              {
                'date': '$month-11',
                'status': 'missed',
                'quantityLiters': 0.0,
                'amountRupees': 0.0,
                'note': '',
              },
            ],
            'summary': {
              'deliveredDays': 1,
              'missedDays': 1,
              'holidayDays': 0,
              'unmarkedDays': 28,
              'totalLiters': 1.5,
              'totalAmountRupees': 90.0,
            },
          }, 200);
        }
        return jsonResp({'data': <dynamic>[]}, 200);
      });
    }

    String statValue(WidgetTester tester, int index) {
      final texts = find.descendant(
        of: find.byKey(ValueKey('passbookStat_$index')),
        matching: find.byType(Text),
      );
      return tester.widget<Text>(texts.first).data ?? '';
    }

    testWidgets(
      'default All dates + All customers + all statuses shows all records, archived data and exact summary math',
      (tester) async {
        final state = buildState();
        final clientStatuses = <String?>[];
        final delivQueries = <Map<String, String>>[];
        final mock = makeMock(
          state,
          clientStatuses: clientStatuses,
          delivQueries: delivQueries,
        );
        await http.runWithClient(() async {
          await pumpWidgetWithMock(tester, const CustomerPassbookPage(), mock);

          await tapVis(tester, find.byKey(const ValueKey('passbookMoreSummary')));
          expect(clientStatuses.first, 'all');
          expect(delivQueries.first.containsKey('fromDate'), isFalse);
          expect(delivQueries.first.containsKey('toDate'), isFalse);

          expect(find.text('Deliveries (6)'), findsOneWidget);
          expect(find.text('Bills (3)'), findsOneWidget);
          expect(find.text('Payments (1)'), findsOneWidget);
          expect(find.text('Punch calendar'), findsOneWidget);

          expect(statValue(tester, 0), '4'); // Delivered days
          expect(statValue(tester, 1), '1'); // Missed days
          expect(statValue(tester, 2), '1'); // Holiday days
          expect(statValue(tester, 3), '6.5'); // Milk L
          expect(statValue(tester, 4), '₹362.50'); // Delivery value
          expect(statValue(tester, 5), '₹280'); // Billed
          expect(statValue(tester, 6), '₹140'); // Paid
          expect(statValue(tester, 7), '₹140'); // Balance

          expect(find.textContaining('d3 lastmonth note'), findsOneWidget);
          expect(
            find.textContaining('d6 archived note'),
            findsOneWidget,
          ); // archived customer's data shown
        }, () => mock);
      },
    );

    testWidgets(
      'search by phone/area/name, customer status filter, customer dropdown and Clear filters work',
      (tester) async {
        final state = buildState();
        final mock = makeMock(state);
        await http.runWithClient(() async {
          await pumpWidgetWithMock(tester, const CustomerPassbookPage(), mock);

          await tapVis(tester, find.byKey(const ValueKey('passbookFilterToggle')));
          await tapVis(tester, find.byKey(const ValueKey('passbookMoreSummary')));
          final search = find.widgetWithText(
            TextField,
            'Search customer (name, phone, area)',
          );
          await tester.ensureVisible(search);
          await tester.pump(const Duration(milliseconds: 100));
          // Phone search
          await tester.enterText(search, '7822841698');
          await tester.pump(const Duration(milliseconds: 150));
          expect(find.text('Deliveries (3)'), findsOneWidget);
          expect(statValue(tester, 3), '3');
          expect(statValue(tester, 5), '₹180');
          expect(statValue(tester, 6), '₹140');
          expect(statValue(tester, 7), '₹40');

          // Area search
          await tester.enterText(search, 'Pune');
          await tester.pump(const Duration(milliseconds: 150));
          expect(find.text('Deliveries (2)'), findsOneWidget);

          // Select specific customer from dropdown
          await tester.enterText(search, '');
          await tester.pump(const Duration(milliseconds: 100));
          await selectDropdown(tester, 'Customer', 'Sona Kathe');
          expect(find.textContaining('9999900002'), findsOneWidget);
          expect(find.textContaining('Buffalo'), findsOneWidget);
          expect(find.text('Deliveries (2)'), findsOneWidget);

          // Reset selection then filter lifecycle Archived
          await selectDropdown(tester, 'Customer', 'All customers');
          await selectDropdown(tester, 'Customer status filter', 'Archived');
          expect(find.text('Deliveries (1)'), findsOneWidget);
          expect(find.textContaining('d6 archived note'), findsOneWidget);
          expect(find.textContaining('d1 current note'), findsNothing);

          await selectDropdown(tester, 'Customer', 'Old Ravi');
          expect(find.textContaining('Archived on'), findsOneWidget);
          expect(find.text('archived note field'), findsOneWidget);

          // Clear filters resets everything
          await tapVis(tester, find.text('Clear filters'));
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.widget<TextField>(search).controller?.text, '');
          expect(find.text('Deliveries (6)'), findsOneWidget);
          expect(
            tester
                .widget<DropdownButtonFormField<String>>(
                  find.widgetWithText(
                    DropdownButtonFormField<String>,
                    'Customer status filter',
                  ),
                )
                .initialValue,
            'all',
          );
        }, () => mock);
      },
    );

    testWidgets(
      'date presets, server range queries, From>To validation and delivery/bill status filters',
      (tester) async {
        final state = buildState();
        final delivQueries = <Map<String, String>>[];
        final mock = makeMock(state, delivQueries: delivQueries);
        await http.runWithClient(() async {
          await pumpWidgetWithMock(tester, const CustomerPassbookPage(), mock);

          await tapVis(tester, find.byKey(const ValueKey('passbookFilterToggle')));

          // Last month → only d3 (15th of last month) is in range
          await selectDropdown(tester, 'Date range', 'Last month');
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.text('Deliveries (1)'), findsOneWidget);
          expect(delivQueries.last['fromDate'], '$lastYm-01');
          expect(delivQueries.last['toDate'], startsWith('$lastYm-'));
          expect(find.textContaining('d3 lastmonth note'), findsOneWidget);
          expect(find.textContaining('d1 current note'), findsNothing);
          // Bills overlapping last month → only b2 (₹120)
          expect(statValue(tester, 5), '₹120');

          // All dates restores all
          await selectDropdown(tester, 'Date range', 'All dates');
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.text('Deliveries (6)'), findsOneWidget);

          // Last 7 days sends exact from/to bounds
          await selectDropdown(tester, 'Date range', 'Last 7 days');
          await tester.pump(const Duration(milliseconds: 500));
          expect(
            delivQueries.last['fromDate'],
            isoDay(now.subtract(const Duration(days: 6))),
          );
          expect(delivQueries.last['toDate'], isoDay(now));

          // Manual From=20 then To=10 → From>To error and no extra deliveries fetch
          await tester.tap(find.byKey(const ValueKey('passbookFromDate')));
          await tester.pump(const Duration(milliseconds: 500));
          await tester.tap(
            find
                .ancestor(
                  of: find.text('20').last,
                  matching: find.byType(InkResponse),
                )
                .first,
            warnIfMissed: false,
          );
          await tester.pump(const Duration(milliseconds: 200));
          await tester.tap(find.text('OK').last, warnIfMissed: false);
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 300));
          final countBeforeInvalid = delivQueries.length;
          await tester.tap(find.byKey(const ValueKey('passbookToDate')));
          await tester.pump(const Duration(milliseconds: 500));
          await tester.tap(
            find
                .ancestor(
                  of: find.text('10').last,
                  matching: find.byType(InkResponse),
                )
                .first,
            warnIfMissed: false,
          );
          await tester.pump(const Duration(milliseconds: 200));
          await tester.tap(find.text('OK').last, warnIfMissed: false);
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 300));
          expect(delivQueries.length, countBeforeInvalid);

          await tapVis(tester, find.text('Clear filters'));
          await tester.pump(const Duration(milliseconds: 500));

          await tapVis(tester, find.byKey(const ValueKey('passbookMoreSummary')));
          // Delivery status filter
          await selectDropdown(tester, 'Delivery status filter', 'Missed');
          expect(find.text('Deliveries (1)'), findsOneWidget);
          expect(
            statValue(tester, 0),
            '0',
          ); // delivered days under missed filter
          expect(statValue(tester, 1), '1'); // missed days
          await selectDropdown(
            tester,
            'Delivery status filter',
            'All delivery statuses',
          );

          // Bill status filter on Bills tab
          await tapVis(tester, find.text('Bills (3)'));
          await selectDropdown(tester, 'Bill status filter', 'Draft');
          expect(find.text('Bills (1)'), findsOneWidget);
          expect(
            statValue(tester, 5),
            '₹100',
          ); // only draft bill b3 billed total
          expect(
            find.byKey(ValueKey('passbookBill_mbill_mcl-2_$curYm')),
            findsOneWidget,
          );
          expect(
            find.byKey(ValueKey('passbookBill_mbill_mcl-1_$curYm')),
            findsNothing,
          );
        }, () => mock);
      },
    );

    testWidgets(
      'profile card shows all master fields; Edit client PUTs and Record delivery posts prefilled customer',
      (tester) async {
        final state = buildState();
        final putBodies = <Map<String, dynamic>>[];
        final delPosts = <Map<String, dynamic>>[];
        final mock = makeMock(
          state,
          clientPutBodies: putBodies,
          deliveryPosts: delPosts,
        );
        await http.runWithClient(() async {
          await pumpWidgetWithMock(tester, const CustomerPassbookPage(), mock);

          await selectDropdown(tester, 'Customer', 'Tushar Chaudhari');
          expect(find.textContaining('7822841698'), findsOneWidget);
          expect(find.textContaining('Niphad village'), findsOneWidget);
          expect(find.textContaining('Morning'), findsOneWidget);
          expect(find.textContaining('Cow'), findsOneWidget);
          expect(find.textContaining('1 L'), findsWidgets);
          expect(find.textContaining('₹60/L'), findsOneWidget);
          expect(find.text('morning customer'), findsOneWidget);
          expect(find.textContaining('This month ($curYm):'), findsOneWidget);
          expect(find.textContaining('Added on'), findsOneWidget);

          // Edit client → PUT
          await tapVis(
            tester,
            find.widgetWithText(OutlinedButton, 'Edit client'),
          );
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Edit Tushar Chaudhari'), findsOneWidget);
          await tester.enterText(
            find.widgetWithText(TextField, 'Rate ₹/L *'),
            '70',
          );
          await tester.tap(find.widgetWithText(ElevatedButton, 'Save Changes'));
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 400));
          expect(putBodies, hasLength(1));
          expect(putBodies.first['ratePerLiter'], 70);
          expect(find.textContaining('₹70/L'), findsOneWidget);

          // Record delivery shortcut → prefilled customer
          await tapVis(
            tester,
            find.widgetWithText(ElevatedButton, 'Record delivery'),
          );
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Record Delivery Entry'), findsOneWidget);
          await tester.enterText(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.widgetWithText(TextField, 'Note'),
            ),
            'passbook quick entry',
          );
          await tester.tap(find.widgetWithText(ElevatedButton, 'Save Entry'));
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 500));
          expect(delPosts, hasLength(1));
          expect(delPosts.first['clientId'], 'mcl-1');
          expect(delPosts.first['status'], 'delivered');
          expect(delPosts.first['quantityLiters'], 1);
          expect(delPosts.first['note'], 'passbook quick entry');
          expect(find.textContaining('passbook quick entry'), findsWidgets);
        }, () => mock);
      },
    );

    testWidgets(
      'Bills tab detail shows summary/lineItems/payments; Send bill → sent and Record payment updates paid',
      (tester) async {
        final state = buildState();
        // Make b1 start as draft so Send bill changes draft → sent
        final bills = (state['bills'] as List).cast<Map<String, dynamic>>();
        bills.first['status'] = 'draft';
        final paymentBodies = <Map<String, dynamic>>[];
        final mock = makeMock(state, paymentPosts: paymentBodies);
        await http.runWithClient(() async {
          await pumpWidgetWithMock(tester, const CustomerPassbookPage(), mock);

          await tapVis(tester, find.text('Bills (3)'));
          final b1Key = ValueKey('passbookBill_mbill_mcl-1_$curYm');
          await tapVis(tester, find.byKey(b1Key));
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.text('Bill MB-CUR-0001'), findsOneWidget);
          expect(find.text('Line items (1)'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('billLineItem_0')),
              matching: find.text('1 L'),
            ),
            findsOneWidget,
          );
          expect(find.textContaining('upi part'), findsOneWidget);

          // Send bill → sheet refreshes in place; close sheet to verify card status
          await tapVis(
            tester,
            find.widgetWithText(OutlinedButton, 'Send bill'),
          );
          // pump past the guarded WhatsApp launch (5 s timeout) so onChanged fires
          await tester.pump(const Duration(seconds: 6));
          expect(find.text('Bill MB-CUR-0001'), findsOneWidget);
          await tapVis(tester, find.widgetWithIcon(IconButton, Icons.close_rounded).last);
          await tester.pump(const Duration(milliseconds: 500));
          expect(
            find.descendant(of: find.byKey(b1Key), matching: find.text('sent')),
            findsOneWidget,
          );

          // Reopen detail → Record payment (sheet button is ElevatedButton)
          await tapVis(tester, find.byKey(b1Key));
          await tester.pump(const Duration(milliseconds: 500));
          await tapVis(
            tester,
            find.widgetWithText(ElevatedButton, 'Record payment'),
          );
          await tester.pump(const Duration(milliseconds: 400));
          await tester.enterText(
            find.widgetWithText(TextField, 'Amount ₹ *'),
            '40',
          );
          await selectDropdown(tester, 'Method', 'UPI');
          await tester.enterText(
            find.descendant(
              of: find.widgetWithText(
                AlertDialog,
                'Record Payment — mbill_mcl-1_$curYm',
              ),
              matching: find.widgetWithText(TextField, 'Note'),
            ),
            'part pay 2',
          );
          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog).last,
              matching: find.widgetWithText(ElevatedButton, 'Record payment'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 600));
          // Close bottom sheet to inspect the refreshed bill card
          if (find.text('Bill MB-CUR-0001').evaluate().isNotEmpty) {
            await tapVis(tester, find.widgetWithIcon(IconButton, Icons.close_rounded).last);
            await tester.pump(const Duration(milliseconds: 500));
          }

          expect(paymentBodies, hasLength(1));
          expect(paymentBodies.first, {
            'amount': 40,
            'method': 'upi',
            'note': 'part pay 2',
          });
          // Paid becomes 20+40 = 60 → Paid ₹60 appears on bill card
          expect(
            find.descendant(
              of: find.byKey(b1Key),
              matching: find.textContaining('Paid ₹60'),
            ),
            findsOneWidget,
          );
        }, () => mock);
      },
    );

    testWidgets(
      'Payments tab server total + itemized + fallback; Punch calendar scope prompt, month data, day detail',
      (tester) async {
        final state = buildState();
        final calMonths = <String>[];
        final mock = makeMock(state, calMonths: calMonths);
        await http.runWithClient(() async {
          await pumpWidgetWithMock(tester, const CustomerPassbookPage(), mock);

          // Payments tab
          await tapVis(tester, find.text('Payments (1)'));
          expect(
            find.text('Total paid on filtered bills: ₹140'),
            findsOneWidget,
          );
          expect(find.textContaining('upi part'), findsOneWidget);
          expect(find.textContaining('UPI'), findsWidgets);
          expect(
            find.text('Bill total paid (no itemized rows)'),
            findsOneWidget,
          ); // b2 has paid 120, no payments list

          // Punch calendar before choosing a single customer → prompt, no API call
          await tapVis(tester, find.text('Punch calendar'));
          expect(
            find.text(
              'Select one customer above to view their monthly punch calendar.',
            ),
            findsOneWidget,
          );
          expect(calMonths, isEmpty);

          // Select customer → calendar loads month & summary
          await selectDropdown(tester, 'Customer', 'Tushar Chaudhari');
          await tester.pump(const Duration(milliseconds: 600));
          expect(calMonths, isNotEmpty);
          expect(calMonths.first, curYm);
          expect(find.text('1 delivered'), findsOneWidget);
          expect(find.text('1 missed'), findsOneWidget);
          expect(find.text('28 unmarked'), findsOneWidget);
          expect(
            find.byKey(ValueKey('passbookCalDay_$curYm-10')),
            findsOneWidget,
          );

          // Tap day → detail sheet
          await tapVis(
            tester,
            find.byKey(ValueKey('passbookCalDay_$curYm-10')),
          );
          expect(find.text('Status: delivered'), findsOneWidget);
          expect(find.text('Litres: 1.5 L'), findsOneWidget);
          expect(find.text('Note: cal day note'), findsOneWidget);
          await tapVis(tester, find.widgetWithText(TextButton, 'Close'));

          // Month nav → next month requested
          await tapVis(tester, find.byIcon(Icons.chevron_right_rounded).last);
          await tester.pump(const Duration(milliseconds: 400));
          expect(calMonths.length, greaterThanOrEqualTo(2));
          expect(calMonths.last, isNot(equals(calMonths.first)));
        }, () => mock);
      },
    );

    testWidgets(
      'Export PDF saves real PDF bytes through native dialog and handles cancel toast without upload',
      (tester) async {
        final state = buildState();
        final tmpDir = Directory.systemTemp.createTempSync(
          'passbook_pdf_test_',
        );
        addTearDown(() {
          if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
        });
        var returnCancel = false;
        var saveFileCalls = 0;
        List<int>? capturedPdfBytes;
        String? savedSourcePath;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tmpDir.path,
        );
        messenger.setMockMethodCallHandler(
          const MethodChannel('flutter_file_dialog'),
          (call) async {
            if (call.method == 'saveFile') {
              saveFileCalls++;
              savedSourcePath =
                  (call.arguments as Map)['sourceFilePath'] as String?;
              final f = File(savedSourcePath!);
              if (f.existsSync()) capturedPdfBytes = f.readAsBytesSync();
              if (returnCancel) return null;
              return 'content://downloads/${call.arguments['fileName'] ?? 'passbook.pdf'}';
            }
            return null;
          },
        );
        addTearDown(() {
          messenger.setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            null,
          );
          messenger.setMockMethodCallHandler(
            const MethodChannel('flutter_file_dialog'),
            null,
          );
        });

        final pathsCalled = <String>[];
        final mock = makeMock(state, httpLog: pathsCalled);

        SharedPreferences.setMockInitialValues({
          'agrovercity_access_token': fakeAccess,
        });
        tester.view.physicalSize = const Size(1100, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await http.runWithClient(() async {
          await tester.pumpWidget(
            const MaterialApp(home: CustomerPassbookPage()),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));

          await tester.runAsync(() async {
            final btn = find.widgetWithText(OutlinedButton, 'Export PDF');
            await tester.ensureVisible(btn);
            await tester.tap(btn);
            await tester.pump();
            await Future<void>.delayed(const Duration(milliseconds: 500));
            await tester.pump();
          });
          await tester.pumpAndSettle();

          expect(savedSourcePath, isNotNull);
          expect(savedSourcePath!.endsWith('.pdf'), isTrue);
          expect(
            savedSourcePath!.contains('customer-passbook-all-customers'),
            isTrue,
          );
          expect(capturedPdfBytes, isNotNull);
          expect(utf8.decode(capturedPdfBytes!.take(8).toList()), '%PDF-1.4');
          expect(
            capturedPdfBytes!.every((b) => b < 128),
            isTrue,
            reason: 'PDF content must be pure ASCII',
          );
          expect(pathsCalled.any((p) => p.contains('/uploads')), isFalse);
          expect(
            find.textContaining('Passbook PDF saved to content://downloads'),
            findsWidgets,
          );

          // Cancel path — clear the first SnackBar first (its timer runs on real clock inside runAsync).
          ScaffoldMessenger.of(
            tester.element(find.byType(CustomerPassbookPage)),
          ).hideCurrentSnackBar();
          await tester.pumpAndSettle();
          returnCancel = true;
          await tester.runAsync(() async {
            final btn = find.widgetWithText(OutlinedButton, 'Export PDF');
            await tester.ensureVisible(btn);
            await tester.tap(btn);
            await tester.pump();
            await Future<void>.delayed(const Duration(milliseconds: 500));
            await tester.pump();
          });
          await tester.pumpAndSettle();
          expect(saveFileCalls, 2);
          expect(
            find.text('Export cancelled — no PDF was saved.'),
            findsWidgets,
          );
        }, () => mock);
      },
    );
  });

  group('PassbookPdf unit (pure Dart)', () {
    test('builds pure-ASCII multi-page PDF with Rs. amounts and escaping-safe text; poppler validates', () {
      final deliveryRows = [
        for (var i = 0; i < 60; i++)
          [
            '12/10/2026',
            'Customer (QA) $i',
            'delivered',
            '1.5',
            '60',
            '90',
            'note (with) parens $i ₹ ·',
          ],
      ];
      final billRows = [
        for (var i = 0; i < 20; i++)
          ['MB-202612-$i', '2026-12', '90', '20', '70', 'sent', 'n$i'],
      ];
      final bytes = PassbookPdf.buildDocument(
        title: 'Customer Passbook',
        headerLines: const ['Customer: QA (Test) — ₹50', 'Range: All dates'],
        sections: [
          PdfTableSection(
            title: 'Deliveries (60)',
            headers: const [
              'Date',
              'Customer',
              'Status',
              'Qty (L)',
              'Rate (Rs.)',
              'Amt (Rs.)',
              'Note',
            ],
            widths: const [62, 103, 56, 52, 66, 72, 120],
            rightAlign: const [false, false, false, true, true, true, false],
            rows: deliveryRows,
            footerRow: const ['', 'Total', '60 days', '90', '', '5400', ''],
          ),
          PdfTableSection(
            title: 'Bills (20)',
            headers: const [
              'Bill',
              'Month',
              'Total (Rs.)',
              'Paid (Rs.)',
              'Bal (Rs.)',
              'Status',
              'Note',
            ],
            widths: const [120, 56, 72, 68, 73, 50, 92],
            rightAlign: const [false, false, true, true, true, false, false],
            rows: billRows,
            footerRow: const ['Total', '20', '1800', '400', '1400', '', ''],
          ),
        ],
      );
      expect(utf8.decode(bytes.take(8).toList()), '%PDF-1.4');
      expect(bytes.every((b) => b < 128), isTrue);

      final hasPoppler =
          Process.runSync('which', ['pdfinfo']).exitCode == 0 &&
          Process.runSync('which', ['pdftotext']).exitCode == 0;
      if (hasPoppler) {
        final dir = Directory.systemTemp.createTempSync(
          'passbook_pdf_poppler_',
        );
        try {
          final file = File('${dir.path}/test.pdf');
          file.writeAsBytesSync(bytes);
          final info = Process.runSync('pdfinfo', [file.path]);
          expect(info.exitCode, 0, reason: info.stderr.toString());
          final pagesMatch = RegExp(r'Pages:\s+(\d+)')
              .firstMatch(info.stdout.toString());
          expect(pagesMatch, isNotNull);
          expect(int.parse(pagesMatch!.group(1)!), greaterThanOrEqualTo(2));
          final txt = Process.runSync('pdftotext', [file.path, '-']);
          expect(txt.exitCode, 0, reason: txt.stderr.toString());
          final out = txt.stdout.toString();
          expect(out, contains('Customer Passbook'));
          expect(out, contains('Rs.'));
          expect(out.contains('₹'), isFalse);
        } finally {
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        }
      }
    });
  });
}
