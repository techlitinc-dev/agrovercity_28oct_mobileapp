import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/ecosystem/profit_loss_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Profit & Loss (docs/01 §2.3) contract after the 2026-12-18 persona-aware
/// rebuild:
/// 1. Add Expense form fields follow the ACTIVE persona — farmer: crop
///    dropdown fed by the farmer's real My Crops (no hardcoded
///    Soybean/Wheat/Onion fallback) + diary-entry submit; transporter: trip
///    dropdown from their bookings + trip-expense submit; women hub:
///    enterprise product-line dropdown + enterprise-expense submit.
/// 2. Personas without a backend expense endpoint get a clear
///    "not available for this persona yet" state.
/// 3. Break-even computes LOCALLY (price = cost ÷ yield, yield = cost ÷
///    price, margin) with no server round trip.
/// 4. Farmer summary cards read the diary analytics totals (the /v1/pnl
///    store is disconnected upstream — docs/gapmodule0.md).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const myCrops = [
    {'id': 'u1_Tomato_Rabi', 'crop': 'Tomato', 'season': 'Rabi'},
    {'id': 'u1_Cotton_Kharif', 'crop': 'Cotton', 'season': 'Kharif'},
  ];
  const bookings = [
    {'id': 'bk1', 'pickup': 'Nashik', 'drop': 'Pune', 'pickupDate': '2026-12-20'},
  ];
  const enterpriseLines = [
    {'id': 'ln1', 'product': 'Pickle'},
  ];
  const diaryAnalytics = {
    'totals': {
      'income': 45000.0,
      'expense': 2500.0,
      'net': 42500.0,
      'entryCount': 3,
    },
    'byCrop': [
      {'cropName': 'Onion', 'income': 45000.0, 'expense': 2500.0, 'net': 42500.0},
    ],
  };

  Future<void> seedSession(String persona) async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken:
            'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
        refreshToken:
            'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig');
    await StorageService.saveUser(UserModel(
      id: 'u1',
      name: 'Tester',
      phone: '9876543210',
      activeProfile: persona,
      linkedProfiles: [persona],
    ));
  }

  MockClient apiMock({void Function(String path, Map<String, dynamic> body)? onPost}) {
    return MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'POST') {
        onPost?.call(path,
            request.body.isEmpty ? {} : jsonDecode(request.body) as Map<String, dynamic>);
        if (path == '/v1/diary/entries') {
          return http.Response(
              jsonEncode({'entry': {'id': 'e1', ...jsonDecode(request.body)}}), 201);
        }
        if (path.startsWith('/v1/transport/bookings/') && path.endsWith('/expenses')) {
          return http.Response('{"ok":true}', 201);
        }
        if (path.startsWith('/v1/women/home-enterprise/') && path.endsWith('/expenses')) {
          return http.Response('{"ok":true}', 201);
        }
        return http.Response('{"error":{"message":"unexpected POST $path"}}', 404);
      }
      if (path == '/v1/pnl/summary') {
        return http.Response(
            jsonEncode({'grossIncome': 0.0, 'productionCost': 0.0, 'netProfit': 0.0}), 200);
      }
      if (path == '/v1/farmer/crops') {
        return http.Response(
            jsonEncode({'data': myCrops, 'page': 1, 'pageSize': 50, 'total': 2}), 200);
      }
      if (path == '/v1/diary/analytics/summary') {
        return http.Response(jsonEncode(diaryAnalytics), 200);
      }
      if (path == '/v1/transport/bookings') {
        return http.Response(
            jsonEncode({'data': bookings, 'page': 1, 'pageSize': 20, 'total': 1}), 200);
      }
      if (path == '/v1/women/home-enterprise') {
        return http.Response(
            jsonEncode({'lines': enterpriseLines, 'totalMonthlyProfitPaisa': 0}), 200);
      }
      return http.Response('{"error":{"message":"unexpected GET $path"}}', 404);
    });
  }

  Future<void> runPage(
    WidgetTester tester,
    String persona,
    Future<void> Function() body, {
    MockClient? client,
  }) async {
    await seedSession(persona);
    await tester.binding.setSurfaceSize(const Size(500, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: ProfitLossPage(lang: 'en')));
      await tester.pump();
      await body();
    }, () => client ?? apiMock());
  }

  group('Break-even — local computation', () {
    testWidgets('price tile shows cost ÷ yield without any server call',
        (tester) async {
      await runPage(tester, 'farmer', () async {
        await tester.pumpAndSettle();
        expect(find.text('Break-even Calculator'), findsOneWidget);
        await tester.enterText(find.widgetWithText(TextField, 'Total Cost (₹)'), '60000');
        await tester.enterText(find.widgetWithText(TextField, 'Expected Yield (q)'), '20');
        await tester.pump();
        expect(find.text('₹3,000/q'), findsOneWidget);
      });
    });

    testWidgets('expected price adds margin and break-even yield tiles',
        (tester) async {
      await runPage(tester, 'farmer', () async {
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextField, 'Total Cost (₹)'), '60000');
        await tester.enterText(find.widgetWithText(TextField, 'Expected Yield (q)'), '20');
        await tester.enterText(find.widgetWithText(TextField, 'Expected Price (₹/q)'), '3500');
        await tester.pump();
        expect(find.text('₹3,000/q'), findsOneWidget);
        expect(find.text('17.1 q'), findsOneWidget);
        expect(find.text('+₹500/q'), findsOneWidget);
      });
    });

    testWidgets('no result block while inputs are empty or zero', (tester) async {
      await runPage(tester, 'farmer', () async {
        await tester.pumpAndSettle();
        expect(find.text('₹3,000/q'), findsNothing);
        await tester.enterText(find.widgetWithText(TextField, 'Total Cost (₹)'), '0');
        await tester.enterText(find.widgetWithText(TextField, 'Expected Yield (q)'), '20');
        await tester.pump();
        expect(find.text('₹0/q'), findsNothing);
      });
    });
  });

  group('Farmer persona', () {
    testWidgets('summary cards read the diary analytics totals', (tester) async {
      await runPage(tester, 'farmer', () async {
        await tester.pumpAndSettle();
        expect(find.text('₹45,000'), findsWidgets);
        expect(find.text('₹2,500'), findsWidgets);
        expect(find.text('₹42,500'), findsWidgets);
        expect(find.text('Crop-wise Economics'), findsOneWidget);
        expect(find.text('Onion'), findsOneWidget);
      });
    });

    testWidgets('crop dropdown lists the farmer\'s My Crops — no hardcoded fallback',
        (tester) async {
      await runPage(tester, 'farmer', () async {
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Crop Expense'));
        await tester.pumpAndSettle();
        // Open the crop dropdown.
        await tester.tap(find.byType(DropdownButtonFormField<String>).first);
        await tester.pumpAndSettle();
        expect(find.text('Tomato'), findsWidgets);
        expect(find.text('Cotton'), findsOneWidget);
        // The dead hardcoded fallback must be gone (docs/gapmodule0.md —
        // those ids 404 upstream with CROP_NOT_FOUND).
        expect(find.text('Soybean'), findsNothing);
        expect(find.text('Wheat'), findsNothing);
      });
    });

    testWidgets('submit posts a diary expense entry against the chosen crop',
        (tester) async {
      Map<String, dynamic>? posted;
      await runPage(tester, 'farmer', () async {
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Crop Expense'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String>).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tomato').last);
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextField, 'Amount (₹)'), '1500');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Expense'));
        await tester.pumpAndSettle();
      }, client: apiMock(onPost: (path, body) => posted = {'path': path, ...body}));
      expect(posted, isNotNull);
      expect(posted!['path'], '/v1/diary/entries');
      expect(posted!['type'], 'expense');
      expect(posted!['cropName'], 'Tomato');
      expect(posted!['category'], 'Fertilizers');
      expect(posted!['amount'], 1500);
      expect(posted!['date'], isNotNull);
    });

    testWidgets('with no crops the submit stays disabled with a guidance hint',
        (tester) async {
      final noCrops = MockClient((request) async {
        final path = request.url.path;
        if (path == '/v1/farmer/crops') {
          return http.Response(
              jsonEncode({'data': <dynamic>[], 'page': 1, 'pageSize': 50, 'total': 0}), 200);
        }
        if (path == '/v1/pnl/summary') {
          return http.Response(
              jsonEncode({'grossIncome': 0.0, 'productionCost': 0.0, 'netProfit': 0.0}), 200);
        }
        if (path == '/v1/diary/analytics/summary') {
          return http.Response(jsonEncode(diaryAnalytics), 200);
        }
        return http.Response('{"error":{"message":"unexpected ${request.method} $path"}}', 404);
      });
      await runPage(tester, 'farmer', () async {
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Crop Expense'));
        await tester.pumpAndSettle();
        expect(find.textContaining('add a crop in My Crops first'), findsOneWidget);
        final button = tester.widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Add Expense'));
        expect(button.onPressed, isNull);
      }, client: noCrops);
    });
  });

  group('Transporter persona', () {
    testWidgets('expense form lists the transporter\'s trips and posts a trip expense',
        (tester) async {
      Map<String, dynamic>? posted;
      await runPage(tester, 'transporter', () async {
        await tester.pumpAndSettle();
        expect(find.widgetWithText(ElevatedButton, 'Add Trip Expense'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Trip Expense'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String>).first);
        await tester.pumpAndSettle();
        expect(find.text('Nashik ➔ Pune'), findsOneWidget);
        await tester.tap(find.text('Nashik ➔ Pune'));
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextField, 'Amount (₹)'), '2000');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Expense'));
        await tester.pumpAndSettle();
      }, client: apiMock(onPost: (path, body) => posted = {'path': path, ...body}));
      expect(posted, isNotNull);
      expect(posted!['path'], '/v1/transport/bookings/bk1/expenses');
      expect(posted!['category'], 'Diesel');
      expect(posted!['amount'], 2000);
    });
  });

  group('Women Hub persona', () {
    testWidgets('expense form lists enterprise lines and posts with month + paisa',
        (tester) async {
      Map<String, dynamic>? posted;
      await runPage(tester, 'womenShg', () async {
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Expense'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String>).first);
        await tester.pumpAndSettle();
        expect(find.text('Pickle'), findsOneWidget);
        await tester.tap(find.text('Pickle'));
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextField, 'Amount (₹)'), '800');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
        await tester.pumpAndSettle();
      }, client: apiMock(onPost: (path, body) => posted = {'path': path, ...body}));
      expect(posted, isNotNull);
      expect(posted!['path'], '/v1/women/home-enterprise/ln1/expenses');
      expect(posted!['amountPaisa'], 80000);
      expect(posted!['month'], isNotNull);
    });
  });

  group('Personas without a backend expense endpoint', () {
    testWidgets('seller gets a clear not-available state, no farmer form',
        (tester) async {
      await runPage(tester, 'seller', () async {
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Expense'));
        await tester.pump();
        expect(find.textContaining('not available for this persona'), findsOneWidget);
        expect(find.text('Crop'), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
      });
    });
  });
}
