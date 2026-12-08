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

/// My Learning (student side, /academy/my-learning) contract:
/// grouped my-learning surface + My Courses / Saved Courses / My Questions /
/// Chat with Instructor endpoints (swagger /v1/courses*).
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
        accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig', refreshToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig');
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
    List<dynamic>? questions,
    void Function(String path, Map<String, dynamic> body)? onPost,
  }) {
    return MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'POST') {
        onPost?.call(path,
            request.body.isEmpty ? {} : jsonDecode(request.body) as Map<String, dynamic>);
        if (path == '/v1/courses/c1/questions') {
          return http.Response(jsonEncode({'data': {'id': 'q9'}}), 201);
        }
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
        return http.Response(
            jsonEncode({'data': [enrolledCourse], 'page': 1, 'pageSize': 20, 'total': 1}), 200);
      }
      if (path == '/v1/courses/my-learning') {
        return http.Response(jsonEncode(learning ?? groupedLearning()), 200);
      }
      if (path == '/v1/courses/mine') {
        return http.Response(jsonEncode({'data': [enrolledCourse], 'total': 1}), 200);
      }
      if (path == '/v1/courses/my-questions') {
        return http.Response(
            jsonEncode({
              'data': questions ??
                  [
                    {
                      'id': 'q1',
                      'question': 'Kitne din me drip se paudha bharta hai?',
                      'courseTitle': 'Drip Fertigation Mastery',
                      'answered': true,
                      'answers': [
                        {'answer': '5-7 din me farak dikhna shuru.', 'answeredBy': 'Dr. Patil'}
                      ],
                    }
                  ],
              'total': 1,
            }),
            200);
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

    test('getMyCourseQuestions parses answers', () async {
      await seedSession();
      final questions = await http.runWithClient(
        () => ApiService.getMyCourseQuestions(),
        () => apiMock(),
      );
      expect(questions.single['answered'], isTrue);
      expect((questions.single['answers'] as List).single['answeredBy'], 'Dr. Patil');
    });

    test('askCourseQuestion posts question + lessonId and accepts 201', () async {
      await seedSession();
      Map<String, dynamic>? posted;
      await http.runWithClient(
        () => ApiService.askCourseQuestion('c1', 'Drip pressure kitna rakhein?',
            lessonId: 'l3'),
        () => apiMock(onPost: (path, body) => posted = {'path': path, ...body}),
      );
      expect(posted!['path'], '/v1/courses/c1/questions');
      expect(posted!['question'], 'Drip pressure kitna rakhein?');
      expect(posted!['lessonId'], 'l3');
    });

    test('askCourseQuestion surfaces server errors as ApiException', () async {
      await seedSession();
      expect(
        () => http.runWithClient(
          () => ApiService.askCourseQuestion('c1', 'Valid question?'),
          () => MockClient((request) async => http.Response(
              '{"error":{"message":"NOT_ENROLLED","code":"NOT_ENROLLED"}}', 403)),
        ),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', contains('NOT_ENROLLED'))),
      );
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

  group('CoursesPage — My Learning sub-sections', () {
    /// Seeds a session, pumps CoursesPage and runs [body] — everything inside
    /// the mocked-http zone so taps that trigger API calls stay offline.
    Future<void> runCoursesPage(WidgetTester tester, Future<void> Function() body,
        {MockClient? client}) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1400));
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

    testWidgets('My Learning shows My Courses / Saved Courses / My Questions',
        (tester) async {
      await runCoursesPage(tester, () async {
        // Top-level tab → My Learning.
        await tester.tap(find.text('My Learning (1)'));
        await tester.pump();

        // Sub-pills with counts.
        expect(find.text('My Courses (1)'), findsOneWidget);
        expect(find.text('Saved Courses (1)'), findsOneWidget);
        expect(find.text('My Questions (1)'), findsOneWidget);

        // My Courses section: Continue Learning group + enrolled course card.
        expect(find.text('Continue Learning (1)'), findsOneWidget);
        expect(find.text('Free Courses (1)'), findsOneWidget);
        expect(find.text('Drip Fertigation Mastery'), findsWidgets);
        expect(find.text('40%'), findsWidgets);
        expect(find.text('Chat with Instructor'), findsWidgets);
        expect(find.text('Ask Question'), findsWidgets);

        // Saved Courses section.
        await tester.tap(find.text('Saved Courses (1)'));
        await tester.pump();
        expect(find.text('Organic Farming Basics'), findsOneWidget);
        expect(find.text('Enroll for Free'), findsOneWidget);

        // My Questions section: answered Q&A card.
        await tester.tap(find.text('My Questions (1)'));
        await tester.pump();
        expect(find.text('Ask a Question'), findsOneWidget);
        expect(find.text('Kitne din me drip se paudha bharta hai?'), findsOneWidget);
        expect(find.text('ANSWERED'), findsOneWidget);
        expect(find.text('5-7 din me farak dikhna shuru.'), findsOneWidget);
        expect(find.text('Dr. Patil'), findsWidgets);
      });
    });

    testWidgets('Ask Question dialog validates and posts', (tester) async {
      final postedQuestions = <String>[];
      await runCoursesPage(
        tester,
        () async {
          await tester.tap(find.text('My Learning (1)'));
          await tester.pump();

          await tester.tap(find.text('Ask Question').first);
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Ask the Instructor'), findsOneWidget);
          expect(find.text('Post Question'), findsOneWidget);

          // Too-short question → validation toast, no post.
          await tester.enterText(find.byType(TextField).last, 'Hi');
          await tester.tap(find.text('Post Question'));
          await tester.pump();
          expect(find.text('Question must be at least 4 characters.'), findsOneWidget);
          expect(postedQuestions, isEmpty);
          // Let the validation SnackBar enter, time out and fully exit so the
          // success toast is not stuck behind it in the queue.
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(seconds: 5));
          await tester.pump(const Duration(milliseconds: 300));

          // Valid question → posts and closes the dialog.
          await tester.enterText(
              find.byType(TextField).last, 'Drip pressure kitna rakhein?');
          await tester.tap(find.text('Post Question'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Ask the Instructor'), findsNothing);
          expect(postedQuestions, ['Drip pressure kitna rakhein?']);
          expect(
              find.text(
                  'Question posted — the instructor’s answer will appear in My Questions.'),
              findsOneWidget);
          await tester.pump(const Duration(seconds: 5));
        },
        client: apiMock(
            onPost: (path, body) {
              if (path == '/v1/courses/c1/questions') {
                postedQuestions.add(body['question']?.toString() ?? '');
              }
            }),
      );
    });

    testWidgets('empty learning shows the enroll hint', (tester) async {
      await runCoursesPage(
        tester,
        () async {
          await tester.tap(find.text('My Learning (0)'));
          await tester.pump();
          expect(find.text('No enrollments yet'), findsOneWidget);
          await tester.tap(find.text('Saved Courses (0)'));
          await tester.pump();
          expect(find.text('No saved courses'), findsOneWidget);
          await tester.tap(find.text('My Questions (0)'));
          await tester.pump();
          expect(find.text('No questions asked yet'), findsOneWidget);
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
