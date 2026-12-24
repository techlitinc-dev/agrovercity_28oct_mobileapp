// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Academic Studio (instructor console)
// Per user decision 2026-12-21: top Create Course / Learner view buttons
// removed (compact icon-only + in the My Courses header opens Create Course
// sheet); Console Modules = Enrollment Requests, Course Learners, Questions
// Desk (1:1 student doubt chat), Certificates (Live Sessions & Assignments
// removed completely; old course Q&A list removed).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'course_builder_page.dart';
import 'create_course_sheet.dart';
import 'enrollment_requests_page.dart';
import 'instructor_tools_pages.dart';
import 'student_chat_desk_page.dart';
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
    if (mounted) setState(() => _loading = true);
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
                              Icon(Icons.school_rounded, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  trLang(widget.lang, 'My Courses (${_courses.length})',
                                      'मेरे कोर्स (${_courses.length})', 'माझे कोर्स (${_courses.length})'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => CourseBuilderPage(lang: widget.lang)),
                                ).then((_) {
                                  if (mounted) _load();
                                }),
                                child: Text(
                                  trLang(widget.lang, 'Open Builder', 'बिल्डर खोलें', 'बिल्डर उघडा'),
                                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent),
                                ),
                              ),
                              IconButton(
                                tooltip: trLang(widget.lang, 'Add course', 'कोर्स जोड़ें', 'कोर्स जोडा'),
                                visualDensity: VisualDensity.compact,
                                onPressed: _createCourse,
                                icon: const Icon(Icons.add_circle_rounded, color: _accent, size: 26),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_courses.isEmpty)
                            farmerEmptyState(
                              Icons.school_outlined,
                              trLang(widget.lang, 'No courses yet', 'अभी कोई कोर्स नहीं', 'अजून कोणता कोर्स नाही'),
                              trLang(widget.lang, 'Tap + next to My Courses to build your first course with modules and uploads.',
                                  'मेरे कोर्स के पास + दबाकर मॉड्यूल और अपलोड के साथ पहला कोर्स बनाएं।',
                                  'माझे कोर्सजवळ + दाबून मॉड्यूल आणि अपलोडसहित पहिला कोर्स बनवा.'),
                              _accent,
                            )
                          else
                            for (final c in _courses) _buildCourseCard(c),
                          const SizedBox(height: 8),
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
                          LayoutBuilder(
                            builder: (ctx, constraints) {
                              final wide = constraints.maxWidth > 620;
                              final cols = wide ? 4 : 2;
                              final spacing = 10.0;
                              final itemW = (constraints.maxWidth - spacing * (cols - 1)) / cols;
                              const itemH = 116.0;
                              return GridView.count(
                                crossAxisCount: cols,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisSpacing: spacing,
                                mainAxisSpacing: spacing,
                                childAspectRatio: itemW / itemH,
                                children: [
                                  _moduleTile(
                                    Icons.inbox_rounded,
                                    trLang(widget.lang, 'Enrollment Requests', 'नामांकन अनुरोध', 'प्रवेश विनंती'),
                                    () => Navigator.push(context,
                                        MaterialPageRoute(builder: (_) => EnrollmentRequestsPage(lang: widget.lang))),
                                  ),
                                  _moduleTile(
                                    Icons.people_alt_rounded,
                                    trLang(widget.lang, 'Course Learners', 'कोर्स शिक्षार्थी', 'कोर्स विद्यार्थी'),
                                    () => Navigator.push(context,
                                        MaterialPageRoute(builder: (_) => StudentsRosterPage(lang: widget.lang))),
                                  ),
                                  _moduleTile(
                                    Icons.forum_rounded,
                                    trLang(widget.lang, 'Questions Desk', 'प्रश्न डेस्क', 'प्रश्न डेस्क'),
                                    () => Navigator.push(context,
                                        MaterialPageRoute(builder: (_) => StudentChatDeskPage(lang: widget.lang))),
                                  ),
                                  _moduleTile(
                                    Icons.workspace_premium_rounded,
                                    trLang(widget.lang, 'Certificates', 'प्रमाणपत्र', 'प्रमाणपत्र'),
                                    () => Navigator.push(context,
                                        MaterialPageRoute(builder: (_) => InstructorCertificatesPage(lang: widget.lang))),
                                  ),
                                ],
                              );
                            },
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
            
              IconButton(
                tooltip: trLang(widget.lang, 'Student chat', 'छात्र चैट', 'विद्यार्थी चॅट'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => StudentChatDeskPage(lang: widget.lang)),
                ),
                icon: const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 21),
              ),
              FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCourseCard(Map<String, dynamic> c) {
    final title = strOf(c, ['title', 'name'], '—');
    final status = strOf(c, ['status'], 'draft').toLowerCase();
    final modules = <Map<String, dynamic>>[
      if (c['modules'] is List)
        ...(c['modules'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final moduleCount = c['modules'] is List
        ? modules.length
        : (numOf(c, ['modulesCount', 'moduleCount'])?.round() ?? 0);
    var lessonCount = 0;
    for (final m in modules) {
      if (m['lessons'] is List) lessonCount += (m['lessons'] as List).length;
    }
    if (c['modules'] is! List) lessonCount = numOf(c, ['lessonsCount', 'lessonCount'])?.round() ?? 0;
    final enrolled = numOf(c, ['enrollmentsCount', 'enrollments', 'studentsCount', 'enrolledCount'])?.round() ?? 0;
    final rating = numOf(c, ['rating']);
    final statusLabel = status == 'pendingreview' ? 'pending review' : status;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        elevation: 0,
        color: Colors.white,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _accent.withValues(alpha: 0.25)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => CourseBuilderPage(lang: widget.lang)),
          ).then((_) {
            if (mounted) _load();
          }),
          child: Padding(
            padding: const EdgeInsets.all(14),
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
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(
                        [
                          '$moduleCount ${trLang(widget.lang, 'modules', 'मॉड्यूल', 'मॉड्यूल')} · $lessonCount ${trLang(widget.lang, 'lessons', 'लेसन', 'लेसन')}',
                          '$enrolled ${trLang(widget.lang, 'students', 'छात्र', 'विद्यार्थी')}',
                          if (rating != null) '★ ${rating.toStringAsFixed(1)}',
                        ].join(' · '),
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                farmerStatusChip(
                  statusLabel,
                  status == 'published'
                      ? const Color(0xFF047857)
                      : status == 'pendingreview'
                          ? const Color(0xFFB45309)
                          : const Color(0xFF64748B),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _moduleTile(IconData icon, String title, VoidCallback onTap) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _accent.withValues(alpha: 0.25)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F7FA),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: _accent, size: 20),
                    ),
                    const Spacer(),
                    const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8), size: 18),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.inter(
                        fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B), height: 1.25),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
