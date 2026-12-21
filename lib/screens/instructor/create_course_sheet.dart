// ==========================================================================
// GURUKUL INSTRUCTOR — SHARED "CREATE COURSE" SHEET
// Fields: Course title *, Crop / topic, Language (hi/mr/en/Other write your
// own), Access (free|paid), Listed price (INR) *, Course cover upload / URL,
// and Add Module with module-wise video / audio / PDF upload rows.
// Submits POST /v1/courses (with explicit module & lesson ids in `modules`),
// then attempts publish and re-reads GET /v1/courses/{id} for the REAL status.
// Live-verified 2026-12-21: server ignores teacher PUT status='published' and
// ignores autoPublish — publishing happens via admin Approve on 5272
// (POST /v1/admin/courses/{id}/review {action:'publish'}). Toast reflects the
// real status instead of falsely claiming the course is already in catalog.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'course_module_widgets.dart';

class InstructorCreateCourseSheet {
  /// Returns the created course map on success, null when cancelled.
  static Future<Map<String, dynamic>?> show(BuildContext context, {String lang = 'en'}) async {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CreateCourseSheet(lang: lang),
    );
  }
}

class _CreateCourseSheet extends StatefulWidget {
  final String lang;
  const _CreateCourseSheet({required this.lang});

  @override
  State<_CreateCourseSheet> createState() => _CreateCourseSheetState();
}

class _CreateCourseSheetState extends State<_CreateCourseSheet> {
  static const Color _accent = Color(0xFF0097A7);

  final _titleCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _customLangCtrl = TextEditingController();
  final _coverUrlCtrl = TextEditingController();
  final _courseMediaUrlCtrl = TextEditingController();

  final List<CourseModuleDraft> _modules = [];

