// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Courses (Gurukul Academy, student side)
// Web parity: /academy (CourseCatalogView.tsx) — search + category + free/
// paid filters, course cards with Enroll for Free / Contact Instructor to
// Enroll, save toggle; My Learning tab (/academy/my-learning) as stacked
// blocks (2026-12-18, user decision): "My Courses (N)" (the grouped
// continueLearning / freeCourses / paidCourses / awaitingAccess /
// completedCourses sections) followed by "Saved Courses (N)" — same card
// style as the catalog, no sub-tabs. Chat with Instructor stays
// (POST /v1/courses/{id}/chat → generic ChatThreadPage on /v1/chat/rooms).
// My Questions / Ask Question were removed entirely (2026-12-18).
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';
import '../instructor/instructor_chat_navigation.dart';
import 'course_contact_dialog.dart';
import 'course_player_page.dart';

class CoursesPage extends StatefulWidget {
  final String lang;
  const CoursesPage({super.key, this.lang = 'en'});

  @override
  State<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends State<CoursesPage> {
  static const Color _accent = Color(0xFFF57C00);

  int _tab = 0; // catalog / my learning
  bool _loading = true;
  bool _learningLoading = true;
  List<Map<String, dynamic>> _courses = [];
  List<Map<String, dynamic>> _allCourses = [];
  Map<String, List<Map<String, dynamic>>> _learning = const {};
  List<Map<String, dynamic>> _myCourses = [];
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

  Future<void> _loadAll() async {
    await Future.wait([_loadCatalog(), _loadLearning()]);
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

  /// IDs of courses the learner already has access to / is enrolled in —
  /// hidden from Course Catalog (2026-12-21 user requirement).
  Set<String> get _enrolledIds {
    final ids = <String>{};
    for (final c in _enrolled) {
      final id = strOf(c, ['id', 'courseId', '_id']);
      if (id.isNotEmpty) ids.add(id);
    }
    for (final c in _courses) {
      if (c['hasAccess'] == true || c['isPurchased'] == true || c['isEnrolled'] == true) {
        final id = strOf(c, ['id', 'courseId', '_id']);
        if (id.isNotEmpty) ids.add(id);
      }
    }
    return ids;
  }

  List<Map<String, dynamic>> get _visibleCatalogCourses {
    final enrolledIds = _enrolledIds;
    if (enrolledIds.isEmpty) return _courses;
    return _courses
        .where((c) => !enrolledIds.contains(strOf(c, ['id', 'courseId', '_id'])))
        .toList();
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
      if (!mounted || roomId.isEmpty) return;
      final String safeRoom = roomId;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(
            roomId: safeRoom,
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

  Widget _paidCourseActionButton(Map<String, dynamic> c) {
    final id = strOf(c, ['id', 'courseId']);
    final hasAccess = c['hasAccess'] == true || c['isPurchased'] == true;
    if (hasAccess) {
      final busy = _busyId == 'chat-$id';
      return OutlinedButton.icon(
        onPressed: busy ? null : () => _openInstructorChat(c),
        icon: busy
            ? const SizedBox(
                width: 13, height: 13,
                child: CircularProgressIndicator(strokeWidth: 2, color: _accent),
              )
            : const Icon(Icons.chat_bubble_outline_rounded, size: 15),
        label: Text(trLang(widget.lang, 'Chat with Instructor', 'प्रशिक्षक से चैट', 'प्रशिक्षकांशी चॅट')),
        style: OutlinedButton.styleFrom(
          foregroundColor: _accent,
          side: const BorderSide(color: Color(0xFFFED7AA)),
          padding: const EdgeInsets.symmetric(vertical: 9),
          textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
    final contactBusy = _busyId == 'contact-$id';
    return OutlinedButton.icon(
      onPressed: contactBusy ? null : () => _contactInstructorToEnroll(c),
      icon: contactBusy
          ? const SizedBox(
              width: 13, height: 13,
              child: CircularProgressIndicator(strokeWidth: 2, color: _accent),
            )
          : const Icon(Icons.chat_bubble_outline_rounded, size: 15),
      style: OutlinedButton.styleFrom(
        foregroundColor: _accent,
        side: const BorderSide(color: Color(0xFFFED7AA)),
        padding: const EdgeInsets.symmetric(vertical: 9),
        textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      label: Text(trLang(widget.lang, 'Contact Instructor to Enroll',
          'नामांकन हेतु प्रशिक्षक से संपर्क करें', 'नाव नोंदणीसाठी प्रशिक्षकांशी संपर्क करा')),
    );
  }

  /// "Contact Instructor to Enroll" — opens the chat window with the course
  /// instructor:
  ///   1. Try POST /v1/courses/{id}/chat immediately (already enrolled /
  ///      contact-unlocked users open chat on one tap, no dialog).
  ///   2. Fallback to existing GET .../contact-requests/mine `chatRoomId` (user
  ///      already has an active contact room).
  ///   3. Otherwise open CourseContactDialog (terms + MPIN per server contract)
  ///      → POST contact-requests → open ChatThreadPage on returned `chatRoomId`.
  Future<void> _contactInstructorToEnroll(Map<String, dynamic> c) async {
    final id = strOf(c, ['id', 'courseId']);
    final title = strOf(c, ['title', 'name'], 'Course');
    final instructorName = strOf(c, ['instructorName', 'instructor']);
    if (id.isEmpty) return;

    setState(() => _busyId = 'contact-$id');
    var firstTry = '';
    try {
      firstTry = extractChatRoomId(await ApiService.openCourseInstructorChat(id));
    } catch (_) {
      firstTry = '';
    }
    if (!mounted) return;
    if (firstTry.isNotEmpty) {
      setState(() => _busyId = null);
      _pushCourseChatThread(firstTry, instructorName, title);
      return;
    }

    final mine = await ApiService.getCourseContactRequestMine(id);
    if (!mounted) return;
    setState(() => _busyId = null);
    final mineRoom = extractChatRoomId(mine);
    if (mineRoom.isNotEmpty) {
      _pushCourseChatThread(mineRoom, instructorName, title);
      return;
    }

    final dialogRoom = await showDialog<String>(
      context: context,
      builder: (_) => CourseContactDialog(course: c, lang: widget.lang),
    );
    if (!mounted || dialogRoom == null || dialogRoom.isEmpty) return;
    _pushCourseChatThread(dialogRoom, instructorName, title);
  }

  /// Push ChatThreadPage with a non-empty immutable `roomId` parameter.
  /// Kept as its own method with an unmodified parameter so release web
  /// (dart2js) never shares a mutable closure box between route builder and
  /// async branching locals.
  void _pushCourseChatThread(String roomId, String instructorName, String courseTitle) {
    if (roomId.isEmpty || !mounted) return;
    final String safeRoomId = roomId;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatThreadPage(
          roomId: safeRoomId,
          title: trLang(widget.lang, 'Chat with Instructor', 'प्रशिक्षक से चैट', 'प्रशिक्षकांशी चॅट'),
          subtitle: instructorName.isNotEmpty ? '$instructorName · $courseTitle' : courseTitle,
          lang: widget.lang,
          accent: _accent,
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
      else if (_visibleCatalogCourses.isEmpty)
        farmerEmptyState(
          Icons.school_outlined,
          _courses.isNotEmpty
              ? trLang(widget.lang, 'All matching courses are in My Learning.',
                  'सभी मेल खाने वाले कोर्स My Learning में हैं।',
                  'जुळणारे सर्व कोर्स My Learning मध्ये आहेत.')
              : trLang(widget.lang, 'No courses match your filters.', 'आपके फ़िल्टर से कोई कोर्स नहीं मिला।', 'तुमच्या फिल्टरशी कोणताही कोर्स जुळत नाही.'),
          _courses.isNotEmpty
              ? trLang(widget.lang, 'You are already enrolled in these courses — continue them from My Learning.',
                  'आप इन कोर्स में पहले से नामांकित हैं — इन्हें My Learning से जारी रखें।',
                  'तुम्ही या कोर्समध्ये आधीच नोंदवलेला आहात — ते My Learning मधून सुरू ठेवा.')
              : trLang(widget.lang, 'Try widening the search or clearing filters.', 'खोज बढ़ाएं या फ़िल्टर साफ़ करें।', 'शोध वाढवा किंवा फिल्टर साफ करा.'),
          _accent,
        )
      else
        ..._visibleCatalogCourses.map(_courseCard),
    ];
  }

  // ---------------------------- my learning tab ----------------------------

  /// My Learning as stacked blocks (2026-12-18, user decision — "arrange my
  /// courses, saved courses in proper block just like course catalog"):
  /// a "My Courses (N)" section (with its grouped sub-sections) followed by
  /// a "Saved Courses (N)" block, catalog card style, no sub-tabs. The My
  /// Questions tab and Ask Question flow were removed entirely.
  List<Widget> _myLearningTab() {
    final saved = _learning['savedCourses'] ?? const <Map<String, dynamic>>[];
    return [
      _sectionHeader(
        trLang(widget.lang, 'My Courses', 'मेरे कोर्स', 'माझे कोर्स'),
        _enrolled.length,
      ),
      ..._myCoursesSection(),
      const SizedBox(height: 10),
      _sectionHeader(
        trLang(widget.lang, 'Saved Courses', 'सहेजे कोर्स', 'जतन केलेले कोर्स'),
        saved.length,
      ),
      ..._savedCoursesSection(saved),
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

  int _progressOf(Map<String, dynamic> c) {
    final v = numOf(c, ['progressPercent', 'progressPct', 'progress']) ?? 0;
    if (v > 0 && v <= 1 && c['progressPercent'] == null && c['progressPct'] == null) {
      return (v * 100).round();
    }
    return v.round().clamp(0, 100);
  }

  Future<void> _openCoursePlayer(Map<String, dynamic> c) async {
    final id = strOf(c, ['id', 'courseId', '_id']);
    if (id.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CoursePlayerPage(
          courseId: id,
          lang: widget.lang,
          initialTitle: strOf(c, ['title', 'name']),
        ),
      ),
    );
    if (mounted) await _loadAll();
  }

  Widget _learningCourseCard(Map<String, dynamic> c,
      {bool awaiting = false, bool completed = false}) {
    final id = strOf(c, ['id', 'courseId', '_id']);
    final progress = _progressOf(c);
    final isDone = completed || c['isCompleted'] == true || progress >= 100;
    final revoked = strOf(c, ['accessStatus']).toLowerCase().contains('revoked');
    final chatBusy = _busyId == 'chat-$id';
    final completedLessons = numOf(c, ['completedLessons']);
    final totalLessons = numOf(c, ['totalLessons', 'lessonsCount']);
    final remainingLessons = numOf(c, ['remainingLessons']) ??
        (totalLessons != null && completedLessons != null
            ? (totalLessons - completedLessons).clamp(0, totalLessons)
            : null);
    return farmerCard(
      borderColor: const Color(0xFFFED7AA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (awaiting)
                farmerStatusChip(
                  trLang(widget.lang, 'AWAITING ACCESS', 'स्वीकृति बाकी', 'स्वीकृति बाकी'),
                  const Color(0xFFB45309),
                )
              else if (revoked)
                farmerStatusChip(
                  trLang(widget.lang, 'ACCESS REVOKED', 'एक्सेस रद्द', 'प्रवेश रद्द'),
                  const Color(0xFFB91C1C),
                )
              else if (isDone)
                farmerStatusChip(
                  trLang(widget.lang, 'COMPLETED', 'पूर्ण', 'पूर्ण'),
                  const Color(0xFF059669),
                )
              else
                farmerStatusChip(
                  progress > 0
                      ? trLang(widget.lang, 'IN PROGRESS', 'जारी', 'सुरू')
                      : trLang(widget.lang, 'NOT STARTED', 'शुरू नहीं', 'सुरू नाही'),
                  progress > 0 ? const Color(0xFFB45309) : const Color(0xFF64748B),
                ),
              if (strOf(c, ['category']).isNotEmpty)
                farmerStatusChip(strOf(c, ['category']).toUpperCase(), const Color(0xFF64748B)),
            ],
          ),
          const SizedBox(height: 6),
          Text(strOf(c, ['title', 'name'], trLang(widget.lang, 'Course', 'कोर्स', 'कोर्स')),
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          const SizedBox(height: 4),
          Text(
            [
              strOf(c, ['instructor', 'instructorName']),
              if (totalLessons != null) '$totalLessons ${trLang(widget.lang, 'lessons', 'पाठ', 'धडे')}',
              if (c['durationHours'] is num) '${c['durationHours']}h',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
          ),
          if (!awaiting) ...[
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
            if (completedLessons != null || remainingLessons != null) ...[
              const SizedBox(height: 4),
              Text(
                [
                  if (completedLessons != null && totalLessons != null)
                    '$completedLessons/$totalLessons ${trLang(widget.lang, 'lessons done', 'पाठ पूरे', 'धडे पूर्ण')}',
                  if (!isDone && remainingLessons != null && remainingLessons > 0)
                    '$remainingLessons ${trLang(widget.lang, 'remaining', 'शेष', 'शिल्लक')}',
                ].join(' · '),
                style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF64748B)),
              ),
            ],
          ],
          const SizedBox(height: 8),
          if (!awaiting && !revoked) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: ValueKey('openPlayer_$id'),
                onPressed: () => _openCoursePlayer(c),
                icon: Icon(isDone ? Icons.replay_rounded : Icons.play_arrow_rounded, size: 15),
                label: Text(
                  isDone
                      ? trLang(widget.lang, 'Review Course', 'कोर्स दोहराएं', 'कोर्स उजळा')
                      : progress > 0
                          ? trLang(widget.lang, 'Continue Learning', 'सीखना जारी रखें', 'शिकणे सुरू ठेवा')
                          : trLang(widget.lang, 'Start Course', 'कोर्स शुरू करें', 'कोर्स सुरू करा'),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
          SizedBox(
            width: double.infinity,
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
                : _paidCourseActionButton(c),
          ),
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
          // 2026-12-25: public course reputation — the catalog feed carries
          // ratingCount/ratingSum (fed by POST /v1/courses/{id}/reviews);
          // show the stars so learners can judge quality before enrolling.
          if (c['ratingCount'] is num && (c['ratingCount'] as num) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: [
                  ...List.generate(5, (i) {
                    final avg = c['ratingSum'] is num && (c['ratingCount'] as num) > 0
                        ? (c['ratingSum'] as num) / (c['ratingCount'] as num)
                        : 0;
                    return Icon(
                      i < avg.round() ? Icons.star_rounded : Icons.star_border_rounded,
                      size: 13,
                      color: const Color(0xFFF59E0B),
                    );
                  }),
                  const SizedBox(width: 4),
                  Text(
                    '${((c['ratingSum'] is num ? c['ratingSum'] as num : 0) / (c['ratingCount'] as num)).toStringAsFixed(1)} (${c['ratingCount']})',
                    style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xFFB45309)),
                  ),
                ],
              ),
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
                : _paidCourseActionButton(c),
          ),
        ],
      ),
    );
  }
}
