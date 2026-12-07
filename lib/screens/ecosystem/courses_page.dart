// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Courses (Gurukul Academy, student side)
// Web parity: /academy (CourseCatalogView.tsx) — search + category + free/
// paid filters, course cards with Enroll for Free / Contact Instructor to
// Enroll, save toggle; My Learning tab (/academy/my-learning) with the
// grouped learner surface — My Courses (continueLearning / freeCourses /
// paidCourses / awaitingAccess / completedCourses), Saved Courses
// (savedCourses), My Questions (GET /v1/courses/my-questions + ask via
// POST /v1/courses/{id}/questions) and Chat with Instructor
// (POST /v1/courses/{id}/chat → generic ChatThreadPage on /v1/chat/rooms).
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';

class CoursesPage extends StatefulWidget {
  final String lang;
  const CoursesPage({super.key, this.lang = 'en'});

  @override
  State<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends State<CoursesPage> {
  static const Color _accent = Color(0xFFF57C00);

  int _tab = 0; // catalog / my learning
  int _learningSub = 0; // my courses / saved courses / my questions
  bool _loading = true;
  bool _learningLoading = true;
  bool _questionsLoading = true;
  List<Map<String, dynamic>> _courses = [];
  List<Map<String, dynamic>> _allCourses = [];
  Map<String, List<Map<String, dynamic>>> _learning = const {};
  List<Map<String, dynamic>> _myCourses = [];
  List<Map<String, dynamic>> _questions = [];
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  String _category = 'All';
  bool _freeOnly = false;
  bool _paidOnly = false;
  final Set<String> _saved = {};
  String? _busyId;

  static const _groupKeys = [
    'continueLearning',
    'freeCourses',
    'paidCourses',
    'awaitingAccess',
    'completedCourses',
  ];

  @override
  void initState() {
    super.initState();
    _loadCatalog();
    _loadLearning();
    _loadQuestions();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() => _loading = true);
    final rows = await ApiService.getCourseCatalog(
      search: _searchCtrl.text.trim(),
      category: _category,
      isFree: _freeOnly ? true : (_paidOnly ? false : null),
    );
    if (!mounted) return;
    setState(() {
      _courses = rows;
      if (_searchCtrl.text.trim().isEmpty && _category == 'All' && !_freeOnly && !_paidOnly) {
        _allCourses = rows;
      }
      _loading = false;
    });
  }

  Future<void> _loadLearning() async {
    final results = await Future.wait([
      ApiService.getMyLearning(),
      ApiService.getMyCourses(),
    ]);
    if (!mounted) return;
    final grouped = results[0] as Map<String, List<Map<String, dynamic>>>;
    setState(() {
      _learning = grouped;
      _myCourses = results[1] as List<Map<String, dynamic>>;
      _learningLoading = false;
      _saved
        ..clear()
        ..addAll((grouped['savedCourses'] ?? [])
            .map((c) => strOf(c, ['id', 'courseId', '_id']))
            .where((id) => id.isNotEmpty));
    });
  }

