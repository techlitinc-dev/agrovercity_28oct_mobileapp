import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/instructor/academic_studio_page.dart';
import 'package:agrovercity_mobile/screens/instructor/batches_questions_page.dart';
import 'package:agrovercity_mobile/screens/instructor/enrollment_requests_page.dart';
import 'package:agrovercity_mobile/screens/instructor/instructor_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/instructor/instructor_tools_pages.dart';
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
        'priceRupees': 499,
        'modulesCount': 4,
        'lessonsCount': 12,
        'enrollmentsCount': 25,
        'rating': 4.6,
      };

  Map<String, dynamic> question() => {
        'id': 'q-1',
        'question': 'Which NPK ratio for basal dose?',
        'askedBy': 'Ramesh Patil',
        'answered': false,
      };

  Future<http.Response> handleInstructor(http.Request req) async {
    switch (req.url.path) {
      case '/v1/teachers/home':
        return jsonResp({
          'profile': {'name': 'Dev instructor', 'headline': 'Agronomy Specialist'},
          'verification': {'identityVerified': true, 'expertiseVerified': true},
          'stats': {'totalCourses': 2, 'publishedCourses': 1, 'totalStudents': 25, 'totalEnrolments': 30},
        }, 200);
      case '/v1/teachers/earnings':
        return jsonResp({
          'grossPaisa': 200000, 'commissionPaisa': 30000, 'netPaisa': 170000,
          'commissionPct': 15, 'nextPayoutDate': '2026-12-14', 'onHold': true,
        }, 200);
      case '/v1/teachers/analytics':
        return jsonResp({'coursesCount': 2, 'studentsCount': 25}, 200);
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
            {'id': 'st-1', 'name': 'Ramesh Patil', 'courseTitle': 'Modern Agronomy 101', 'progressPct': 60},
          ],
        }, 200);
      case '/v1/teachers/batches':
        return jsonResp({
          'data': [{'id': 'b-1', 'name': 'Morning Batch A', 'studentsCount': 12, 'schedule': 'Mon–Fri 7am'}],
        }, 200);
      case '/v1/teachers/assignments':
        return jsonResp({
          'data': [
            {'id': 'as-1', 'title': 'Soil test report', 'studentName': 'Ramesh Patil', 'status': 'submitted'},
          ],
        }, 200);
      case '/v1/teachers/me':
        return jsonResp({'name': 'Dev instructor', 'headline': 'Agronomy Specialist'}, 200);
      case '/v1/courses/crs-1/questions':
        return jsonResp({'data': [question()]}, 200);
      case '/v1/courses/crs-1/curriculum':
        return jsonResp({'modules': [{'id': 'm-1', 'title': 'Soil Science'}]}, 200);
      default:
        return jsonResp({'error': {'code': 'X'}}, 500);
    }
  }

  MockClient instructorMock() => MockClient(handleInstructor);

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': fakeAccess});
    tester.view.physicalSize = const Size(900, 1900);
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
    testWidgets('three stat cards + Go-to links; no earnings block', (tester) async {
      await pumpPage(tester, const InstructorDashboardPage(), act: () async {
        expect(find.text('My courses'), findsOneWidget); // stat label (value 1)
        expect(find.text('Students'), findsOneWidget);
        expect(find.text('Open enquiries'), findsOneWidget);
        expect(find.text('Go to'), findsOneWidget);
        expect(find.text('Academic Studio'), findsOneWidget);
        expect(find.text('Course Builder'), findsOneWidget);
        expect(find.text('Batches & Questions'), findsOneWidget);
        expect(find.text('Earnings'), findsNothing);
        expect(find.text('Dev instructor'), findsNothing); // profile card removed
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('AcademicStudioPage', () {
    testWidgets('create course + learner view + My Courses + console modules',
        (tester) async {
      await pumpPage(tester, const AcademicStudioPage(), act: () async {
        expect(find.text('Create Course'), findsOneWidget);
        expect(find.text('Learner view'), findsOneWidget);
        expect(find.text('My Courses (1)'), findsOneWidget);
        expect(find.text('Modern Agronomy 101'), findsOneWidget);
        expect(find.text('Console Modules'), findsOneWidget);
        expect(find.text('Enrollment Requests'), findsOneWidget);
        expect(find.text('Course Learners'), findsOneWidget);
        expect(find.text('Questions Desk'), findsOneWidget);
        expect(find.text('Live Sessions'), findsOneWidget);
        expect(find.text('Assignments'), findsOneWidget);
        expect(find.text('Certificates'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('create course sheet posts to /v1/courses then auto-publishes (PUT status)',
        (tester) async {
      String? createBody;
      String? publishBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/courses') {
          createBody = req.body;
          return jsonResp({'id': 'crs-2', 'title': 'Tomato Protection Masterclass'}, 201);
        }
        // 2026-12-18: the sheet publishes right after create so the course
        // reaches the student catalog (server creates `pendingReview`; the
        // catalog only serves `published`).
        if (req.method == 'PUT' && req.url.path == '/v1/courses/crs-2') {
          publishBody = req.body;
          return jsonResp({'id': 'crs-2', 'status': 'published'}, 200);
        }
        return handleInstructor(req);
      });
      await pumpPage(tester, const AcademicStudioPage(), mock: mock, act: () async {
        await tester.tap(find.text('Create Course'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(
            find.widgetWithText(TextField, 'Course title *'), 'Tomato Protection Masterclass');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text('Create & Open Builder'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(createBody, isNotNull);
        expect(jsonDecode(createBody!), {
          'title': 'Tomato Protection Masterclass',
          'category': 'General',
          'accessType': 'free',
          'priceRupees': 0,
          'language': 'hi',
        });
        expect(publishBody, isNotNull, reason: 'create must auto-publish');
        expect(jsonDecode(publishBody!), {'status': 'published'});
        expect(find.textContaining('visible in the Courses catalog'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('BatchesQuestionsPage', () {
    testWidgets('unanswered question + answer posts', (tester) async {
      String? answerBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-1/questions/q-1/answers') {
          answerBody = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handleInstructor(req);
      });
      await pumpPage(tester, const BatchesQuestionsPage(), mock: mock, act: () async {
        expect(find.text('Which NPK ratio for basal dose?'), findsOneWidget);
        expect(find.text('Unanswered'), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, 'Answer'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.enterText(
            find.widgetWithText(TextField, 'Your answer *'), 'Use 10-26-26 basal…');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text('Send Answer'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(answerBody, isNotNull);
        expect(jsonDecode(answerBody!), {'answer': 'Use 10-26-26 basal…'});
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('batches tab lists batch with schedule', (tester) async {
      await pumpPage(tester, const BatchesQuestionsPage(initialTab: 1));
      expect(find.text('Morning Batch A'), findsOneWidget);
      expect(find.text('12 students · Mon–Fri 7am'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('EnrollmentRequestsPage', () {
    testWidgets('accept action posts to enquiries/{id}/accept', (tester) async {
      String? path;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path.startsWith('/v1/teachers/enquiries/')) {
          path = req.url.path;
          return jsonResp({'ok': true}, 200);
        }
        return handleInstructor(req);
      });
      await pumpPage(tester, const EnrollmentRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Accept'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(path, '/v1/teachers/enquiries/en-1/accept');
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('StudentsRosterPage', () {
    testWidgets('roster card + certificate issue posts', (tester) async {
      String? issuePath;
      final mock = MockClient((req) async {
        if (req.method == 'POST' &&
            req.url.path == '/v1/teachers/courses/crs-1/students/st-1/certificate') {
          issuePath = req.url.path;
          return jsonResp({'ok': true}, 200);
        }
        return handleInstructor(req);
      });
      await pumpPage(tester, const StudentsRosterPage(), mock: mock, act: () async {
        expect(find.text('Ramesh Patil'), findsOneWidget);
        await tester.tap(find.byTooltip('Issue certificate'));
        await tester.pump(const Duration(milliseconds: 400));
        // Pick the course in the dialog and issue.
        // Single course is pre-selected — tap Issue directly.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Issue'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(issuePath, '/v1/teachers/courses/crs-1/students/st-1/certificate');
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Assignments tool', () {
    testWidgets('grade dialog validates marks and posts', (tester) async {
      String? gradeBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/teachers/assignments/as-1/grade') {
          gradeBody = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handleInstructor(req);
      });
      await pumpPage(tester, const InstructorAssignmentsPage(), mock: mock, act: () async {
        expect(find.text('Soil test report'), findsOneWidget);
        await tester.tap(find.text('Grade'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(find.widgetWithText(TextField, 'Marks (0-100) *'), '150');
        await tester.tap(find.text('Submit'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(gradeBody, isNull); // out of range
        await tester.enterText(find.widgetWithText(TextField, 'Marks (0-100) *'), '85');
        await tester.tap(find.text('Submit'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(gradeBody, isNotNull);
        expect(jsonDecode(gradeBody!), {'marks': 85});
      });
      await tester.pumpWidget(const SizedBox());
    });
  });
}
