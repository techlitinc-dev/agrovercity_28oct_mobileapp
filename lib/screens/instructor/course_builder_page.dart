// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Course Builder
// Web parity: /instructor/course-builder (CourseBuilderHomePage) —
// Create Course (title / crop-topic / language / access / listed price)
// + Learner view (academy catalog) + My Courses management: modules,
// submit for review, publish/unpublish, duplicate, delete. CourseStatus:
// draft | pendingReview | published | unpublished | rejected | archived.
// API: I2 (courses/mine), POST /v1/courses (create), PUT /v1/courses/{id}
// (status/edit), duplicate, DELETE.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../ecosystem/courses_page.dart';
import '../farmer/farmer_page_common.dart';
import 'create_course_sheet.dart';

class CourseBuilderPage extends StatefulWidget {
  final String lang;
  const CourseBuilderPage({super.key, this.lang = 'en'});

  @override
  State<CourseBuilderPage> createState() => _CourseBuilderPageState();
}

class _CourseBuilderPageState extends State<CourseBuilderPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  List<Map<String, dynamic>> _courses = [];
  String? _busyId;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final courses = await ApiService.getTeacherCourses();
    if (!mounted) return;
    setState(() {
      _courses = courses;
      _loadError = ApiService.lastLoadError(ApiService.tagInstructorCourses);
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
                          const SizedBox(height: 12),
                          if (_loadError != null && _courses.isEmpty)
                            LoadErrorState(
                              message: _loadError!,
                              onRetry: _load,
                              retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
                            )
                          else if (_courses.isEmpty)
                            farmerEmptyState(
                              Icons.construction_rounded,
                              trLang(widget.lang, 'No courses yet', 'अभी कोई कोर्स नहीं', 'अजून कोणता कोर्स नाही'),
                              trLang(widget.lang, 'Create your first course — details, modules, lessons, publish.',
                                  'पहला कोर्स बनाएं — विवरण, मॉड्यूल, पाठ, प्रकाशन।', 'पहिला कोर्स बनवा — तपशील, मॉड्यूल, धडे, प्रकाशन.'),
                              _accent,
                            )
                          else
                            for (final c in _courses) _buildCourseCard(c),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createCourse() async {
    final course = await InstructorCreateCourseSheet.show(context, lang: widget.lang);
    if (course == null || !mounted) return;
    await _load();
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
                child: const Icon(Icons.construction_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Course Builder', 'कोर्स बिल्डर', 'कोर्स बिल्डर'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Details → Modules → Lessons → Publish',
                          'विवरण → मॉड्यूल → पाठ → प्रकाशन', 'तपशील → मॉड्यूल → धडे → प्रकाशन'),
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
    final id = strOf(c, ['id', 'courseId']);
    final title = strOf(c, ['title', 'name'], '—');
    final status = strOf(c, ['status'], 'draft').toLowerCase();
    final price = numOf(c, ['priceRupees', 'price']);
    final category = strOf(c, ['category', 'domain'], '');

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: GoogleFonts.inter(
                        fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              farmerStatusChip(
                status,
                status == 'published' ? const Color(0xFF047857) : const Color(0xFF64748B),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (category.isNotEmpty) category,
              if (price != null) '₹${price.round()}' else trLang(widget.lang, 'Free', 'मुफ़्त', 'मोफत'),
            ].join(' · '),
            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: _busyId == id ? null : () => _showModules(id, title),
                  icon: const Icon(Icons.account_tree_rounded, size: 15),
                  label: Text(trLang(widget.lang, 'Modules', 'मॉड्यूल', 'मॉड्यूल'),
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 6),
              if (status == 'draft' || status == 'rejected') ...[
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB45309),
                      side: BorderSide(color: Colors.amber.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                    onPressed: _busyId == id
                        ? null
                        : () => _act(id, () => ApiService.setCourseStatus(id, 'pendingReview'),
                            trLang(widget.lang, 'Submitted for review.', 'रिव्यु के लिए भेजा गया।', 'तपासणीसाठी पाठवले.')),
                    icon: const Icon(Icons.rate_review_outlined, size: 15),
                    label: Text(trLang(widget.lang, 'Submit for Review', 'रिव्यु हेतु', 'तपासणीसाठी'),
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 6),
              ] else if (status == 'pendingreview') ...[
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF64748B),
                      side: BorderSide(color: Colors.grey.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                    onPressed: null,
                    icon: const Icon(Icons.hourglass_top_rounded, size: 15),
                    label: Text(trLang(widget.lang, 'Under review', 'जांच जारी', 'तपासणी सुरू'),
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 6),
              ] else ...[
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: status == 'published' ? Colors.red.shade600 : const Color(0xFF047857),
                      side: BorderSide(
                          color: status == 'published' ? Colors.red.shade300 : Colors.green.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                    onPressed: _busyId == id
                        ? null
                        : () => _act(
                            id,
                            () => ApiService.setCourseStatus(
                                id, status == 'published' ? 'unpublished' : 'published'),
                            status == 'published'
                                ? trLang(widget.lang, 'Course unpublished.', 'कोर्स अप्रकाशित हुआ।', 'कोर्स अप्रकाशित झाला.')
                                : trLang(widget.lang, 'Course published.', 'कोर्स प्रकाशित हुआ।', 'कोर्स प्रकाशित झाला.')),
                    icon: Icon(
                        status == 'published' ? Icons.unpublished_outlined : Icons.publish_rounded,
                        size: 15),
                    label: Text(
                        status == 'published'
                            ? trLang(widget.lang, 'Unpublish', 'अप्रकाशित', 'अप्रकाशित')
                            : trLang(widget.lang, 'Publish', 'प्रकाशित', 'प्रकाशित'),
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              IconButton(
                tooltip: trLang(widget.lang, 'Edit', 'संपादित', 'सुधारा'),
                onPressed: _busyId == id ? null : () => _showCourseForm(existing: c),
                icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF64748B)),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Duplicate', 'डुप्लिकेट', 'डुप्लिकेट'),
                onPressed: _busyId == id
                    ? null
                    : () => _act(id, () => ApiService.duplicateCourse(id),
                        trLang(widget.lang, 'Course duplicated.', 'कोर्स नकल हुआ।', 'कोर्सची प्रत बनली.')),
                icon: const Icon(Icons.copy_rounded, size: 16, color: Color(0xFF64748B)),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Delete', 'हटाएं', 'काढा'),
                onPressed: _busyId == id
                    ? null
                    : () => _act(id, () => ApiService.deleteCourse(id),
                        trLang(widget.lang, 'Course deleted.', 'कोर्स हटाया गया।', 'कोर्स काढला.')),
                icon: Icon(Icons.delete_outline_rounded, size: 16, color: Colors.red.shade400),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showCourseForm({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final titleCtrl = TextEditingController(text: strOf(existing ?? {}, ['title', 'name']));
    final categoryCtrl = TextEditingController(text: strOf(existing ?? {}, ['category', 'domain']));
    final priceCtrl = TextEditingController(
        text: numOf(existing ?? {}, ['priceRupees', 'price'])?.toString() ?? '');
    final descCtrl = TextEditingController(text: strOf(existing ?? {}, ['description', 'summary']));
    var level = strOf(existing ?? {}, ['level'], 'beginner');
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEdit ? trLang(widget.lang, 'Edit course', 'कोर्स संपादित', 'कोर्स सुधारा')
                   : trLang(widget.lang, 'New course', 'नया कोर्स', 'नवीन कोर्स'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Title *', 'शीर्षक *', 'शीर्षक *'),
                      icon: Icons.menu_book_outlined),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: categoryCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Category', 'श्रेणी', 'श्रेणी'),
                      hint: 'Agronomy, Dairy…'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Level', 'स्तर', 'स्तर')),
                  items: ['beginner', 'intermediate', 'advanced']
                      .map((l) => DropdownMenuItem(value: l, child: Text(l, style: GoogleFonts.inter(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => level = v ?? level,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Price (₹, 0 = free)', 'मूल्य (₹, 0 = मुफ़्त)', 'किंमत (₹, 0 = मोफत)'),
                    icon: Icons.currency_rupee_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Description', 'विवरण', 'तपशील')),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
              ],
            ),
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
                      if (titleCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the title.', 'शीर्षक दर्ज करें।', 'शीर्षक टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'title': titleCtrl.text.trim(),
                          'level': level,
                        };
                        if (categoryCtrl.text.trim().isNotEmpty) payload['category'] = categoryCtrl.text.trim();
                        if (descCtrl.text.trim().isNotEmpty) payload['description'] = descCtrl.text.trim();
                        final price = num.tryParse(priceCtrl.text.trim());
                        if (price != null) payload['priceRupees'] = price;
                        if (isEdit) {
                          await ApiService.updateCourse(strOf(existing, ['id', 'courseId']), payload);
                        } else {
                          await ApiService.createTeacherCourse(payload);
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, isEdit ? 'Save' : 'Create', isEdit ? 'सहेजें' : 'बनाएं', isEdit ? 'जतन करा' : 'बनवा')),
            ),
          ],
        ),
      ),
    );
  }

  void _showModules(String courseId, String courseTitle) async {
    setState(() => _busyId = courseId);
    Map<String, dynamic> curriculum;
    try {
      curriculum = await ApiService.getCourseCurriculum(courseId);
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
      setState(() => _busyId = null);
      return;
    }
    if (!mounted) return;
    setState(() => _busyId = null);

    final modules = <Map<String, dynamic>>[
      if (curriculum['modules'] is List)
        ...(curriculum['modules'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final titleCtrl = TextEditingController();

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
                  '${trLang(widget.lang, 'Modules', 'मॉड्यूल', 'मॉड्यूल')} — $courseTitle',
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                ),
                const Divider(height: 18),
                for (final m in modules)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(Icons.account_tree_rounded, size: 16, color: _accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(strOf(m, ['title', 'name'], '—'),
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600, color: const Color(0xFF334155)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                        ),
                        IconButton(
                          onPressed: () async {
                            try {
                              await ApiService.deleteCourseModule(courseId, strOf(m, ['id', 'moduleId']));
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                farmerToast(context,
                                    trLang(widget.lang, 'Module deleted.', 'मॉड्यूल हटाया।', 'मॉड्यूल काढला.'), _accent);
                              }
                              await _load();
                            } on ApiException catch (e) {
                              if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                            }
                          },
                          icon: Icon(Icons.delete_outline_rounded, size: 16, color: Colors.red.shade400),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: titleCtrl,
                        decoration: farmerInputDeco(trLang(widget.lang, 'New module title', 'नया मॉड्यूल', 'नवीन मॉड्यूल')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                      onPressed: () async {
                        if (titleCtrl.text.trim().isEmpty) return;
                        try {
                          await ApiService.addCourseModule(courseId, {'title': titleCtrl.text.trim()});
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(context,
                                trLang(widget.lang, 'Module added.', 'मॉड्यूल जोड़ा।', 'मॉड्यूल जोडला.'), _accent);
                          }
                          await _load();
                        } on ApiException catch (e) {
                          if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                        }
                      },
                      child: Text(trLang(widget.lang, 'Add', 'जोड़ें', 'जोडा'),
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
