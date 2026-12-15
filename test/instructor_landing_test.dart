import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/home_screen.dart';
import 'package:agrovercity_mobile/screens/instructor/instructor_landing_screen.dart';

/// Gurukul Instructor landing (docs/10) — the farmer-layout persona home
/// with the 10 instructor surfaces (mainfeatures.md §3.9), the live
/// "My Gurukul" context card and the sculpted bottom nav.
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
          // 2026-12-15: list loads surface failures as an error + Retry state,
          // so the mock must answer the courses list with an honest empty list.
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
      linkedProfiles: const ['farmer', 'instructor'],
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

  testWidgets('farmer-layout chrome + 4 instructor home surfaces', (tester) async {
    await pumpLanding(tester);
    expect(find.text('Agrovercity'), findsOneWidget);
    expect(find.text('All Services'), findsOneWidget);
    expect(find.text('Switch Persona'), findsOneWidget);
    expect(find.text('AI Bot'), findsOneWidget);
    for (final t in ['Dashboard', 'Studio', 'Builder', 'Batches']) {
      expect(find.textContaining(t), findsWidgets, reason: t);
    }
    // Removed from the home All Services (reachable via Studio → Console Modules).
    for (final t in ['Enrollment', 'Roster', 'Chat', 'Assignments', 'Certificates', 'Catalog']) {
      expect(find.textContaining(t), findsNothing, reason: t);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('live context card shows courses/students/net earnings', (tester) async {
    await pumpLanding(tester);
    expect(find.text('My Gurukul'), findsOneWidget);
    expect(find.text('4'), findsWidgets); // courses
    expect(find.text('42'), findsOneWidget); // students
    expect(find.text('₹4250'), findsOneWidget); // net 425000 paisa
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Course Builder tile opens the builder', (tester) async {
    await pumpLanding(tester, act: () async {
      await tester.tap(find.textContaining('Builder'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('No courses yet'), findsOneWidget);
      expect(find.text('Create Course'), findsOneWidget);
      expect(find.text('Learner view'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });
}
