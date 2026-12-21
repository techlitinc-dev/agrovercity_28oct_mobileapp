import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/ecosystem/courses_page.dart';
import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Courses (student side, /academy) contract after the 2026-12-18 rebuild:
/// catalog (search + dynamic categories from the actual courses + free/paid
/// filters), My Learning as stacked blocks — "My Courses (N)" (grouped
/// continue/free/paid/awaiting/completed sections) followed by
/// "Saved Courses (N)" — and Chat with Instructor. The My Questions tab and
/// the Ask Question flow were removed entirely (user decision).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const enrolledCourse = {
    'id': 'c1',
    'title': 'Drip Fertigation Mastery',
    'category': 'Irrigation',
    'instructor': 'Dr. Patil',
    'isFree': true,
    'lessonsCount': 12,
    'progressPct': 40,
  };
  const savedCourse = {
    'id': 'c2',
    'title': 'Organic Farming Basics',
    'category': 'Organic',
    'instructor': 'Smt. Deshmukh',
    'isFree': true,
  };

  Map<String, dynamic> groupedLearning() => {
        'data': [enrolledCourse],
        'total': 1,
        'continueLearning': [enrolledCourse],
        'freeCourses': [enrolledCourse],
        'paidCourses': <dynamic>[],
        'awaitingAccess': <dynamic>[],
        'completedCourses': <dynamic>[],
        'savedCourses': [savedCourse],
        'sessions': <dynamic>[],
      };

  Future<void> seedSession() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig');
    await StorageService.saveUser(UserModel(
      id: 'u1',
      name: 'Learner',
      phone: '9876543210',
      activeProfile: 'farmer',
      linkedProfiles: const ['farmer'],
    ));
  }

  MockClient apiMock({
    Map<String, dynamic>? learning,
    List<Map<String, dynamic>>? catalog,
    void Function(String path, Map<String, dynamic> body)? onPost,
  }) {
    return MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'POST') {
        onPost?.call(path,
            request.body.isEmpty ? {} : jsonDecode(request.body) as Map<String, dynamic>);
        if (path == '/v1/courses/c1/chat') {
          return http.Response(jsonEncode({'roomId': 'room-1'}), 200);
        }
        if (path == '/v1/chat/rooms/room-1/messages') {
          return http.Response(
              jsonEncode({'data': {'id': 'm1', 'text': 'Namaste', 'senderId': 'u1'}}), 201);
        }
        if (path == '/v1/chat/rooms/room-1/read') {
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{"error":{"message":"unexpected POST $path"}}', 404);
      }
      if (path == '/v1/courses') {
        final list = catalog ?? [enrolledCourse];
        return http.Response(
            jsonEncode({'data': list, 'page': 1, 'pageSize': 20, 'total': list.length}), 200);
      }
      if (path == '/v1/courses/my-learning') {
        return http.Response(jsonEncode(learning ?? groupedLearning()), 200);
      }
      if (path == '/v1/courses/mine') {
        return http.Response(jsonEncode({'data': [enrolledCourse], 'total': 1}), 200);
      }
      if (path == '/v1/chat/rooms/room-1/messages') {
        return http.Response(
            jsonEncode({
              'data': [
                {'id': 'm0', 'text': 'Hello, doubt solved?', 'senderId': 'teacher-1',
                  'senderName': 'Dr. Patil', 'createdAt': '2026-12-07T09:00:00Z'},
              ]
            }),
            200);
      }
      return http.Response('{"error":{"message":"unexpected GET $path"}}', 404);
    });
  }

  group('My Learning API surface', () {
    test('getMyLearning parses the grouped learner surface', () async {
      await seedSession();
      final grouped = await http.runWithClient(
        () => ApiService.getMyLearning(),
        () => apiMock(),
      );
      expect(grouped['continueLearning']!.single['id'], 'c1');
      expect(grouped['freeCourses']!.single['id'], 'c1');
      expect(grouped['paidCourses'], isEmpty);
      expect(grouped['awaitingAccess'], isEmpty);
      expect(grouped['completedCourses'], isEmpty);
      expect(grouped['savedCourses']!.single['id'], 'c2');
      expect(grouped['all']!.single['id'], 'c1');
    });

    test('getMyLearning tolerates an empty grouped payload', () async {
      await seedSession();
      final grouped = await http.runWithClient(
        () => ApiService.getMyLearning(),
        () => apiMock(learning: {'data': [], 'total': 0}),
      );
      for (final key in [
        'all',
        'continueLearning',
        'freeCourses',
        'paidCourses',
        'awaitingAccess',
        'completedCourses',
        'savedCourses'
      ]) {
        expect(grouped[key], isEmpty, reason: '$key should default to []');
      }
    });

    test('getMyCourses parses {data, total}', () async {
      await seedSession();
      final mine = await http.runWithClient(
        () => ApiService.getMyCourses(),
        () => apiMock(),
      );
      expect(mine.single['title'], 'Drip Fertigation Mastery');
    });

    test('openCourseInstructorChat returns the room payload', () async {
      await seedSession();
      final room = await http.runWithClient(
        () => ApiService.openCourseInstructorChat('c1'),
        () => apiMock(),
      );
      expect(room['roomId'], 'room-1');
    });

    test('chat room messages list/send/mark-read round-trip', () async {
      await seedSession();
      final client = apiMock();
      final messages = await http.runWithClient(
        () => ApiService.getChatRoomMessages('room-1'),
        () => client,
      );
      expect(messages.single['senderName'], 'Dr. Patil');

      Map<String, dynamic>? posted;
      final sent = await http.runWithClient(
        () => ApiService.sendChatRoomMessage('room-1', 'Namaste'),
        () => apiMock(onPost: (path, body) => posted = {'path': path, ...body}),
      );
      expect(posted!['path'], '/v1/chat/rooms/room-1/messages');
      expect(posted!['text'], 'Namaste');
      expect(sent['data']['id'], 'm1');

      final readOk = await http.runWithClient(
        () => ApiService.markChatRoomRead('room-1'),
        () => client,
      );
      expect(readOk, isTrue);
    });
  });

  group('CoursesPage — catalog + My Learning blocks', () {
    /// Seeds a session, pumps CoursesPage and runs [body] — everything inside
    /// the mocked-http zone so taps that trigger API calls stay offline.
    Future<void> runCoursesPage(WidgetTester tester, Future<void> Function() body,
        {MockClient? client}) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(
        () async {
          await tester.pumpWidget(const MaterialApp(home: CoursesPage(lang: 'en')));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          await tester.pump();
          await body();
        },
        () => client ?? apiMock(),
      );
    }

    testWidgets('catalog hides enrolled courses and shows un-enrolled teacher courses + categories',
        (tester) async {
      const unEnrolled = {
        'id': 'c3',
        'title': 'Soil Health Basics',
        'category': 'Soil',
        'instructor': 'Dr. Patil',
        'isFree': true,
        'lessonsCount': 6,
      };
      final client = apiMock(catalog: [enrolledCourse, unEnrolled]);
      await runCoursesPage(tester, () async {
        // Enrolled course (c1, in My Learning) is hidden from Course Catalog;
        // un-enrolled teacher-published course renders with its category.
        expect(find.text('Soil Health Basics'), findsOneWidget);
        expect(find.text('SOIL'), findsOneWidget);
        expect(find.text('Drip Fertigation Mastery'), findsNothing);
        expect(find.text('Enroll for Free'), findsOneWidget);
        // Category dropdown still derives from all live courses (incl. Irrigation).
        await tester.tap(find.text('All'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Soil'), findsWidgets);
        expect(find.text('Irrigation'), findsWidgets);
      }, client: client);
    });

    testWidgets('My Learning shows My Courses and Saved Courses as stacked blocks',
        (tester) async {
      await runCoursesPage(tester, () async {
        await tester.tap(find.text('My Learning (1)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Section headers (no sub-tabs — both blocks render at once).
        expect(find.text('My Courses (1)'), findsOneWidget);
        expect(find.text('Saved Courses (1)'), findsOneWidget);

        // My Courses block: grouped sections + enrolled course card.
        expect(find.text('Continue Learning (1)'), findsOneWidget);
        expect(find.text('Free Courses (1)'), findsOneWidget);
        expect(find.text('Drip Fertigation Mastery'), findsWidgets);
        expect(find.text('40%'), findsWidgets);
        expect(find.text('Chat with Instructor'), findsWidgets);

        // Saved Courses block below, no tapping required.
        expect(find.text('Organic Farming Basics'), findsOneWidget);
        expect(find.text('Enroll for Free'), findsOneWidget);

        // My Questions / Ask Question are gone everywhere.
        expect(find.text('My Questions (1)'), findsNothing);
        expect(find.text('Ask Question'), findsNothing);
        expect(find.text('Ask a Question'), findsNothing);
      });
    });

    testWidgets('empty learning shows both block hints without sub-tabs',
        (tester) async {
      await runCoursesPage(
        tester,
        () async {
          await tester.tap(find.text('My Learning (0)'));
          await tester.pump();
          expect(find.text('My Courses (0)'), findsOneWidget);
          expect(find.text('No enrollments yet'), findsOneWidget);
          expect(find.text('Saved Courses (0)'), findsOneWidget);
          expect(find.text('No saved courses'), findsOneWidget);
          expect(find.text('My Questions'), findsNothing);
        },
        client: MockClient((request) async {
          final path = request.url.path;
          if (path == '/v1/courses/my-learning') {
            return http.Response(
                '{"data":[],"total":0,"continueLearning":[],"freeCourses":[],'
                '"paidCourses":[],"awaitingAccess":[],"completedCourses":[],'
                '"savedCourses":[],"sessions":[]}',
                200);
          }
          return http.Response('{"data":[],"total":0}', 200);
        }),
      );
    });
  });
}
