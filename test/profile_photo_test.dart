import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';
import 'package:agrovercity_mobile/widgets/user_avatar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late File tempImage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempImage = File('${Directory.systemTemp.path}/avatar_test.png');
    await tempImage.writeAsBytes([0x89, 0x50, 0x4E, 0x47]);
  });

  Future<void> seedSession() => StorageService.saveTokens(
      accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');

  Map<String, dynamic> userJson(String photoUrl) => {
        'id': 'u1',
        'name': 'Photo User',
        'phone': '9876543210',
        'photoUrl': photoUrl,
        'activeProfile': 'farmer',
      };

  group('uploadAvatarImage', () {
    test('sends a well-formed multipart file (field files + filename + mime)',
        () async {
      await seedSession();
      final url = await http.runWithClient(
        () => ApiService.uploadAvatarImage(
            bytes: [0x89, 0x50, 0x4E, 0x47], filename: 'avatar_test.png'),
        () => MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/v1/uploads');
          expect(request.headers['Authorization'], contains('testsig'));
          // Regression: the request must be a real multipart file part —
          // field name `files`, a filename, and an image/* content type.
          // Building this from a picker path (content:// URIs) used to
          // throw PathNotFoundException before any bytes were sent.
          // (package:http writes part headers lowercase; MIME headers are
          // case-insensitive per RFC 2045.)
          final body = latin1.decode(request.bodyBytes).toLowerCase();
          expect(body, contains('name="files"'));
          expect(body, contains('filename="avatar_test.png"'));
          expect(body, contains('content-type: image/png'));
          return http.Response(
              jsonEncode([
                {
                  'url': '/local-uploads/uploads/user_u1/abc.png',
                  'storagePath': 'uploads/user_u1/abc.png',
                  'contentType': 'image/png',
                  'sizeBytes': 4,
                }
              ]),
              200);
        }),
      );
      expect(url,
          'http://65.20.92.22:8000/local-uploads/uploads/user_u1/abc.png');
    });

    test('401 throws UnauthorizedException (pendingKyc scope)', () async {
      await seedSession();
      expect(
        () => http.runWithClient(
          () => ApiService.uploadAvatarImage(
              bytes: [0x89, 0x50, 0x4E, 0x47], filename: 'avatar_test.png'),
          () => MockClient((request) async => http.Response(
              jsonEncode({
                'error': {'code': 'INVALID_TOKEN', 'fieldErrors': {}}
              }),
              401)),
        ),
        throwsA(isA<UnauthorizedException>()),
      );
    });
  });

  group('updateProfilePhoto', () {
    test('uploads then persists photoUrl via PUT /v1/users/me', () async {
      await seedSession();
      await StorageService.saveUser(UserModel(
          id: 'u1', name: 'Photo User', phone: '9876543210'));

      final user = await http.runWithClient(
        () => ApiService.updateProfilePhoto(
            bytes: [0x89, 0x50, 0x4E, 0x47], filename: 'avatar_test.png'),
        () => MockClient((request) async {
          if (request.url.path == '/v1/uploads') {
            return http.Response(
                jsonEncode([
                  {'url': '/local-uploads/uploads/user_u1/abc.png'}
                ]),
                200);
          }
          expect(request.url.path, '/v1/users/me');
          expect(request.method, 'PUT');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['photoUrl'],
              'http://65.20.92.22:8000/local-uploads/uploads/user_u1/abc.png');
          return http.Response(
              jsonEncode(userJson(body['photoUrl']!.toString())), 200);
        }),
      );

      expect(user.photoUrl,
          'http://65.20.92.22:8000/local-uploads/uploads/user_u1/abc.png');
      // Nothing queued — the account could save directly.
      expect(await StorageService.getPendingAvatarPath(), isNull);
      final stored = await StorageService.getUser();
      expect(stored!.photoUrl, user.photoUrl);
    });

    test('pendingKyc: keeps photo on device and queues it', () async {
      await seedSession();
      await StorageService.saveUser(UserModel(
          id: 'u1', name: 'Photo User', phone: '9876543210'));

      final user = await http.runWithClient(
        () => ApiService.updateProfilePhoto(
            bytes: [0x89, 0x50, 0x4E, 0x47], filename: 'avatar_test.png'),
        () => MockClient((request) async => http.Response(
            jsonEncode({
              'error': {'code': 'INVALID_TOKEN', 'fieldErrors': {}}
            }),
            401)),
      );

      // The photo must be materialized to a real on-device file (picker
      // paths can be content:// URIs that dart:io cannot render or reopen).
      final queuedPath = await StorageService.getPendingAvatarPath();
      expect(queuedPath,
          '${Directory.systemTemp.path}/agrovercity_pending_avatar.png');
      expect(await File(queuedPath!).readAsBytes(), [0x89, 0x50, 0x4E, 0x47]);
      expect(user.photoUrl, queuedPath);
      final stored = await StorageService.getUser();
      expect(stored!.photoUrl, queuedPath);
    });
  });

  group('flushPendingAvatar', () {
    test('uploads queued file, saves URL, clears the queue', () async {
      await seedSession();
      await StorageService.saveUser(UserModel(
          id: 'u1', name: 'Photo User', phone: '9876543210'));
      await StorageService.savePendingAvatarPath(tempImage.path);

      final ok = await http.runWithClient(
        () => ApiService.flushPendingAvatar(),
        () => MockClient((request) async {
          if (request.url.path == '/v1/uploads') {
            return http.Response(
                jsonEncode([
                  {'url': '/local-uploads/uploads/user_u1/flush.png'}
                ]),
                200);
          }
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode(userJson(body['photoUrl']!.toString())),
              200);
        }),
      );

      expect(ok, isTrue);
      expect(await StorageService.getPendingAvatarPath(), isNull);
      final stored = await StorageService.getUser();
      expect(stored!.photoUrl,
          contains('/local-uploads/uploads/user_u1/flush.png'));
    });

    test('no-op when nothing is queued', () async {
      await seedSession();
      final ok = await http.runWithClient(
        () => ApiService.flushPendingAvatar(),
        () => MockClient(
            (request) async => fail('no HTTP expected when queue is empty')),
      );
      expect(ok, isFalse);
    });
  });

  group('UserAvatar', () {
    testWidgets('renders the bundled asset when no photo is set',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: UserAvatar(
            user: UserModel(id: 'u1', name: '', phone: ''),
            size: 48),
      ));
      expect(find.byType(Image), findsOneWidget);
      final img = tester.widget<Image>(find.byType(Image));
      expect(img.image, isA<AssetImage>());
    });

    testWidgets('renders a network image for server photoUrl', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: UserAvatar(
          user: UserModel(
              id: 'u1',
              name: '',
              phone: '',
              photoUrl: '/local-uploads/uploads/user_u1/abc.png'),
          size: 48,
        ),
      ));
      final img = tester.widget<Image>(find.byType(Image));
      expect(img.image, isA<NetworkImage>());
      expect((img.image as NetworkImage).url,
          'http://65.20.92.22:8000/local-uploads/uploads/user_u1/abc.png');
    });

    testWidgets('renders a file image for a queued on-device photo',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: UserAvatar(
          user: UserModel(
              id: 'u1', name: '', phone: '', photoUrl: tempImage.path),
          size: 48,
        ),
      ));
      final img = tester.widget<Image>(find.byType(Image));
      expect(img.image, isA<FileImage>());
    });
  });
}
