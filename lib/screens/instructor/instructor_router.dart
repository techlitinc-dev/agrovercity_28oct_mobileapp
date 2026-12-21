// ==========================================================================
// GURUKUL INSTRUCTOR ROUTER (docs/10) — maps persona-menu tiles to pages.
// Live Sessions / Batches / Assignments / Batches & Questions removed
// 2026-12-21 (user decision); Student Chat / Questions Desk / Teacher Chat
// open the 1:1 student doubt chat desk (StudentChatDeskPage).
// ==========================================================================

import 'package:flutter/material.dart';
import 'academic_studio_page.dart';
import 'course_builder_page.dart';
import 'enrollment_requests_page.dart';
import 'instructor_dashboard_page.dart';
import 'instructor_tools_pages.dart';
import 'student_chat_desk_page.dart';
import 'students_roster_page.dart';

bool openInstructorFeature(BuildContext context, String tileTitle, {String lang = 'en'}) {
  final page = switch (tileTitle) {
    'Dashboard' => InstructorDashboardPage(lang: lang),
    'Academic Studio' => AcademicStudioPage(lang: lang),
    'Course Builder' => CourseBuilderPage(lang: lang),
    'Enrollment Requests' => EnrollmentRequestsPage(lang: lang),
    'Students Roster' => StudentsRosterPage(lang: lang),
    'Course Learners' => StudentsRosterPage(lang: lang),
    'Questions Desk' => StudentChatDeskPage(lang: lang),
    'Student Chat' => StudentChatDeskPage(lang: lang),
    'Chat' => StudentChatDeskPage(lang: lang),
    'Messages' => StudentChatDeskPage(lang: lang),
    'Teacher Chat' => StudentChatDeskPage(lang: lang),
    'Certificates' => InstructorCertificatesPage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
