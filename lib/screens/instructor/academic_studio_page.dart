// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Academic Studio (instructor console)
// Web parity: /instructor/home (InstructorConsoleHome) — Create Course
// (title / crop-topic / language / access / listed price) + Learner view
// (academy catalog), My Courses list, and the Console Modules grid:
// Enrollment Requests, Course Learners, Questions Desk, Live Sessions,
// Assignments, Certificates.
// API: I2 (courses/mine); create → POST /v1/courses.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../ecosystem/courses_page.dart';
import '../farmer/farmer_page_common.dart';
import 'batches_questions_page.dart';
import 'create_course_sheet.dart';
import 'course_builder_page.dart';
import 'enrollment_requests_page.dart';
import 'instructor_tools_pages.dart';
import 'students_roster_page.dart';

class AcademicStudioPage extends StatefulWidget {
  final String lang;
  const AcademicStudioPage({super.key, this.lang = 'en'});

  @override
  State<AcademicStudioPage> createState() => _AcademicStudioPageState();
}

class _AcademicStudioPageState extends State<AcademicStudioPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  List<Map<String, dynamic>> _courses = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final courses = await ApiService.getTeacherCourses();
    if (!mounted) return;
    setState(() {
      _courses = courses;
      _loading = false;
    });
  }

  Future<void> _createCourse() async {
    final course = await InstructorCreateCourseSheet.show(context, lang: widget.lang);
    if (course == null || !mounted) return;
    await _load();
    if (!mounted) return;
    // Website behavior: after create, open the course builder.
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CourseBuilderPage(lang: widget.lang)),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _accent,
                                    padding: const EdgeInsets.symmetric(vertical: 11),
                                  ),
                                  onPressed: _createCourse,
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: Text(
                                    trLang(widget.lang, 'Create Course', 'कोर्स बनाएं', 'कोर्स बनवा'),
                                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _accent,
                                  side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                ),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => CoursesPage(lang: widget.lang)),
                                ),
                                icon: const Icon(Icons.visibility_outlined, size: 16),
                                label: Text(
                                  trLang(widget.lang, 'Learner view', 'शिक्षार्थी दृश्य', 'विद्यार्थी दृश्य'),
                                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Icon(Icons.school_rounded, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'My Courses (${_courses.length})', 'मेरे कोर्स (${_courses.length})', 'माझे कोर्स (${_courses.length})'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => CourseBuilderPage(lang: widget.lang)),
                                ).then((_) => _load()),
                                child: Text(
                                  trLang(widget.lang, 'Open Builder', 'बिल्डर खोलें', 'बिल्डर उघडा'),
                                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_courses.isEmpty)
                            farmerEmptyState(
                              Icons.school_outlined,
                              trLang(widget.lang, 'No courses yet', 'अभी कोई कोर्स नहीं', 'अजून कोणता कोर्स नाही'),
                              trLang(widget.lang, 'Build your first course with Create Course.',
                                  'कोर्स बनाएं से पहला कोर्स बनाएं।', 'कोर्स बनवा मधून पहिला कोर्स बनवा.'),
                              _accent,
                            )
                          else
                            for (final c in _courses) _buildCourseCard(c),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Icon(Icons.dashboard_customize_outlined, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'Console Modules', 'कंसोल मॉड्यूल', 'कन्सोल मॉड्यूल'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _moduleTile(
                            Icons.inbox_rounded,
                            trLang(widget.lang, 'Enrollment Requests', 'नामांकन अनुरोध', 'प्रवेश विनंती'),
                            trLang(widget.lang, 'Paid-course contact requests & access grants', 'पेड कोर्स अनुरोध व एक्सेस', 'पेड कोर्स विनंती व प्रवेश'),
                            () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => EnrollmentRequestsPage(lang: widget.lang))),
                          ),
                          _moduleTile(
                            Icons.people_alt_rounded,
                            trLang(widget.lang, 'Course Learners', 'कोर्स शिक्षार्थी', 'कोर्स विद्यार्थी'),
                            trLang(widget.lang, 'Rosters, progress, revoke & re-grant', 'रोस्टर, प्रगति, प्रवेश प्रबंधन', 'रोस्टर, प्रगती, प्रवेश व्यवस्थापन'),
                            () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => StudentsRosterPage(lang: widget.lang))),
                          ),
                          _moduleTile(
                            Icons.mail_outline_rounded,
                            trLang(widget.lang, 'Questions Desk', 'प्रश्न डेस्क', 'प्रश्न डेस्क'),
                            trLang(widget.lang, 'Course enquiries & fee quotes', 'कोर्स पूछताछ व शुल्क', 'कोर्स चौकशी व फी'),
                            () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => BatchesQuestionsPage(lang: widget.lang))),
                          ),
                          _moduleTile(
                            Icons.layers_rounded,
                            trLang(widget.lang, 'Live Sessions', 'लाइव सत्र', 'थेटर सत्र'),
                            trLang(widget.lang, 'Batches, sessions, attendance', 'बैच, सत्र, उपस्थिति', 'बॅच, सत्र, उपस्थिती'),
                            () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => BatchesQuestionsPage(lang: widget.lang, initialTab: 1))),
                          ),
                          _moduleTile(
                            Icons.assignment_rounded,
                            trLang(widget.lang, 'Assignments', 'असाइनमेंट', 'असाइनमेंट'),
                            trLang(widget.lang, 'Review submissions & grade', 'सबमिशन जांचें व ग्रेड दें', 'सबमिशन तपासा व ग्रेड द्या'),
                            () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => InstructorAssignmentsPage(lang: widget.lang))),
                          ),
                          _moduleTile(
                            Icons.workspace_premium_rounded,
                            trLang(widget.lang, 'Certificates', 'प्रमाणपत्र', 'प्रमाणपत्र'),
                            trLang(widget.lang, 'Issue, download & revoke', 'जारी, डाउनलोड व रद्द', 'जारी, डाउनलोड व रद्द'),
                            () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => InstructorCertificatesPage(lang: widget.lang))),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF00838F), Color(0xFF0097A7), Color(0xFF00ACC1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 14, 16),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.auto_awesome_motion_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Academic Studio', 'एकेडमिक स्टूडियो', 'अकॅडमिक स्टुडिओ'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Gurukul instructor workspace', 'गुरुकुल प्रशिक्षक कार्यक्षेत्र', 'गुरुकुल प्रशिक्षक कार्यक्षेत्र'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCourseCard(Map<String, dynamic> c) {
    final title = strOf(c, ['title', 'name'], '—');
    final status = strOf(c, ['status'], 'draft').toLowerCase();
    final modules = numOf(c, ['modulesCount', 'moduleCount']) ?? 0;
    final lessons = numOf(c, ['lessonsCount', 'lessonCount']) ?? 0;
    final enrolled = numOf(c, ['enrollmentsCount', 'enrolledCount', 'studentsCount']) ?? 0;
    final rating = numOf(c, ['rating']);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: farmerCard(
        borderColor: _accent.withValues(alpha: 0.25),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFE0F7FA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.menu_book_rounded, color: _accent, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: GoogleFonts.inter(
                          fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(
                    [
                      '$modules ${trLang(widget.lang, 'modules', 'मॉड्यूल', 'मॉड्यूल')} · $lessons ${trLang(widget.lang, 'lessons', 'लेसन', 'लेसन')} · $enrolled ${trLang(widget.lang, 'students', 'छात्र', 'विद्यार्थी')}',
                      if (rating != null) '★ ${rating.toStringAsFixed(1)}',
                    ].join(' · '),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
            farmerStatusChip(
              status,
              status == 'published' ? const Color(0xFF047857) : const Color(0xFF64748B),
            ),
          ],
        ),
      ),
    );
  }

  Widget _moduleTile(IconData icon, String title, String subtitle, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: farmerCard(
        borderColor: _accent.withValues(alpha: 0.25),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F7FA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: _accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: GoogleFonts.inter(
                            fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                    Text(subtitle,
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ),
    );
  }
}
