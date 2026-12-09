// ==========================================================================
// GURUKUL INSTRUCTOR PAGES (docs/10) — Assignments & Certificates
// Assignments: /instructor/assignments — list + grade. Certificates:
// /instructor/certificates — verify by id + revoke. API: I10, I11.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class InstructorAssignmentsPage extends StatefulWidget {
  final String lang;
  const InstructorAssignmentsPage({super.key, this.lang = 'en'});

  @override
  State<InstructorAssignmentsPage> createState() => _InstructorAssignmentsPageState();
}

class _InstructorAssignmentsPageState extends State<InstructorAssignmentsPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  List<Map<String, dynamic>> _assignments = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ApiService.getTeacherAssignments();
    if (!mounted) return;
    setState(() {
      _assignments = rows;
      _loading = false;
    });
  }

  Future<void> _grade(Map<String, dynamic> a) async {
    final id = strOf(a, ['id', 'assignmentId']);
    final student = strOf(a, ['studentName', 'student'], '');
    final marksCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            '${trLang(widget.lang, 'Grade', 'ग्रेड', 'ग्रेड')}${student.isEmpty ? '' : ' — $student'}',
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: marksCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Marks (0-100) *', 'अंक (0-100) *', 'गुण (0-100) *'),
                    icon: Icons.grade_rounded),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(trLang(widget.lang, 'Feedback (optional)', 'प्रतिक्रिया (वैकल्पिक)', 'अभिप्राय (ऐच्छिक)')),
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
                      final marks = num.tryParse(marksCtrl.text.trim());
                      if (marks == null || marks < 0 || marks > 100) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter marks between 0 and 100.', '0 से 100 अंक दर्ज करें।', '0 ते 100 गुण टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{'marks': marks};
                        if (notesCtrl.text.trim().isNotEmpty) payload['feedback'] = notesCtrl.text.trim();
                        await ApiService.gradeAssignment(id, payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) farmerToast(context, trLang(widget.lang, 'Graded.', 'ग्रेड दिया।', 'ग्रेड दिला.'), _accent);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Submit', 'जमा करें', 'सबमिट')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _header(
            trLang(widget.lang, 'Assignments', 'असाइनमेंट', 'असाइनमेंट'),
            trLang(widget.lang, '${_assignments.length} to review', '${_assignments.length} जाँच हेतु', '${_assignments.length} तपासणीस'),
          ),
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
                    : _assignments.isEmpty
                        ? farmerEmptyState(
                            Icons.assignment_outlined,
                            trLang(widget.lang, 'No assignments yet', 'अभी कोई असाइनमेंट नहीं', 'अजून कोणतेही असाइनमेंट नाही'),
                            trLang(widget.lang, 'Student submissions appear here for grading.',
                                'छात्रों के सबमिशन यहाँ ग्रेडिंग हेतु दिखेंगे।', 'विद्यार्थ्यांची सबमिशन येथे ग्रेडिंगसाठी दिसतील.'),
                            _accent,
                          )
                        : Column(
                            children: [
                              for (final a in _assignments) _card(a),
                            ],
                          ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(String title, String subtitle) {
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
                    Text(title,
                        style: GoogleFonts.inter(
                            fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text(subtitle,
                        style: GoogleFonts.inter(
                            fontSize: 11, color: Colors.white.withValues(alpha: 0.85))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> a) {
    final id = strOf(a, ['id', 'assignmentId']);
    final title = strOf(a, ['title', 'name'], '—');
    final student = strOf(a, ['studentName', 'student'], '');
    final course = strOf(a, ['courseTitle', 'course'], '');
    final status = strOf(a, ['status'], 'submitted').toLowerCase();
    final graded = status == 'graded';

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Row(
        children: [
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
                    if (student.isNotEmpty) student,
                    if (course.isNotEmpty) course,
                    status,
                  ].join(' · '),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (graded)
            farmerStatusChip(trLang(widget.lang, 'Graded', 'ग्रेडेड', 'ग्रेडेड'), const Color(0xFF047857))
          else
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent,
                side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
              onPressed: _busyId == id ? null : () => _grade(a),
              child: Text(trLang(widget.lang, 'Grade', 'ग्रेड', 'ग्रेड'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

// ==========================================================================
// Certificates tool — verify a certificate by id and revoke it.
// ==========================================================================

class InstructorCertificatesPage extends StatefulWidget {
  final String lang;
  const InstructorCertificatesPage({super.key, this.lang = 'en'});

  @override
  State<InstructorCertificatesPage> createState() => _InstructorCertificatesPageState();
}

class _InstructorCertificatesPageState extends State<InstructorCertificatesPage> {
  static const Color _accent = Color(0xFF0097A7);

  final TextEditingController _idCtrl = TextEditingController();
  Map<String, dynamic>? _verified;
  bool _busy = false;

  Future<void> _verify() async {
    final id = _idCtrl.text.trim();
    if (id.isEmpty) return;
    setState(() {
      _busy = true;
      _verified = null;
    });
    try {
      final d = await ApiService.verifyTeacherCertificate(id);
      if (!mounted) return;
      setState(() => _verified = d);
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revoke() async {
    final id = _idCtrl.text.trim();
    setState(() => _busy = true);
    try {
      await ApiService.revokeTeacherCertificate(id);
      if (mounted) {
        farmerToast(context, trLang(widget.lang, 'Certificate revoked.', 'प्रमाणपत्र रद्द।', 'प्रमाणपत्र रद्द.'), Colors.red.shade700);
        setState(() => _verified = null);
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          Container(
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
                            trLang(widget.lang, 'Certificates', 'प्रमाणपत्र', 'प्रमाणपत्र'),
                            style: GoogleFonts.inter(
                                fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                          Text(
                            trLang(widget.lang, 'Verify or revoke by certificate id', 'आईडी से सत्यापित या रद्द करें', 'आयडीने तपासा किंवा रद्द करा'),
                            style: GoogleFonts.inter(
                                fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  farmerCard(
                    borderColor: _accent.withValues(alpha: 0.25),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _idCtrl,
                            decoration: farmerInputDeco(
                              trLang(widget.lang, 'Certificate ID', 'प्रमाणपत्र आईडी', 'प्रमाणपत्र आयडी'),
                              icon: Icons.workspace_premium_outlined,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: _accent, foregroundColor: Colors.white),
                          onPressed: _busy ? null : _verify,
                          child: Text(trLang(widget.lang, 'Verify', 'सत्यापित', 'तपासा'),
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: Center(child: CircularProgressIndicator(color: _accent)),
                    )
                  else if (_verified != null)
                    farmerCard(
                      borderColor: const Color(0xFFA5D6A7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.workspace_premium_rounded,
                                  color: Color(0xFF047857), size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  strOf(_verified!, ['status'], 'valid').toUpperCase(),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF047857)),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _revoke,
                                icon: Icon(Icons.block_rounded, size: 15, color: Colors.red.shade600),
                                label: Text(trLang(widget.lang, 'Revoke', 'रद्द', 'रद्द'),
                                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.red.shade600)),
                              ),
                            ],
                          ),
                          const Divider(height: 16),
                          for (final e in _verified!.entries.where((e) => e.value != null).take(8))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 120,
                                    child: Text(
                                      e.key.replaceAll(RegExp(r'(?<!^)(?=[A-Z])'), ' '),
                                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(e.value.toString(),
                                        style: GoogleFonts.inter(
                                            fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          trLang(widget.lang, 'Issue certificates from the Students Roster, then verify them here.',
                              'छात्र सूची से प्रमाणपत्र दें, फिर यहाँ सत्यापित करें।', 'विद्यार्थी यादीतून प्रमाणपत्र द्या, मग येथे तपासा.'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF94A3B8)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
