import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/ecosystem/ai_crop_scanner_page.dart';
import 'package:agrovercity_mobile/screens/ecosystem/coins_rewards_page.dart';
import 'package:agrovercity_mobile/screens/ecosystem/invite_earn_page.dart';
import 'package:agrovercity_mobile/screens/ecosystem/land_records_page.dart';
import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// 2026-12-19 round-2 contracts (user reports):
/// 1. AI Crop Scanner renders the SERVER field names (diseaseName /
///    chemicalTreatment / organicTreatment / dosage), has no Plot ID field
///    or Scan ID line, and exposes the full stored history (backend persists
///    every scan — POST/GET/DELETE all live-verified) with detail + delete.
/// 2. Land-record downloads save to the phone (native save dialog) and tell
///    the user where — the old mobile downloadBytes() was a no-op stub.
/// 3. Uploads have NO client-side MB/GB limit (2026-12-21 user decision) —
///    original bytes are sent as-is to the server.
/// 4. Invite & Earn uses the server's real invited/joined model — no 7/12
///    verification fiction anywhere, share link rendered as a link.
/// 5. Coins & Rewards shows real server data only — no tier block, no
///    reputation badge card, no "earned via…" static lines.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const scan1 = {
    'scanId': 'scan_1',
    'scanMode': 'general',
    'photoUrl': '/local-uploads/scans/u1/x_leaf.jpg',
    'diagnosis': {
      'diseaseName': 'Early Blight',
      'crop': 'Tomato',
      'pathogen': 'Alternaria solani',
      'confidence': 0.87,
      'symptoms': 'Brown round spots on leaves',
      'chemicalTreatment': 'Mancozeb 75% WP',
      'organicTreatment': 'Neem oil 5% solution',
      'dosage': '2.5 g/L',
      'severity': 'moderate',
    },
    'confidence': 0.87,
    'createdAt': '2026-12-19T06:58:21.645016+00:00',
  };
  const scan2 = {
    'scanId': 'scan_2',
    'scanMode': 'general',
    'photoUrl': '/local-uploads/scans/u1/y_leaf.jpg',
    'diagnosis': {
      'diseaseName': 'Leaf Curl',
      'crop': 'Chilli',
      'confidence': 0.74,
      'organicTreatment': 'Neem cake mulch',
    },
    'confidence': 0.74,
    'createdAt': '2026-12-18T10:20:00.000000+00:00',
  };

  const uploaded712 = {
    'id': 'doc712',
    'docType': '712',
    'fileName': '712_312_Ozarkhed_Niphad_Nashik.pdf',
    'downloadUrl': '/local-uploads/vault/u1/abc_712.pdf',
    'uploadedAt': '2026-12-19T06:00:00.000000',
    'sizeBytes': 2048,
  };

  const utf8Headers = {'content-type': 'application/json; charset=utf-8'};

  Future<void> seedSession() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken:
            'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
        refreshToken:
            'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig');
    await StorageService.saveUser(UserModel(
      id: 'u1',
      name: 'Ramesh Patil',
      phone: '9876543210',
      activeProfile: 'farmer',
      linkedProfiles: const ['farmer'],
      village: 'Ozarkhed',
      tehsil: 'Niphad',
      district: 'Nashik',
    ));
  }

  group('AI Crop Scanner', () {
    MockClient scansMock({Set<String>? deleted}) {
      return MockClient((request) async {
        final path = request.url.path;
        if (path == '/v1/advisory/disease-scans') {
          final rows = [scan1, scan2]
              .where((s) => !(deleted?.contains(s['scanId']) ?? false))
              .toList();
          return http.Response(
              jsonEncode({'data': rows, 'nextCursor': null}), 200,
              headers: utf8Headers);
        }
        if (request.method == 'DELETE' &&
            path.startsWith('/v1/advisory/disease-scans/')) {
          deleted?.add(path.split('/').last);
          return http.Response('{"ok":true}', 200, headers: utf8Headers);
        }
        return http.Response('{"error":{"message":"unexpected $path"}}', 404,
            headers: utf8Headers);
      });
    }

    testWidgets(
        'history rows render server disease names; no Plot ID / Scan ID UI',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(
            const MaterialApp(home: AiCropScannerPage(lang: 'en')));
        await tester.pumpAndSettle();
        // server diagnosis.diseaseName renders (was "Scan result" before)
        expect(find.text('Early Blight'), findsOneWidget);
        expect(find.text('Leaf Curl'), findsOneWidget);
        expect(find.textContaining('Plot ID'), findsNothing);
        expect(find.textContaining('Scan ID'), findsNothing);
        expect(find.text('View all'), findsOneWidget);
      }, scansMock);
    });

    testWidgets('View all opens full history with detail sheet and delete',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final deleted = <String>{};
      await http.runWithClient(() async {
        await tester.pumpWidget(
            const MaterialApp(home: AiCropScannerPage(lang: 'en')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('View all'));
        await tester.pumpAndSettle();
        expect(find.text('Scan History'), findsOneWidget);
        expect(find.text('Early Blight'), findsOneWidget);
        expect(find.text('Leaf Curl'), findsOneWidget);

        // detail sheet renders the stored protocol under server keys
        await tester.tap(find.text('Early Blight'));
        await tester.pumpAndSettle();
        expect(find.text('Organic control'), findsOneWidget);
        expect(find.text('Neem oil 5% solution'), findsOneWidget);
        expect(find.text('Mancozeb 75% WP'), findsOneWidget);
        // tapping the barrier dismisses the detail sheet
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // delete flow hits DELETE /v1/advisory/disease-scans/{id}
        await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
        await tester.pumpAndSettle();
        expect(find.text('Delete this scan report?'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(deleted.contains('scan_1'), isTrue);
        expect(find.text('Early Blight'), findsNothing);
        expect(find.text('Leaf Curl'), findsOneWidget);
      }, () => scansMock(deleted: deleted));
    });

    test('scanLeafPhoto posts the leaf image as multipart', () async {
      await seedSession();
      final mock = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/v1/advisory/disease-scan') {
          final body = request.body;
          expect(body.contains('name="image"'), isTrue);
          expect(body.contains('leaf.jpg'), isTrue);
          return http.Response(
              jsonEncode({
                'gate': {'passed': true},
                'results': [
                  {'diseaseName': 'Early Blight', 'confidence': 0.87}
                ],
                'scanId': 'scan_x',
                'demo': false,
              }),
              200,
              headers: utf8Headers);
        }
        return http.Response('{"error":{"message":"unexpected"}}', 404,
            headers: utf8Headers);
      });
      final payload = await http.runWithClient(
        () => ApiService.scanLeafPhoto(
            bytes: [1, 2, 3], filename: 'leaf.jpg'),
        () => mock,
      );
      expect(payload['scanId'], 'scan_x');
    });
  });

  group('Land record download to phone', () {
    testWidgets('Download saves via the native dialog and notifies',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var saveFileCalled = false;
      // path_provider (temp dir for the pre-save file) + flutter_file_dialog
      // (native "Save to Downloads" dialog) — both plugin channels mocked.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => '/tmp');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('flutter_file_dialog'), (call) async {
        if (call.method == 'saveFile') saveFileCalled = true;
        return 'content://downloads/712_312_Ozarkhed_Niphad_Nashik.pdf';
      });
      addTearDown(() {
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(
                const MethodChannel('plugins.flutter.io/path_provider'), null);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('flutter_file_dialog'), null);
      });

      final mock = MockClient((request) async {
        final path = request.url.path;
        if (path == '/v1/land-records/search') {
          return http.Response(jsonEncode({'data': []}), 200,
              headers: utf8Headers);
        }
        if (path == '/v1/vault/documents') {
          return http.Response(jsonEncode({'data': [uploaded712]}), 200,
              headers: utf8Headers);
        }
        if (path == '/v1/users/me') {
          return http.Response(
              jsonEncode({'id': 'u1', 'name': 'Ramesh Patil', 'phone': '9876543210'}),
              200,
              headers: utf8Headers);
        }
        // vault download URLs are public — plain GET returns the PDF bytes
        if (path == '/local-uploads/vault/u1/abc_712.pdf') {
          return http.Response.bytes([37, 80, 68, 70], 200,
              headers: utf8Headers);
        }
        return http.Response('{"error":{"message":"unexpected $path"}}', 404,
            headers: utf8Headers);
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(
            const MaterialApp(home: LandRecordsPage(lang: 'en')));
        await tester.pumpAndSettle();
        // The save chain does real IO (temp file) + a plugin channel round
        // trip — inside widget tests that needs the real event loop.
        await tester.runAsync(() async {
          await tester.tap(find.widgetWithText(OutlinedButton, 'Download'));
          await tester.pump();
          await Future<void>.delayed(const Duration(milliseconds: 250));
          await tester.pump();
        });
        expect(saveFileCalled, isTrue);
        expect(
            find.text('Land record downloaded to your phone.'), findsOneWidget);
      }, () => mock);
    });
  });

  group('upload size limit removed (2026-12-21)', () {
    test('6 MB PDF uploads to vault with full original byte count (no client cap)', () async {
      final sixMbBytes = List<int>.generate(6 * 1024 * 1024, (i) => i % 256);
      var sentLen = 0;
      final mock = MockClient((req) async {
        expect(req.url.path, '/v1/vault/documents');
        sentLen = req.bodyBytes.length;
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'id': 'doc-big',
            'title': '712_record.pdf',
            'docType': '712',
            'fileName': '712_record.pdf',
            'sizeBytes': 6 * 1024 * 1024,
          })),
          201,
          headers: {'content-type': 'application/json'},
        );
      });
      const fakeAccess =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';
      await http.runWithClient(() async {
        SharedPreferences.setMockInitialValues({'agrovercity_access_token': fakeAccess});
        final doc = await ApiService.uploadVaultDocument(
          docType: '712',
          fileName: '712_record.pdf',
          fileBytes: sixMbBytes,
        );
        expect(doc.id, 'doc-big');
        expect(sentLen, greaterThan(6 * 1024 * 1024));
      }, () => mock);
    });
  });

  group('Invite & Earn (server invited/joined model)', () {
    const referred = [
      {'name': 'Sita Kadam', 'status': 'invited', 'invitedAt': '2026-12-18T09:00:00Z'},
      {'name': 'Ravi Jadhav', 'status': 'joined', 'joinedAt': '2026-12-19T08:00:00Z'},
    ];
    MockClient inviteMock() {
      return MockClient((request) async {
        if (request.url.path == '/v1/referrals/summary') {
          return http.Response(
              jsonEncode({
                'referralCode': 'ref_u1',
                'shareLink': 'https://agrovercity.in/r/ref_u1',
                'shareMessage': 'Join! ref_u1',
                'stats': {'invited': 1, 'joined': 1, 'totalEarnedCoins': 100},
                'referred': referred,
              }),
              200,
              headers: utf8Headers);
        }
        return http.Response('{"error":{"message":"unexpected"}}', 404,
            headers: utf8Headers);
      });
    }

    testWidgets('shows Awaiting joining / Joined — zero 7/12 copy',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(
            const MaterialApp(home: InviteEarnPage(lang: 'en')));
        await tester.pumpAndSettle();
        expect(find.text('Awaiting joining'), findsOneWidget);
        expect(find.text('Joined'), findsWidgets);
        expect(find.textContaining('7/12'), findsNothing);
        expect(find.textContaining('verification'), findsNothing);
        // share link rendered as an underlined tappable link — 2026-12-24:
        // the dead agrovercity.in domain is rewritten to the reachable site.
        expect(find.text('http://65.20.92.22:5173/register?ref=ref_u1'), findsOneWidget);
        // invite code fully visible
        expect(find.text('ref_u1'), findsWidgets);
      }, inviteMock);
    });
  });

  group('Coins & Rewards (real data only)', () {
    MockClient coinsMock() {
      return MockClient((request) async {
        final path = request.url.path;
        if (path == '/v1/gamification/status') {
          return http.Response(
              jsonEncode({
                'balance': 1000,
                'level': {'tier': 'bronze', 'coinsToNextTier': 200},
              }),
              200,
              headers: utf8Headers);
        }
        if (path == '/v1/gamification/ledger') {
          return http.Response(
              jsonEncode({
                'data': [
                  {'id': 'l1', 'amount': 100, 'reason': 'referral_bonus', 'at': '2026-12-19T08:00:00Z'}
                ]
              }),
              200,
              headers: utf8Headers);
        }
        if (path == '/v1/gamification/rewards') {
          return http.Response(
              jsonEncode({
                'data': [
                  {'type': 'soil_test', 'title': 'Soil Test', 'coinsCost': 500, 'available': true}
                ]
              }),
              200,
              headers: utf8Headers);
        }
        if (path == '/v1/gamification/leaderboard') {
          return http.Response(jsonEncode({'data': []}), 200, headers: utf8Headers);
        }
        if (path == '/v1/referrals/summary') {
          return http.Response(
              jsonEncode({
                'referralCode': 'ref_u1',
                'stats': {'joined': 1, 'totalEarnedCoins': 100},
                'referred': <dynamic>[],
              }),
              200,
              headers: utf8Headers);
        }
        if (path == '/v1/users/me') {
          return http.Response(
              jsonEncode({'id': 'u1', 'name': 'Ramesh Patil', 'phone': '9876543210'}),
              200,
              headers: utf8Headers);
        }
        return http.Response('{"error":{"message":"unexpected $path"}}', 404,
            headers: utf8Headers);
      });
    }

    testWidgets('no tier block / badge card / static earned-via lines',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(
            const MaterialApp(home: CoinsRewardsPage(lang: 'en')));
        await tester.pumpAndSettle();
        // stat titles render upper-cased by the shared _stat widget
        expect(find.text('CURRENT BALANCE'), findsOneWidget);
        expect(find.text('1000 Coins'), findsOneWidget);
        expect(find.text('Coin Ledger'), findsOneWidget);
        expect(find.textContaining('Tier'), findsNothing);
        expect(find.textContaining('Reputation'), findsNothing);
        expect(find.textContaining('Earned via'), findsNothing);
        expect(find.textContaining('50 coins'), findsNothing);
        expect(find.textContaining('7/12'), findsNothing);
      }, coinsMock);
    });
  });
}
