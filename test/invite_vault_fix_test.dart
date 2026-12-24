import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/ecosystem/invite_earn_page.dart';
import 'package:agrovercity_mobile/services/api_service.dart';

/// 2026-12-24 fixes (user reports):
/// - Invite & Earn: the server's shareLink pointed at the never-registered
///   domain agrovercity.in (NXDOMAIN → "site can't be reached"). The app
///   rewrites dead-domain links to the reachable website
///   {api-host}:5173/register?ref=<code>.
/// - My Land Records / Document Vault: the multipart part went out without
///   a Content-Type, so the server's {jpeg,png,pdf} whitelist 415'd even a
///   genuine PDF. vaultMimeTypeFor() now sets it by extension
///   (live-reproduced 415 → 201 with the header).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  group('vault MIME contract', () {
    test('maps extensions onto the server whitelist', () {
      expect(ApiService.vaultMimeTypeFor('712_-_Village_Taluka_Nashik.pdf'), 'application/pdf');
      expect(ApiService.vaultMimeTypeFor('photo.PNG'), 'image/png');
      expect(ApiService.vaultMimeTypeFor('scan.jpg'), 'image/jpeg');
      expect(ApiService.vaultMimeTypeFor('scan.jpeg'), 'image/jpeg');
      expect(ApiService.vaultMimeTypeFor('noextension'), 'image/jpeg');
    });
  });

  testWidgets('Invite & Earn rewrites the dead-domain share link to the reachable site',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/referrals/summary') {
        // The server's CURRENT (pre-deploy) payload with the dead domain.
        return jsonRes({
          'inviteCode': 'ref_test1',
          'shareLink': 'https://agrovercity.in/r/ref_test1',
          'shareMessage':
              'Agrovercity par judiye! Mera referral code ref_test1 use karein: https://agrovercity.in/r/ref_test1',
          'stats': {'invited': 0, 'joined': 0, 'totalEarnedCoins': 0},
          'referred': [],
        });
      }
      return jsonRes({'data': []});
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: InviteEarnPage(lang: 'en')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      // The tappable link row shows the REWRITTEN reachable URL, not the
      // dead domain.
      expect(
          find.text('http://65.20.92.22:5173/register?ref=ref_test1'), findsOneWidget);
      expect(find.textContaining('agrovercity.in'), findsNothing);
    }, () => mock);
  });
}
