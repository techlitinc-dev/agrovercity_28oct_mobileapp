// ==========================================================================
// GURUKUL INSTRUCTOR — SHARED "CREATE COURSE" SHEET
// Website parity (InstructorConsoleHome / CourseBuilderHomePage): fields
// Course title *, Crop / topic, Language (hi/mr/en), Access (free|paid),
// Listed price (INR) * (required when paid). Submits to POST /v1/courses
// (academy courses module) and returns the created course map so callers
// can navigate (the website opens the full builder on the new course).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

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
  // Empty by default (2026-12-15) — _create() falls back to "General" only
  // when the teacher leaves it blank.
  final _categoryCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  String _language = 'hi';
  String _accessType = 'free';
  bool _creating = false;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _categoryCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      !_creating &&
      _titleCtrl.text.trim().length >= 3 &&
      (_accessType == 'free' || (num.tryParse(_priceCtrl.text.trim()) ?? 0) > 0);

  Future<void> _create() async {
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final course = await ApiService.createCourse({
        'title': _titleCtrl.text.trim(),
        'category': _categoryCtrl.text.trim().isEmpty ? 'General' : _categoryCtrl.text.trim(),
        'accessType': _accessType,
        'priceRupees': _accessType == 'paid' ? num.tryParse(_priceCtrl.text.trim()) ?? 0 : 0,
        'language': _language,
      });
      // Publish immediately (2026-12-18, user decision). The server creates
      // courses as `pendingReview`, and the student catalog
      // (GET /v1/courses — the Courses tile) only serves `published` ones;
      // live-verified that without this step a teacher-created course never
      // reaches the catalog or its category filter. Self-publish is
      // teacher-allowed server-side (no admin gate); the builder's
      // Unpublish toggle remains the reversal path. A publish failure must
      // not lose the created course — it stays `pendingReview` with the
      // builder Publish toggle as the retry.
      var courseId = strOf(course, ['id']);
      for (final k in ['course', 'data']) {
        if (courseId.isEmpty && course[k] is Map) {
          courseId = strOf(Map<String, dynamic>.from(course[k] as Map), ['id']);
        }
      }
      var published = false;
      if (courseId.isNotEmpty) {
        try {
          await ApiService.setCourseStatus(courseId, 'published');
          course['status'] = 'published';
          published = true;
        } on ApiException catch (_) {
          published = false;
        } catch (_) {
          published = false;
        }
      }
      if (!mounted) return;
      farmerToast(
        context,
        published
            ? trLang(
                widget.lang,
                'Course published — it is now visible in the Courses catalog under its category.',
                'कोर्स प्रकाशित — अब यह Courses कैटलॉग में अपनी श्रेणी के अंतर्गत दिखेगा।',
                'कोर्स प्रकाशित — आता तो Courses कॅटलॉगमध्ये त्याच्या श्रेणीखाली दिसेल.',
              )
            : trLang(
                widget.lang,
                'Course created (pending review) — open the Course Builder and tap Publish to list it in the catalog.',
                'कोर्स बन गया (समीक्षा बाकी) — कैटलॉग में लिस्ट करने के लिए Course Builder में Publish दबाएं।',
                'कोर्स तयार झाला (समीक्षा बाकी) — कॅटलॉगमध्ये सूचीबद्ध करण्यासाठी Course Builder मध्ये Publish दाबा.',
              ),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                  width: 40, height: 4,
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
              Text(
                trLang(widget.lang,
                    'Free courses enrol instantly; for paid courses learners pay you directly and you grant access manually.',
                    'मुफ़्त कोर्स में तुरंत नामांकन होता है; पेड़ कोर्स में शिक्षार्थी सीधे आपको भुगतान करता है और आप एक्सेस देते हैं।',
                    'मोफत कोर्समध्ये लगेच प्रवेश होतो; पेड कोर्समध्ये विद्यार्थी थेट तुम्हाला पैसे देतो आणि तुम्ही प्रवेश देता.'),
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B), height: 1.35),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleCtrl,
                onChanged: (_) => setState(() {}),
                decoration: farmerInputDeco(
                    trLang(widget.lang, 'Course title *', 'कोर्स शीर्षक *', 'कोर्स शीर्षक *'),
                    hint: 'Tomato Protection Masterclass'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _categoryCtrl,
                      decoration: farmerInputDeco(
                          trLang(widget.lang, 'Crop / topic', 'फसल / विषय', 'पीक / विषय'),
                          hint: trLang(widget.lang, 'e.g. General', 'जैसे General', 'उदा. General')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _language,
                      decoration: farmerInputDeco(trLang(widget.lang, 'Language', 'भाषा', 'भाषा')),
                      items: [
                        DropdownMenuItem(value: 'hi', child: Text('Hindi', style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'mr', child: Text('Marathi', style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'en', child: Text('English', style: GoogleFonts.inter(fontSize: 12))),
                      ],
                      onChanged: (v) => setState(() => _language = v ?? _language),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _accessType,
                      decoration: farmerInputDeco(trLang(widget.lang, 'Access', 'पहुंच', 'प्रवेश')),
                      items: [
                        DropdownMenuItem(
                          value: 'free',
                          child: Text(
                            trLang(widget.lang, 'Free — instant enrolment', 'मुफ़्त — तुरंत नामांकन', 'मोफत — लगेच प्रवेश'),
                            style: GoogleFonts.inter(fontSize: 11.5),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'paid',
                          child: Text(
                            trLang(widget.lang, 'Paid — learner pays you directly', 'पेड — शिक्षार्थी सीधे भुगतान', 'पेड — विद्यार्थी थेट पेमेंट'),
                            style: GoogleFonts.inter(fontSize: 11.5),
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
              if (_accessType == 'free') ...[
                const SizedBox(height: 10),
                Text(
                  trLang(widget.lang, 'Price', 'मूल्य', 'किंमत'),
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                ),
                Text(
                  trLang(widget.lang, 'Free (₹0)', 'मुफ़्त (₹0)', 'मोफत (₹0)'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF64748B)),
                ),
              ],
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
                        width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  trLang(widget.lang, 'Create & Open Builder', 'बनाएं और बिल्डर खोलें', 'बनवा आणि बिल्डर उघडा'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
