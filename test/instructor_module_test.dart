import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/instructor/academic_studio_page.dart';
import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';
import 'package:agrovercity_mobile/screens/instructor/enrollment_requests_page.dart';
import 'package:agrovercity_mobile/screens/instructor/instructor_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/instructor/students_roster_page.dart';

/// Gurukul Instructor module pages (docs/10) against a mocked
/// /v1/teachers/* + /v1/courses/* backend.
void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> course() => {
        'id': 'crs-1',
        'title': 'Modern Agronomy 101',
        'status': 'published',
        'category': 'Agronomy',
        'language': 'hi',
        'priceRupees': 499,
        'modules': [
          {
            'id': 'm-1',
            'title': 'Soil Science',
            'order': 1,
            'lessons': [
              {'id': 'l-1', 'title': 'Soil basics', 'kind': 'video', 'durationMinutes': 10},
              {'id': 'l-2', 'title': 'NPK notes', 'kind': 'pdf', 'durationMinutes': 5},
            ],
          },
        ],
        'enrollmentsCount': 25,
        'rating': 4.6,
      };

  Future<http.Response> handleInstructor(http.Request req) async {
    switch (req.url.path) {
      case '/v1/teachers/courses/mine':
        return jsonResp({'data': [course()]}, 200);
      case '/v1/teachers/enquiries':
        return jsonResp({
          'data': [
            {'id': 'en-1', 'name': 'Sunita Kadam', 'courseTitle': 'Modern Agronomy 101', 'message': 'Batch timing?', 'status': 'open'},
          ],
        }, 200);
      case '/v1/teachers/students':
        return jsonResp({
          'data': [
            {
              'enrollmentId': 'st-1_crs-1',
              'studentId': 'st-1',
              'studentName': 'Ramesh Patil',
              'courseId': 'crs-1',
              'courseTitle': 'Modern Agronomy 101',
              'progressPercent': 60,
              'isCompleted': false,
              'certificateId': null,
              'accessStatus': 'granted',
            },
          ],
        }, 200);
      case '/v1/courses/crs-1':
        if (req.method == 'GET') return jsonResp(course(), 200);
        break;
      default:
        break;
    }
    return jsonResp({'error': {'code': 'X'}}, 500);
  }

  MockClient instructorMock() => MockClient(handleInstructor);

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': fakeAccess});
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, () => mock ?? instructorMock());
  }

  group('InstructorDashboardPage', () {
    testWidgets('three stat cards + Go-to links; batches/assignments removed', (tester) async {
      await pumpPage(tester, const InstructorDashboardPage(), act: () async {
        expect(find.text('My courses'), findsOneWidget);
        expect(find.text('Students'), findsOneWidget);
        expect(find.text('Open enquiries'), findsOneWidget);
        expect(find.text('Go to'), findsOneWidget);
        expect(find.text('Academic Studio'), findsOneWidget);
        expect(find.text('Course Builder'), findsOneWidget);
        expect(find.text('Questions Desk'), findsOneWidget);
        expect(find.text('Batches & Questions'), findsNothing);
        expect(find.text('Live Sessions'), findsNothing);
        expect(find.text('Assignments'), findsNothing);
        expect(find.text('Earnings'), findsNothing);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('AcademicStudioPage', () {
    testWidgets('compact + add course + My Courses + 4 aligned console modules, removed items absent',
        (tester) async {
      await pumpPage(tester, const AcademicStudioPage(), act: () async {
        expect(find.text('Create Course'), findsNothing);
        expect(find.text('Learner view'), findsNothing);
        expect(find.byTooltip('Add course'), findsOneWidget);
        expect(find.text('My Courses (1)'), findsOneWidget);
        expect(find.text('Modern Agronomy 101'), findsOneWidget);
        expect(find.textContaining('1 modules · 2 lessons'), findsOneWidget);
        expect(find.text('Console Modules'), findsOneWidget);
        expect(find.text('Enrollment Requests'), findsOneWidget);
        expect(find.text('Course Learners'), findsOneWidget);
        expect(find.text('Questions Desk'), findsOneWidget);
        expect(find.text('Certificates'), findsOneWidget);
        expect(find.text('Live Sessions'), findsNothing);
        expect(find.text('Assignments'), findsNothing);
        expect(find.text('Batches & Questions'), findsNothing);
        expect(find.text('New Batch'), findsNothing);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('create via compact + posts modules & checks real GET status (pending admin review toast)',
        (tester) async {
      String? createBody;
      String? publishBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/courses') {
          createBody = req.body;
          return jsonResp({'id': 'crs-2', 'title': 'Tomato Protection Masterclass', 'status': 'pendingReview'}, 201);
        }
        if (req.method == 'PUT' && req.url.path == '/v1/courses/crs-2') {
          publishBody = req.body;
          // Real server behavior (live-verified): ignores teacher published.
          return jsonResp({'id': 'crs-2', 'status': 'pendingReview'}, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/courses/crs-2') {
          return jsonResp({'id': 'crs-2', 'status': 'pendingReview', 'modules': []}, 200);
        }
        return handleInstructor(req);
      });
      await pumpPage(tester, const AcademicStudioPage(), mock: mock, act: () async {
        await tester.tap(find.byTooltip('Add course'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.enterText(
            find.widgetWithText(TextField, 'Course title *'), 'Tomato Protection Masterclass');
        await tester.pump(const Duration(milliseconds: 200));
        final submit = find.widgetWithText(FilledButton, 'Create Course');
        await tester.ensureVisible(submit);
        await tester.pump();
        await tester.tap(submit);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900));
        expect(createBody, isNotNull);
        expect(jsonDecode(createBody!), {
          'title': 'Tomato Protection Masterclass',
          'category': 'General',
          'accessType': 'free',
          'priceRupees': 0,
          'language': 'hi',
          'modules': <dynamic>[],
        });
        expect(publishBody, isNotNull);
        expect(jsonDecode(publishBody!), {'status': 'published'});
        // Honest amber toast — never claims published when server kept pendingReview.
        expect(find.textContaining('pending admin review'), findsOneWidget);
        expect(find.textContaining('visible in the Courses catalog'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    });

    testWidgets('create shows published toast only when server GET confirms published', (tester) async {
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/courses') {
          return jsonResp({'id': 'crs-2', 'status': 'pendingReview'}, 201);
        }
        if (req.method == 'PUT' && req.url.path == '/v1/courses/crs-2') {
          return jsonResp({'id': 'crs-2', 'status': 'published'}, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/courses/crs-2') {
          return jsonResp({'id': 'crs-2', 'status': 'published'}, 200);
        }
        return handleInstructor(req);
      });
      await pumpPage(tester, const AcademicStudioPage(), mock: mock, act: () async {
        await tester.tap(find.byTooltip('Add course'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.enterText(
            find.widgetWithText(TextField, 'Course title *'), 'Tomato Protection Masterclass');
        await tester.pump(const Duration(milliseconds: 200));
        final submit = find.widgetWithText(FilledButton, 'Create Course');
        await tester.ensureVisible(submit);
        await tester.pump();
        await tester.tap(submit);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900));
        expect(find.textContaining('visible in the Courses catalog'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });
    });
  });

  group('EnrollmentRequestsPage (paid-course contact requests)', () {
    List<Map<String, dynamic>> contactRequests() => [
          {
            'requestId': 'req-1',
            'courseId': 'crs-1',
            'courseTitle': 'Modern Agronomy 101',
            'learnerName': 'Sunita Kadam',
            'learnerIdentityVerified': true,
            'learnerContact': {'phone': '+919811122233', 'whatsapp': '919811122233'},
            'priceRupees': 499,
            'currency': 'INR',
            'requestedAt': '2026-12-21T06:00:00Z',
            'accessStatus': 'none',
            'requestStatus': 'contacted',
          },
        ];

    testWidgets('lists /v1/instructor/enrollment-requests rows + pending banner (not /teachers/enquiries)',
        (tester) async {
      var enquiriesCalled = false;
      final rows = contactRequests();
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/teachers/enquiries') {
          enquiriesCalled = true;
          return jsonResp({'data': []}, 200);
        }
        if (req.url.path == '/v1/instructor/enrollment-requests') {
          return jsonResp({'data': rows, 'total': rows.length, 'pendingCount': 1}, 200);
        }
        return jsonResp({'data': []}, 200);
      });
      await pumpPage(tester, const EnrollmentRequestsPage(), mock: mock, act: () async {
        expect(enquiriesCalled, isFalse);
        expect(find.text('Sunita Kadam'), findsOneWidget);
        expect(find.text('Waiting for access grant'), findsOneWidget);
        expect(find.textContaining('1 request(s) waiting for you to grant access'), findsOneWidget);
        expect(find.text('Chat'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Chat button opens ChatThreadPage via POST /courses/{courseId}/chat',
        (tester) async {
      var courseChatCalled = false;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-1/chat') {
          courseChatCalled = true;
          return jsonResp({'roomId': 'room-er-1'}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-er-1/messages') {
          return jsonResp({'data': [
            {'id': 'm1', 'text': 'Please share fee details', 'fromId': 'learner-1', 'createdAt': '2026-12-21T10:00:00Z'},
          ]}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-er-1/read') {
          return jsonResp({'ok': true}, 200);
        }
        if (req.url.path == '/v1/instructor/enrollment-requests') {
          return jsonResp({'data': contactRequests(), 'total': 1, 'pendingCount': 1}, 200);
        }
        return jsonResp({'data': []}, 200);
      });
      await pumpPage(tester, const EnrollmentRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.widgetWithText(ElevatedButton, 'Chat'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(courseChatCalled, isTrue);
        expect(find.byType(ChatThreadPage), findsOneWidget);
        expect(find.text('Please share fee details'), findsOneWidget);
        Navigator.of(tester.element(find.byType(ChatThreadPage))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpWidget(const SizedBox());
      });
    });

    testWidgets('Grant Course Access requires ack checkbox and posts paymentReceivedAck body',
        (tester) async {
      String? grantPath;
      Map<String, dynamic>? grantBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/instructor/enrollment-requests/req-1/grant') {
          grantPath = req.url.path;
          grantBody = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          return jsonResp({'success': true, 'alreadyGranted': false}, 200);
        }
        if (req.url.path == '/v1/instructor/enrollment-requests') {
          return jsonResp({'data': contactRequests(), 'total': 1, 'pendingCount': 1}, 200);
        }
        return jsonResp({'data': []}, 200);
      });
      await pumpPage(tester, const EnrollmentRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.widgetWithText(ElevatedButton, 'Grant Course Access'));
        await tester.pump(const Duration(milliseconds: 400));
        final dlgBtn = find.descendant(
            of: find.byType(AlertDialog), matching: find.widgetWithText(ElevatedButton, 'Grant Course Access'));
        expect(tester.widget<ElevatedButton>(dlgBtn).onPressed, isNull,
            reason: 'submit disabled until payment ack checkbox ticked');

        await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(Checkbox)));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.enterText(
            find.widgetWithText(TextField, 'External payment reference (optional)'), 'UPI-12345');
        await tester.enterText(find.widgetWithText(TextField, 'Private note (optional)'), 'Paid in cash');
        await tester.tap(dlgBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(grantPath, '/v1/instructor/enrollment-requests/req-1/grant');
        expect(grantBody, {
          'paymentReceivedAck': true,
          'externalPaymentRef': 'UPI-12345',
          'instructorNote': 'Paid in cash',
        });
        await tester.pumpWidget(const SizedBox());
      });
    });

    testWidgets('Dismiss confirm posts dismiss endpoint and refreshes list',
        (tester) async {
      String? dismissPath;
      final rows = contactRequests();
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/instructor/enrollment-requests/req-1/dismiss') {
          dismissPath = req.url.path;
          rows.clear();
          return jsonResp({'ok': true}, 200);
        }
        if (req.url.path == '/v1/instructor/enrollment-requests') {
          return jsonResp({'data': rows, 'total': rows.length, 'pendingCount': rows.length}, 200);
        }
        return jsonResp({'data': []}, 200);
      });
      await pumpPage(tester, const EnrollmentRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.widgetWithText(OutlinedButton, 'Dismiss'));
        await tester.pump(const Duration(milliseconds: 400));
        final confirmBtn = find.descendant(
            of: find.byType(AlertDialog), matching: find.widgetWithText(ElevatedButton, 'Dismiss'));
        await tester.tap(confirmBtn);
        await tester.pump(const Duration(milliseconds: 500));
        expect(dismissPath, '/v1/instructor/enrollment-requests/req-1/dismiss');
        expect(find.text('Sunita Kadam'), findsNothing);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('StudentsRosterPage', () {
    testWidgets('roster card maps server keys + certificate issue posts to studentId', (tester) async {
      String? issuePath;
      final mock = MockClient((req) async {
        if (req.method == 'POST' &&
            req.url.path == '/v1/teachers/courses/crs-1/students/st-1/certificate') {
          issuePath = req.url.path;
          return jsonResp({'certificateId': 'CERT-1', 'success': true}, 200);
        }
        return handleInstructor(req);
      });
      await pumpPage(tester, const StudentsRosterPage(), mock: mock, act: () async {
        expect(find.text('Ramesh Patil'), findsOneWidget);
        await tester.tap(find.byTooltip('Issue certificate'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Issue'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(issuePath, '/v1/teachers/courses/crs-1/students/st-1/certificate');
      });
      await tester.pumpWidget(const SizedBox());
    });
  });
}
