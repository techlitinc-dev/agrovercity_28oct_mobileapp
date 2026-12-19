import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/woman_hub/enterprise_income_page.dart';
import 'package:agrovercity_mobile/screens/woman_hub/garden_planner_page.dart';
import 'package:agrovercity_mobile/screens/woman_hub/my_businesses_page.dart';
import 'package:agrovercity_mobile/screens/woman_hub/woman_hub_dashboard_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Woman Hub module (docs/03 — web /womenHub* parity, mainfeatures.md §3.7):
/// Dashboard, My Business & Management, Kitchen Garden Planner, Home
/// Enterprise Income — rendering + key interactions against mocked /v1/women/*.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// UTF-8-safe JSON response (plain http.Response latin1-encodes and throws
  /// on non-ASCII like the Śaka calendar label).
  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  Future<void> seedSession() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');
    await StorageService.saveUser(UserModel(
      id: 'w1',
      name: 'Sunita',
      phone: '9876543210',
      activeProfile: 'womenShg',
      linkedProfiles: const ['womenShg'],
    ));
  }

  Future<void> pumpPage(WidgetTester tester, Widget page, MockClient client,
      [Future<void> Function()? body]) async {
    await seedSession();
    await tester.binding.setSurfaceSize(const Size(900, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await http.runWithClient(
      () async {
        await tester.pumpWidget(MaterialApp(home: page));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        if (body != null) await body();
      },
      () => client,
    );
  }

  group('Woman Hub Dashboard', () {
    MockClient dashboardMock() => MockClient((request) async {
          if (request.url.path == '/v1/women/dashboard') {
            return jsonRes({
              'garden': {
                'byStage': {'sowing': 2, 'harvest': 1},
                'recent': [
                  {'name': 'Spinach', 'season': 'winter', 'stage': 'sowing'}
                ],
              },
              'businesses': {'count': 3, 'activeCount': 2},
              'enterprise': {'totalMonthlyProfitPaisa': 450000, 'lineCount': 2},
              'customers': {
                'count': 5,
                'totalSalesPaisa': 120000,
                'totalCostPaisa': 70000,
                'totalProfitPaisa': 50000,
                'totalCashReceivedPaisa': 90000,
                'totalRemainingPaisa': 30000,
              },
              'reminders': [
                {'cropName': 'Methi', 'type': 'water', 'dueDate': '2026-12-09', 'daysLeft': 2}
              ],
              'calendar': {'label': 'Margashirsha 16, 1948 Śaka'},
            });
          }
          return jsonRes({'data': []});
        });

    testWidgets('renders calendar, stage chips, cards, khata and reminders',
        (tester) async {
      await pumpPage(tester, const WomanHubDashboardPage(lang: 'en'),
          dashboardMock(), () async {
        expect(find.text('Margashirsha 16, 1948 Śaka'), findsOneWidget);
        expect(find.text('Sowing · 2'), findsOneWidget);
        expect(find.text('Harvest · 1'), findsOneWidget);
        expect(find.text('Sprout · 0'), findsOneWidget);
        expect(find.textContaining('Spinach'), findsOneWidget);
        expect(find.text('TOTAL BUSINESS'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.text('ENTERPRISE PROFIT TOTAL'), findsOneWidget);
        expect(find.text('₹4500'), findsOneWidget);
        // Customer khata tiles (paise ÷ 100).
        expect(find.text('TOTAL REVENUE'), findsOneWidget);
        expect(find.text('₹1200'), findsOneWidget);
        expect(find.text('TOTAL PROFIT'), findsOneWidget);
        expect(find.text('₹500'), findsOneWidget);
        expect(find.text('CASH RECEIVED'), findsOneWidget);
        expect(find.text('REMAINING PAYMENT'), findsOneWidget);
        expect(find.text('₹300'), findsOneWidget);
        // Reminders.
        expect(find.textContaining('Methi'), findsOneWidget);
        expect(find.text('2d left'), findsOneWidget);
      });
    });

    testWidgets('empty dashboard shows zero states', (tester) async {
      await pumpPage(
        tester,
        const WomanHubDashboardPage(lang: 'en'),
        MockClient((request) async => jsonRes({
              'garden': {'byStage': {}, 'recent': []},
              'businesses': {'count': 0, 'activeCount': 0},
              'enterprise': {'totalMonthlyProfitPaisa': 0, 'lineCount': 0},
              'customers': {'count': 0},
              'reminders': [],
              'calendar': {'label': 'Margashirsha 16, 1948 Śaka'},
            })),
        () async {
          expect(find.text('Sowing · 0'), findsOneWidget);
          expect(
              find.text(
                  'No crops yet — start with the garden planner.'),
              findsOneWidget);
          expect(find.text('No reminders due in the next 7 days.'),
              findsOneWidget);
        },
      );
    });
  });

  group('My Business & Management', () {
    const activeBiz = {
      'id': 'b1',
      'name': 'Sunita Tiffin Service',
      'category': 'tiffin/dabba service',
      'status': 'active',
      'serviceArea': 'Dindori',
    };
    const pausedBiz = {
      'id': 'b2',
      'name': 'Pickle Papad Corner',
      'category': 'pickle-papad',
      'status': 'paused',
    };

    MockClient businessesMock(List<String> log,
            {List<Map<String, dynamic>>? rows}) =>
        MockClient((request) async {
          final path = request.url.path;
          log.add('${request.method} $path');
          if (path == '/v1/women/businesses' && request.method == 'GET') {
            return jsonRes({'data': rows ?? [activeBiz, pausedBiz]});
          }
          if (path == '/v1/women/businesses/b1/pause' ||
              path == '/v1/women/businesses/b2/resume') {
            return jsonRes({'ok': true});
          }
          return jsonRes({'data': []});
        });

    testWidgets('lists businesses with status chips; Pause posts live',
        (tester) async {
      final log = <String>[];
      await pumpPage(
        tester,
        const MyBusinessesPage(lang: 'en'),
        businessesMock(log),
        () async {
          expect(find.text('Sunita Tiffin Service'), findsOneWidget);
          expect(find.text('Pickle Papad Corner'), findsOneWidget);
          expect(find.text('Active'), findsOneWidget);
          expect(find.text('Paused'), findsOneWidget);
          expect(find.text('Pause'), findsOneWidget);
          expect(find.text('Resume'), findsOneWidget);

          await tester.ensureVisible(find.text('Pause'));
          await tester.tap(find.text('Pause'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(log, contains('POST /v1/women/businesses/b1/pause'));
          expect(find.text('Business paused.'), findsOneWidget);
          await tester.pump(const Duration(seconds: 5));
        },
      );
    });

    testWidgets('empty list shows the add-business hint', (tester) async {
      await pumpPage(
        tester,
        const MyBusinessesPage(lang: 'en'),
        businessesMock([], rows: const []),
        () async {
          expect(find.text('No businesses yet'), findsOneWidget);
          expect(find.text('Add Business'), findsWidgets);
        },
      );
    });
  });

  group('Kitchen Garden Planner', () {
    const crop = {
      'id': 'c1',
      'name': 'Spinach',
      'stage': 'sowing',
      'season': 'winter',
      'sownOn': '2026-12-01',
      'reminders': [
        {'id': 'r1', 'type': 'water', 'dueDate': '2026-12-09'},
        {'id': 'r2', 'type': 'fertilizer', 'dueDate': '2026-12-05', 'doneAt': '2026-12-05'},
      ],
      'yields': [],
    };

    MockClient gardenMock(List<String> log,
            {Map<String, dynamic>? postBody, List<Map<String, dynamic>>? items}) =>
        MockClient((request) async {
          final path = request.url.path;
          log.add('${request.method} $path');
          if (path == '/v1/women/garden-crops' && request.method == 'GET') {
            return jsonRes({
              'items': items ?? [crop],
              'calendar': {'label': 'Margashirsha 16, 1948 Śaka'},
            });
          }
          if (path == '/v1/women/garden-templates') {
            return jsonRes({'data': []});
          }
          if (path == '/v1/women/garden-crops/c1/stage') {
            postBody?.addAll(
                jsonDecode(request.body) as Map<String, dynamic>);
            return jsonRes({'ok': true});
          }
          if (path == '/v1/women/garden-crops/c1/reminders/r1/done') {
            return jsonRes({'ok': true});
          }
          return jsonRes({'data': []});
        });

    testWidgets('renders crop card with stages + pending reminder; Advance Stage posts; calendar removed',
        (tester) async {
      final log = <String>[];
      final stageBody = <String, dynamic>{};
      await pumpPage(
        tester,
        const GardenPlannerPage(lang: 'en'),
        gardenMock(log, postBody: stageBody),
        () async {
          expect(find.text('Spinach'), findsOneWidget);
          // 2026-12-19 (user decision): the Śaka calendar banner was removed
          // from the kitchen garden page even though the API still sends it.
          expect(find.textContaining('Margashirsha 16, 1948 Śaka'),
              findsNothing);
          expect(find.textContaining('Indian calendar'), findsNothing);
          // Pending reminder visible, done one hidden.
          expect(find.text('water · due 2026-12-09'), findsOneWidget);
          expect(find.text('fertilizer · due 2026-12-05'), findsNothing);
          expect(find.text('Mark done'), findsOneWidget);

          await tester.ensureVisible(find.text('Advance Stage'));
          await tester.tap(find.text('Advance Stage'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(log, contains('POST /v1/women/garden-crops/c1/stage'));
          expect(stageBody['stage'], 'sprout');
          await tester.pump(const Duration(seconds: 5));

          // Mark done completes the reminder.
          await tester.ensureVisible(find.text('Mark done'));
          await tester.tap(find.text('Mark done'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(log, contains('POST /v1/women/garden-crops/c1/reminders/r1/done'));
          await tester.pump(const Duration(seconds: 5));
        },
      );
    });

    testWidgets('empty garden shows the empty state', (tester) async {
      await pumpPage(
        tester,
        const GardenPlannerPage(lang: 'en'),
        gardenMock([], items: const []),
        () async {
          expect(find.text('No crops yet'), findsOneWidget);
          expect(find.text('Add Crop'), findsWidgets);
        },
      );
    });
  });

  group('Home Enterprise Income', () {
    MockClient enterpriseMock() => MockClient((request) async {
          final path = request.url.path;
          if (path == '/v1/women/home-enterprise') {
            return jsonRes({
              'lines': [
                {
                  'id': 'l1',
                  'product': 'Pickle',
                  'quantity': '20 jars',
                  'pricePaisa': 15000,
                  'monthlyProfitPaisa': 300000,
                  'expenses': [
                    {'id': 'e1', 'note': 'jars & labels', 'amountPaisa': 20000}
                  ],
                }
              ],
              'totalMonthlyProfitPaisa': 300000,
            });
          }
          if (path == '/v1/women/home-enterprise/ledger') {
            return jsonRes({
              'revenueTotalPaisa': 500000,
              'costTotalPaisa': 180000,
              'expenseTotalPaisa': 20000,
              'totalProfitPaisa': 300000,
              'rows': [
                {'product': 'Pickle', 'month': '2026-12', 'revenuePaisa': 500000}
              ],
            });
          }
          if (path == '/v1/women/home-enterprise/graph') {
            return jsonRes({
              'series': [
                {'month': '2026-11', 'totalProfitPaisa': 250000},
                {'month': '2026-12', 'totalProfitPaisa': 300000},
              ],
            });
          }
          return jsonRes({'data': []});
        });

    testWidgets('renders totals, product line, ledger tiles and profit graph',
        (tester) async {
      await pumpPage(tester, const EnterpriseIncomePage(lang: 'en'),
          enterpriseMock(), () async {
        expect(find.text('TOTAL MONTHLY PROFIT'), findsOneWidget);
        expect(find.text('₹3000'), findsWidgets);
        expect(find.text('Pickle'), findsWidgets);
        expect(find.textContaining('20 jars'), findsOneWidget);
        expect(find.textContaining('jars & labels'), findsOneWidget);
        // Ledger tiles.
        expect(find.text('Ledger'), findsOneWidget);
        expect(find.text('REVENUE'), findsOneWidget);
        expect(find.text('₹5000'), findsOneWidget);
        expect(find.text('COST'), findsOneWidget);
        expect(find.text('₹1800'), findsOneWidget);
        expect(find.text('EXPENSES'), findsOneWidget);
        expect(find.text('₹200'), findsOneWidget);
        expect(find.text('TOTAL PROFIT'), findsOneWidget);
        // Graph.
        expect(find.text('Profit graph (last 6 months)'), findsOneWidget);
        expect(find.text('11'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);
        expect(find.text('₹2500'), findsOneWidget);
      });
    });

    testWidgets('empty enterprise shows the empty state', (tester) async {
      await pumpPage(
        tester,
        const EnterpriseIncomePage(lang: 'en'),
        MockClient((request) async => jsonRes(
            request.url.path == '/v1/women/home-enterprise/graph'
                ? {'series': []}
                : {'lines': [], 'totalMonthlyProfitPaisa': 0})),
        () async {
          expect(find.text('No product lines yet'), findsOneWidget);
          expect(find.text('Add Product Line'), findsWidgets);
        },
      );
    });
  });
}
