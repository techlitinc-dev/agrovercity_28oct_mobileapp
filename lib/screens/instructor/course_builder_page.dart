// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Course Builder
// Manage courses: compact + in My Courses header opens the shared Create
// Course sheet; Modules manager reads real modules from GET /v1/courses/{id}
// (never /curriculum, which omits modules) and saves modules/lessons with
// explicit `id`s via POST .../modules and PUT .../modules/{module_id}.
// Publish is admin-reviewed on the server (POST /v1/admin/courses/{id}/review
// {action:'publish'}); teacher status buttons reflect real server states
// (draft / pendingReview / unpublished / published).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';
import 'course_module_widgets.dart';
import 'create_course_sheet.dart';
import 'student_chat_desk_page.dart';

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
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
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

  Future<void> _createCourse() async {
    final course = await InstructorCreateCourseSheet.show(context, lang: widget.lang);
    if (course == null || !mounted) return;
    await _load();
  }

  List<Map<String, dynamic>> _modulesOf(Map<String, dynamic> c) {
    if (c['modules'] is! List) return const [];
    return (c['modules'] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  String _statusLabel(String status) {
    if (status == 'pendingreview') return 'pending review';
    return status;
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
                              Icon(Icons.school_rounded, size: 16, color: _accent),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  trLang(widget.lang, 'My Courses (${_courses.length})',
                                      'मेरे कोर्स (${_courses.length})', 'माझे कोर्स (${_courses.length})'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                                ),
                              ),
                              IconButton(
                                tooltip: trLang(widget.lang, 'Add course', 'कोर्स जोड़ें', 'कोर्स जोडा'),
                                onPressed: _createCourse,
                                icon: const Icon(Icons.add_circle_rounded, color: _accent, size: 26),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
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
                              trLang(widget.lang, 'Tap + next to My Courses to create a course with modules and uploads.',
                                  'मेरे कोर्स के पास + दबाकर मॉड्यूल और अपलोड के साथ कोर्स बनाएं।',
                                  'माझे कोर्सजवळ + दाबून मॉड्यूल आणि अपलोडसहित कोर्स बनवा.'),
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
                      trLang(widget.lang, 'Details → Modules → Lessons → Admin Approval',
                          'विवरण → मॉड्यूल → पाठ → व्यवस्थापक स्वीकृति', 'तपशील → मॉड्यूल → धडे → प्रशासक मंजुरी'),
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
    final id = strOf(c, ['id', 'courseId']);
    final title = strOf(c, ['title', 'name'], '—');
    final status = strOf(c, ['status'], 'draft').toLowerCase();
    final price = numOf(c, ['priceRupees', 'price']);
    final category = strOf(c, ['category', 'domain'], '');
    final language = strOf(c, ['language']);
    final modules = _modulesOf(c);
    final moduleCount = modules.isNotEmpty || c['modules'] is List
        ? modules.length
        : (numOf(c, ['modulesCount', 'moduleCount'])?.round() ?? 0);
    var lessonCount = 0;
    for (final m in modules) {
      if (m['lessons'] is List) lessonCount += (m['lessons'] as List).length;
    }
    if (c['modules'] is! List) lessonCount = numOf(c, ['lessonsCount', 'lessonCount'])?.round() ?? 0;

    Widget actionButton({
      required String label,
      required IconData icon,
      required Color color,
      required VoidCallback? onPressed,
      Color? borderColor,
    }) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: borderColor ?? color.withValues(alpha: 0.45)),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

    Widget lifecycleButton() {
      if (status == 'draft' || status == 'rejected') {
        return actionButton(
          label: trLang(widget.lang, 'Submit for Review', 'समीक्षा हेतु भेजें', 'तपासणीसाठी पाठवा'),
          icon: Icons.rate_review_outlined,
          color: const Color(0xFFB45309),
          onPressed: _busyId == id
              ? null
              : () => _act(id, () => ApiService.setCourseStatus(id, 'pendingReview'),
                  trLang(widget.lang, 'Submitted for admin review.', 'व्यवस्थापक समीक्षा के लिए भेजा गया।', 'प्रशासक तपासणीसाठी पाठवले.')),
        );
      }
      if (status == 'pendingreview') {
        return actionButton(
          label: trLang(widget.lang, 'Pending Admin Review', 'समीक्षा बाकी', 'तपासणी बाकी'),
          icon: Icons.hourglass_top_rounded,
          color: const Color(0xFF64748B),
          onPressed: null,
          borderColor: Colors.grey.shade300,
        );
      }
      if (status == 'unpublished') {
        return actionButton(
          label: trLang(widget.lang, 'Resubmit for Review', 'पुनः समीक्षा हेतु', 'पुन्हा तपासणीसाठी'),
          icon: Icons.publish_rounded,
          color: const Color(0xFF047857),
          onPressed: _busyId == id
              ? null
              : () => _act(id, () => ApiService.setCourseStatus(id, 'pendingReview'),
                  trLang(widget.lang, 'Submitted for admin review.', 'व्यवस्थापक समीक्षा के लिए भेजा गया।', 'प्रशासक तपासणीसाठी पाठवले.')),
        );
      }
      return actionButton(
        label: trLang(widget.lang, 'Unpublish', 'अप्रकाशित', 'अप्रकाशित'),
        icon: Icons.unpublished_outlined,
        color: Colors.red.shade600,
        onPressed: _busyId == id
            ? null
            : () => _act(id, () => ApiService.setCourseStatus(id, 'unpublished'),
                trLang(widget.lang, 'Course unpublished.', 'कोर्स अप्रकाशित हुआ।', 'कोर्स अप्रकाशित झाला.')),
      );
    }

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
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              farmerStatusChip(
                _statusLabel(status),
                status == 'published'
                    ? const Color(0xFF047857)
                    : status == 'pendingreview'
                        ? const Color(0xFFB45309)
                        : const Color(0xFF64748B),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (category.isNotEmpty) category,
              price != null && price > 0 ? '₹${price.round()}' : trLang(widget.lang, 'Free', 'मुफ़्त', 'मोफत'),
              if (language.isNotEmpty) language,
            ].join(' · '),
            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 3),
          Text(
            '$moduleCount ${trLang(widget.lang, 'modules', 'मॉड्यूल', 'मॉड्यूल')} · $lessonCount ${trLang(widget.lang, 'lessons', 'लेसन', 'लेसन')}',
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: _accent),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: actionButton(
                  label: '${trLang(widget.lang, 'Modules', 'मॉड्यूल', 'मॉड्यूल')} ($moduleCount)',
                  icon: Icons.account_tree_rounded,
                  color: _accent,
                  onPressed: _busyId == id ? null : () => _showModules(id, title),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: lifecycleButton()),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _smallOutlineBtn(
                  trLang(widget.lang, 'Edit', 'संपादित', 'सुधारा'),
                  onPressed: _busyId == id ? null : () => _showCourseForm(existing: c),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _smallOutlineBtn(
                  trLang(widget.lang, 'Duplicate', 'डुप्लिकेट', 'डुप्लिकेट'),
                  onPressed: _busyId == id
                      ? null
                      : () => _act(id, () => ApiService.duplicateCourse(id),
                          trLang(widget.lang, 'Course duplicated.', 'कोर्स नकल हुआ।', 'कोर्सची प्रत बनली.')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _smallOutlineBtn(
                  trLang(widget.lang, 'Delete', 'हटाएं', 'काढा'),
                  color: Colors.red.shade600,
                  onPressed: _busyId == id ? null : () => _confirmDeleteCourse(id, title),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallOutlineBtn(String label, {required VoidCallback? onPressed, Color? color}) {
    final c = color ?? const Color(0xFF475569);
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: c,
        side: BorderSide(color: c.withValues(alpha: 0.3)),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Future<void> _confirmDeleteCourse(String id, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(trLang(widget.lang, 'Delete course?', 'कोर्स हटाएं?', 'कोर्स काढायचा?'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text('$title — ${trLang(widget.lang, 'If the course is published it must be unpublished first.', 'यदि कोर्स प्रकाशित है तो पहले अप्रकाशित करें।', 'कोर्स प्रकाशित असल्यास आधी अप्रकाशित करा.')}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'काढा')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _act(id, () async {
      try {
        await ApiService.deleteCourse(id);
      } on ApiException {
        await ApiService.setCourseStatus(id, 'unpublished');
        await ApiService.deleteCourse(id);
      }
    }, trLang(widget.lang, 'Course deleted.', 'कोर्स हटाया गया।', 'कोर्स काढला गेला.'));
  }

  void _showCourseForm({Map<String, dynamic>? existing}) {
    showDialog(
      context: context,
      builder: (_) => _EditCourseDialog(
        lang: widget.lang,
        existing: existing,
        onSaved: _load,
      ),
    );
  }

  Future<void> _showModules(String courseId, String courseTitle) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CourseModulesSheet(
        courseId: courseId,
        courseTitle: courseTitle,
        lang: widget.lang,
      ),
    );
    if (mounted) await _load();
  }
}

// ==========================================================================
// Edit course details dialog — owns its controllers (safe disposal).
// ==========================================================================

class _EditCourseDialog extends StatefulWidget {
  final String lang;
  final Map<String, dynamic>? existing;
  final Future<void> Function() onSaved;

  const _EditCourseDialog({required this.lang, this.existing, required this.onSaved});

  @override
  State<_EditCourseDialog> createState() => _EditCourseDialogState();
}

class _EditCourseDialogState extends State<_EditCourseDialog> {
  static const Color _accent = Color(0xFF0097A7);

  late final TextEditingController titleCtrl;
  late final TextEditingController categoryCtrl;
  late final TextEditingController priceCtrl;
  late final TextEditingController descCtrl;
  late final TextEditingController langCtrl;
  late String level;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing ?? const <String, dynamic>{};
    titleCtrl = TextEditingController(text: strOf(e, ['title', 'name']));
    categoryCtrl = TextEditingController(text: strOf(e, ['category', 'domain']));
    priceCtrl = TextEditingController(text: numOf(e, ['priceRupees', 'price'])?.toString() ?? '');
    descCtrl = TextEditingController(text: strOf(e, ['description', 'summary']));
    langCtrl = TextEditingController(text: strOf(e, ['language']));
    const validLevels = ['all_levels', 'beginner', 'intermediate', 'advanced', 'masterclass'];
    final rawLevel = strOf(e, ['level'], 'beginner');
    level = validLevels.contains(rawLevel) ? rawLevel : 'beginner';
  }

  @override
  void dispose() {
    titleCtrl.dispose();
    categoryCtrl.dispose();
    priceCtrl.dispose();
    descCtrl.dispose();
    langCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        isEdit
            ? trLang(widget.lang, 'Edit course', 'कोर्स संपादित', 'कोर्स सुधारा')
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
                  icon: Icons.menu_book_outlined, hint: trLang(widget.lang, 'Enter course title', 'कोर्स शीर्षक लिखें', 'कोर्स शीर्षक लिहा')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: categoryCtrl,
              decoration: farmerInputDeco(trLang(widget.lang, 'Category', 'श्रेणी', 'श्रेणी'),
                  hint: trLang(widget.lang, 'Enter category', 'श्रेणी लिखें', 'श्रेणी लिहा')),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: level,
              decoration: farmerInputDeco(trLang(widget.lang, 'Level', 'स्तर', 'स्तर')),
              items: ['all_levels', 'beginner', 'intermediate', 'advanced', 'masterclass']
                  .map((l) => DropdownMenuItem(value: l, child: Text(l, style: GoogleFonts.inter(fontSize: 12))))
                  .toList(),
              onChanged: (v) => setState(() => level = v ?? level),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: langCtrl,
              decoration: farmerInputDeco(trLang(widget.lang, 'Language', 'भाषा', 'भाषा'),
                  hint: trLang(widget.lang, 'Enter language', 'भाषा लिखें', 'भाषा लिहा')),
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
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
          onPressed: busy
              ? null
              : () async {
                  if (titleCtrl.text.trim().length < 3) {
                    setState(() => error = trLang(widget.lang, 'Title must be at least 3 characters.',
                        'शीर्षक कम से कम 3 अक्षर का होना चाहिए।', 'शीर्षक किमान 3 अक्षरांचे असावे.'));
                    return;
                  }
                  setState(() {
                    busy = true;
                    error = null;
                  });
                  try {
                    final payload = <String, dynamic>{
                      'title': titleCtrl.text.trim(),
                      'level': level,
                      'category': categoryCtrl.text.trim().isEmpty ? 'General' : categoryCtrl.text.trim(),
                      'description': descCtrl.text.trim(),
                      if (langCtrl.text.trim().isNotEmpty) 'language': langCtrl.text.trim(),
                      'priceRupees': num.tryParse(priceCtrl.text.trim()) ?? 0,
                    };
                    if (isEdit) {
                      await ApiService.updateCourse(
                          strOf(widget.existing!, ['id', 'courseId']), payload);
                    } else {
                      await ApiService.createCourse({
                        ...payload,
                        'accessType': (num.tryParse(priceCtrl.text.trim()) ?? 0) > 0 ? 'paid' : 'free',
                      });
                    }
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    await widget.onSaved();
                  } on ApiException catch (e) {
                    if (mounted) {
                      setState(() {
                        busy = false;
                        error = e.message;
                      });
                    }
                  }
                },
          child: Text(trLang(widget.lang, isEdit ? 'Save' : 'Create', isEdit ? 'सहेजें' : 'बनाएं', isEdit ? 'जतन करा' : 'बनवा')),
        ),
      ],
    );
  }
}

