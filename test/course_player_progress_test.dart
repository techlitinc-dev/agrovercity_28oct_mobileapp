import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';
import 'package:agrovercity_mobile/screens/ecosystem/course_player_page.dart';
import 'package:agrovercity_mobile/screens/instructor/certificate_preview_page.dart';
import 'package:agrovercity_mobile/screens/instructor/student_chat_desk_page.dart';

void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Object body, int status) => http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  Future<void> pumpPage(
    WidgetTester tester,
    Widget page,
    MockClient mock, {
    Future<void> Function()? act,
  }) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': fakeAccess,
      'agrovercity_user': jsonEncode({
        'id': 'u1',
        'name': 'Learner',
        'phone': '+919999999999',
        'activeProfile': 'farmer',
      }),
    });
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await act?.call();
    }, () => mock);
  }

  group('CoursePlayerPage (student progress linked to lessons & certificate)', () {
    testWidgets('loads /learn + /progress, marks lesson complete/incomplete, updates % and remaining',
        (tester) async {
      final completed = <String>{'l1'};
      final postedBodies = <Map<String, dynamic>>[];

      Map<String, dynamic> learnPayload() => {
            'id': 'c1',
            'title': 'Drip Fertigation Mastery',
            'instructorName': 'Dr. Patil',
            'modules': [
              {
                'id': 'm1',
                'title': 'Basics',
                'order': 1,
                'lessons': [
                  {'id': 'l1', 'title': 'Intro to Drip', 'kind': 'video', 'durationMinutes': 10, 'order': 1},
                  {'id': 'l2', 'title': 'Emitters Setup', 'kind': 'pdf', 'durationMinutes': 15, 'order': 2,
                   'mediaUrl': 'https://example.com/emitters.pdf',
                   'resources': [{'title': 'Emitter chart', 'downloadUrl': 'https://example.com/chart.pdf', 'fileType': 'pdf'}]},
                ],
              },
              {
                'id': 'm2',
                'title': 'Advanced',
                'order': 2,
                'lessons': [
                  {'id': 'l3', 'title': 'Fertigation Schedule', 'kind': 'audio', 'durationMinutes': 12, 'order': 1,
                   'mediaUrl': 'https://example.com/fert.mp3'},
                ],
              },
            ],
            'userProgress': {
              'completedLessonIds': completed.toList(),
              'progressPercent': (completed.length * 100 / 3).round(),
              'certificateId': completed.length == 3 ? 'CERT-9' : null,
            },
          };

      Map<String, dynamic> progressPayload() => {
            'completedLessons': completed.length,
            'totalLessons': 3,
            'remainingLessons': 3 - completed.length,
            'modulesRemaining': completed.contains('l3') ? 0 : 1,
            'progressPercent': (completed.length * 100 / 3).round(),
            if (completed.length == 3) 'certificateId': 'CERT-9',
          };

      final mock = MockClient((req) async {
        if (req.url.path == '/v1/courses/c1/learn') return jsonResp(learnPayload(), 200);
        if (req.url.path == '/v1/courses/c1/progress') return jsonResp(progressPayload(), 200);
        final m = RegExp(r'^/v1/courses/c1/lessons/(l\d)/progress$').firstMatch(req.url.path);
        if (m != null && req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          postedBodies.add({'lessonId': m.group(1), ...body});
          if (body['completed'] == true) {
            completed.add(m.group(1)!);
          } else {
            completed.remove(m.group(1));
          }
          return jsonResp({
            'completedLessonIds': completed.toList(),
            'progressPercent': (completed.length * 100 / 3).round(),
            if (completed.length == 3) 'certificateId': 'CERT-9',
          }, 200);
        }
        return jsonResp({'error': 'unexpected ${req.method} ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const CoursePlayerPage(courseId: 'c1', lang: 'en'), mock, act: () async {
        expect(find.text('Drip Fertigation Mastery'), findsOneWidget);
        // Starts on first incomplete lesson (l2).
        expect(find.textContaining('Lesson 2 of 3'), findsOneWidget);
        expect(find.text('Emitters Setup'), findsWidgets);
        expect(find.text('33%'), findsWidgets);
        expect(find.textContaining('1 / 3 lessons completed'), findsOneWidget);
        expect(find.textContaining('2 lessons remaining · 1 modules remaining'), findsOneWidget);
        expect(find.text('Emitter chart (PDF)'), findsOneWidget);

        // Mark l2 complete -> 67%, advances to l3.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Mark complete'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(postedBodies.last, {'lessonId': 'l2', 'completed': true});
        expect(find.text('67%'), findsWidgets);
        expect(find.text('Fertigation Schedule'), findsWidgets);
        expect(find.textContaining('1 lessons remaining · 1 modules remaining'), findsOneWidget);

        // Mark l3 complete -> 100%, View Certificate button appears.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Mark complete'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(postedBodies.last, {'lessonId': 'l3', 'completed': true});
        expect(find.text('100%'), findsWidgets);
        expect(find.textContaining('Course completed!'), findsOneWidget);
        expect(find.text('View Course Completion Certificate'), findsOneWidget);

        // Mark l3 incomplete -> back to 67%, certificate button hidden.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Mark incomplete'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(postedBodies.last, {'lessonId': 'l3', 'completed': false});
        expect(find.text('67%'), findsWidgets);
        expect(find.text('View Course Completion Certificate'), findsNothing);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('View Course Completion Certificate opens CertificatePreviewPage when certificateId issued',
        (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/courses/c1/learn') {
          return jsonResp({
            'id': 'c1',
            'title': 'Drip Fertigation Mastery',
            'instructorName': 'Dr. Patil',
            'modules': [
              {'id': 'm1', 'title': 'M1', 'order': 1, 'lessons': [
                {'id': 'l1', 'title': 'Only Lesson', 'kind': 'video', 'durationMinutes': 5, 'order': 1},
              ]},
            ],
            'userProgress': {'completedLessonIds': ['l1'], 'progressPercent': 100, 'certificateId': 'CERT-9'},
          }, 200);
        }
        if (req.url.path == '/v1/courses/c1/progress') {
          return jsonResp({'completedLessons': 1, 'totalLessons': 1, 'progressPercent': 100, 'certificateId': 'CERT-9'}, 200);
        }
        if (req.url.path == '/v1/courses/c1/certificate') {
          return jsonResp({'certificateId': 'CERT-9', 'courseTitle': 'Drip Fertigation Mastery'}, 200);
        }
        if (req.url.path == '/v1/teachers/certificates/CERT-9/download') {
          return jsonResp({
            'certificateId': 'CERT-9',
            'recipientName': 'Learner',
            'courseTitle': 'Drip Fertigation Mastery',
            'instructorName': 'Dr. Patil',
            'issuedAt': '2026-12-21T10:00:00Z',
            'institution': 'GyanSetu Digital Krishi Gurukul',
            'platform': 'Agrovercity',
            'fingerprintSha256': 'a' * 64,
            'verificationUrl': 'https://agrovercity.com/verify/cert/CERT-9',
          }, 200);
        }
        if (req.url.path == '/v1/teachers/certificates/verify/CERT-9') {
          return jsonResp({'isValid': true, 'certificateId': 'CERT-9', 'credential': null, 'revoked': null}, 200);
        }
        return jsonResp({'error': 'unexpected ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const CoursePlayerPage(courseId: 'c1', lang: 'en'), mock, act: () async {
        expect(find.text('100%'), findsWidgets);
        final btn = find.text('View Course Completion Certificate');
        await tester.ensureVisible(btn);
        await tester.tap(btn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(CertificatePreviewPage), findsOneWidget);
        expect(find.text('Learner'), findsWidgets);
        expect(find.text('CERT-9'), findsWidgets);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Instructor chat opening fixes', () {
    testWidgets('StudentChatDeskPage uses existing roomId directly without calling locked /teachers/chat/open',
        (tester) async {
      var teacherOpenCalls = 0;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/teachers/students') {
          return jsonResp({'data': [
            {'studentId': 'st-9', 'studentName': 'Meena Desai', 'courseId': 'c9', 'courseTitle': 'Paid 9'},
          ]}, 200);
        }
        if (req.url.path == '/v1/teachers/chat/rooms') {
          return jsonResp({'data': [
            {'id': 'dm_st-9_inst-1', 'studentId': 'st-9', 'studentName': 'Meena Desai'},
          ]}, 200);
        }
        if (req.url.path == '/v1/instructor/enrollment-requests') {
          return jsonResp({'data': [], 'total': 0, 'pendingCount': 0}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/teachers/chat/open') {
          teacherOpenCalls++;
          return jsonResp({'error': {'code': 'CHAT_LOCKED_FOR_ENROLLMENT', 'message': 'locked'}}, 403);
        }
        if (req.url.path == '/v1/chat/rooms/dm_st-9_inst-1') return jsonResp({'id': 'dm_st-9_inst-1'}, 200);
        if (req.url.path == '/v1/chat/rooms/dm_st-9_inst-1/messages') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/chat/rooms/dm_st-9_inst-1/read') return jsonResp({'ok': true}, 200);
        return jsonResp({'error': 'unexpected ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const StudentChatDeskPage(lang: 'en'), mock, act: () async {
        await tester.tap(find.text('Meena Desai'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(teacherOpenCalls, 0);
        expect(find.byType(ChatThreadPage), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('locked contact chat surfaces real server error instead of swallowing it', (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/teachers/students') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/teachers/chat/rooms') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/instructor/enrollment-requests') {
          return jsonResp({
            'data': [
              {'requestId': 'r1', 'courseId': 'cp', 'courseTitle': 'Paid', 'learnerName': 'Asha', 'requestStatus': 'contacted'},
            ],
          }, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/courses/cp/chat') {
          return jsonResp({'error': {'code': 'NOT_ENROLLED', 'message': 'chat with the instructor unlocks after you enrol or contact them'}}, 403);
        }
        if (req.method == 'POST' && req.url.path == '/v1/teachers/chat/open') {
          return jsonResp({'error': {'code': 'CHAT_LOCKED_FOR_ENROLLMENT', 'message': 'chat unlocks after enrolment'}}, 403);
        }
        return jsonResp({'data': []}, 200);
      });

      await pumpPage(tester, const StudentChatDeskPage(lang: 'en'), mock, act: () async {
        await tester.tap(find.text('Asha'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.textContaining('chat with the instructor unlocks after you enrol or contact them'), findsOneWidget);
        expect(find.byType(ChatThreadPage), findsNothing);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });
}
