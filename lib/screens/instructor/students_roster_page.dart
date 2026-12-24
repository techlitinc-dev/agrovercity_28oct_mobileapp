// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Students Roster
// Web parity: /instructor/students — all students + per-course roster with
// certificate issue. API: I6.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'student_chat_desk_page.dart';
import 'instructor_chat_navigation.dart';

class StudentsRosterPage extends StatefulWidget {
  final String lang;
  const StudentsRosterPage({super.key, this.lang = 'en'});

  @override
  State<StudentsRosterPage> createState() => _StudentsRosterPageState();
}

class _StudentsRosterPageState extends State<StudentsRosterPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  List<Map<String, dynamic>> _students = [];
  List<Map<String, dynamic>> _courses = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTeacherStudents(),
      ApiService.getTeacherCourses(),
    ]);
    if (!mounted) return;
    setState(() {
      _students = results[0];
      _courses = results[1];
      _loading = false;
    });
  }

  Future<void> _issueCertificate(String courseId, String studentId, String name) async {
    setState(() => _busyId = studentId);
    try {
      await ApiService.issueStudentCertificate(courseId, studentId);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Certificate issued to $name.', '$name को प्रमाणपत्र दिया।', '$name ला प्रमाणपत्र दिले.'),
          const Color(0xFF047857),
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _header(),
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
                    : _students.isEmpty
                        ? farmerEmptyState(
                            Icons.groups_outlined,
                            trLang(widget.lang, 'No students yet', 'अभी कोई छात्र नहीं', 'अजून कोणतेही विद्यार्थी नाही'),
                            trLang(widget.lang, 'Enrolled students appear here once courses have enrollments.',
                                'नामांकन होते ही छात्र यहाँ दिखेंगे।', 'अ‍ॅडमिशन झाल्यावर विद्यार्थी येथे दिसतील.'),
                            _accent,
                          )
                        : Column(
                            children: [
                              for (final s in _students) _card(s),
                            ],
                          ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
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
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Students Roster', 'छात्र सूची', 'विद्यार्थी यादी'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, '${_students.length} students', '${_students.length} छात्र', '${_students.length} विद्यार्थी'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> s) {
    final id = strOf(s, ['studentId', 'userId', 'id']);
    final name = strOf(s, ['studentName', 'name'], '—');
    final courseTitle = strOf(s, ['courseTitle', 'course'], '');
    final progress = numOf(s, ['progressPercent', 'progress', 'progressPct']);
    final certified = strOf(s, ['certificateId']).isNotEmpty ||
        s['certificateIssued'] == true ||
        s['hasCertificate'] == true;
    final rowCourseId = strOf(s, ['courseId']);
    final courseLive = rowCourseId.isEmpty ||
        _courses.any((c) => strOf(c, ['id', 'courseId']) == rowCourseId);

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFE0F7FA),
            child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(
                  [
                    if (courseTitle.isNotEmpty) courseTitle,
                    if (progress != null) '${progress.round()}%',
                    if (certified) trLang(widget.lang, 'Certified', 'प्रमाणित', 'प्रमाणित'),
                  ].join(' · '),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
              const SizedBox(width: 8),
              ],
            ),
          ),
          if (strOf(s, ['studentId', 'userId', 'id']).isNotEmpty)
            IconButton(
              tooltip: trLang(widget.lang, 'Chat with student', 'छात्र से चैट करें', 'विद्यार्थ्याशी चॅट करा'),
              onPressed: () => openInstructorStudentChatWindow(
                context,
                title: name,
                subtitle: courseTitle,
                lang: widget.lang,
                studentId: strOf(s, ['studentId', 'userId', 'id']),
                courseId: rowCourseId,
                accent: _accent,
              ),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 19, color: Color(0xFF0097A7)),
            ),
          if (!certified && _courses.isNotEmpty && courseLive)
            IconButton(
              tooltip: trLang(widget.lang, 'Issue certificate', 'प्रमाणपत्र दें', 'प्रमाणपत्र द्या'),
              onPressed: _busyId == id
                  ? null
                  : () => _pickCourseAndIssue(id, name, preselectCourseId: rowCourseId.isNotEmpty ? rowCourseId : null),
              icon: const Icon(Icons.workspace_premium_outlined, size: 18, color: Color(0xFFB45309)),
            ),
        ],
      ),
    );
  }

  void _pickCourseAndIssue(String studentId, String name, {String? preselectCourseId}) {
    // Single-course teachers (or a row's own course) get the course pre-selected.
    final liveIds = {for (final c in _courses) strOf(c, ['id', 'courseId'])};
    String? courseId = _courses.length == 1
        ? strOf(_courses.first, ['id', 'courseId'])
        : (preselectCourseId != null && liveIds.contains(preselectCourseId) ? preselectCourseId : null);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Issue certificate', 'प्रमाणपत्र दें', 'प्रमाणपत्र द्या'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: DropdownButtonFormField<String>(
            initialValue: courseId,
            decoration: farmerInputDeco(trLang(widget.lang, 'Course *', 'कोर्स *', 'कोर्स *')),
            items: [
              for (final c in _courses)
                DropdownMenuItem(
                  value: strOf(c, ['id', 'courseId']),
                  child: Text(strOf(c, ['title', 'name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                ),
            ],
            onChanged: (v) => courseId = v,
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF047857), foregroundColor: Colors.white),
              onPressed: courseId == null
                  ? null
                  : () async {
                      Navigator.pop(ctx);
                      await _issueCertificate(courseId!, studentId, name);
                    },
              child: Text(trLang(widget.lang, 'Issue', 'दें', 'द्या')),
            ),
          ],
        ),
      ),
    );
  }
}
