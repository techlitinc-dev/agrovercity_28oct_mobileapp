import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Regression tests for "Failed to add persona: invalid or expired token".
///
/// Root causes fixed:
/// 1. `ensureAuth()` returned any `eyJ…` token without checking `exp` — once
///    the OTP-login access token expired, every /v1/users/me/* call died
///    with 401 INVALID_TOKEN.
/// 2. Three profile-update flows re-saved the session with
///    `refreshToken: ''`, permanently destroying the ability to refresh.
/// Fix: expiry-aware ensureAuth → POST /v1/auth/refresh → renewed tokens
/// persisted; unrecoverable sessions raise "Session expired — please log in
/// again" instead of silently using a dead token.
void main() {
  String jwt({required int exp, String type = 'access'}) {
    String b64(Map<String, dynamic> m) =>
        base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    return '${b64({'alg': 'HS256', 'typ': 'JWT'})}.${b64({'sub': 'u1', 'type': type, 'exp': exp, 'iat': exp - 3600})}.sig';
  }

  int epochSeconds([Duration fromNow = const Duration(hours: 1)]) =>
      DateTime.now().toUtc().add(fromNow).millisecondsSinceEpoch ~/ 1000;

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  group('ApiService.isJwtExpired', () {
    test('future exp is not expired', () {
      expect(ApiService.isJwtExpired(jwt(exp: epochSeconds())), isFalse);
    });

    test('past exp is expired', () {
      expect(ApiService.isJwtExpired(jwt(exp: epochSeconds(const Duration(hours: -2)))), isTrue);
    });

    test('exp within the skew window counts as expired', () {
      expect(ApiService.isJwtExpired(jwt(exp: epochSeconds(const Duration(seconds: 10)))), isTrue);
    });

    test('malformed tokens are treated as expired', () {
      expect(ApiService.isJwtExpired('eyJabc.def'), isTrue);
      expect(ApiService.isJwtExpired('not-a-jwt'), isTrue);
    });
  });

  group('ensureAuth renewal', () {
    test('valid stored token is returned without any HTTP call', () async {
      SharedPreferences.setMockInitialValues({
        'agrovercity_access_token': jwt(exp: epochSeconds()),
        'agrovercity_refresh_token': jwt(exp: epochSeconds(), type: 'refresh'),
      });
      final mock = MockClient((req) async => jsonResp({'unexpected': true}, 500));
      final token = await http.runWithClient(() => ApiService.ensureAuth(), () => mock);
      expect(token, startsWith('eyJ'));
    });

    test('expired access token is exchanged via /v1/auth/refresh and persisted', () async {
      final expiredAccess = jwt(exp: epochSeconds(const Duration(hours: -2)));
      final newAccess = jwt(exp: epochSeconds(const Duration(hours: 2)));
      final newRefresh = jwt(exp: epochSeconds(const Duration(days: 30)), type: 'refresh');
      SharedPreferences.setMockInitialValues({
        'agrovercity_access_token': expiredAccess,
        'agrovercity_refresh_token': jwt(exp: epochSeconds(const Duration(days: 29)), type: 'refresh'),
      });
      String? refreshPath;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/auth/refresh') {
          refreshPath = req.url.path;
          return jsonResp({'accessToken': newAccess, 'refreshToken': newRefresh, 'tokenType': 'bearer'}, 200);
        }
        return jsonResp({'error': {'code': 'X'}}, 500);
      });
      final token = await http.runWithClient(() => ApiService.ensureAuth(), () => mock);
      expect(refreshPath, '/v1/auth/refresh');
      expect(token, newAccess);
      expect(await StorageService.getAccessToken(), newAccess);
      expect(await StorageService.getRefreshToken(), newRefresh);
    });

    test('expired access + failed refresh raises a clear session-expired error', () async {
      SharedPreferences.setMockInitialValues({
        'agrovercity_access_token': jwt(exp: epochSeconds(const Duration(hours: -2))),
        'agrovercity_refresh_token': jwt(exp: epochSeconds(const Duration(days: 29)), type: 'refresh'),
      });
      final mock = MockClient((req) async => jsonResp({'error': {'code': 'INVALID_TOKEN', 'message': 'invalid or expired token'}}, 401));
      expect(
        () => http.runWithClient(() => ApiService.ensureAuth(), () => mock),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('Session expired'))),
      );
    });

    test('concurrent callers share ONE refresh round-trip (single-flight)', () async {
      SharedPreferences.setMockInitialValues({
        'agrovercity_access_token': jwt(exp: epochSeconds(const Duration(hours: -2))),
        'agrovercity_refresh_token': jwt(exp: epochSeconds(const Duration(days: 29)), type: 'refresh'),
      });
      var refreshCount = 0;
      final newAccess = jwt(exp: epochSeconds(const Duration(hours: 2)));
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/auth/refresh') {
          refreshCount++;
          // Hold the refresh so all five callers pile onto the in-flight one.
          await Future<void>.delayed(const Duration(milliseconds: 300));
          return jsonResp({'accessToken': newAccess, 'refreshToken': jwt(exp: epochSeconds(const Duration(days: 30)), type: 'refresh'), 'tokenType': 'bearer'}, 200);
        }
        return jsonResp({'error': {'code': 'X'}}, 500);
      });
      final tokens = await http.runWithClient(() async {
        return Future.wait([
          ApiService.ensureAuth(),
          ApiService.ensureAuth(),
          ApiService.ensureAuth(),
          ApiService.ensureAuth(),
          ApiService.ensureAuth(),
        ]);
      }, () => mock);
      expect(refreshCount, 1);
      expect(tokens, everyElement(newAccess));
    });

    test('expired access + no refresh token raises session-expired (never demo fallback)', () async {
      SharedPreferences.setMockInitialValues({
        'agrovercity_access_token': jwt(exp: epochSeconds(const Duration(hours: -2))),
      });
      final mock = MockClient((req) async => jsonResp({'ok': 1}, 200));
      expect(
        () => http.runWithClient(() => ApiService.ensureAuth(), () => mock),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('Session expired'))),
      );
    });
  });
}
