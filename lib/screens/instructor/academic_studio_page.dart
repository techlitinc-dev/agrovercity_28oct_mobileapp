// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Academic Studio
// Web parity: /instructor/home — instructor console home: my courses,
// enquiries accept, teacher profile edit. API: I2, I5 (accept), I11 (me PUT).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'course_builder_page.dart';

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
  List<Map<String, dynamic>> _enquiries = [];
  Map<String, dynamic> _profile = {};
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTeacherCourses(),
      ApiService.getTeacherEnquiries(),
      ApiService.getTeacherProfile(),
    ]);
    if (!mounted) return;
    setState(() {
      _courses = results[0] as List<Map<String, dynamic>>;
      _enquiries = results[1] as List<Map<String, dynamic>>;
      _profile = results[2] as Map<String, dynamic>;
      _loading = false;
    });
  }

  Future<void> _act(String id, Future<void> Function() call, String msg) async {
    setState(() => _busyId = id);
    try {
      await call();
      if (mounted) farmerToast(context, msg, _accent);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final openEnquiries = _enquiries.where((e) =>
        strOf(e, ['status'], 'open').toLowerCase() == 'open' ||
        strOf(e, ['status']).isEmpty).length;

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
                              Text(
                                trLang(widget.lang, 'My Courses (${_courses.length})', 'मेरे कोर्स (${_courses.length})', 'माझे कोर्स (${_courses.length})'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const CourseBuilderPage()),
                                ).then((_) => _load()),
                                child: Text(
                                  trLang(widget.lang, 'Open Course Builder', 'कोर्स बिल्डर', 'कोर्स बिल्डर'),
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
                              trLang(widget.lang, 'Build your first course in the Course Builder.',
                                  'कोर्स बिल्डर में पहला कोर्स बनाएं।', 'कोर्स बिल्डरमध्ये पहिला कोर्स बनवा.'),
                              _accent,
                            )
                          else
                            for (final c in _courses) _buildCourseCard(c),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Icon(Icons.mail_outline_rounded, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'Enquiries ($openEnquiries)', 'पूछताछ ($openEnquiries)', 'चौकश्या ($openEnquiries)'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_enquiries.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Center(
                                child: Text(
                                  trLang(widget.lang, 'No enquiries yet.', 'अभी कोई पूछताछ नहीं।', 'अजून कोणती चौकशी नाही.'),
                                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                                ),
                              ),
                            )
                          else
                            for (final e in _enquiries) _buildEnquiryCard(e),
                          const SizedBox(height: 8),
                          farmerCard(
                            child: Row(
                              children: [
                                const Icon(Icons.badge_outlined, size: 17, color: Color(0xFF64748B)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    strOf(_profile, ['headline']).isEmpty
                                        ? trLang(widget.lang, 'Set your teacher headline', 'अपनी उपाधि जोड़ें', 'तुमचे शीर्षक जोडा')
                                        : strOf(_profile, ['headline']),
                                    style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                TextButton(
                                  onPressed: _showProfileEdit,
                                  child: Text(trLang(widget.lang, 'Edit', 'संपादित', 'सुधारा'),
                                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent)),
                                ),
                              ],
                            ),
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
                      trLang(widget.lang, 'Instructor console home', 'प्रशिक्षक कंसोल', 'प्रशिक्षक कन्सोल'),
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

    return farmerCard(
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
    );
  }

  Widget _buildEnquiryCard(Map<String, dynamic> e) {
    final id = strOf(e, ['id', 'enquiryId']);
    final name = strOf(e, ['name', 'studentName', 'fromName'], '—');
    final course = strOf(e, ['courseTitle', 'course', 'subject'], '');
    final message = strOf(e, ['message', 'question'], '');
    final status = strOf(e, ['status'], 'open').toLowerCase();

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name,
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
              ),
              farmerStatusChip(status, status == 'open' ? const Color(0xFFB45309) : const Color(0xFF64748B)),
            ],
          ),
          if (course.isNotEmpty)
            Text(course,
                style: GoogleFonts.inter(fontSize: 11, color: _accent),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          if (message.isNotEmpty)
            Text(message,
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          if (status == 'open' || status.isEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busyId == id
                    ? null
                    : () => _act(id, () => ApiService.teacherEnquiryAction(id, 'accept'),
                        trLang(widget.lang, 'Enquiry accepted.', 'पूछताछ स्वीकारी।', 'चौकशी स्वीकारली.')),
                child: Text(trLang(widget.lang, 'Accept', 'स्वीकारें', 'स्वीकारा'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF047857))),
              ),
            ),
        ],
      ),
    );
  }

  void _showProfileEdit() {
    final headlineCtrl = TextEditingController(text: strOf(_profile, ['headline']));
    final bioCtrl = TextEditingController(text: strOf(_profile, ['bio']));
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Teacher profile', 'शिक्षक प्रोफाइल', 'शिक्षक प्रोफाइल'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: headlineCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Headline', 'उपाधि', 'शीर्षक'),
                    hint: 'Agricultural Science Specialist'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bioCtrl,
                maxLines: 3,
                decoration: farmerInputDeco(trLang(widget.lang, 'Bio', 'परिचय', 'परिचय')),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.saveTeacherProfile({
                          'headline': headlineCtrl.text.trim(),
                          'bio': bioCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }
}
