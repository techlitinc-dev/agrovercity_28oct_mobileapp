import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/home_screen.dart';
import 'package:agrovercity_mobile/screens/instructor/instructor_landing_screen.dart';

/// Gurukul Instructor landing (docs/10) — farmer-layout persona home with
/// the 4 instructor blocks in 3 columns (3 in row 1, 1 in row 2 — user
/// decision 2026-12-21), live "My Gurukul" context card and bottom nav.
void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  MockClient mockClient() => MockClient((req) async {
        switch (req.url.path) {
          case '/v1/teachers/home':
            return jsonResp({
              'profile': {'name': 'Dev instructor', 'headline': 'Agronomy Specialist'},
              'verification': {'identityVerified': true, 'expertiseVerified': true},
              'stats': {'totalCourses': 4, 'publishedCourses': 3, 'totalStudents': 42, 'totalEnrolments': 60},
            }, 200);
          case '/v1/teachers/earnings':
            return jsonResp({
              'grossPaisa': 500000, 'commissionPaisa': 75000, 'netPaisa': 425000,
              'commissionPct': 15, 'nextPayoutDate': '2026-12-14', 'onHold': true,
            }, 200);
          case '/v1/teachers/courses/mine':
            return jsonResp({'data': []}, 200);
          default:
            return jsonResp({'error': {'code': 'X'}}, 500);
        }
      });

  Future<void> pumpLanding(WidgetTester tester, {Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': fakeAccess});
    final user = UserModel(
      id: 'u1',
      phone: '+919999999999',
      name: 'Dev Instructor',
      activeProfile: 'instructor',
      linkedProfiles: const ['instructor'],
    );
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: HomeScreen(user: user)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, mockClient);
  }

  testWidgets('HomeScreen routes instructor to InstructorLandingScreen', (tester) async {
    await pumpLanding(tester);
    expect(find.byType(InstructorLandingScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('4 blocks in 3 columns: 3 in row 1, Student Chat in row 2 (Batches & Questions removed) with identical card shape',
      (tester) async {
    await pumpLanding(tester);
    expect(find.text('Agrovercity'), findsOneWidget);
    expect(find.text('All Services'), findsOneWidget);

    for (final t in ['Dashboard', 'Academic\nStudio', 'Course\nBuilder', 'Student Chat']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    for (final t in ['Batches', 'Questions', 'Enrollment', 'Roster', 'Assignments', 'Certificates', 'Catalog', 'Live Sessions']) {
      expect(find.textContaining(t), findsNothing, reason: t);
    }

    Rect cardRect(String title) =>
        tester.getRect(find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first);

    final r1 = cardRect('Dashboard');
    final r2 = cardRect('Academic\nStudio');
    final r3 = cardRect('Course\nBuilder');
    final r4 = cardRect('Student Chat');

    expect(r1.top, closeTo(r2.top, 0.5));
    expect(r2.top, closeTo(r3.top, 0.5));
    expect(r1.left, lessThan(r2.left));
    expect(r2.left, lessThan(r3.left));

    for (final r in [r2, r3, r4]) {
      expect(r.width, closeTo(r1.width, 0.5));
      expect(r.height, closeTo(r1.height, 0.5));
    }
    expect(r1.height, closeTo(136, 0.5));

    // Row 2: Student Chat under col 1.
    expect(r4.top, greaterThan(r1.bottom));
    expect(r4.left, closeTo(r1.left, 0.5));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Student Chat card in All Services opens the student chat window',
      (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.text('Student Chat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Filter by student name'), findsWidgets);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('live context card shows courses/students/net earnings', (tester) async {
    await pumpLanding(tester);
    expect(find.text('My Gurukul'), findsOneWidget);
    expect(find.text('4'), findsWidgets);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('₹4250'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Course Builder tile opens builder without Create Course / Learner view buttons',
      (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.text('Course\nBuilder'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('No courses yet'), findsOneWidget);
      expect(find.text('My Courses (0)'), findsOneWidget);
      expect(find.text('Learner view'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Create Course'), findsNothing);
      expect(find.text('Create Course'), findsNothing);
      expect(find.byTooltip('Add course'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });
}