// ==========================================================================
// Modules manager sheet — reads GET /v1/courses/{id} `modules` fresh on open
// and after every add/edit/upload/delete. Sends complete CourseModule bodies
// with explicit `id` on POST .../modules and PUT .../modules/{id}.
// ==========================================================================

class _CourseModulesSheet extends StatefulWidget {
  final String courseId;
  final String courseTitle;
  final String lang;

  const _CourseModulesSheet({
    required this.courseId,
    required this.courseTitle,
    required this.lang,
  });

  @override
  State<_CourseModulesSheet> createState() => _CourseModulesSheetState();
}

class _CourseModulesSheetState extends State<_CourseModulesSheet> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _modules = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = _modules.isEmpty;
        _error = null;
      });
    }
    try {
      final course = await ApiService.getCourseById(widget.courseId);
      final mods = <Map<String, dynamic>>[];
      if (course['modules'] is List) {
        for (final m in (course['modules'] as List).whereType<Map>()) {
          mods.add(Map<String, dynamic>.from(m));
        }
      }
      mods.sort((a, b) => (numOf(a, ['order']) ?? 0).compareTo(numOf(b, ['order']) ?? 0));
      if (!mounted) return;
      setState(() {
        _modules = mods;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = trLang(widget.lang, 'Could not load modules.', 'मॉड्यूल लोड नहीं हो सके।', 'मॉड्यूल लोड होऊ शकले नाहीत.');
        _loading = false;
      });
    }
  }

  Future<void> _openModuleEditor({Map<String, dynamic>? existingModule}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ModuleEditorDialog(
        courseId: widget.courseId,
        lang: widget.lang,
        number: existingModule == null ? _modules.length + 1 : _modules.indexOf(existingModule) + 1,
        existingModule: existingModule,
      ),
    );
    if (saved == true && mounted) {
      await _load();
      if (mounted) {
        farmerToast(context,
            trLang(widget.lang, 'Module saved with lessons.', 'मॉड्यूल पाठ सहित सहेजा गया।', 'मॉड्यूल धड्यांसहित जतन झाले.'),
            _accent);
      }
    }
  }

  Future<void> _deleteModule(Map<String, dynamic> m) async {
    final moduleId = strOf(m, ['id', 'moduleId']);
    if (moduleId.isEmpty || _busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(trLang(widget.lang, 'Delete module?', 'मॉड्यूल हटाएं?', 'मॉड्यूल काढायचे?'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text(strOf(m, ['title', 'name'])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'काढा')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ApiService.deleteCourseModule(widget.courseId, moduleId);
      await _load();
      if (mounted) {
        farmerToast(context, trLang(widget.lang, 'Module deleted.', 'मॉड्यूल हटाया।', 'मॉड्यूल काढला.'), _accent);
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLessonMedia(String url) async {
    final full = ApiService.absoluteMediaUrl(url);
    try {
      final ok = await launchUrl(Uri.parse(full), mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        farmerToast(context,
            trLang(widget.lang, 'Could not open media link.', 'मीडिया लिंक नहीं खुल सका।', 'मीडिया लिंक उघडता आला नाही.'),
            Colors.red.shade700);
      }
    } catch (_) {
      if (mounted) {
        farmerToast(context,
            trLang(widget.lang, 'Could not open media link.', 'मीडिया लिंक नहीं खुल सका।', 'मीडिया लिंक उघडता आला नाही.'),
            Colors.red.shade700);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.86,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: Color(0xFFF8FAFC),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${trLang(widget.lang, 'Modules', 'मॉड्यूल', 'मॉड्यूल')} (${_modules.length})',
                        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                      ),
                      Text(
                        widget.courseTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const Divider(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: _accent))
                  : _error != null && _modules.isEmpty
                      ? LoadErrorState(message: _error!, onRetry: _load)
                      : _modules.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  trLang(widget.lang,
                                      'No modules yet — tap Add Module below to name a module and upload video, audio or PDF lessons.',
                                      'अभी कोई मॉड्यूल नहीं — नीचे Add Module दबाकर मॉड्यूल का नाम दें और वीडियो, ऑडियो या PDF पाठ अपलोड करें।',
                                      'अजून मॉड्यूल नाहीत — खाली Add Module दाबून मॉड्यूलचे नाव द्या आणि व्हिडिओ, ऑडिओ किंवा PDF धडे अपलोड करा.'),
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B), height: 1.4),
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              color: _accent,
                              child: ListView(
                                children: [
                                  for (var i = 0; i < _modules.length; i++) _moduleCard(i, _modules[i]),
                                ],
                              ),
                            ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _busy ? null : () => _openModuleEditor(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(trLang(widget.lang, 'Add Module', 'मॉड्यूल जोड़ें', 'मॉड्यूल जोडा'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _moduleCard(int index, Map<String, dynamic> m) {
    final lessons = <Map<String, dynamic>>[];
    if (m['lessons'] is List) {
      for (final l in (m['lessons'] as List).whereType<Map>()) {
        lessons.add(Map<String, dynamic>.from(l));
      }
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${trLang(widget.lang, 'Module', 'मॉड्यूल', 'मॉड्यूल')} ${index + 1}',
                  style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w800, color: _accent),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strOf(m, ['title', 'name'], '—'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                ),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Edit module', 'मॉड्यूल संपादित', 'मॉड्यूल संपादित करा'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _openModuleEditor(existingModule: m),
                icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF64748B)),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Delete module', 'मॉड्यूल हटाएं', 'मॉड्यूल काढा'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _deleteModule(m),
                icon: Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red.shade400),
              ),
            ],
          ),
          if (strOf(m, ['description']).isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(strOf(m, ['description']),
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
          ],
          const Divider(height: 16),
          if (lessons.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                trLang(widget.lang, 'No lessons yet — use Add lesson to upload video, audio or PDF.',
                    'अभी कोई पाठ नहीं — Add lesson से वीडियो, ऑडियो या PDF अपलोड करें।',
                    'अजून धडे नाहीत — Add lesson ने व्हिडिओ, ऑडिओ किंवा PDF अपलोड करा.'),
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
              ),
            )
          else
            for (var j = 0; j < lessons.length; j++) _lessonTile(lessons[j], j),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: _accent,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              onPressed: () => _openModuleEditor(existingModule: m),
              icon: const Icon(Icons.upload_file_rounded, size: 16),
              label: Text(trLang(widget.lang, 'Add lesson', 'पाठ जोड़ें', 'धडा जोडा'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lessonTile(Map<String, dynamic> l, int index) {
    final kind = strOf(l, ['kind'], 'video');
    final mediaUrl = strOf(l, ['mediaUrl']);
    final dur = numOf(l, ['durationMinutes'])?.round() ?? 0;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Icon(courseLessonKindIcon(kind), size: 18, color: _accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strOf(l, ['title'], 'Lesson ${index + 1}'),
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                ),
                Text(
                  '${courseLessonKindLabel(kind, widget.lang)} · $dur min',
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          if (mediaUrl.isNotEmpty)
            IconButton(
              tooltip: trLang(widget.lang, 'Open lesson media', 'पाठ मीडिया खोलें', 'धडा मीडिया उघडा'),
              visualDensity: VisualDensity.compact,
              onPressed: () => _openLessonMedia(mediaUrl),
              icon: const Icon(Icons.open_in_new_rounded, size: 17, color: Color(0xFF0097A7)),
            ),
        ],
      ),
    );
  }
}

class _ModuleEditorDialog extends StatefulWidget {
  final String courseId;
  final String lang;
  final int number;
  final Map<String, dynamic>? existingModule;

  const _ModuleEditorDialog({
    required this.courseId,
    required this.lang,
    required this.number,
    this.existingModule,
  });

  @override
  State<_ModuleEditorDialog> createState() => _ModuleEditorDialogState();
}

class _ModuleEditorDialogState extends State<_ModuleEditorDialog> {
  static const Color _accent = Color(0xFF0097A7);

  late final CourseModuleDraft _draft;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _draft = widget.existingModule != null
        ? CourseModuleDraft.fromJson(widget.existingModule!)
        : CourseModuleDraft();
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_draft.titleCtrl.text.trim().isEmpty) {
      setState(() => _error = trLang(widget.lang, 'Enter a module name.', 'मॉड्यूल का नाम दर्ज करें।', 'मॉड्यूलचे नाव टाका.'));
      return;
    }
    final modErr = validateCourseModules([_draft], widget.lang);
    if (modErr != null) {
      setState(() => _error = modErr);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final payload = _draft.toModuleJson(widget.number);
      if (widget.existingModule != null) {
        final moduleId = strOf(widget.existingModule!, ['id', 'moduleId'], _draft.id);
        payload['id'] = moduleId;
        await ApiService.updateCourseModule(widget.courseId, moduleId, payload);
      } else {
        await ApiService.addCourseModule(widget.courseId, payload);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = trLang(widget.lang, 'Could not save module — please try again.',
              'मॉड्यूल सहेजा नहीं जा सका — पुनः प्रयास करें।', 'मॉड्यूल जतन होऊ शकला नाही — पुन्हा प्रयत्न करा.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingModule != null;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        isEdit
            ? trLang(widget.lang, 'Edit Module & Upload Lessons', 'मॉड्यूल संपादित और पाठ अपलोड', 'मॉड्यूल संपादित व धडे अपलोड')
            : trLang(widget.lang, 'Add Module', 'मॉड्यूल जोड़ें', 'मॉड्यूल जोडा'),
        style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CourseModuleDraftEditor(
                module: _draft,
                number: widget.number,
                lang: widget.lang,
                accent: _accent,
                onChanged: () {
                  if (mounted) setState(() {});
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Text(trLang(widget.lang, 'Save Module', 'मॉड्यूल सहेजें', 'मॉड्यूल जतन करा')),
        ),
      ],
    );
  }
}
