import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/link.dart';
// ignore: depend_on_referenced_packages
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/milk_vendor/milk_bill_detail_sheet.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Milk bill polish batch (2026-12-22): segmented-switch geometry
/// (asserted via the live widgets in the milk suites), exact-due Record
/// payment prefill + exceeds-due guard, and WhatsApp-first Send.
class FakeUrlLauncher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final List<String> launched = [];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launch(
    String url, {
    required bool useSafariVC,
    required bool useWebView,
    required bool enableJavaScript,
    required bool enableDomStorage,
    required bool universalLinksOnly,
    required Map<String, String> headers,
    String? webOnlyWindowName,
  }) async {
    launched.add(url);
    return true;
  }
}

Future<void> pumpHarness(
  WidgetTester tester,
  Future<void> Function(BuildContext ctx) act,
) async {
  SharedPreferences.setMockInitialValues({});
  await StorageService.saveTokens(
      accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LW1pbGsiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LW1pbGsiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');
  await StorageService.saveUser(UserModel(
    id: 'milk1', name: 'Milk Vendor', phone: '9876500002',
    activeProfile: 'milkVendor', linkedProfiles: const ['milkVendor'],
  ));
  await tester.binding.setSurfaceSize(const Size(900, 2200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(home: Builder(builder: (ctx) {
    return Scaffold(body: Center(child: ElevatedButton(onPressed: () => act(ctx), child: const Text('GO'))));
  })));
  await tester.pump();
  await tester.tap(find.text('GO'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Record payment exact-due prefill (100.50 must not become 101)', () {
    const bill = {
      'id': 'mbill_x',
      'clientId': 'mcl_1',
      'month': '2026-12',
      'summary': {'totalRupees': 100.50},
      'paidAmountRupees': 0,
    };

    testWidgets('prefills the exact due and blocks an amount above it', (tester) async {
      await pumpHarness(tester, (ctx) async {
        showMilkSellerRecordPaymentDialog(ctx, bill: bill, lang: 'en');
      });
      await tester.pump(const Duration(milliseconds: 400));
      // prefill is the exact due, NOT rounded up
      final field = tester.widget<TextField>(find.widgetWithText(TextField, 'Amount ₹ *'));
      expect(field.controller!.text, '100.5');
      // over-due amount is blocked client-side with the exact due
      // (submit path itself is covered by the mocked milk suites)
      await tester.enterText(find.widgetWithText(TextField, 'Amount ₹ *'), '101');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Record payment'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Amount exceeds the outstanding due of ₹100.5'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('Send bill — WhatsApp-first', () {
    testWidgets('launches wa.me with the client phone and a bill message after /send', (tester) async {
      final fake = FakeUrlLauncher();
      final orig = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = fake;
      addTearDown(() => UrlLauncherPlatform.instance = orig);

      String? sentId;
      const bill = {
        'id': 'mbill_9',
        'billNumber': 'mbill_9',
        'clientId': 'mcl_9',
        'clientPhone': '+919812345678',
        'month': '2026-12',
        'periodStart': '2026-12-01',
        'periodEnd': '2026-12-31',
        'summary': {'totalRupees': 1200},
        'paidAmountRupees': 200,
        'status': 'sent',
      };
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/milk-seller/bills/mbill_9/send') {
          sentId = 'mbill_9';
          return http.Response.bytes(utf8.encode(jsonEncode({'ok': true})), 200,
              headers: {'content-type': 'application/json; charset=utf-8'});
        }
        return http.Response.bytes(utf8.encode(jsonEncode({'data': []})), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      });
      await http.runWithClient(() async {
        await pumpHarness(tester, (ctx) async {
          showMilkSellerBillDetail(ctx, bill: bill, lang: 'en');
        });
        await tester.pump(const Duration(milliseconds: 800));
        // detail sheet Send bill → marks sent server-side, then WhatsApp opens
        final sendBtn = find.widgetWithText(OutlinedButton, 'Send bill');
        await tester.scrollUntilVisible(
          sendBtn,
          140,
          scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first,
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(sendBtn);
        await tester.pump(const Duration(milliseconds: 800));
      }, () => mock);
      expect(sentId, 'mbill_9');
      expect(fake.launched, hasLength(1));
      expect(fake.launched.single, startsWith('https://wa.me/919812345678?text='));
      expect(Uri.decodeComponent(fake.launched.single), contains('Customer:'));
      expect(Uri.decodeComponent(fake.launched.single), contains('Balance: Rs. 1000'));
      await tester.pump(const Duration(seconds: 1));
    });  });
}