  Future<void> _loadQuestions() async {
    final rows = await ApiService.getMyCourseQuestions();
    if (!mounted) return;
    setState(() {
      _questions = rows;
      _questionsLoading = false;
    });
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadCatalog(), _loadLearning(), _loadQuestions()]);
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _loadCatalog);
  }

  List<String> get _categories => [
        'All',
        ...{..._allCourses.map((c) => strOf(c, ['category'])).where((c) => c.isNotEmpty)},
      ];

  /// Unique enrolled courses across the my-learning groups (continue/free/
  /// paid/awaiting/completed), falling back to the flat `all` list and then
  /// to GET /v1/courses/mine.
  List<Map<String, dynamic>> get _enrolled {
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    void addAll(Iterable<Map<String, dynamic>> rows) {
      for (final c in rows) {
        final id = strOf(c, ['id', 'courseId', '_id']);
        final key = id.isNotEmpty ? id : strOf(c, ['title', 'name']);
        if (key.isNotEmpty && seen.add(key)) out.add(c);
      }
    }

    for (final g in _groupKeys) {
      addAll(_learning[g] ?? const []);
    }
    if (out.isEmpty) addAll(_learning['all'] ?? const []);
    if (out.isEmpty) addAll(_myCourses);
    return out;
  }

  Future<void> _enrollFree(Map<String, dynamic> c) async {
    final id = strOf(c, ['id', 'courseId']);
    final name = strOf(c, ['title', 'name'], 'course');
    setState(() => _busyId = id);
    try {
      await ApiService.enrollCourse(id);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Enrolled in "$name"! Find it under My Learning.',
              '"$name" में नामांकन हुआ! My Learning में देखें।', '"$name" मध्ये नाव नोंदवले! My Learning मध्ये पहा.'),
          const Color(0xFF059669),
        );
      }
      await _loadAll();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _toggleSave(Map<String, dynamic> c) async {
    final id = strOf(c, ['id', 'courseId']);
    final saved = _saved.contains(id);
    final ok = await ApiService.toggleCourseSave(id, save: !saved);
    if (!mounted) return;
    if (ok) {
      setState(() => saved ? _saved.remove(id) : _saved.add(id));
      farmerToast(
        context,
        saved
            ? trLang(widget.lang, 'Removed "${strOf(c, ['title'])}" from saved courses.',
                '"${strOf(c, ['title'])}" सहेजे गए कोर्स से हटाया गया।', '"${strOf(c, ['title'])}" जतन केलेल्या कोर्समधून हटवला.')
            : trLang(widget.lang, 'Saved "${strOf(c, ['title'])}" for later.',
                '"${strOf(c, ['title'])}" सहेजा गया।', '"${strOf(c, ['title'])}" जतन केला.'),
        const Color(0xFF059669),
      );
      _loadLearning();
    }
  }

  Future<void> _openInstructorChat(Map<String, dynamic> c) async {
    final id = strOf(c, ['id', 'courseId', '_id']);
    final title = strOf(c, ['title', 'name'],
        trLang(widget.lang, 'Course', 'कोर्स', 'कोर्स'));
    setState(() => _busyId = 'chat-$id');
    try {
      final resp = await ApiService.openCourseInstructorChat(id);
      var roomId = strOf(resp, ['roomId', 'chatRoomId', 'id', '_id']);
      if (roomId.isEmpty) {
        for (final k in ['data', 'room', 'chat']) {
          final nested = resp[k];
          if (nested is Map) {
            roomId = strOf(Map<String, dynamic>.from(nested),
                ['roomId', 'chatRoomId', 'id', '_id']);
            if (roomId.isNotEmpty) break;
          }
        }
      }
      if (roomId.isEmpty) {
        throw ApiException(trLang(
            widget.lang,
            'Chat room unavailable — please try again',
            'चैट रूम उपलब्ध नहीं — कृपया पुनः प्रयास करें',
            'चॅट रूम उपलब्ध नाही — कृपया पुन्हा प्रयत्न करा'));
      }
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(
            roomId: roomId,
            title: trLang(widget.lang, 'Chat with Instructor', 'प्रशिक्षक से चैट', 'प्रशिक्षकांशी चॅट'),
            subtitle: title,
            lang: widget.lang,
            accent: _accent,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showAskQuestionDialog([Map<String, dynamic>? course]) {
    final enrolled = _enrolled;
    if (enrolled.isEmpty) {
      farmerToast(
        context,
        trLang(
          widget.lang,
          'Enroll in a course first to ask the instructor a question.',
          'प्रशिक्षक से सवाल पूछने के लिए पहले किसी कोर्स में नामांकन करें।',
          'प्रशिक्षकांना प्रश्न विचारण्यासाठी आधी कोर्समध्ये नाव नोंदवा.',
        ),
        const Color(0xFF0369A1),
      );
      return;
    }
    String? selectedId = course == null
        ? strOf(enrolled.first, ['id', 'courseId', '_id'])
        : strOf(course, ['id', 'courseId', '_id']);
    final questionCtrl = TextEditingController();
    bool posting = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'Ask the Instructor', 'प्रशिक्षक से पूछें', 'प्रशिक्षकांना विचारा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (course == null)
                DropdownButtonFormField<String>(
                  initialValue: selectedId,
                  isExpanded: true,
                  decoration: farmerInputDeco(
                      trLang(widget.lang, 'Course', 'कोर्स', 'कोर्स')),
                  items: enrolled
                      .map((c) => DropdownMenuItem(
                            value: strOf(c, ['id', 'courseId', '_id']),
                            child: Text(
                              strOf(c, ['title', 'name'],
                                  trLang(widget.lang, 'Course', 'कोर्स', 'कोर्स')),
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) => setDlg(() => selectedId = v),
                ),
              if (course == null) const SizedBox(height: 10),
              TextField(
                controller: questionCtrl,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                decoration: farmerInputDeco(
                  trLang(
                    widget.lang,
                    'Type your question (min 4 characters)…',
                    'अपना सवाल लिखें (कम से कम 4 अक्षर)…',
                    'तुमचा प्रश्न लिहा (किमान ४ अक्षरे)…',
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द करें', 'रद्द करा')),
            ),
            ElevatedButton(
              onPressed: posting
                  ? null
                  : () async {
                      final q = questionCtrl.text.trim();
                      if (q.length < 4) {
                        farmerToast(
                          context,
                          trLang(
                            widget.lang,
                            'Question must be at least 4 characters.',
                            'सवाल कम से कम 4 अक्षरों का होना चाहिए।',
                            'प्रश्न किमान ४ अक्षरांचा हवा.',
                          ),
                          Colors.red.shade700,
                        );
                        return;
                      }
                      setDlg(() => posting = true);
                      try {
                        await ApiService.askCourseQuestion(selectedId ?? '', q);
                        if (!mounted) return;
                        if (ctx.mounted) Navigator.pop(ctx);
                        farmerToast(
                          context,
                          trLang(
                            widget.lang,
                            'Question posted — the instructor’s answer will appear in My Questions.',
                            'सवाल पोस्ट हुआ — प्रशिक्षक का उत्तर My Questions में दिखेगा।',
                            'प्रश्न पोस्ट झाला — प्रशिक्षकाचे उत्तर My Questions मध्ये दिसेल.',
                          ),
                          const Color(0xFF059669),
                        );
                        _loadQuestions();
                      } on ApiException catch (e) {
                        setDlg(() => posting = false);
                        if (mounted) {
                          farmerToast(context, e.message, Colors.red.shade700);
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(posting
                  ? trLang(widget.lang, 'Posting…', 'पोस्ट हो रहा है…', 'पोस्ट होत आहे…')
                  : trLang(widget.lang, 'Post Question', 'सवाल पोस्ट करें', 'प्रश्न पोस्ट करा')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadAll,
      lang: widget.lang,
      title: trLang(widget.lang, 'Courses', 'कोर्स', 'कोर्स'),
      subtitle: trLang(
        widget.lang,
        'Gurukul Academy — learn modern farming from experts',
        'गुरुकुल अकादमी — विशेषज्ञों से आधुनिक खेती सीखें',
        'गुरुकुल अकादमी — तज्ज्ञांकडून आधुनिक शेती शिका',
      ),
      icon: Icons.school_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Course Catalog', 'कोर्स कैटलॉग', 'कोर्स कॅटलॉग'),
              '${trLang(widget.lang, 'My Learning', 'मेरी लर्निंग', 'माझे लर्निंग')} (${_enrolled.length})',
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 10),
          if (_tab == 0) ..._catalogTab() else ..._myLearningTab(),
        ],
      ),
    );
  }

  // ------------------------------ catalog tab ------------------------------

  List<Widget> _catalogTab() {
    return [
      TextField(
        controller: _searchCtrl,
        onChanged: _onSearch,
        decoration: farmerInputDeco(
          trLang(widget.lang, 'Search crop, problem, topic…', 'फसल, समस्या, विषय खोजें…', 'पीक, समस्या, विषय शोधा…'),
          icon: Icons.search_rounded,
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _categories.contains(_category) ? _category : 'All',
              isExpanded: true,
              decoration: farmerInputDeco(trLang(widget.lang, 'Category', 'श्रेणी', 'श्रेणी')),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12))))
                  .toList(),
              onChanged: (v) {
                setState(() => _category = v ?? 'All');
                _loadCatalog();
              },
            ),
          ),
          const SizedBox(width: 8),
          _filterPill(trLang(widget.lang, 'Free', 'मुफ्त', 'मोफत'), _freeOnly, () {
            setState(() {
              _freeOnly = !_freeOnly;
              if (_freeOnly) _paidOnly = false;
            });
            _loadCatalog();
          }),
          const SizedBox(width: 6),
          _filterPill(trLang(widget.lang, 'Paid', 'पेड', 'सशुल्क'), _paidOnly, () {
            setState(() {
              _paidOnly = !_paidOnly;
              if (_paidOnly) _freeOnly = false;
            });
            _loadCatalog();
          }),
        ],
      ),
      const SizedBox(height: 10),
      if (_loading)
        _loadingLabel(trLang(widget.lang, 'Loading courses…', 'कोर्स लोड हो रहे हैं…', 'कोर्स लोड होत आहेत…'))
      else if (_courses.isEmpty)
        farmerEmptyState(
          Icons.school_outlined,
          trLang(widget.lang, 'No courses match your filters.', 'आपके फ़िल्टर से कोई कोर्स नहीं मिला।', 'तुमच्या फिल्टरशी कोणताही कोर्स जुळत नाही.'),
          trLang(widget.lang, 'Try widening the search or clearing filters.', 'खोज बढ़ाएं या फ़िल्टर साफ़ करें।', 'शोध वाढवा किंवा फिल्टर साफ करा.'),
          _accent,
        )
      else
        ..._courses.map(_courseCard),
    ];
  }

  // ---------------------------- my learning tab ----------------------------

  List<Widget> _myLearningTab() {
    final saved = _learning['savedCourses'] ?? const <Map<String, dynamic>>[];
    return [
      farmerTabPills(
        tabs: [
          '${trLang(widget.lang, 'My Courses', 'मेरे कोर्स', 'माझे कोर्स')} (${_enrolled.length})',
          '${trLang(widget.lang, 'Saved Courses', 'सहेजे कोर्स', 'जतन केलेले कोर्स')} (${saved.length})',
          '${trLang(widget.lang, 'My Questions', 'मेरे सवाल', 'माझे प्रश्न')} (${_questions.length})',
        ],
        selected: _learningSub,
        color: const Color(0xFF0288D1),
        onTap: (i) => setState(() => _learningSub = i),
      ),
      const SizedBox(height: 8),
      if (_learningSub == 0) ..._myCoursesSection()
      else if (_learningSub == 1) ..._savedCoursesSection(saved)
      else ..._myQuestionsSection(),
    ];
  }

  List<Widget> _myCoursesSection() {
    if (_learningLoading) {
      return [_loadingLabel(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'))];
    }
    final grouped = _groupKeys.any((g) => (_learning[g] ?? const []).isNotEmpty);
    if (!grouped) {
      final flat = _enrolled;
      if (flat.isEmpty) {
        return [
          farmerEmptyState(
            Icons.menu_book_outlined,
            trLang(widget.lang, 'No enrollments yet', 'अभी कोई नामांकन नहीं', 'अजून नाव नोंदवलेले नाही'),
            trLang(
              widget.lang,
              'Enroll in a free course from the catalog and it appears here.',
              'कैटलॉग से किसी मुफ्त कोर्स में नामांकन करें, वह यहां दिखेगा।',
              'कॅटलॉगमधील मोफत कोर्समध्ये नाव नोंदवा, तो येथे दिसेल.',
            ),
            _accent,
          ),
        ];
      }
      return flat.map((c) => _learningCourseCard(c)).toList();
    }
    final labels = <String, String>{
      'continueLearning': trLang(widget.lang, 'Continue Learning', 'सीखना जारी रखें', 'शिकणे सुरू ठेवा'),
      'freeCourses': trLang(widget.lang, 'Free Courses', 'मुफ्त कोर्स', 'मोफत कोर्स'),
      'paidCourses': trLang(widget.lang, 'Paid Courses', 'पेड कोर्स', 'सशुल्क कोर्स'),
      'awaitingAccess': trLang(widget.lang, 'Awaiting Instructor Access', 'प्रशिक्षक की स्वीकृति बाकी', 'प्रशिक्षकाच्या स्वीकृतीची प्रतीक्षा'),
      'completedCourses': trLang(widget.lang, 'Completed Courses', 'पूरे हुए कोर्स', 'पूर्ण झालेले कोर्स'),
    };
    return [
      for (final g in _groupKeys)
        if ((_learning[g] ?? const []).isNotEmpty) ...[
          _sectionHeader(labels[g]!, _learning[g]!.length),
          ..._learning[g]!.map((c) => _learningCourseCard(c,
              awaiting: g == 'awaitingAccess', completed: g == 'completedCourses')),
        ],
    ];
  }

  List<Widget> _savedCoursesSection(List<Map<String, dynamic>> saved) {
    if (_learningLoading) {
      return [_loadingLabel(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'))];
    }
    if (saved.isEmpty) {
      return [
        farmerEmptyState(
          Icons.bookmark_border_rounded,
          trLang(widget.lang, 'No saved courses', 'कोई कोर्स सहेजा नहीं', 'कोणताही कोर्स जतन केलेला नाही'),
          trLang(
            widget.lang,
            'Tap the bookmark on any catalog course to save it for later.',
            'कैटलॉग में किसी भी कोर्स पर बुकमार्क दबाकर बाद के लिए सहेजें।',
            'कॅटलॉगमधील कोर्सवर बुकमार्क दाबून नंतरसाठी जतन करा.',
          ),
          _accent,
        ),
      ];
    }
    return saved.map(_savedCourseCard).toList();
  }

  List<Widget> _myQuestionsSection() {
    if (_questionsLoading) {
      return [_loadingLabel(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'))];
    }
    return [
      if (_enrolled.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton.icon(
            onPressed: () => _showAskQuestionDialog(),
            icon: const Icon(Icons.help_outline_rounded, size: 16),
            label: Text(trLang(widget.lang, 'Ask a Question', 'सवाल पूछें', 'प्रश्न विचारा')),
            style: OutlinedButton.styleFrom(
              foregroundColor: _accent,
              side: const BorderSide(color: Color(0xFFFED7AA)),
              padding: const EdgeInsets.symmetric(vertical: 9),
              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      if (_questions.isEmpty)
        farmerEmptyState(
          Icons.quiz_outlined,
          trLang(widget.lang, 'No questions asked yet', 'अभी कोई सवाल नहीं पूछा', 'अजून कोणताही प्रश्न विचारला नाही'),
          trLang(
            widget.lang,
            'Ask a question from any enrolled course and the instructor’s answers will appear here.',
            'किसी भी नामांकित कोर्स से सवाल पूछें, प्रशिक्षक के उत्तर यहां दिखेंगे।',
            'नोंदणी केलेल्या कोर्समधून प्रश्न विचारा, प्रशिक्षकांची उत्तरे येथे दिसतील.',
          ),
          _accent,
        )
      else
        ..._questions.map(_questionCard),
    ];
  }

  // ------------------------------- widgets --------------------------------

  Widget _loadingLabel(String label) {
    return Padding(
      padding: const EdgeInsets.all(30),
      child: Center(
        child: Text(label,
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
      ),
    );
  }

  Widget _sectionHeader(String title, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: Color(0xFF0288D1), shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            '$title ($count)',
            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
        ],
      ),
    );
  }

  int _progressOf(Map<String, dynamic> c) => c['progressPct'] is num
      ? (c['progressPct'] as num).toInt()
      : (c['progress'] is num ? (c['progress'] as num).toInt() : 0);

  Widget _learningCourseCard(Map<String, dynamic> c,
      {bool awaiting = false, bool completed = false}) {
    final id = strOf(c, ['id', 'courseId', '_id']);
    final progress = _progressOf(c);
    final chatBusy = _busyId == 'chat-$id';
    return farmerCard(
      borderColor: const Color(0xFFFED7AA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (awaiting)
                farmerStatusChip(
                  trLang(widget.lang, 'AWAITING ACCESS', 'स्वीकृति बाकी', 'स्वीकृति बाकी'),
                  const Color(0xFFB45309),
                )
              else if (completed)
                farmerStatusChip(
                  trLang(widget.lang, 'COMPLETED', 'पूर्ण', 'पूर्ण'),
                  const Color(0xFF059669),
                ),
              if (awaiting || completed) const SizedBox(width: 6),
              if (strOf(c, ['category']).isNotEmpty)
                farmerStatusChip(strOf(c, ['category']).toUpperCase(), const Color(0xFF64748B)),
            ],
          ),
          if (awaiting || completed || strOf(c, ['category']).isNotEmpty)
            const SizedBox(height: 6),
          Text(strOf(c, ['title', 'name'], trLang(widget.lang, 'Course', 'कोर्स', 'कोर्स')),
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          const SizedBox(height: 4),
          Text(
            [
              strOf(c, ['instructor', 'instructorName']),
              if (c['lessonsCount'] is num) '${c['lessonsCount']} ${trLang(widget.lang, 'lessons', 'पाठ', 'धडे')}',
              if (c['durationHours'] is num) '${c['durationHours']}h',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: (progress.clamp(0, 100)) / 100,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFF1F5F9),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF059669)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text('$progress%',
                  style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w900, color: const Color(0xFF059669))),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: chatBusy ? null : () => _openInstructorChat(c),
                  icon: chatBusy
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0288D1)),
                        )
                      : const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                  label: Text(trLang(widget.lang, 'Chat with Instructor', 'प्रशिक्षक से चैट', 'प्रशिक्षकांशी चॅट')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0288D1),
                    side: const BorderSide(color: Color(0xFFBAE6FD)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showAskQuestionDialog(c),
                  icon: const Icon(Icons.help_outline_rounded, size: 14),
                  label: Text(trLang(widget.lang, 'Ask Question', 'सवाल पूछें', 'प्रश्न विचारा')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: const BorderSide(color: Color(0xFFFED7AA)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _savedCourseCard(Map<String, dynamic> c) {
    final id = strOf(c, ['id', 'courseId', '_id']);
    final isFree = c['isFree'] == true || (c['priceRupees'] is num && (c['priceRupees'] as num) <= 0) || c['price'] == 0;
    final price = c['priceRupees'] ?? c['price'];
    return farmerCard(
      borderColor: const Color(0xFFFED7AA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              farmerStatusChip(
                isFree ? trLang(widget.lang, 'FREE', 'मुफ्त', 'मोफत') : '₹${price is num ? price.round() : '—'}',
                isFree ? const Color(0xFF059669) : const Color(0xFFB45309),
              ),
              const SizedBox(width: 6),
              if (strOf(c, ['category']).isNotEmpty)
                farmerStatusChip(strOf(c, ['category']).toUpperCase(), const Color(0xFF64748B)),
              const Spacer(),
              IconButton(
                onPressed: () => _toggleSave(c),
                tooltip: trLang(widget.lang, 'Remove from saved', 'सहेजे से हटाएं', 'जतन केलेल्यांमधून हटवा'),
                icon: const Icon(Icons.bookmark_rounded, size: 18, color: _accent),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Text(strOf(c, ['title', 'name'], trLang(widget.lang, 'Course', 'कोर्स', 'कोर्स')),
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          const SizedBox(height: 3),
          Text(
            [
              strOf(c, ['instructor', 'instructorName']),
              if (c['lessonsCount'] is num) '${c['lessonsCount']} ${trLang(widget.lang, 'lessons', 'पाठ', 'धडे')}',
              if (c['durationHours'] is num) '${c['durationHours']}h',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: isFree
                ? ElevatedButton(
                    onPressed: _busyId == id ? null : () => _enrollFree(c),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(_busyId == id
                        ? trLang(widget.lang, 'Enrolling…', 'नामांकन हो रहा है…', 'नाव नोंद होत आहे…')
                        : trLang(widget.lang, 'Enroll for Free', 'मुफ्त नामांकन', 'मोफत नाव नोंदवा')),
                  )
                : OutlinedButton(
                    onPressed: () => farmerToast(
                      context,
                      trLang(
                        widget.lang,
                        'Paid enrollment connects you with the instructor — contact request sent from the web academy for now.',
                        'पेड नामांकन प्रशिक्षक से जोड़ता है — अभी संपर्क अनुरोध वेब अकादमी से भेजें।',
                        'सशुल्क नाव नोंदणी प्रशिक्षकांशी जोडते — सध्या संपर्क विनंती वेब अकादमीतून पाठवा.',
                      ),
                      const Color(0xFF0369A1),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: const BorderSide(color: Color(0xFFFED7AA)),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(trLang(widget.lang, 'Contact Instructor to Enroll', 'नामांकन हेतु प्रशिक्षक से संपर्क करें', 'नाव नोंदणीसाठी प्रशिक्षकांशी संपर्क करा')),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _questionCard(Map<String, dynamic> q) {
    final answers = <Map<String, dynamic>>[
      if (q['answers'] is List)
        ...(q['answers'] as List).whereType<Map>().map((a) => Map<String, dynamic>.from(a)),
      if (q['answer'] is String && (q['answer'] as String).isNotEmpty)
        {'answer': q['answer']},
    ];
    final answered = q['answered'] == true ||
        strOf(q, ['status']).toLowerCase() == 'answered' ||
        answers.isNotEmpty;
    final courseTitle = strOf(q, ['courseTitle', 'courseName', 'course']);
    return farmerCard(
      borderColor: const Color(0xFFBAE6FD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              farmerStatusChip(
                answered
                    ? trLang(widget.lang, 'ANSWERED', 'उत्तर मिला', 'उत्तर मिळाले')
                    : trLang(widget.lang, 'AWAITING ANSWER', 'उत्तर बाकी', 'उत्तर बाकी'),
                answered ? const Color(0xFF059669) : const Color(0xFFB45309),
              ),
              const SizedBox(width: 6),
              if (courseTitle.isNotEmpty)
                Expanded(
                  child: Text(
                    courseTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF64748B)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            strOf(q, ['question', 'text', 'title']),
            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A), height: 1.35),
          ),
          if (answers.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final a in answers)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strOf(a, ['answeredBy', 'instructor', 'by'],
                          trLang(widget.lang, 'Instructor', 'प्रशिक्षक', 'प्रशिक्षक')),
                      style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.w800, color: const Color(0xFF059669)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strOf(a, ['answer', 'text', 'body']),
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF14532D), height: 1.35),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _filterPill(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: active ? _accent : Colors.white,
          border: Border.all(color: active ? _accent : const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(label,
            style: GoogleFonts.inter(
                fontSize: 11, fontWeight: FontWeight.bold, color: active ? Colors.white : const Color(0xFF64748B))),
      ),
    );
  }

  Widget _courseCard(Map<String, dynamic> c) {
    final id = strOf(c, ['id', 'courseId']);
    final isFree = c['isFree'] == true || (c['priceRupees'] is num && (c['priceRupees'] as num) <= 0) || c['price'] == 0;
    final price = c['priceRupees'] ?? c['price'];
    final saved = _saved.contains(id);
    return farmerCard(
      borderColor: const Color(0xFFFED7AA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              farmerStatusChip(
                isFree ? trLang(widget.lang, 'FREE', 'मुफ्त', 'मोफत') : '₹${price is num ? price.round() : '—'}',
                isFree ? const Color(0xFF059669) : const Color(0xFFB45309),
              ),
              const SizedBox(width: 6),
              if (strOf(c, ['category']).isNotEmpty)
                farmerStatusChip(strOf(c, ['category']).toUpperCase(), const Color(0xFF64748B)),
              const Spacer(),
              IconButton(
                onPressed: () => _toggleSave(c),
                tooltip: saved
                    ? trLang(widget.lang, 'Remove from saved', 'सहेजे से हटाएं', 'जतन केलेल्यांमधून हटवा')
                    : trLang(widget.lang, 'Save course', 'कोर्स सहेजें', 'कोर्स जतन करा'),
                icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    size: 18, color: saved ? _accent : const Color(0xFF94A3B8)),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Text(strOf(c, ['title', 'name'], trLang(widget.lang, 'Course', 'कोर्स', 'कोर्स')),
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          const SizedBox(height: 3),
          Text(
            [
              strOf(c, ['instructor', 'instructorName']),
              if (c['lessonsCount'] is num) '${c['lessonsCount']} ${trLang(widget.lang, 'lessons', 'पाठ', 'धडे')}',
              if (c['durationHours'] is num) '${c['durationHours']}h',
              if (c['enrollments'] is num) '${c['enrollments']} ${trLang(widget.lang, 'learners', 'शिक्षार्थी', 'शिक्षार्थी')}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
          ),
          if (strOf(c, ['description', 'summary']).isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(strOf(c, ['description', 'summary']),
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 10, height: 1.35, color: const Color(0xFF475569))),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: isFree
                ? ElevatedButton(
                    onPressed: _busyId == id ? null : () => _enrollFree(c),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(_busyId == id
                        ? trLang(widget.lang, 'Enrolling…', 'नामांकन हो रहा है…', 'नाव नोंद होत आहे…')
                        : trLang(widget.lang, 'Enroll for Free', 'मुफ्त नामांकन', 'मोफत नाव नोंदवा')),
                  )
                : OutlinedButton(
                    onPressed: () => farmerToast(
                      context,
                      trLang(
                        widget.lang,
                        'Paid enrollment connects you with the instructor — contact request sent from the web academy for now.',
                        'पेड नामांकन प्रशिक्षक से जोड़ता है — अभी संपर्क अनुरोध वेब अकादमी से भेजें।',
                        'सशुल्क नाव नोंदणी प्रशिक्षकांशी जोडते — सध्या संपर्क विनंती वेब अकादमीतून पाठवा.',
                      ),
                      const Color(0xFF0369A1),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: const BorderSide(color: Color(0xFFFED7AA)),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(trLang(widget.lang, 'Contact Instructor to Enroll', 'नामांकन हेतु प्रशिक्षक से संपर्क करें', 'नाव नोंदणीसाठी प्रशिक्षकांशी संपर्क करा')),
                  ),
          ),
        ],
      ),
    );
  }
}
