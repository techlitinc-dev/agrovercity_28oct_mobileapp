import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/persona_option.dart';
import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/persona_landing_screen.dart';
import 'package:agrovercity_mobile/services/api_service.dart';

/// Regression tests for the persona-switch routing bugs reported on the web
/// build ("AMS opens the generic landing, persona not switched, 422 + 409"):
///
/// 1. `switchPersona('agriMarketSeller')` must activate the server's
///    `agriMarketSeller` profile — the old fuzzy contains('seller') mapping
///    activated the wrong `seller` (Vyapari) profile, so HomeScreen fell
///    through to PersonaLandingScreen instead of AmsLandingScreen.
/// 2. `linkProfile('womenShg')` must send the server's `womenHub` type —
///    the missing mapping made POST /v1/users/me/profiles return
///    422 INVALID_PROFILE_TYPE.
/// 3. PersonaLandingScreen / ProfileCompletionBadge render without
///    RenderFlex overflows at narrow phone widths.
void main() {
  Map<String, dynamic> userJson(String active) => {
        'id': 'u1',
        'name': 'Dev User',
        'phone': '+919999999999',
        'activeProfile': active,
        'linkedProfiles': ['farmer', active],
      };

  http.Response jsonResp(Map<String, dynamic> body, int status) => http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  void seedAuth() {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
  }

  group('serverProfileType / appPersonaKey mappings', () {
    test('womenShg maps to server type womenHub (was: 422 INVALID_PROFILE_TYPE)', () {
      expect(ApiService.serverProfileType('womenShg'), 'womenHub');
      expect(ApiService.appPersonaKey('womenHub'), 'womenShg');
    });

    test('agriMarketSeller, landlord, instructor pass through unchanged', () {
      expect(ApiService.serverProfileType('agriMarketSeller'), 'agriMarketSeller');
      expect(ApiService.serverProfileType('landlord'), 'landlord');
      expect(ApiService.serverProfileType('instructor'), 'instructor');
      expect(ApiService.serverProfileType('milkVendor'), 'milkSeller'); // canonical web/server ID
      expect(ApiService.appPersonaKey('milkSeller'), 'milkVendor');
    });

    test('vyapari: seller is the sole app key; server broker echo maps back to seller', () {
      // The legacy `vyapari` app persona was removed 2026-12-10.
      expect(ApiService.serverProfileType('seller'), 'seller');
      expect(ApiService.appPersonaKey('broker'), 'seller');
      expect(PersonaOption.findByKey('broker').key, 'seller');
      expect(PersonaOption.findByKey('vyapari').key, 'seller');
      expect(PersonaOption.findByKey('Agri Vyapari').key, 'seller');
    });
  });

  group('switchPersona activates the requested profile', () {
    test('agriMarketSeller hits /agriMarketSeller/activate (not /seller/activate)', () async {
      seedAuth();
      final requested = <String>[];
      final mock = MockClient((req) async {
        requested.add('${req.method} ${req.url.path}');
        if (req.method == 'POST' &&
            req.url.path == '/v1/users/me/profiles/agriMarketSeller/activate') {
          return jsonResp({
            'activeProfile': 'agriMarketSeller',
            'user': userJson('agriMarketSeller'),
          }, 200);
        }
        return jsonResp({'error': {'code': 'NOT_FOUND'}}, 404);
      });

      UserModel? updated;
      await http.runWithClient(() async {
        updated = await ApiService.switchPersona('agriMarketSeller');
      }, () => mock);

      expect(
        requested,
        contains('POST /v1/users/me/profiles/agriMarketSeller/activate'),
      );
      expect(requested, isNot(contains('POST /v1/users/me/profiles/seller/activate')));
      expect(requested, isNot(contains('POST /v1/auth/quick-login')));
      expect(updated!.activeProfile, 'agriMarketSeller');
    });

    test('womenShg activates the womenHub server type', () async {
      seedAuth();
      final requested = <String>[];
      final mock = MockClient((req) async {
        requested.add('${req.method} ${req.url.path}');
        if (req.method == 'POST' &&
            req.url.path == '/v1/users/me/profiles/womenHub/activate') {
          return jsonResp({
            'activeProfile': 'womenHub',
            'user': userJson('womenHub'),
          }, 200);
        }
        return jsonResp({'error': {'code': 'NOT_FOUND'}}, 404);
      });

      UserModel? updated;
      await http.runWithClient(() async {
        updated = await ApiService.switchPersona('womenShg');
      }, () => mock);

      expect(requested, contains('POST /v1/users/me/profiles/womenHub/activate'));
      // Server type is normalized back to the app key for the UI.
      expect(updated!.activeProfile, 'womenShg');
    });
  });

  group('linkProfile sends the server profile type', () {
    test('womenShg links as profileType womenHub', () async {
      seedAuth();
      String? capturedBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/users/me/profiles') {
          capturedBody = req.body;
          return jsonResp(userJson('womenHub'), 200);
        }
        return jsonResp({'error': {'code': 'X'}}, 500);
      });

      final ok = await http.runWithClient(
        () => ApiService.linkProfile('womenShg'),
        () => mock,
      );

      expect(ok, isTrue);
      expect(jsonDecode(capturedBody!), {'profileType': 'womenHub'});
    });
  });

  group('no RenderFlex overflows on the generic persona landing', () {
    Future<List<FlutterErrorDetails>> captureOverflows(
      WidgetTester tester,
      Size size,
    ) async {
      seedAuth();
      final mock = MockClient((req) async => jsonResp({'error': {'code': 'X'}}, 500));
      // All 9 roster personas now have dedicated landings — pump the
      // generic landing directly for the overflow check.
      final user = UserModel(
        id: 'u1',
        phone: '+919999999999',
        name: 'Repro User',
        activeProfile: 'farmer',
        linkedProfiles: const ['farmer'],
      );
      final errors = <FlutterErrorDetails>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d);
      try {
        await http.runWithClient(() async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(MaterialApp(home: PersonaLandingScreen(user: user)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }, () => mock);
      } finally {
        FlutterError.onError = prevOnError;
      }
      return errors.where((d) => d.exceptionAsString().contains('overflowed')).toList();
    }

    testWidgets('360x640 phone', (tester) async {
      final overflows = await captureOverflows(tester, const Size(360, 640));
      expect(overflows, isEmpty,
          reason: overflows.map((e) => e.exceptionAsString()).join('\n'));
    });

    testWidgets('1280x800 web window', (tester) async {
      final overflows = await captureOverflows(tester, const Size(1280, 800));
      expect(overflows, isEmpty,
          reason: overflows.map((e) => e.exceptionAsString()).join('\n'));
    });
  });
}
