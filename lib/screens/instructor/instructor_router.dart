// ==========================================================================
// GURUKUL INSTRUCTOR ROUTER (docs/10) — maps the persona-menu tiles to the
// dedicated web-parity pages. Returns true when handled.
// ==========================================================================

import 'package:flutter/material.dart';
import 'academic_studio_page.dart';
import 'batches_questions_page.dart';
import 'course_builder_page.dart';
import 'enrollment_requests_page.dart';
import 'instructor_dashboard_page.dart';
import 'instructor_tools_pages.dart';
import 'students_roster_page.dart';
import 'teacher_chat_rooms_page.dart';

bool openInstructorFeature(BuildContext context, String tileTitle, {String lang = 'en'}) {
  final page = switch (tileTitle) {
    'Dashboard' => InstructorDashboardPage(lang: lang),
    'Academic Studio' => AcademicStudioPage(lang: lang),
    'Course Builder' => CourseBuilderPage(lang: lang),
    'Batches & Questions' => BatchesQuestionsPage(lang: lang),
    'Enrollment Requests' => EnrollmentRequestsPage(lang: lang),
    'Students Roster' => StudentsRosterPage(lang: lang),
    'Course Learners' => StudentsRosterPage(lang: lang),
    'Questions Desk' => BatchesQuestionsPage(lang: lang),
    'Live Sessions' => BatchesQuestionsPage(lang: lang, initialTab: 1),
    'Teacher Chat' => TeacherChatRoomsPage(lang: lang),
    'Batches' => BatchesQuestionsPage(lang: lang, initialTab: 1),
    'Assignments' => InstructorAssignmentsPage(lang: lang),
    'Certificates' => InstructorCertificatesPage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
