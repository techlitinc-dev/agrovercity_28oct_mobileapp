import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';
import 'package:agrovercity_mobile/screens/ecosystem/course_contact_dialog.dart';
import 'package:agrovercity_mobile/screens/ecosystem/courses_page.dart';
import 'package:agrovercity_mobile/screens/instructor/academic_studio_page.dart';
import 'package:agrovercity_mobile/screens/instructor/course_builder_page.dart';
import 'package:agrovercity_mobile/screens/instructor/instructor_dashboard_page.dart';
import 'package:agrovercity_mobile/screens/instructor/instructor_router.dart';
import 'package:agrovercity_mobile/screens/instructor/student_chat_desk_page.dart';
import 'package:agrovercity_mobile/screens/instructor/students_roster_page.dart';
import 'package:agrovercity_mobile/screens/kyc_verification_screen.dart';

/// End-to-end widget tests (mocked HTTP) for user request 2026-12-21:
/// - Contact Instructor to Enroll opens chat window (immediately when
///   unlocked; via terms + MPIN unlock dialog when not yet connected).
/// - Chat window available in all services for gurukul instructor / Teacher
///   persona communicating with other users/student personas.
void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Object? body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> paidCourse() => {
        'id': 'crs-paid',
        'title': 'Organic Wheat Masterclass',
        'status': 'published',
        'category': 'Wheat',
        'language': 'hi',
        'accessType': 'paid',
        'priceRupees': 499,
        'currency': 'INR',
        'instructorName': 'Dr. Sharma',
        'instructorId': 'inst-user-1',
      };

  Future<void> pumpPage(
    WidgetTester tester,
    Widget page,
    MockClient mock, {
    Future<void> Function()? act,
    String userId = 'farmer-1',
  }) async {
    final user = UserModel(
      id: userId,
      name: 'Test User',
      phone: '+919999999999',
      activeProfile: 'farmer',
      linkedProfiles: const ['farmer'],
    );
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': fakeAccess,
      'agrovercity_user': jsonEncode(user.toJson()),
    });
    tester.view.physicalSize = const Size(1100, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }, () => mock);
  }

  MockClient catalogBaseMock(Future<http.Response> Function(http.Request req) extra) {
    return MockClient((req) async {
      if (req.method == 'GET' && req.url.path == '/v1/courses') {
        return jsonResp({'data': [paidCourse()], 'total': 1}, 200);
      }
      if (req.url.path == '/v1/courses/my-learning') {
        return jsonResp({'data': [], 'continueLearning': [], 'savedCourses': []}, 200);
      }
      if (req.url.path == '/v1/courses/mine') {
        return jsonResp({'data': []}, 200);
      }
      return extra(req);
    });
  }

  group('Learner — Contact Instructor to Enroll opens chat window', () {
    testWidgets('already-unlocked learner: opens chat window immediately on click, no contact dialog',
        (tester) async {
      var contactPostCalls = 0;
      final mock = catalogBaseMock((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-paid/chat') {
          return jsonResp({'roomId': 'room-already-open'}, 200);
        }
        if (req.url.path == '/v1/courses/crs-paid/chat') return jsonResp({'roomId': 'room-already-open'}, 200);
        if (req.url.path == '/v1/courses/crs-paid/contact-requests') {
          if (req.method == 'POST') contactPostCalls++;
          return jsonResp({'request': null, 'status': 'notRequested'}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-already-open/messages') {
          return jsonResp({'data': [
            {'id': 'm1', 'text': 'Welcome to my course!', 'fromId': 'inst-user-1', 'fromName': 'Dr. Sharma', 'createdAt': '2026-12-21T09:00:00Z'},
          ]}, 200);
        }
        if (req.url.path.endsWith('/read')) return jsonResp({'ok': true}, 200);
        return jsonResp({'data': []}, 200);
      });

      await pumpPage(tester, const CoursesPage(lang: 'en'), mock, act: () async {
        final btn = find.widgetWithText(OutlinedButton, 'Contact Instructor to Enroll');
        await tester.ensureVisible(btn);
        await tester.pump();
        await tester.tap(btn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        expect(contactPostCalls, 0, reason: 'already unlocked -> no contact-request needed');
        expect(find.byType(CourseContactDialog), findsNothing);
        expect(find.byType(ChatThreadPage), findsOneWidget);
        expect(find.text('Chat with Instructor'), findsOneWidget);
        expect(find.textContaining('Dr. Sharma'), findsWidgets);
        expect(find.text('Welcome to my course!'), findsOneWidget);
      });
    });

    testWidgets('locked learner: Contact dialog (terms + MPIN + first message) -> POST contact-requests -> opens chat',
        (tester) async {
      var contactCreated = false;
      Map<String, dynamic>? contactBody;
      Map<String, dynamic>? messageBody;
      final messages = <Map<String, dynamic>>[];

      final mock = catalogBaseMock((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-paid/chat') {
          if (!contactCreated) {
            return jsonResp({
              'error': {'code': 'NOT_ENROLLED', 'message': 'chat with the instructor unlocks after you enrol or contact them', 'fieldErrors': {}},
            }, 403);
          }
          return jsonResp({'roomId': 'room-after-contact'}, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/courses/crs-paid/contact-requests/mine') {
          return jsonResp({'request': null, 'status': 'notRequested'}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-paid/contact-requests') {
          contactBody = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          contactCreated = true;
          return jsonResp({
            'status': 'contacted',
            'chatRoomId': 'room-contact-99',
            'instructorContact': {'name': 'Dr. Sharma', 'phone': '+919800000001'},
            'request': {'id': 'req-x'},
          }, 201);
        }
        if (req.url.path == '/v1/chat/rooms/room-contact-99/messages') {
          if (req.method == 'POST') {
            messageBody = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
            messages.add({
              'id': 'm_new',
              'text': messageBody!['text'],
              'fromId': 'farmer-1',
              'createdAt': '2026-12-21T10:00:00Z',
            });
            return jsonResp(messages.last, 201);
          }
          return jsonResp({'data': messages}, 200);
        }
        if (req.url.path.endsWith('/read')) return jsonResp({'ok': true}, 200);
        return jsonResp({'data': []}, 200);
      });

      await pumpPage(tester, const CoursesPage(lang: 'en'), mock, act: () async {
        final btn = find.widgetWithText(OutlinedButton, 'Contact Instructor to Enroll');
        await tester.ensureVisible(btn);
        await tester.pump();
        await tester.tap(btn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(CourseContactDialog), findsOneWidget);
        expect(find.text('Contact Dr. Sharma'), findsOneWidget);
        expect(find.textContaining('Listed price: INR 499'), findsOneWidget);
        expect(find.textContaining('Agrovercity only connects learners and instructors.'), findsOneWidget);
        expect(find.textContaining('use the web academy'), findsNothing);

        final submit = find.widgetWithText(FilledButton, 'Open Chat Window');
        expect(tester.widget<FilledButton>(submit).onPressed, isNull,
            reason: 'submit disabled before terms + 4-digit MPIN');

        await tester.tap(find.byType(Checkbox));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(
            find.widgetWithText(TextField, 'Enter your 4-digit MPIN *'), '12');
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.widget<FilledButton>(submit).onPressed, isNull, reason: 'MPIN must be 4 digits');

        await tester.enterText(
            find.widgetWithText(TextField, 'Enter your 4-digit MPIN *'), '1234');
        await tester.enterText(
            find.widgetWithText(TextField, 'Message to instructor (optional)'),
            'Namaste sir, I want to enroll');
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);

        await tester.tap(submit);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        expect(contactBody, {
          'termsAccepted': true,
          'termsVersion': '2026-11-01',
          'mpin': '1234',
        });
        expect(messageBody, {'text': 'Namaste sir, I want to enroll'});
        expect(find.byType(ChatThreadPage), findsOneWidget);
        expect(find.text('Namaste sir, I want to enroll'), findsOneWidget);
      });
    });

    testWidgets('existing contact chatRoomId from /contact-requests/mine opens chat without MPIN prompt',
        (tester) async {
      var contactPostCalls = 0;
      final mock = catalogBaseMock((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-paid/chat') {
          return jsonResp({'error': {'code': 'NOT_ENROLLED', 'message': 'chat unlocks after contact'}}, 403);
        }
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-paid/contact-requests') contactPostCalls++;
        if (req.method == 'GET' && req.url.path == '/v1/courses/crs-paid/contact-requests/mine') {
          return jsonResp({
            'status': 'contacted',
            'chatRoomId': 'room-existing-mine',
            'request': {'id': 'r1'},
          }, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-existing-mine/messages') {
          return jsonResp({'data': []}, 200);
        }
        if (req.url.path.endsWith('/read')) return jsonResp({'ok': true}, 200);
        return jsonResp({'data': []}, 200);
      });

      await pumpPage(tester, const CoursesPage(lang: 'en'), mock, act: () async {
        final btn = find.widgetWithText(OutlinedButton, 'Contact Instructor to Enroll');
        await tester.ensureVisible(btn);
        await tester.pump();
        await tester.tap(btn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(contactPostCalls, 0);
        expect(find.byType(CourseContactDialog), findsNothing);
        expect(find.byType(ChatThreadPage), findsOneWidget);
      });
    });

    testWidgets('KYC_REQUIRED error shows server message + Complete KYC button and opens KYC screen',
        (tester) async {
      final mock = catalogBaseMock((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-paid/chat') {
          return jsonResp({'error': {'code': 'NOT_ENROLLED', 'message': 'chat unlocks after contact'}}, 403);
        }
        if (req.method == 'GET' && req.url.path == '/v1/courses/crs-paid/contact-requests/mine') {
          return jsonResp({'request': null, 'status': 'notRequested'}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-paid/contact-requests') {
          return jsonResp({
            'error': {'code': 'KYC_REQUIRED', 'message': 'complete identity KYC before contacting an instructor', 'fieldErrors': {}},
          }, 403);
        }
        return jsonResp({'data': []}, 200);
      });

      await pumpPage(tester, const CoursesPage(lang: 'en'), mock, act: () async {
        final btn = find.widgetWithText(OutlinedButton, 'Contact Instructor to Enroll');
        await tester.ensureVisible(btn);
        await tester.pump();
        await tester.tap(btn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        await tester.tap(find.byType(Checkbox));
        await tester.enterText(find.widgetWithText(TextField, 'Enter your 4-digit MPIN *'), '1234');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.widgetWithText(FilledButton, 'Open Chat Window'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.textContaining('complete identity KYC before contacting an instructor'), findsOneWidget);
        final kycBtn = find.widgetWithText(OutlinedButton, 'Complete KYC');
        expect(kycBtn, findsOneWidget);

        await tester.tap(kycBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(KycVerificationScreen), findsOneWidget);
      });
    });

    testWidgets('paid course with hasAccess is hidden from catalog and shows Chat with Instructor in My Learning',
        (tester) async {
      final course = {...paidCourse(), 'hasAccess': true, 'progressPercent': 25};
      final mock = MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/v1/courses') {
          return jsonResp({'data': [course], 'total': 1}, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/courses/my-learning') {
          return jsonResp({
            'data': [course],
            'paidCourses': [course],
          }, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-paid/chat') {
          return jsonResp({'roomId': 'room-access'}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-access/messages') return jsonResp({'data': []}, 200);
        if (req.url.path.endsWith('/read')) return jsonResp({'ok': true}, 200);
        return jsonResp({'data': []}, 200);
      });

      await pumpPage(tester, const CoursesPage(lang: 'en'), mock, act: () async {
        // Enrolled (hasAccess) course no longer appears in Course Catalog.
        expect(find.text('Contact Instructor to Enroll'), findsNothing);
        expect(find.text(course['title'] as String), findsNothing);

        await tester.tap(find.text('My Learning (1)'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('25%'), findsOneWidget);
        expect(find.text('Continue Learning'), findsOneWidget);

        final chatBtn = find.widgetWithText(OutlinedButton, 'Chat with Instructor').first;
        await tester.ensureVisible(chatBtn);
        await tester.pump();
        await tester.tap(chatBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(ChatThreadPage), findsOneWidget);
      });
    });
  });

  group('Gurukul instructor / Teacher persona — chat window in all services', () {
    Map<String, dynamic> instructorCourse() => {
          'id': 'crs-1',
          'title': 'Instructor Course',
          'status': 'published',
          'modules': const [],
        };

    MockClient instructorMockBase(Future<http.Response> Function(http.Request req) extra) {
      return MockClient((req) async {
        if (req.url.path == '/v1/teachers/courses/mine') {
          return jsonResp({'data': [instructorCourse()], 'total': 1}, 200);
        }
        if (req.url.path == '/v1/teachers/students') {
          return jsonResp({'data': [
            {
              'enrollmentId': 'enr-1',
              'studentId': 'st-1',
              'studentName': 'Ramesh Patil',
              'courseId': 'crs-1',
              'courseTitle': 'Instructor Course',
              'progressPercent': 20,
            },
          ]}, 200);
        }
        if (req.url.path == '/v1/teachers/enquiries') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/teachers/chat/rooms') return jsonResp({'data': []}, 200);
        return extra(req);
      });
    }

    testWidgets('header Student chat icon opens chat desk on Studio, Builder & Dashboard',
        (tester) async {
      final mock = instructorMockBase((req) async => jsonResp({'data': []}, 200));
      for (final page in [
        const AcademicStudioPage(lang: 'en'),
        const CourseBuilderPage(lang: 'en'),
        const InstructorDashboardPage(lang: 'en'),
      ]) {
        await pumpPage(tester, page, mock, act: () async {
          final icon = find.byTooltip('Student chat');
          expect(icon, findsOneWidget, reason: '${page.runtimeType} has header Student chat icon');
          await tester.tap(icon);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.byType(StudentChatDeskPage), findsOneWidget, reason: '${page.runtimeType} opens chat desk');
          expect(find.widgetWithText(TextField, 'Filter by student name'), findsOneWidget);
        });
      }
    });

    testWidgets('Students Roster per-card Chat icon opens 1:1 chat via POST /teachers/chat/open',
        (tester) async {
      Map<String, dynamic>? openBody;
      final mock = instructorMockBase((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/teachers/chat/open') {
          openBody = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          return jsonResp({'roomId': 'dm_st-1_inst-1'}, 201);
        }
        if (req.url.path == '/v1/chat/rooms/dm_st-1_inst-1/messages') {
          return jsonResp({'data': []}, 200);
        }
        if (req.url.path.endsWith('/read')) return jsonResp({'ok': true}, 200);
        return jsonResp({'data': []}, 200);
      });

      await pumpPage(tester, const StudentsRosterPage(lang: 'en'), mock, userId: 'inst-user-1', act: () async {
        await tester.tap(find.byTooltip('Chat with student'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(openBody, {'studentId': 'st-1'});
        expect(find.byType(ChatThreadPage), findsOneWidget);
      });
    });

    testWidgets('Student Chat desk also lists contact-request learners and opens chat via /courses/{id}/chat',
        (tester) async {
      var courseChatCalled = false;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/teachers/students') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/teachers/chat/rooms') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/instructor/enrollment-requests') {
          return jsonResp({
            'data': [
              {
                'requestId': 'req-c1',
                'courseId': 'crs-paid-9',
                'courseTitle': 'Paid Course 9',
                'learnerName': 'Meena Desai',
                'accessStatus': 'none',
                'requestStatus': 'contacted',
              },
            ],
            'total': 1,
            'pendingCount': 1,
          }, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-paid-9/chat') {
          courseChatCalled = true;
          return jsonResp({'roomId': 'room-meena-contact'}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-meena-contact/messages') return jsonResp({'data': []}, 200);
        if (req.url.path.endsWith('/read')) return jsonResp({'ok': true}, 200);
        return jsonResp({'data': []}, 200);
      });

      await pumpPage(tester, const StudentChatDeskPage(lang: 'en'), mock, userId: 'inst-user-1', act: () async {
        expect(find.text('Meena Desai'), findsOneWidget);
        expect(find.text('Students (1)'), findsOneWidget);
        await tester.tap(find.text('Meena Desai'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(courseChatCalled, isTrue);
        expect(find.byType(ChatThreadPage), findsOneWidget);
      });
    });

    testWidgets('router maps Student Chat / Chat / Messages to chat desk; removed routes still false',
        (tester) async {
      late BuildContext ctx;
      final mock = instructorMockBase((req) async => jsonResp({'data': []}, 200));
      await pumpPage(
        tester,
        Builder(builder: (c) {
          ctx = c;
          return const SizedBox.shrink();
        }),
        mock,
        act: () async {
          expect(openInstructorFeature(ctx, 'Student Chat', lang: 'en'), isTrue);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.byType(StudentChatDeskPage), findsOneWidget);
          expect(openInstructorFeature(ctx, 'Live Sessions'), isFalse);
          expect(openInstructorFeature(ctx, 'Assignments'), isFalse);
          expect(openInstructorFeature(ctx, 'Batches'), isFalse);
          expect(openInstructorFeature(ctx, 'Batches & Questions'), isFalse);
        },
      );
    });
  });
}
