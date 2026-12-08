import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> seedSession() => StorageService.saveTokens(
      accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');

  Future<void> seedUser() => StorageService.saveUser(UserModel(
      id: 'u1',
      name: 'Pending User',
      phone: '9876543210',
      activeProfile: 'womenShg',
      linkedProfiles: const ['womenShg'],
    ));

  Future<void> seedEmailUser() => StorageService.saveUser(UserModel(
      id: 'u1',
      name: 'Pending User',
      phone: '9876543210',
      email: 'old@example.com',
      activeProfile: 'womenShg',
      linkedProfiles: const ['womenShg'],
    ));


  group('updateUserProfile — pendingKyc 401 queues the edit', () {
    test('401 → refresh retry → still 401 → queued + merged locally',
        () async {
      await seedSession();
      await seedUser();
      var putCount = 0;

      final updated = await http.runWithClient(
        () => ApiService.updateUserProfile({
          'email': 'farmer@example.com',
          'soilType': 'Laterite Soil',
          'state': 'Goa',
          'landAreaAcres': 2.5,
          'activeCrops': ['Maize'],
        }),
        () => MockClient((request) async {
          if (request.url.path == '/v1/auth/refresh') {
            return http.Response(
                jsonEncode(
                    {'accessToken': 'eyJfresh', 'refreshToken': 'eyJr2'}),
                200);
          }
          expect(request.url.path, '/v1/users/me');
          expect(request.method, 'PUT');
          putCount++;
          return http.Response(
              jsonEncode({
                'error': {
                  'code': 'INVALID_TOKEN',
                  'message': 'invalid or expired token',
                  'fieldErrors': {}
                }
              }),
              401);
        }),
      );

      // PUT tried twice (original + after refresh), then queued.
      expect(putCount, 2);
      expect(updated.email, 'farmer@example.com');
      expect(updated.soilType, 'Laterite Soil');
      expect(updated.state, 'Goa');
      expect(updated.landAreaAcres, 2.5);
      expect(updated.activeCrops, ['Maize']);

      final pending = await StorageService.getPendingProfileUpdate();
      expect(pending, isNotNull);
      expect(pending!['email'], 'farmer@example.com');

      // Local copy persisted too.
      final stored = await StorageService.getUser();
      expect(stored!.email, 'farmer@example.com');
    });

    test('401 → refresh succeeds → retry PUT 200 → no queue, server user wins',
        () async {
      await seedSession();
      await seedUser();

      final updated = await http.runWithClient(
        () => ApiService.updateUserProfile({'village': 'ServerVillage'}),
        () => MockClient((request) async {
          if (request.url.path == '/v1/auth/refresh') {
            return http.Response(
                jsonEncode(
                    {'accessToken': 'eyJfresh', 'refreshToken': 'eyJr2'}),
                200);
          }
          return http.Response(
              jsonEncode({
                'id': 'u1',
                'name': 'Pending User',
                'phone': '9876543210',
                'village': 'ServerVillage',
                'activeProfile': 'womenShg',
              }),
              200);
        }),
      );

      expect(updated.village, 'ServerVillage');
      expect(await StorageService.getPendingProfileUpdate(), isNull);
    });

    test('explicit null email in payload clears the merged email', () async {
      await seedSession();
      await seedEmailUser();

      await http.runWithClient(
        () => ApiService.updateUserProfile({'email': null}),
        () => MockClient((request) async => http.Response(
            jsonEncode({
              'error': {'code': 'INVALID_TOKEN', 'fieldErrors': {}}
            }),
            401)),
      );

      final stored = await StorageService.getUser();
      expect(stored!.email, isNull);
    });
  });

  group('flushPendingProfileUpdate', () {
    test('sends queued payload, clears queue, persists server user', () async {
      await seedSession();
      await seedUser();
      await StorageService.savePendingProfileUpdate(
          {'email': 'flush@example.com', 'district': 'Panaji'});

      var flushed = false;
      final ok = await http.runWithClient(
        () => ApiService.flushPendingProfileUpdate(),
        () => MockClient((request) async {
          expect(request.method, 'PUT');
          expect(request.url.path, '/v1/users/me');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['email'], 'flush@example.com');
          flushed = true;
          return http.Response(
              jsonEncode({
                'id': 'u1',
                'name': 'Pending User',
                'phone': '9876543210',
                'email': 'flush@example.com',
                'district': 'Panaji',
                'activeProfile': 'womenShg',
              }),
              200);
        }),
      );

      expect(ok, isTrue);
      expect(flushed, isTrue);
      expect(await StorageService.getPendingProfileUpdate(), isNull);
      final stored = await StorageService.getUser();
      expect(stored!.email, 'flush@example.com');
      expect(stored.district, 'Panaji');
    });

    test('returns false without clearing when still unauthorized', () async {
      await seedSession();
      await seedUser();
      await StorageService.savePendingProfileUpdate({'email': 'x@y.in'});

      final ok = await http.runWithClient(
        () => ApiService.flushPendingProfileUpdate(),
        () => MockClient((request) async => http.Response(
            jsonEncode({
              'error': {'code': 'INVALID_TOKEN', 'fieldErrors': {}}
            }),
            401)),
      );

      expect(ok, isFalse);
      expect(await StorageService.getPendingProfileUpdate(), isNotNull);
    });

    test('no-op when nothing is queued', () async {
      await seedSession();
      final ok = await http.runWithClient(
        () => ApiService.flushPendingProfileUpdate(),
        () => MockClient(
            (request) async => fail('no HTTP expected when queue is empty')),
      );
      expect(ok, isFalse);
    });
  });
}
