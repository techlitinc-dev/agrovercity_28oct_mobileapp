import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Well-formed fake JWTs (exp 2096) so `ApiService.ensureAuth`'s expiry
/// check passes them through without HTTP.
const String kFakeAccessJwt =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';
const String kFakeRefreshJwt =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig';

/// Login payload for a user who selected ONLY Women Hub at registration.
/// The server auto-linked farmer — the app must hide it.
Map<String, dynamic> _womenHubLoginPayload() => {
      'accessToken': kFakeAccessJwt,
      'refreshToken': kFakeRefreshJwt,
      'isNewUser': false,
      'user': {
        'id': 'user_1',
        'name': 'Proof User',
        'phone': '9876543210',
        'activeProfile': 'womenHub',
        'primaryProfile': 'womenHub',
        'linkedProfiles': ['farmer', 'womenHub'],
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('StorageService chosen personas', () {
    test('save/get round-trip and addChosenPersona dedupes', () async {
      await StorageService.saveChosenPersonas(['womenShg']);
      expect(await StorageService.getChosenPersonas(), {'womenShg'});
      await StorageService.addChosenPersona('farmer');
      await StorageService.addChosenPersona('farmer');
      expect(await StorageService.getChosenPersonas(), {'womenShg', 'farmer'});
    });

    test('null when never recorded (pre-feature accounts)', () async {
      expect(await StorageService.getChosenPersonas(), isNull);
    });

    test('survives clearAll (logout) so the filter works after re-login',
        () async {
      await StorageService.saveChosenPersonas(['womenShg']);
      await StorageService.saveTokens(
          accessToken: kFakeAccessJwt, refreshToken: kFakeRefreshJwt);
      await StorageService.clearAll();
      expect(await StorageService.getChosenPersonas(), {'womenShg'});
      expect(await StorageService.getAccessToken(), isNull);
    });
  });

  group('login — server-auto-linked farmer is hidden', () {
    test('womenHub-only registration: farmer stripped from linkedProfiles',
        () async {
      await StorageService.saveChosenPersonas(['womenShg']);
      final auth = await http.runWithClient(
        () => ApiService.loginWithPhoneMpin('9876543210', '1234'),
        () => MockClient((request) async {
          expect(request.url.path, '/v1/auth/login');
          return http.Response(jsonEncode(_womenHubLoginPayload()), 200);
        }),
      );
      expect(auth.user.activeProfile, 'womenHub');
      expect(auth.user.linkedProfiles, ['womenHub']);

      // The sanitized user must also be what got persisted.
      final stored = await StorageService.getUser();
      expect(stored!.linkedProfiles, ['womenHub']);
    });

    test('farmer kept when it was chosen at registration', () async {
      await StorageService.saveChosenPersonas(['farmer', 'womenShg']);
      final auth = await http.runWithClient(
        () => ApiService.loginWithPhoneMpin('9876543210', '1234'),
        () => MockClient((request) async =>
            http.Response(jsonEncode(_womenHubLoginPayload()), 200)),
      );
      expect(auth.user.linkedProfiles, ['farmer', 'womenHub']);
    });

    test('no filtering for accounts registered before this tracking', () async {
      final auth = await http.runWithClient(
        () => ApiService.loginWithPhoneMpin('9876543210', '1234'),
        () => MockClient((request) async =>
            http.Response(jsonEncode(_womenHubLoginPayload()), 200)),
      );
      expect(auth.user.linkedProfiles, ['farmer', 'womenHub']);
    });
  });

  group('getMyProfiles — farmer filtered from live payload', () {
    Map<String, dynamic> profilesPayload() => {
          'linkedProfiles': ['farmer', 'womenHub'],
          'activeProfile': 'womenHub',
          'primaryProfile': 'womenHub',
          'disabledProfiles': <dynamic>[],
          'personas': <dynamic>[],
        };

    test('farmer stripped when not chosen', () async {
      await StorageService.saveChosenPersonas(['womenShg']);
      await StorageService.saveTokens(
          accessToken: kFakeAccessJwt, refreshToken: kFakeRefreshJwt);
      final profiles = await http.runWithClient(
        () => ApiService.getMyProfiles(),
        () => MockClient((request) async {
          expect(request.url.path, '/v1/users/me/profiles');
          return http.Response(jsonEncode(profilesPayload()), 200);
        }),
      );
      expect(profiles['linkedProfiles'], ['womenHub']);
    });

    test('farmer kept when chosen', () async {
      await StorageService.saveChosenPersonas(['farmer']);
      await StorageService.saveTokens(
          accessToken: kFakeAccessJwt, refreshToken: kFakeRefreshJwt);
      final profiles = await http.runWithClient(
        () => ApiService.getMyProfiles(),
        () => MockClient((request) async =>
            http.Response(jsonEncode(profilesPayload()), 200)),
      );
      expect(profiles['linkedProfiles'], ['farmer', 'womenHub']);
    });
  });

  group('unlinkProfile — DELETE /v1/users/me/profiles/{type}', () {
    test('returns true when the server unlinks', () async {
      await StorageService.saveTokens(
          accessToken: kFakeAccessJwt, refreshToken: kFakeRefreshJwt);
      final ok = await http.runWithClient(
        () => ApiService.unlinkProfile('farmer'),
        () => MockClient((request) async {
          expect(request.method, 'DELETE');
          expect(request.url.path, '/v1/users/me/profiles/farmer');
          return http.Response('{}', 200);
        }),
      );
      expect(ok, isTrue);
    });

    test('returns false (no throw) when token is scoped out — retried later',
        () async {
      await StorageService.saveTokens(
          accessToken: kFakeAccessJwt, refreshToken: kFakeRefreshJwt);
      final ok = await http.runWithClient(
        () => ApiService.unlinkProfile('farmer'),
        () => MockClient((request) async => http.Response(
            jsonEncode({
              'error': {
                'code': 'INVALID_TOKEN',
                'message': 'invalid or expired token',
                'fieldErrors': {}
              }
            }),
            401)),
      );
      expect(ok, isFalse);
    });
  });
}