  String _language = 'hi';
  String _accessType = 'free';
  bool _creating = false;
  bool _coverUploading = false;
  String? _coverName;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _categoryCtrl.dispose();
    _priceCtrl.dispose();
    _customLangCtrl.dispose();
    _coverUrlCtrl.dispose();
    _courseMediaUrlCtrl.dispose();
    for (final m in _modules) {
      m.dispose();
    }
    super.dispose();
  }

  bool get _canSubmit =>
      !_creating &&
      !_coverUploading &&
      _titleCtrl.text.trim().length >= 3 &&
      (_language != 'other' || _customLangCtrl.text.trim().isNotEmpty) &&
      (_accessType == 'free' || (num.tryParse(_priceCtrl.text.trim()) ?? 0) > 0);

  void _addModule() {
    setState(() {
      _modules.add(CourseModuleDraft());
    });
  }

  void _removeModule(CourseModuleDraft m) {
    setState(() => _modules.remove(m));
    WidgetsBinding.instance.addPostFrameCallback((_) => m.dispose());
  }

  Future<void> _pickCover() async {
    if (_coverUploading) return;
    setState(() => _coverUploading = true);
    try {
      final url = await pickAndUploadCoverImage();
      if (!mounted) return;
      if (url != null && url.isNotEmpty) {
        setState(() {
          _coverUrlCtrl.text = url;
          _coverName = 'Cover image uploaded';
        });
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } catch (_) {
      if (mounted) {
        farmerToast(
            context,
            trLang(widget.lang, 'Cover upload failed — please try again or paste a link.',
                'कवर अपलोड विफल — पुनः प्रयास करें या लिंक पेस्ट करें।', 'कव्हर अपलोड अयशस्वी — पुन्हा प्रयत्न करा.'),
            Colors.red.shade700);
      }
    } finally {
      if (mounted) setState(() => _coverUploading = false);
    }
  }

  Future<void> _create() async {
    final modError = validateCourseModules(_modules, widget.lang);
    if (modError != null) {
      setState(() => _error = modError);
      return;
    }
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final payload = <String, dynamic>{
        'title': _titleCtrl.text.trim(),
        'category': _categoryCtrl.text.trim().isEmpty ? 'General' : _categoryCtrl.text.trim(),
        'language': _language == 'other' ? _customLangCtrl.text.trim() : _language,
        'accessType': _accessType,
        'priceRupees': _accessType == 'paid' ? num.tryParse(_priceCtrl.text.trim()) ?? 0 : 0,
        if (_coverUrlCtrl.text.trim().isNotEmpty) 'thumbnailUrl': _coverUrlCtrl.text.trim(),
        if (_courseMediaUrlCtrl.text.trim().isNotEmpty) 'mediaUrl': _courseMediaUrlCtrl.text.trim(),
        'modules': [for (var i = 0; i < _modules.length; i++) _modules[i].toModuleJson(i + 1)],
      };
      final course = await ApiService.createCourse(payload);
      var courseId = strOf(course, ['id']);
      for (final k in ['course', 'data']) {
        if (courseId.isEmpty && course[k] is Map) {
          courseId = strOf(Map<String, dynamic>.from(course[k] as Map), ['id']);
        }
      }
      var realStatus = strOf(course, ['status'], 'pendingReview');
      if (courseId.isNotEmpty) {
        try {
          await ApiService.setCourseStatus(courseId, 'published');
        } catch (_) {
          // Teacher self-publish is ignored by the server (admin review gate).
        }
        try {
          final fresh = await ApiService.getCourseById(courseId);
          realStatus = strOf(fresh, ['status'], realStatus);
          if (fresh['modules'] is List) course['modules'] = fresh['modules'];
        } catch (_) {}
      }
      course['status'] = realStatus;
      if (!mounted) return;
      final published = realStatus.toLowerCase() == 'published';
      farmerToast(
        context,
        published
            ? trLang(widget.lang,
                'Course published — it is now visible in the Courses catalog under its category.',
                'कोर्स प्रकाशित — अब यह Courses कैटलॉग में अपनी श्रेणी के अंतर्गत दिखेगा।',
                'कोर्स प्रकाशित — आता तो Courses कॅटलॉगमध्ये त्याच्या श्रेणीखाली दिसेल.')
            : trLang(widget.lang,
                'Course created with modules — pending admin review. Approve it on Admin Panel (Gurukul Courses → Approve) to appear in the Courses catalog.',
                'कोर्स मॉड्यूल सहित बन गया — व्यवस्थापक समीक्षा बाकी। Courses कैटलॉग में दिखने के लिए Admin Panel (Gurukul Courses → Approve) पर स्वीकृत करें।',
                'कोर्स मॉड्यूलसहित तयार — प्रशासक तपासणी बाकी. Courses कॅटलॉगमध्ये दिसण्यासाठी Admin Panel (Gurukul Courses → Approve) वर मंजूर करा.'),
        published ? const Color(0xFF059669) : const Color(0xFFB45309),
      );
      Navigator.of(context).pop(course);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _creating = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _creating = false;
          _error = trLang(widget.lang, 'Could not create course — please try again.',
              'कोर्स नहीं बन सका — कृपया पुनः प्रयास करें।', 'कोर्स तयार होऊ शकला नाही — पुन्हा प्रयत्न करा.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                trLang(widget.lang, 'Create Course', 'कोर्स बनाएं', 'कोर्स बनवा'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
              ),
              const SizedBox(height: 4),
              Text(
                trLang(widget.lang,
                    'Free courses enrol instantly once published; add modules and upload video, audio or PDF lessons below.',
                    'प्रकाशित होने पर मुफ़्त कोर्स में तुरंत नामांकन होता है; नीचे मॉड्यूल जोड़ें और वीडियो, ऑडियो या PDF पाठ अपलोड करें।',
                    'प्रकाशित झाल्यावर मोफत कोर्समध्ये लगेच प्रवेश होतो; खाली मॉड्यूल जोडा आणि व्हिडिओ, ऑडिओ किंवा PDF धडे अपलोड करा.'),
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B), height: 1.35),
              ),
              const SizedBox(height: 12),

              // Basic details block (uniform card shape).
              _panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _titleCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Course title *', 'कोर्स शीर्षक *', 'कोर्स शीर्षक *'),
                        hint: trLang(widget.lang, 'Enter course name', 'कोर्स का नाम लिखें', 'कोर्सचे नाव लिहा'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _categoryCtrl,
                            decoration: farmerInputDeco(
                              trLang(widget.lang, 'Crop / topic', 'फसल / विषय', 'पीक / विषय'),
                              hint: trLang(widget.lang, 'Enter crop / topic', 'फसल / विषय लिखें', 'पीक / विषय लिहा'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _language,
                            isExpanded: true,
                            decoration: farmerInputDeco(trLang(widget.lang, 'Language', 'भाषा', 'भाषा')),
                            items: [
                              DropdownMenuItem(value: 'hi', child: Text('Hindi', style: GoogleFonts.inter(fontSize: 12))),
                              DropdownMenuItem(value: 'mr', child: Text('Marathi', style: GoogleFonts.inter(fontSize: 12))),
                              DropdownMenuItem(value: 'en', child: Text('English', style: GoogleFonts.inter(fontSize: 12))),
                              DropdownMenuItem(
                                value: 'other',
                                child: Text(
                                  trLang(widget.lang, 'Other (write your own)', 'अन्य (स्वयं लिखें)', 'इतर (स्वतः लिहा)'),
                                  style: GoogleFonts.inter(fontSize: 12),
                                ),
                              ),
                            ],
                            onChanged: (v) => setState(() => _language = v ?? _language),
                          ),
                        ),
                      ],
                    ),
                    if (_language == 'other') ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _customLangCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Custom language *', 'अन्य भाषा *', 'इतर भाषा *'),
                          hint: trLang(widget.lang, 'Enter language name', 'भाषा का नाम लिखें', 'भाषेचे नाव लिहा'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _accessType,
                            isExpanded: true,
                            decoration: farmerInputDeco(trLang(widget.lang, 'Access', 'पहुंच', 'प्रवेश')),
                            items: [
                              DropdownMenuItem(
                                value: 'free',
                                child: Text(
                                  trLang(widget.lang, 'Free', 'मुफ़्त', 'मोफत'),
                                  style: GoogleFonts.inter(fontSize: 12),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'paid',
                                child: Text(
                                  trLang(widget.lang, 'Paid', 'पेड', 'पेड'),
                                  style: GoogleFonts.inter(fontSize: 12),
                                ),
                              ),
                            ],
                            onChanged: (v) => setState(() => _accessType = v ?? _accessType),
                          ),
                        ),
                        if (_accessType == 'paid') ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _priceCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType: TextInputType.number,
                              decoration: farmerInputDeco(
                                trLang(widget.lang, 'Listed price (INR) *', 'सूचीबद्ध मूल्य (₹) *', 'सूचीबद्ध किंमत (₹) *'),
                                icon: Icons.currency_rupee_rounded,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Course-level upload block (cover image + intro media URL).
              _panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.upload_rounded, size: 17, color: _accent),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            trLang(widget.lang, 'Course Upload', 'कोर्स अपलोड', 'कोर्स अपलोड'),
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _accent,
                          side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                        ),
                        onPressed: _coverUploading ? null : _pickCover,
                        icon: _coverUploading
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(strokeWidth: 2, color: _accent),
                              )
                            : const Icon(Icons.image_outlined, size: 17),
                        label: Text(
                          _coverName != null
                              ? trLang(widget.lang, 'Cover uploaded — tap to change', 'कवर अपलोड हुआ — बदलने हेतु टैप करें', 'कव्हर अपलोड झाले — बदलण्यासाठी टॅप करा')
                              : trLang(widget.lang, 'Upload cover image', 'कवर छवि अपलोड करें', 'कव्हर प्रतिमा अपलोड करा'),
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _coverUrlCtrl,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Cover image URL (optional)', 'कवर छवि URL (वैकल्पिक)', 'कव्हर प्रतिमा URL (ऐच्छिक)'),
                        hint: trLang(widget.lang, 'Paste cover image link', 'कवर छवि लिंक पेस्ट करें', 'कव्हर प्रतिमा लिंक पेस्ट करा'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _courseMediaUrlCtrl,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Course intro / media URL (optional)', 'कोर्स परिचय / मीडिया URL (वैकल्पिक)', 'कोर्स परिचय / मीडिया URL (ऐच्छिक)'),
                        hint: trLang(widget.lang, 'Paste course intro video link', 'कोर्स परिचय वीडियो लिंक पेस्ट करें', 'कोर्स परिचय व्हिडिओ लिंक पेस्ट करा'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Modules container — uniform cards inside, exact 10px gaps.
              _panel(
                color: const Color(0xFFF8FAFC),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.account_tree_rounded, size: 18, color: _accent),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            trLang(widget.lang, 'Modules (${_modules.length})', 'मॉड्यूल (${_modules.length})', 'मॉड्यूल (${_modules.length})'),
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: _accent,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          ),
                          onPressed: _addModule,
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: Text(trLang(widget.lang, 'Add Module', 'मॉड्यूल जोड़ें', 'मॉड्यूल जोडा'),
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                    Text(
                      trLang(widget.lang,
                          'Add module option: give each module a name, then use Add lesson inside it to upload video, audio or PDF with module name.',
                          'प्रत्येक मॉड्यूल का नाम दें और उसके अंदर Add lesson से वीडियो, ऑडियो या PDF अपलोड करें।',
                          'प्रत्येक मॉड्यूलचे नाव द्या आणि त्यात Add lesson वापरून व्हिडिओ, ऑडिओ किंवा PDF अपलोड करा.'),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B), height: 1.3),
                    ),
                    for (var i = 0; i < _modules.length; i++) ...[
                      const SizedBox(height: 10),
                      Builder(
                        builder: (_) {
                          final m = _modules[i];
                          return CourseModuleDraftEditor(
                            key: ValueKey(m.id),
                            module: m,
                            number: i + 1,
                            lang: widget.lang,
                            accent: _accent,
                            onChanged: () {
                              if (mounted) setState(() {});
                            },
                            onRemove: () => _removeModule(m),
                          );
                        },
                      ),
                    ],
                    if (_modules.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _accent,
                            side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                          ),
                          onPressed: _addModule,
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: Text(trLang(widget.lang, 'Add Module', 'मॉड्यूल जोड़ें', 'मॉड्यूल जोडा'),
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFB45309)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        trLang(widget.lang,
                            'Courses are saved immediately with modules and submitted for admin review. Admin approves them on the Admin Panel (Gurukul Courses → Approve) so they appear in the student Courses catalog.',
                            'कोर्स मॉड्यूल सहित तुरंत सहेजे जाते हैं और व्यवस्थापक समीक्षा के लिए भेजे जाते हैं। Admin Panel (Gurukul Courses → Approve) पर स्वीकृति के बाद ये Courses कैटलॉग में दिखते हैं।',
                            'कोर्स मॉड्यूलसहित लगेच जतन होतात आणि प्रशासक तपासणीसाठी पाठवले जातात. Admin Panel (Gurukul Courses → Approve) वर मंजुरीनंतर ते Courses कॅटलॉगमध्ये दिसतात.'),
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF92400E), height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _canSubmit ? _create : null,
                icon: _creating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  trLang(widget.lang, 'Create Course', 'कोर्स बनाएं', 'कोर्स बनवा'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel({required Widget child, Color color = Colors.white}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _accent.withValues(alpha: 0.3)),
      ),
      child: child,
    );
  }
}
