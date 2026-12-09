// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Batches & Questions
// Web parity: /instructor/enquiries desk — course questions with
// answered/unanswered pills + answer composer; batches management.
// API: I7 (questions/answers), I9 (batches/sessions).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class BatchesQuestionsPage extends StatefulWidget {
  final String lang;
  final int initialTab;
  const BatchesQuestionsPage({super.key, this.lang = 'en', this.initialTab = 0});

  @override
  State<BatchesQuestionsPage> createState() => _BatchesQuestionsPageState();
}

class _BatchesQuestionsPageState extends State<BatchesQuestionsPage> {
  static const Color _accent = Color(0xFF0097A7);

  late int _tab;
  bool _loading = true;
  List<Map<String, dynamic>> _courses = [];
  List<Map<String, dynamic>> _questions = [];
  List<Map<String, dynamic>> _batches = [];
  String? _selectedCourseId;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final courses = await ApiService.getTeacherCourses();
    if (!mounted) return;
    final id = _selectedCourseId ?? (courses.isNotEmpty ? strOf(courses.first, ['id', 'courseId']) : null);
    List<Map<String, dynamic>> questions = [];
    List<Map<String, dynamic>> batches = await ApiService.getTeacherBatches();
    if (id != null) {
      questions = await ApiService.getCourseQuestions(id);
    }
    if (!mounted) return;
    setState(() {
      _courses = courses;
      _selectedCourseId = id;
      _questions = questions;
      _batches = batches;
      _loading = false;
    });
  }

  Future<void> _answer(Map<String, dynamic> q) async {
    final courseId = _selectedCourseId;
    if (courseId == null) return;
    final qId = strOf(q, ['id', 'questionId']);
    final answerCtrl = TextEditingController();
    var busy = false;
    String? error;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  trLang(widget.lang, 'Answer question', 'प्रश्न का उत्तर', 'प्रश्नाचे उत्तर'),
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                ),
                const SizedBox(height: 4),
                Text(
                  strOf(q, ['question', 'text'], '—'),
                  style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF475569)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: answerCtrl,
                  maxLines: 3,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Your answer *', 'आपका उत्तर *', 'तुमचे उत्तर *')),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF047857),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: busy
                      ? null
                      : () async {
                          if (answerCtrl.text.trim().isEmpty) {
                            setSheet(() => error = trLang(
                                widget.lang, 'Write the answer.', 'उत्तर लिखें।', 'उत्तर लिहा.'));
                            return;
                          }
                          setSheet(() {
                            busy = true;
                            error = null;
                          });
                          try {
                            await ApiService.answerCourseQuestion(courseId, qId, answerCtrl.text.trim());
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              farmerToast(
                                context,
                                trLang(widget.lang, 'Answer posted.', 'उत्तर पोस्ट हुआ।', 'उत्तर पोस्ट झाले.'),
                                const Color(0xFF047857),
                              );
                            }
                            await _load();
                          } on ApiException catch (e) {
                            setSheet(() {
                              busy = false;
                              error = e.message;
                            });
                          }
                        },
                  icon: const Icon(Icons.send_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Send Answer', 'उत्तर भेजें', 'उत्तर पाठवा'),
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createBatch() async {
    final nameCtrl = TextEditingController();
    final courseCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'New batch', 'नया बैच', 'नवा बॅच'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Batch name *', 'बैच नाम *', 'बॅच नाव *')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: courseCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Course (optional)', 'कोर्स (वैकल्पिक)', 'कोर्स (ऐच्छिक)')),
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
                      if (nameCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the batch name.', 'बैच नाम दर्ज करें।', 'बॅच नाव टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{'name': nameCtrl.text.trim()};
                        if (courseCtrl.text.trim().isNotEmpty) payload['courseTitle'] = courseCtrl.text.trim();
                        await ApiService.createTeacherBatch(payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Create', 'बनाएं', 'बनवा')),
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
          _buildHeader(),
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Questions (${_questions.length})', 'प्रश्न (${_questions.length})', 'प्रश्न (${_questions.length})'),
              trLang(widget.lang, 'Batches (${_batches.length})', 'बैच (${_batches.length})', 'बॅच (${_batches.length})'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : _tab == 0 ? _buildQuestions() : _buildBatches(),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _tab == 1
          ? FloatingActionButton.extended(
              backgroundColor: _accent,
              icon: const Icon(Icons.group_add_rounded, color: Colors.white),
              label: Text(
                trLang(widget.lang, 'New Batch', 'नया बैच', 'नवा बॅच'),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              onPressed: _createBatch,
            )
          : null,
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
                child: const Icon(Icons.quiz_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Batches & Questions', 'बैच और प्रश्न', 'बॅच व प्रश्न'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Enquiries desk', 'पूछताछ डेस्क', 'चौकशी डेस्क'),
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

  Widget _buildQuestions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_courses.length > 1)
          farmerCard(
            child: DropdownButtonFormField<String>(
              initialValue: _selectedCourseId,
              decoration: farmerInputDeco(trLang(widget.lang, 'Course', 'कोर्स', 'कोर्स')),
              items: [
                for (final c in _courses)
                  DropdownMenuItem(
                    value: strOf(c, ['id', 'courseId']),
                    child: Text(strOf(c, ['title', 'name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                  ),
              ],
              onChanged: (v) async {
                if (v == null) return;
                setState(() => _selectedCourseId = v);
                await _load();
              },
            ),
          ),
        if (_questions.isEmpty)
          farmerEmptyState(
            Icons.quiz_outlined,
            trLang(widget.lang, 'No questions yet', 'अभी कोई प्रश्न नहीं', 'अजून कोणतेही प्रश्न नाही'),
            trLang(widget.lang, 'Student questions on the selected course appear here.',
                'चुने कोर्स के छात्र प्रश्न यहाँ दिखेंगे।', 'निवडलेल्या कोर्सचे विद्यार्थी प्रश्न येथे दिसतील.'),
            _accent,
          )
        else
          for (final q in _questions) _buildQuestionCard(q),
      ],
    );
  }

  Widget _buildQuestionCard(Map<String, dynamic> q) {
    final text = strOf(q, ['question', 'text'], '—');
    final by = strOf(q, ['askedBy', 'studentName', 'byName'], '');
    final answered = q['answered'] == true || q['isAnswered'] == true ||
        strOf(q, ['status']).toLowerCase() == 'answered';

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(text,
                    style: GoogleFonts.inter(
                        fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
              ),
              farmerStatusChip(
                answered
                    ? trLang(widget.lang, 'Answered', 'उत्तर दिया', 'उत्तर दिले')
                    : trLang(widget.lang, 'Unanswered', 'अनुत्तरित', 'न उत्तरलेले'),
                answered ? const Color(0xFF047857) : const Color(0xFFB45309),
              ),
            ],
          ),
          if (by.isNotEmpty)
            Text(by,
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8))),
          if (!answered)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busyId != null ? null : () => _answer(q),
                child: Text(trLang(widget.lang, 'Answer', 'उत्तर दें', 'उत्तर द्या'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF047857))),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBatches() {
    if (_batches.isEmpty) {
      return farmerEmptyState(
        Icons.groups_outlined,
        trLang(widget.lang, 'No batches yet', 'अभी कोई बैच नहीं', 'अजून कोणतेही बॅच नाही'),
        trLang(widget.lang, 'Group your students into batches and schedule sessions.',
            'छात्रों को बैच में बांटें और सेशन तय करें।', 'विद्यार्थ्यांचे बॅच करा व सेशन ठरवा.'),
        _accent,
      );
    }
    return Column(
      children: [
        for (final b in _batches)
          farmerCard(
            borderColor: _accent.withValues(alpha: 0.25),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F7FA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.groups_rounded, color: _accent, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strOf(b, ['name', 'title'], '—'),
                          style: GoogleFonts.inter(
                              fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      Text(
                        [
                          if (numOf(b, ['studentsCount', 'size']) != null)
                            '${numOf(b, ['studentsCount', 'size'])!.round()} ${trLang(widget.lang, 'students', 'छात्र', 'विद्यार्थी')}',
                          if (strOf(b, ['schedule', 'timing']).isNotEmpty) strOf(b, ['schedule', 'timing']),
                        ].join(' · '),
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
