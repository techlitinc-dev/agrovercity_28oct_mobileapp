import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/ecosystem/ads_promotions_page.dart';
import 'package:agrovercity_mobile/screens/ecosystem/coins_rewards_page.dart';
import 'package:agrovercity_mobile/screens/ecosystem/invite_earn_page.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Ads & Promotions + Invite & Earn + Coins & Rewards contract after the
/// 2026-12-19 fixes (user reports: "request validation failed" on campaign
/// publish / invite send / reward redeem; "add image upload + more promotion
/// targets"; "invite code not shareable"; "remove static rewards data"):
/// 1. Campaign publish sends the server-required fields (bannerUrl ≥5,
///    title ≥3, headline ≥5, explicit placement) and the form enforces them.
/// 2. Promotion Target offers the caller's real listing families (lot /
///    vehicle / equipment / course) plus External Link.
/// 3. Direct invite posts {name, phone} (InviteRequest) and the invite code
///    has a WhatsApp share action beside Copy.
/// 4. Redeem posts {rewardType, coins} (RedeemRequest) and the store renders
///    only server-available rewards (seeded static rows hidden).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const lot = {'id': 'lot1', 'crop': 'Onion', 'quantity': 12};
  const vehicle = {'id': 'vh1', 'type': 'Tata Ace', 'vehicleNo': 'MH-12-AB-1234'};
  const machine = {'id': 'eq1', 'name': 'JCB 3DX', 'type': 'excavator'};
  const course = {'id': 'cr1', 'title': 'Drip Fertigation'};
  const seededReward = {
    'type': 'voucher',
    'title': 'खाद वाउचर',
    'coinsCost': 300,
    'available': false,
  };
  const liveReward = {
    'type': 'soil_test',
    'title': 'Soil Test',
    'coinsCost': 500,
    'available': true,
  };

  Future<void> seedSession() async {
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
      activeProfile: 'farmer',
      linkedProfiles: const ['farmer'],
    ));
  }

  Map<String, dynamic>? captured;

  /// http.Response decodes bodyBytes as latin-1 unless the content-type
  /// declares UTF-8 — Devanagari payloads (seeded reward titles) fail
  /// jsonDecode silently inside _getJson otherwise.
  const utf8Headers = {'content-type': 'application/json; charset=utf-8'};

  MockClient apiMock() {
    return MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'POST') {
        captured = {
          'path': path,
          if (request.body.isNotEmpty)
            'body': jsonDecode(request.body) as Map<String, dynamic>,
        };
        if (path == '/v1/ads' ||
            path == '/v1/referrals/invite' ||
            path == '/v1/gamification/redeem') {
          return http.Response('{"ok":true}', 201, headers: utf8Headers);
        }
        return http.Response('{"error":{"message":"unexpected POST $path"}}', 404, headers: utf8Headers);
      }
      if (path == '/v1/ads/mine') {
        return http.Response(jsonEncode({'data': <dynamic>[]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/market/lots') {
        return http.Response(jsonEncode({'data': [lot]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/transport/vehicles/my') {
        return http.Response(jsonEncode({'data': [vehicle]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/equipment/owner/fleet') {
        return http.Response(jsonEncode({'data': [machine]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/courses/mine') {
        return http.Response(jsonEncode({'data': [course]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/referrals/summary') {
        return http.Response(
            jsonEncode({
              'referralCode': 'ref_u1',
              'shareLink': 'https://agrovercity.in/r/ref_u1',
              'shareMessage': 'Join Agrovercity! Code ref_u1',
              'stats': {'invited': 0, 'joined': 0, 'totalEarnedCoins': 0},
              'referred': <dynamic>[],
            }),
            200);
      }
      if (path == '/v1/gamification/status') {
        return http.Response(jsonEncode({'balance': 1000, 'level': {'tier': 'bronze'}}), 200, headers: utf8Headers);
      }
      if (path == '/v1/gamification/ledger') {
        return http.Response(jsonEncode({'data': <dynamic>[]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/gamification/rewards') {
        return http.Response(jsonEncode({'data': [seededReward, liveReward]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/gamification/leaderboard') {
        return http.Response(jsonEncode({'data': <dynamic>[]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/users/me' || path == '/v1/users/me/profile') {
        return http.Response(
            jsonEncode({'id': 'u1', 'name': 'Tester', 'phone': '9876543210'}), 200);
      }
      return http.Response('{"error":{"message":"unexpected GET $path"}}', 404, headers: utf8Headers);
    });
  }

  group('Ads & Promotions', () {
    testWidgets('Publish stays disabled until the server mins are met',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: AdsPromotionsPage(lang: 'en')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create Campaign'));
        await tester.pumpAndSettle();

        ElevatedButton publish() => tester.widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Publish Campaign'));
        expect(publish().onPressed, isNull);

        await tester.enterText(
            find.widgetWithText(TextField, 'Campaign Title *'), 'Onion Sale');
        await tester.enterText(
            find.widgetWithText(TextField, 'Ad Headline *'), 'Fresh Nashik Onions');
        await tester.pump();
        expect(publish().onPressed, isNull); // still no banner

        await tester.enterText(find.widgetWithText(TextField, 'Banner Image URL *'),
            'https://example.com/banner.png');
        await tester.enterText(
            find.widgetWithText(TextField, 'Budget (₹) * (min 500)'), '500');
        await tester.pumpAndSettle();
        expect(publish().onPressed, isNotNull);
      }, apiMock);
    });

    testWidgets('Publish posts the server-required payload with placement',
        (tester) async {
      captured = null;
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: AdsPromotionsPage(lang: 'en')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create Campaign'));
        await tester.pumpAndSettle();
        await tester.enterText(
            find.widgetWithText(TextField, 'Campaign Title *'), 'Onion Sale');
        await tester.enterText(
            find.widgetWithText(TextField, 'Ad Headline *'), 'Fresh Nashik Onions');
        await tester.enterText(find.widgetWithText(TextField, 'Banner Image URL *'),
            'https://example.com/banner.png');
        await tester.enterText(
            find.widgetWithText(TextField, 'Budget (₹) * (min 500)'), '750');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Publish Campaign'));
        await tester.pumpAndSettle();
      }, apiMock);
      expect(captured?['path'], '/v1/ads');
      final body = captured!['body'] as Map<String, dynamic>;
      expect(body['title'], 'Onion Sale');
      expect(body['headline'], 'Fresh Nashik Onions');
      expect(body['bannerUrl'], 'https://example.com/banner.png');
      expect(body['placement'], 'home_hero');
      expect(body['targetType'], 'lot'); // first family with listings
      expect(body['targetId'], 'lot1');
      expect(body['budgetRupees'], 750);
    });

    testWidgets('Promotion Target offers every listing family with items',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: AdsPromotionsPage(lang: 'en')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create Campaign'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String>).first);
        await tester.pumpAndSettle();
        expect(find.text('My Produce Lot'), findsWidgets);
        expect(find.text('My Vehicle'), findsWidgets);
        expect(find.text('My Equipment'), findsWidgets);
        expect(find.text('My Course'), findsWidgets);
        expect(find.text('External Link / General Promotion'), findsWidgets);
      }, apiMock);
    });
  });

  group('Invite & Earn', () {
    testWidgets('invite requires a name and posts {name, phone}', (tester) async {
      captured = null;
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: InviteEarnPage(lang: 'en')));
        await tester.pumpAndSettle();
        // WhatsApp share action sits next to Copy.
        expect(find.widgetWithText(ElevatedButton, 'WhatsApp'), findsOneWidget);
        expect(find.text('ref_u1'), findsWidgets);

        await tester.enterText(
            find.widgetWithText(TextField, "Farmer's mobile number (+91…)"), '9876543210');
        await tester.pump();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Send Invite'));
        await tester.pump();
        expect(captured, isNull); // name missing → nothing posted

        await tester.enterText(
            find.widgetWithText(TextField, "Farmer's name *"), 'Ramesh Patil');
        await tester.pump();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Send Invite'));
        await tester.pumpAndSettle();
      }, apiMock);
      expect(captured?['path'], '/v1/referrals/invite');
      expect(captured!['body'], {'name': 'Ramesh Patil', 'phone': '+919876543210'});
    });
  });

  group('Coins & Rewards', () {
    testWidgets('rewards store hides seeded static rows, shows available ones',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: CoinsRewardsPage(lang: 'en')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Rewards Store'));
        await tester.tap(find.text('Rewards Store'));
        await tester.pumpAndSettle();
        expect(find.text('Soil Test'), findsOneWidget);
        expect(find.text('खाद वाउचर'), findsNothing);
      }, apiMock);
    });

    testWidgets('redeem posts {rewardType, coins}', (tester) async {
      captured = null;
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: CoinsRewardsPage(lang: 'en')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Rewards Store'));
        await tester.tap(find.text('Rewards Store'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Redeem'));
        await tester.pumpAndSettle();
      }, apiMock);
      expect(captured?['path'], '/v1/gamification/redeem');
      expect(captured!['body'], {'rewardType': 'soil_test', 'coins': 500});
    });

    testWidgets('invite tab sends the name with the phone', (tester) async {
      captured = null;
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: CoinsRewardsPage(lang: 'en')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Invite & Earn'));
        await tester.tap(find.text('Invite & Earn'));
        await tester.pumpAndSettle();
        await tester.enterText(
            find.widgetWithText(TextField, "Farmer's name *"), 'Sunita');
        await tester.enterText(
            find.widgetWithText(TextField, '10-digit mobile number'), '9123456789');
        await tester.pump();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Send Invite'));
        await tester.pumpAndSettle();
      }, apiMock);
      expect(captured?['path'], '/v1/referrals/invite');
      expect(captured!['body'], {'name': 'Sunita', 'phone': '+919123456789'});
    });
  });
}
