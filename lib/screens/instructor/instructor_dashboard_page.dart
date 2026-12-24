// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Dashboard
// Web parity: /instructor/dashboard — three stat cards (My courses,
// Students, Open enquiries) + a "Go to" quick-link grid (Academic Studio,
// Course Builder, Questions Desk student chat). No earnings block (website
// dashboard has none; earnings live under separate routed pages).
// API: GET /v1/teachers/courses/mine (I2), /students (I6), /enquiries (I5).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'academic_studio_page.dart';
import 'course_builder_page.dart';
import 'student_chat_desk_page.dart';

class InstructorDashboardPage extends StatefulWidget {
  final String lang;
  const InstructorDashboardPage({super.key, this.lang = 'en'});

  @override
  State<InstructorDashboardPage> createState() => _InstructorDashboardPageState();
}

class _InstructorDashboardPageState extends State<InstructorDashboardPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  int _courses = 0;
  int _students = 0;
  int _openEnquiries = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTeacherCourses(),
      ApiService.getTeacherStudents(),
      ApiService.getTeacherEnquiries(),
    ]);
    if (!mounted) return;
    final enquiries = results[2];
    setState(() {
      _courses = results[0].length;
      _students = results[1].length;
      _openEnquiries = enquiries.where((e) {
        final s = strOf(e, ['status'], 'open').toLowerCase();
        return s == 'open' || s.isEmpty;
      }).length;
      _loading = false;
    });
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
                              _stat(
                                trLang(widget.lang, 'My courses', 'मेरे कोर्स', 'माझे कोर्स'),
                                '$_courses',
                              ),
                              _stat(
                                trLang(widget.lang, 'Students', 'छात्र', 'विद्यार्थी'),
                                '$_students',
                              ),
                              _stat(
                                trLang(widget.lang, 'Open enquiries', 'खुली पूछताछ', 'खुले चौकश्या'),
                                '$_openEnquiries',
                                accent: true,
                              ),
                            ].expand((w) => [Expanded(child: w), const SizedBox(width: 8)]).toList()
                              ..removeLast(),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(Icons.navigation_rounded, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'Go to', 'जाएं', 'येथे जा'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _goToTile(
                            Icons.auto_awesome_motion_rounded,
                            trLang(widget.lang, 'Academic Studio', 'एकेडमिक स्टूडियो', 'अकॅडमिक स्टुडिओ'),
                            trLang(widget.lang, 'Instructor console home', 'प्रशिक्षक कंसोल', 'प्रशिक्षक कन्सोल'),
                            () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => AcademicStudioPage(lang: widget.lang))),
                          ),
                          _goToTile(
                            Icons.construction_rounded,
                            trLang(widget.lang, 'Course Builder', 'कोर्स बिल्डर', 'कोर्स बिल्डर'),
                            trLang(widget.lang, 'Create, edit & publish courses', 'कोर्स बनाएं, संपादित व प्रकाशित करें', 'कोर्स बनवा, सुधारा व प्रकाशित करा'),
                            () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => CourseBuilderPage(lang: widget.lang))),
                          ),
                          _goToTile(
                            Icons.forum_rounded,
                            trLang(widget.lang, 'Questions Desk', 'प्रश्न डेस्क', 'प्रश्न डेस्क'),
                            trLang(widget.lang, '1:1 student doubt chat', '1:1 छात्र संदेह चैट', '1:1 विद्यार्थी संशय चॅट'),
                            () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => StudentChatDeskPage(lang: widget.lang))),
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
                child: const Icon(Icons.co_present_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Dashboard', 'डैशबोर्ड', 'डॅशबोर्ड'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Gurukul cockpit', 'गुरुकुल कॉकपिट', 'गुरुकुल कॉकपिट'),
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

  Widget _stat(String label, String value, {bool accent = false}) {
    return farmerCard(
      borderColor: accent ? const Color(0xFFB45309).withValues(alpha: 0.4) : _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
          const SizedBox(height: 2),
          Text(label,
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _goToTile(IconData icon, String title, String subtitle, VoidCallback onTap) {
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
