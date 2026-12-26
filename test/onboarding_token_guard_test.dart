import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/services/firebase_otp_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Onboarding-token guard (2026-12-26): a farmer who skipped KYC at
/// registration holds a restricted `type: onboarding` token — every module
/// call used to die with the server's cryptic 401 INVALID_TOKEN
/// ("invalid or expired token", live-reproduced). ensureAuth now rejects
/// scoped tokens up front with an actionable message; the registration/KYC
/// family opts out via allowOnboarding.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String jwt(String type, {int expMinutes = 60}) {
    final payload = base64Url.encode(utf8.encode(jsonEncode({
      'sub': 'user_probe',
      'type': type,
      'exp': DateTime.now().toUtc().add(Duration(minutes: expMinutes)).millisecondsSinceEpoch ~/ 1000,
    })));
    return 'eyJhbGciOiJIUzI1NiJ9.$payload.fakesig';
  }

  test('jwtTokenType reads the type claim', () {
    expect(ApiService.jwtTokenType(jwt('onboarding')), 'onboarding');
    expect(ApiService.jwtTokenType(jwt('access')), 'access');
    expect(ApiService.jwtTokenType('not-a-jwt'), '');
  });

  test('module call with a live onboarding token throws the actionable ONBOARDING_TOKEN error', () async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(accessToken: jwt('onboarding'), refreshToken: jwt('refresh'));
    expect(
      () => ApiService.ensureAuth(),
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'ONBOARDING_TOKEN')
          .having((e) => e.message, 'message', contains('KYC'))),
    );
  });

  test('registration/KYC calls may use the onboarding token (allowOnboarding)', () async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(accessToken: jwt('onboarding'), refreshToken: jwt('refresh'));
    final token = await ApiService.ensureAuth(allowOnboarding: true);
    expect(ApiService.jwtTokenType(token), 'onboarding');
  });

  test('a full access token passes unchanged', () async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(accessToken: jwt('access'), refreshToken: jwt('refresh'));
    final token = await ApiService.ensureAuth();
    expect(ApiService.jwtTokenType(token), 'access');
  });

  test('hasOnboardingSession reflects the stored token type', () async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(accessToken: jwt('onboarding'), refreshToken: jwt('refresh'));
    expect(await ApiService.hasOnboardingSession(), isTrue);
    await StorageService.saveTokens(accessToken: jwt('access'), refreshToken: jwt('refresh'));
    expect(await ApiService.hasOnboardingSession(), isFalse);
  });

  test('Play Integrity "missing app identifier" maps to actionable guidance (not raw logcat text)', () {
    final e = FirebaseAuthException(
      code: 'unknown',
      message: 'This request is missing a valid app identifier, meaning that Play Integrity checks and reCAPTCHA checks were unsuccessful. Please try again, or check the logcat for more details.',
    );
    final msg = firebaseOtpErrorMessage(e);
    expect(msg, contains('SHA-1'));
    expect(msg.toLowerCase(), isNot(contains('logcat')));
  });
}
