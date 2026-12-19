import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/woman_hub/enterprise_income_page.dart';
import 'package:agrovercity_mobile/screens/woman_hub/woman_hub_dashboard_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';
import 'package:agrovercity_mobile/utils/ledger_pdf.dart';
import 'package:agrovercity_mobile/utils/saka_calendar.dart';

/// 2026-12-19 Woman Hub round (user decisions):
/// 1. Home Enterprise profit graph has its own From/To filter — the server
///    graph endpoint ignores from/to (probed live), so the page slices the
///    loaded monthly buckets client-side.
/// 2. Export Ledger produces a PDF — generated in-app by lib/utils/ledger_pdf.dart
///    (the server export endpoint is CSV-only and no PDF endpoint exists).
/// 3. The dashboard Indian-calendar card opens IndianCalendarPage: today's
///    full details + the full Śaka year (lib/utils/saka_calendar.dart).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  Future<void> seedSession() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
        refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig');
    await StorageService.saveUser(UserModel(
      id: 'w1',
      name: 'Sunita',
      phone: '9876543210',
      activeProfile: 'womenShg',
      linkedProfiles: const ['womenShg'],
    ));
  }

  group('LedgerPdf', () {
    test('builds a valid PDF with the ledger table and totals', () {
      final bytes = LedgerPdf.build(
        rows: [
          {
            'product': 'Pickle',
            'month': '2026-12',
            'revenuePaisa': 50000,
            'costPaisa': 20000,
            'expensesPaisa': 5000,
            'profitPaisa': 25000,
          }
        ],
        revenueTotalPaisa: 50000,
        costTotalPaisa: 20000,
        expenseTotalPaisa: 5000,
        totalProfitPaisa: 25000,
        from: '2026-12-01',
        to: '2026-12-31',
        generatedAt: DateTime(2026, 12, 19),
      );
      final s = latin1.decode(bytes, allowInvalid: true);
      expect(s.startsWith('%PDF-1.4'), isTrue);
      expect(s.contains('Home Enterprise Ledger'), isTrue);
      expect(s.contains('From 2026-12-01  To 2026-12-31'), isTrue);
      expect(s.contains('Pickle'), isTrue);
      expect(s.contains('TOTAL'), isTrue);
      expect(s.trimRight().endsWith('%%EOF'), isTrue);
    });

    test('paginates long ledgers across pages', () {
      final rows = List<Map<String, dynamic>>.generate(
          60,
          (i) => {
                'product': 'Line $i',
                'month': '2026-11',
                'revenuePaisa': 100,
                'costPaisa': 50,
                'expensesPaisa': 10,
                'profitPaisa': 40,
              });
      final s = latin1.decode(LedgerPdf.build(
        rows: rows,
        revenueTotalPaisa: 6000,
        costTotalPaisa: 3000,
        expenseTotalPaisa: 600,
        totalProfitPaisa: 2400,
        generatedAt: DateTime(2026, 12, 19),
      ));
      expect(s.contains('/Count 2'), isTrue);
    });
  });

  group('SakaCalendar', () {
    test('month lookup and month lengths follow the civil-calendar rule', () {
      expect(SakaCalendar.monthIndex('Margashirsha'), 8);
      expect(SakaCalendar.monthIndex('kartik'), 7);
      expect(SakaCalendar.monthLength(8, 1948), 30); // Margashirsha (months 7-12: 30)
      expect(SakaCalendar.monthLength(1, 1948), 31); // Vaisakha (months 2-6: 31)
      expect(SakaCalendar.monthLength(6, 1948), 30); // Ashwin
      expect(SakaCalendar.monthLength(0, 1948), 30); // Chaitra, 2026 not leap
      expect(SakaCalendar.monthLength(0, 1946), 31); // Chaitra, 2024 leap
    });

    test('dateFor anchors the server date to the device date', () {
      const sakaYear = 1948;
      final anchor = DateTime(2026, 12, 19);
      DateTime d(int m, int day) => SakaCalendar.dateFor(m, day, sakaYear,
          anchorToday: anchor, anchorMonthIdx: 8, anchorDay: 28);
      expect(d(8, 28), DateTime(2026, 12, 19)); // today
      expect(d(8, 1), DateTime(2026, 11, 22)); // Margashirsha 1
      expect(d(9, 1), DateTime(2026, 12, 22)); // Pausha 1 (Margashirsha 30 days)
      expect(d(0, 1), DateTime(2026, 3, 22)); // Chaitra 1 (30-day back-count)
    });

    test('monthGrid pads leading blanks to the weekday', () {
      final cells = SakaCalendar.monthGrid(8, 1948,
          anchorToday: DateTime(2026, 12, 19), anchorMonthIdx: 8, anchorDay: 28);
      final leading = cells.takeWhile((c) => c == null).length;
      expect(leading, DateTime(2026, 11, 22).weekday % 7); // Sunday-first grid
      expect(cells.where((c) => c != null).length, 30);
    });
  });

  group('EnterpriseIncomePage', () {
    MockClient enterpriseMock({List<String>? log}) => MockClient((request) async {
          log?.add('${request.method} ${request.url.path}');
          final path = request.url.path;
          if (path == '/v1/women/home-enterprise') {
            return jsonRes({
              'lines': [
                {'id': 'l1', 'product': 'Pickle', 'monthlyProfitPaisa': 30000}
              ],
              'totalMonthlyProfitPaisa': 30000,
            });
          }
          if (path == '/v1/women/home-enterprise/ledger') {
            return jsonRes({
              'lines': [
                {
                  'product': 'Pickle',
                  'month': '2026-12',
                  'revenuePaisa': 50000,
                  'costPaisa': 20000,
                  'expensesPaisa': 5000,
                  'profitPaisa': 25000,
                }
              ],
              'revenueTotalPaisa': 50000,
              'costTotalPaisa': 20000,
              'expenseTotalPaisa': 5000,
              'totalProfitPaisa': 25000,
            });
          }
          if (path == '/v1/women/home-enterprise/graph') {
            return jsonRes({
              'series': [
                for (var i = 7; i <= 12; i++)
                  {'month': '2026-${i.toString().padLeft(2, '0')}', 'totalProfitPaisa': i * 100}
              ]
            });
          }
          return jsonRes({'error': 'unexpected'}, 404);
        });

    testWidgets('graph From/To filter slices the bars client-side',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(900, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: EnterpriseIncomePage(lang: 'en')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        // all six bars initially
        for (final m in ['07', '08', '09', '10', '11', '12']) {
          expect(find.text(m), findsOneWidget);
        }
        // open the GRAPH From picker (ledger card also has From/To — take last)
        await tester.tap(find.widgetWithText(InputDecorator, 'From').last);
        await tester.pumpAndSettle();
        await tester.tap(find.descendant(
            of: find.byType(Dialog), matching: find.text('15')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'OK'));
        await tester.pumpAndSettle();
        // graph Apply is the second Apply button
        await tester.tap(find.widgetWithText(ElevatedButton, 'Apply').last);
        await tester.pump();
        // only December remains (from = 2026-12-15): month label + its value
        expect(find.text('12'), findsOneWidget);
        expect(find.text('11'), findsNothing);
        expect(find.text('₹12'), findsOneWidget);
        expect(find.text('₹11'), findsNothing);
      }, enterpriseMock);
    });

    testWidgets('Export Ledger generates a PDF without calling the CSV API',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(900, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final log = <String>[];
      String? savedSourcePath;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => '/tmp');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('flutter_file_dialog'), (call) async {
        if (call.method == 'saveFile') {
          savedSourcePath = (call.arguments as Map)['sourceFilePath'] as String?;
        }
        return 'content://downloads/ledger.pdf';
      });
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('flutter_file_dialog'), null);
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: EnterpriseIncomePage(lang: 'en')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(find.widgetWithText(OutlinedButton, 'Export Ledger (PDF)'));
          await tester.pump();
          await Future<void>.delayed(const Duration(milliseconds: 250));
          await tester.pump();
        });
        expect(savedSourcePath, isNotNull);
        expect(savedSourcePath!.endsWith('.pdf'), isTrue);
        expect(find.text('Ledger PDF downloaded to your phone.'), findsOneWidget);
        expect(log.where((l) => l.contains('/export')), isEmpty);
      }, () => enterpriseMock(log: log));
    });
  });

  group('Dashboard Indian calendar', () {
    MockClient dashboardMock() => MockClient((request) async {
          if (request.url.path == '/v1/women/dashboard') {
            return jsonRes({
              'garden': {'byStage': {}, 'recent': []},
              'businesses': {'count': 0, 'activeCount': 0},
              'enterprise': {'totalMonthlyProfitPaisa': 0, 'lineCount': 0},
              'customers': {},
              'reminders': [],
              'calendar': {
                'sakaYear': 1948,
                'month': 'Margashirsha',
                'day': 28,
                'label': 'Margashirsha 28, 1948 Śaka',
              },
            });
          }
          return jsonRes({'data': []});
        });

    testWidgets('tapping the calendar card opens full details + full year',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(900, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: WomanHubDashboardPage(lang: 'en')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        await tester.tap(find.text('Margashirsha 28, 1948 Śaka'));
        await tester.pumpAndSettle();
        // detail header + full year
        expect(find.text('Indian Calendar'), findsOneWidget);
        expect(find.text('TODAY'), findsOneWidget);
        expect(find.text('Full year — Śaka 1948'), findsOneWidget);
        expect(find.textContaining('Chaitra · Śaka 1948'), findsOneWidget);
        expect(find.textContaining('Margashirsha · Śaka 1948'), findsOneWidget);
        expect(find.text('This month'), findsOneWidget);
        // today is highlighted inside the Margashirsha grid
        expect(find.text('28'), findsWidgets);
        // tapping a day cell opens the dual-date sheet
        await tester.tap(find.text('1').first);
        await tester.pumpAndSettle();
        expect(find.textContaining('Chaitra, 1948 Śaka'), findsOneWidget);
      }, dashboardMock);
    });
  });
}
