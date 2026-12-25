// ==========================================================================
// COURSE PLAYER (docs/01 §2.3 / docs/10) — learner classroom & progress
// Web parity: /academy/courses/:id/learn (CoursePlayerPage.tsx):
//   - GET  /v1/courses/{id}/learn     → modules[].lessons[] + userProgress
//     {completedLessonIds, progressPercent, certificateId}
//   - GET  /v1/courses/{id}/progress  → completed vs total lessons, modules
//     done/remaining, percent, certificateId
//   - POST /v1/courses/{id}/lessons/{lessonId}/progress {completed} → Mark
//     complete / Mark incomplete; updates percent & auto-advances on complete.
// Shows real % completed + remaining lessons/modules, inline video playback
// (video_player) + audio/PDF open links + resources, Chat with Instructor,
// and View Course Completion Certificate once certificateId is issued.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../services/api_service.dart';
import '../../utils/certificate_pdf.dart';
import '../../utils/certificate_status.dart';
import '../../widgets/rating_dialog.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';
import '../instructor/certificate_preview_page.dart';

class CoursePlayerPage extends StatefulWidget {
  final String courseId;
  final String lang;
  final String initialTitle;

  const CoursePlayerPage({
    super.key,
    required this.courseId,
    this.lang = 'en',
    this.initialTitle = '',
  });

  @override
  State<CoursePlayerPage> createState() => _CoursePlayerPageState();
}

class _LessonEntry {
  final String moduleId;
  final String moduleTitle;
  final Map<String, dynamic> lesson;
  final int index;
  const _LessonEntry({
    required this.moduleId,
    required this.moduleTitle,
    required this.lesson,
    required this.index,
  });
}

class _CoursePlayerPageState extends State<CoursePlayerPage> {
  static const Color _accent = Color(0xFFF57C00);
  static const Color _green = Color(0xFF059669);

  bool _loading = true;
  String? _error;
  String? _notice;
  bool _saving = false;
  bool _chatBusy = false;
  bool _certBusy = false;

  Map<String, dynamic> _course = {};
  Map<String, dynamic> _progressInfo = {};
  List<_LessonEntry> _lessons = [];
  int _index = 0;
  Set<String> _completedIds = {};
  num _progressPct = 0;
  String _certId = '';

  VideoPlayerController? _videoCtrl;
  String _videoForLesson = '';
  bool _videoFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _disposeVideo();
    super.dispose();
  }

  void _disposeVideo() {
    _videoCtrl?.dispose();
    _videoCtrl = null;
    _videoForLesson = '';
    _videoFailed = false;
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final learn = await ApiService.getCourseLearning(widget.courseId);
      Map<String, dynamic> prog = const {};
      try {
        prog = await ApiService.getCourseProgress(widget.courseId);
      } catch (_) {}
      if (!mounted) return;
      _applyLearnPayload(learn, prog);
      setState(() => _loading = false);
      _syncVideoForCurrentLesson();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = trLang(widget.lang, 'Could not open the classroom — please try again.',
            'कक्षा नहीं खुल सकी — कृपया पुनः प्रयास करें।', 'वर्ग उघडता आला नाही — पुन्हा प्रयत्न करा.');
        _loading = false;
      });
    }
  }

  void _applyLearnPayload(Map<String, dynamic> learn, Map<String, dynamic> prog) {
    _course = learn['course'] is Map
        ? Map<String, dynamic>.from(learn['course'] as Map)
        : Map<String, dynamic>.from(learn);
    _progressInfo = prog.isNotEmpty
        ? prog
        : (learn['progress'] is Map ? Map<String, dynamic>.from(learn['progress'] as Map) : <String, dynamic>{});

    final rawModules = _course['modules'] is List
        ? (_course['modules'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    rawModules.sort((a, b) => (numOf(a, ['order']) ?? 0).compareTo(numOf(b, ['order']) ?? 0));
    final flat = <_LessonEntry>[];
    for (final m in rawModules) {
      final lessons = m['lessons'] is List
          ? (m['lessons'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      lessons.sort((a, b) => (numOf(a, ['order']) ?? 0).compareTo(numOf(b, ['order']) ?? 0));
      for (final l in lessons) {
        flat.add(_LessonEntry(
          moduleId: strOf(m, ['id']),
          moduleTitle: strOf(m, ['title']),
          lesson: l,
          index: flat.length,
        ));
      }
    }
    // Some /learn payloads put lessons at top level when there are no modules.
    if (flat.isEmpty && _course['lessons'] is List) {
      for (final l in (_course['lessons'] as List).whereType<Map>()) {
        flat.add(_LessonEntry(
          moduleId: '',
          moduleTitle: '',
          lesson: Map<String, dynamic>.from(l),
          index: flat.length,
        ));
      }
    }
    _lessons = flat;

    final up = learn['userProgress'] is Map
        ? Map<String, dynamic>.from(learn['userProgress'] as Map)
        : <String, dynamic>{};
    final completedRaw = up['completedLessonIds'] ?? _progressInfo['completedLessonIds'];
    _completedIds = completedRaw is List
        ? completedRaw.map((e) => e.toString()).toSet()
        : <String>{};
    _progressPct = numOf(up, ['progressPercent']) ??
        numOf(_progressInfo, ['progressPercent', 'percent', 'progressPct']) ??
        (_lessons.isEmpty ? 0 : (_completedIds.length * 100 / _lessons.length));
    _certId = strOf(up, ['certificateId']).isNotEmpty
        ? strOf(up, ['certificateId'])
        : strOf(_progressInfo, ['certificateId']);

    final firstIncomplete = _lessons.indexWhere((e) => !_completedIds.contains(strOf(e.lesson, ['id'])));
    _index = firstIncomplete >= 0 ? firstIncomplete : 0;
  }

  _LessonEntry? get _current =>
      _lessons.isEmpty ? null : _lessons[_index.clamp(0, _lessons.length - 1)];

  void _syncVideoForCurrentLesson() {
    final entry = _current;
    final lesson = entry?.lesson ?? const <String, dynamic>{};
    final kind = strOf(lesson, ['kind'], 'video').toLowerCase();
    final url = strOf(lesson, ['mediaUrl']);
    if (kind != 'video' || url.isEmpty) {
      if (_videoCtrl != null) {
        setState(() => _disposeVideo());
      }
      return;
    }
    if (_videoForLesson == url && _videoCtrl != null) return;
    _disposeVideo();
    _videoForLesson = url;
    final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
    _videoCtrl = ctrl;
    ctrl.initialize().then((_) {
      if (!mounted || _videoCtrl != ctrl) return;
      setState(() {});
    }).catchError((_) {
      if (!mounted || _videoCtrl != ctrl) return;
      setState(() => _videoFailed = true);
    });
  }

  void _selectLesson(int idx) {
    if (idx < 0 || idx >= _lessons.length || idx == _index) return;
    setState(() {
      _index = idx;
      _notice = null;
    });
    _syncVideoForCurrentLesson();
  }

  Future<void> _setLessonCompleted(bool completed) async {
    final entry = _current;
    if (entry == null || _saving) return;
    final lessonId = strOf(entry.lesson, ['id']);
    if (lessonId.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
      _notice = null;
    });
    try {
      final res = await ApiService.updateCourseLessonProgress(
        widget.courseId,
        lessonId,
        completed: completed,
      );
      Map<String, dynamic> prog = const {};
      try {
        prog = await ApiService.getCourseProgress(widget.courseId);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        final ids = res['completedLessonIds'];
        if (ids is List) {
          _completedIds = ids.map((e) => e.toString()).toSet();
        } else {
          _completedIds = {..._completedIds};
          if (completed) {
            _completedIds.add(lessonId);
          } else {
            _completedIds.remove(lessonId);
          }
        }
        _progressPct = numOf(res, ['progressPercent']) ??
            numOf(prog, ['progressPercent', 'percent', 'progressPct']) ??
            (_lessons.isEmpty ? 0 : (_completedIds.length * 100 / _lessons.length));
        if (res.containsKey('certificateId')) {
          _certId = strOf(res, ['certificateId']);
        } else if (prog.containsKey('certificateId')) {
          _certId = strOf(prog, ['certificateId']);
        } else if (_progressPct < 100) {
          _certId = '';
        }
        if (prog.isNotEmpty) _progressInfo = prog;
        if (completed) {
          _notice = _progressPct >= 100
              ? trLang(widget.lang, 'Course completed! Your Course Completion Certificate is ready.',
                  'कोर्स पूरा हुआ! आपका पूरा होने का प्रमाणपत्र तैयार है।',
                  'कोर्स पूर्ण झाला! तुमचे पूर्णत्व प्रमाणपत्र तयार आहे.')
              : trLang(widget.lang, 'Lesson marked complete.', 'पाठ पूरा चिह्नित हुआ।', 'धडा पूर्ण चिन्हांकित झाला.');
          if (_index < _lessons.length - 1) {
            _index++;
          }
        }
        _saving = false;
      });
      _syncVideoForCurrentLesson();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = trLang(widget.lang, 'Could not save progress — please try again.',
            'प्रगति सहेजी नहीं गई — कृपया पुनः प्रयास करें।', 'प्रगती जतवली गेली नाही — पुन्हा प्रयत्न करा.');
      });
    }
  }

  Future<void> _openInstructorChat() async {
    if (_chatBusy) return;
    setState(() => _chatBusy = true);
    try {
      final resp = await ApiService.openCourseInstructorChat(widget.courseId);
      final roomId = strOf(resp, ['roomId', 'chatRoomId', 'id']);
      if (!mounted) return;
      if (roomId.isEmpty) {
        farmerToast(context, trLang(widget.lang, 'Chat room unavailable right now.',
            'चैट रूम अभी उपलब्ध नहीं है।', 'चॅट रूम सध्या उपलब्ध नाही.'), Colors.red.shade700);
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(
            roomId: roomId,
            title: trLang(widget.lang, 'Chat with Instructor', 'प्रशिक्षक से चैट', 'प्रशिक्षकांशी चॅट'),
            subtitle: strOf(_course, ['title', 'name'], widget.initialTitle),
            lang: widget.lang,
            accent: _accent,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _chatBusy = false);
    }
  }

  Future<void> _openCertificate() async {
    if (_certBusy) return;
    setState(() => _certBusy = true);
    try {
      Map<String, dynamic> courseCert = {};
      Map<String, dynamic> download = {};
      Map<String, dynamic> verify = {};
      try {
        courseCert = await ApiService.getCourseCertificateInfo(widget.courseId);
      } catch (_) {}
      if (_certId.isNotEmpty) {
        try {
          download = await ApiService.downloadTeacherCertificate(_certId);
        } catch (_) {}
        try {
          verify = await ApiService.verifyTeacherCertificate(_certId);
        } catch (_) {}
      }
      if (!mounted) return;
      final verified = isAdminVerifiedCertificate(verify);
      final valid = verify.isEmpty ? true : isCertificateServerValid(verify);
      final data = CertificateRenderData.fromMaps(
        download: download,
        verify: verify,
        courseCert: courseCert,
        studentRow: {
          'certificateId': _certId,
          'courseTitle': strOf(_course, ['title', 'name'], widget.initialTitle),
          'instructorName': strOf(_course, ['instructorName', 'instructor']),
          'progressPercent': 100,
          'isCompleted': true,
        },
        statusLabel: !valid
            ? certificateRevokedStatusLabel
            : verified
                ? certificateAdminVerifiedStatusLabel
                : certificatePendingAdminStatusLabel,
        isAdminVerified: verified && valid,
      );
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CertificatePreviewPage(data: data, lang: widget.lang)),
      );
    } finally {
      if (mounted) setState(() => _certBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = strOf(_course, ['title', 'name'], widget.initialTitle.isEmpty
        ? trLang(widget.lang, 'Course Player', 'कोर्स प्लेयर', 'कोर्स प्लेयर')
        : widget.initialTitle);
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(title),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : _error != null && _course.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(fontSize: 12.5, color: Colors.red.shade700)),
                              const SizedBox(height: 8),
                              Text(
                                trLang(widget.lang,
                                    'Course content unlocks after enrolment (free) or after your instructor grants access (paid).',
                                    'कोर्स सामग्री नामांकन (मुफ्त) या प्रशिक्षक द्वारा एक्सेस देने (पेड) के बाद खुलती है।',
                                    'कोर्स सामग्री नावनोंदणी (मोफत) किंवा प्रशिक्षकाकडून प्रवेश मिळाल्यावर (सशुल्क) उघडते.'),
                                textAlign: TextAlign.center,
                                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                                onPressed: _load,
                                child: Text(trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न')),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: _accent,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                          children: [
                            if (_error != null) _banner(_error!, Colors.red.shade700, const Color(0xFFFEF2F2)),
                            if (_notice != null) _banner(_notice!, const Color(0xFF047857), const Color(0xFFECFDF5)),
                            _buildProgressCard(),
                            const SizedBox(height: 12),
                            if (_lessons.isEmpty)
                              farmerEmptyState(
                                Icons.menu_book_outlined,
                                trLang(widget.lang, 'No lessons published yet', 'अभी कोई पाठ प्रकाशित नहीं', 'अजून कोणतेही धडे प्रकाशित नाहीत'),
                                trLang(widget.lang, 'The instructor has not added lessons to this course yet.',
                                    'प्रशिक्षक ने अभी इस कोर्स में पाठ नहीं जोड़े हैं।',
                                    'प्रशिक्षकाने अजून या कोर्समध्ये धडे जोडले नाहीत.'),
                                _accent,
                              )
                            else ...[
                              _buildMediaCard(_current!),
                              const SizedBox(height: 12),
                              _buildLessonDetailCard(_current!),
                              const SizedBox(height: 12),
                              _buildLessonListCard(),
                            ],
                            if (_certId.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 46,
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFD97706),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: _certBusy ? null : _openCertificate,
                                  icon: const Icon(Icons.workspace_premium_rounded, size: 18),
                                  label: Text(
                                    trLang(widget.lang, 'View Course Completion Certificate',
                                        'कोर्स पूर्ण प्रमाणपत्र देखें', 'कोर्स पूर्ण प्रमाणपत्र पहा'),
                                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            ],
                            // 2026-12-25: two-way reputation — a finished
                            // student rates the course (POST /v1/courses/{id}/
                            // reviews, feeds the public catalog stars); the
                            // instructor's reply flow lives in the ratings
                            // center.
                            if (_progressPct >= 100 && !_ratedThisSession) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 46,
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFB45309),
                                    side: const BorderSide(color: Color(0xFFFCD34D)),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: _rateBusy ? null : _rateCourse,
                                  icon: const Icon(Icons.star_rounded, size: 18),
                                  label: Text(
                                    trLang(widget.lang, 'Rate this course', 'इस कोर्स को रेट करें', 'या कोर्सला रेट द्या'),
                                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  bool _rateBusy = false;
  bool _ratedThisSession = false;

  Future<void> _rateCourse() async {
    setState(() => _rateBusy = true);
    try {
      // reviewText is server-required (min 2 chars) — an empty box submits a
      // short honest sentence instead of failing the student.
      final done = await showRatingDialog(
        context,
        lang: widget.lang,
        title: trLang(widget.lang, 'Rate this course', 'इस कोर्स को रेट करें', 'या कोर्सला रेट द्या'),
        subtitle: trLang(widget.lang, 'Your review appears on the public course page.',
            'आपकी समीक्षा सार्वजनिक कोर्स पेज पर दिखेगी।', 'तुमचा आढावा सार्वजनिक कोर्स पृष्ठावर दिसेल.'),
        reviewLabel: trLang(widget.lang, 'Review *', 'समीक्षा *', 'आढावा *'),
        onSubmit: (stars, comment) => ApiService.submitCourseReview(
          widget.courseId,
          stars: stars,
          comment: comment.isEmpty
              ? trLang(widget.lang, 'Completed the course.', 'कोर्स पूरा किया।', 'कोर्स पूर्ण केला.')
              : comment,
        ),
      );
      if (done && mounted) {
        setState(() => _ratedThisSession = true);
        farmerToast(
          context,
          trLang(widget.lang, 'Thanks! Your review was recorded.', 'धन्यवाद! आपकी समीक्षा दर्ज हो गई।',
              'धन्यवाद! तुमचा आढावा नोंदवला गेला.'),
          _accent,
        );
      }
    } finally {
      if (mounted) setState(() => _rateBusy = false);
    }
  }

  Widget _buildHeader(String title) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEF6C00), Color(0xFFF57C00), Color(0xFFFF9800)],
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
                child: const Icon(Icons.play_lesson_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text(
                      '${strOf(_course, ['instructorName', 'instructor'], trLang(widget.lang, 'Instructor', 'प्रशिक्षक', 'प्रशिक्षक'))} · ${_lessons.length} ${trLang(widget.lang, 'lessons', 'पाठ', 'धडे')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.88)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Refresh', 'रीफ्रेश', 'रिफ्रेश'),
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _banner(String text, Color fg, Color bg) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: fg.withValues(alpha: 0.3))),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: fg),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg))),
        ],
      ),
    );
  }

  Widget _buildProgressCard() {
    final pct = _progressPct.clamp(0, 100).round();
    final totalLessons = numOf(_progressInfo, ['totalLessons']) ?? _lessons.length;
    final completedLessons = numOf(_progressInfo, ['completedLessons']) ?? _completedIds.length;
    final remainingLessons = numOf(_progressInfo, ['remainingLessons']) ??
        (totalLessons - completedLessons).clamp(0, totalLessons);
    final modulesRemaining = numOf(_progressInfo, ['modulesRemaining']);
    final isDone = pct >= 100 || _progressInfo['isCompleted'] == true;

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(trLang(widget.lang, 'Course progress', 'कोर्स प्रगति', 'कोर्स प्रगती'),
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
              ),
              farmerStatusChip(
                isDone
                    ? trLang(widget.lang, 'Completed', 'पूर्ण', 'पूर्ण')
                    : pct > 0
                        ? trLang(widget.lang, 'In progress', 'जारी', 'सुरू')
                        : trLang(widget.lang, 'Not started', 'शुरू नहीं', 'सुरू नाही'),
                isDone ? _green : _accent,
              ),
              const SizedBox(width: 8),
              Text('$pct%',
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w900, color: _green)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct / 100,
              minHeight: 8,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: const AlwaysStoppedAnimation(_green),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              '$completedLessons / $totalLessons ${trLang(widget.lang, 'lessons completed', 'पाठ पूरे', 'धडे पूर्ण')}',
              if (!isDone)
                '$remainingLessons ${trLang(widget.lang, 'lessons remaining', 'पाठ शेष', 'धडे शिल्लक')}',
              if (modulesRemaining != null && !isDone)
                '$modulesRemaining ${trLang(widget.lang, 'modules remaining', 'मॉड्यूल शेष', 'मॉड्यूल्स शिल्लक')}',
            ].join(' · '),
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaCard(_LessonEntry entry) {
    final lesson = entry.lesson;
    final kind = strOf(lesson, ['kind'], 'video').toLowerCase();
    final url = strOf(lesson, ['mediaUrl']);
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: kind == 'video' && url.isNotEmpty && _videoCtrl != null && !_videoFailed
            ? _buildVideoPlayer()
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        kind == 'audio'
                            ? Icons.headphones_rounded
                            : kind == 'pdf'
                                ? Icons.picture_as_pdf_outlined
                                : Icons.play_circle_outline_rounded,
                        size: 40,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                      const SizedBox(height: 8),
                      if (url.isNotEmpty)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                          icon: const Icon(Icons.open_in_new_rounded, size: 15),
                          label: Text(
                            kind == 'audio'
                                ? trLang(widget.lang, 'Play audio lesson', 'ऑडियो पाठ चलाएं', 'ऑडिओ धडा चालवा')
                                : kind == 'pdf'
                                    ? trLang(widget.lang, 'Open PDF material', 'PDF सामग्री खोलें', 'PDF सामग्री उघडा')
                                    : trLang(widget.lang, 'Open lesson material', 'पाठ सामग्री खोलें', 'धडा सामग्री उघडा'),
                            style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        )
                      else
                        Text(
                          strOf(lesson, ['description'], trLang(widget.lang, 'No media attached to this lesson yet.',
                              'इस पाठ में अभी कोई मीडिया नहीं है।', 'या धड्यात अजून मीडिया नाही.')),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.65)),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildVideoPlayer() {
    final ctrl = _videoCtrl!;
    if (!ctrl.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: _accent));
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        Center(child: VideoPlayer(ctrl)),
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => ctrl.value.isPlaying ? ctrl.pause() : ctrl.play()),
              child: Center(
                child: AnimatedOpacity(
                  opacity: ctrl.value.isPlaying ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(999)),
                    child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: VideoProgressIndicator(ctrl, allowScrubbing: true, colors: const VideoProgressColors(playedColor: _accent)),
        ),
      ],
    );
  }

  Widget _buildLessonDetailCard(_LessonEntry entry) {
    final lesson = entry.lesson;
    final lessonId = strOf(lesson, ['id']);
    final done = _completedIds.contains(lessonId);
    final kind = strOf(lesson, ['kind'], 'video');
    final mins = numOf(lesson, ['durationMinutes']) ?? 0;
    final resources = lesson['resources'] is List
        ? (lesson['resources'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${trLang(widget.lang, 'Lesson', 'पाठ', 'धडा')} ${entry.index + 1} ${trLang(widget.lang, 'of', 'में से', 'पैकी')} ${_lessons.length}${entry.moduleTitle.isNotEmpty ? ' • ${entry.moduleTitle}' : ''}',
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w800, color: const Color(0xFF94A3B8)),
                    ),
                    const SizedBox(height: 2),
                    Text(strOf(lesson, ['title'], trLang(widget.lang, 'Lesson', 'पाठ', 'धडा')),
                        style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              farmerStatusChip(
                done ? trLang(widget.lang, 'Completed', 'पूर्ण', 'पूर्ण') : '$mins min • $kind',
                done ? _green : const Color(0xFF64748B),
              ),
            ],
          ),
          if (strOf(lesson, ['description']).isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(strOf(lesson, ['description']),
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569), height: 1.4)),
          ],
          if (resources.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(trLang(widget.lang, 'Notes & materials', 'नोट्स और सामग्री', 'नोट्स व सामग्री'),
                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
            const SizedBox(height: 4),
            for (final r in resources)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: _green, padding: const EdgeInsets.symmetric(vertical: 4)),
                  onPressed: () {
                    final u = strOf(r, ['downloadUrl', 'url']);
                    if (u.isNotEmpty) launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.download_outlined, size: 15),
                  label: Text(
                    '${strOf(r, ['title'], 'Material')} (${strOf(r, ['fileType'], 'pdf').toUpperCase()})',
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _index == 0 || _saving ? null : () => _selectLesson(_index - 1),
                  icon: const Icon(Icons.chevron_left_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Previous', 'पिछला', 'मागील'),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: done ? const Color(0xFFFFFBEB) : _green,
                    foregroundColor: done ? const Color(0xFFB45309) : Colors.white,
                    side: done ? const BorderSide(color: Color(0xFFFCD34D)) : BorderSide.none,
                    elevation: 0,
                  ),
                  onPressed: _saving ? null : () => _setLessonCompleted(!done),
                  icon: _saving
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(done ? Icons.remove_done_rounded : Icons.check_rounded, size: 16),
                  label: Text(
                    _saving
                        ? trLang(widget.lang, 'Saving…', 'सहेज रहे हैं…', 'जतवत आहोत…')
                        : done
                            ? trLang(widget.lang, 'Mark incomplete', 'अपूर्ण चिह्नित करें', 'अपूर्ण चिन्हांकित करा')
                            : trLang(widget.lang, 'Mark complete', 'पूरा चिह्नित करें', 'पूर्ण चिन्हांकित करा'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _index >= _lessons.length - 1 || _saving ? null : () => _selectLesson(_index + 1),
                  icon: const Icon(Icons.chevron_right_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Next', 'अगला', 'पुढील'),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF0288D1),
                side: const BorderSide(color: Color(0xFFBAE6FD)),
              ),
              onPressed: _chatBusy ? null : _openInstructorChat,
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
              label: Text(trLang(widget.lang, 'Chat with Instructor', 'प्रशिक्षक से चैट', 'प्रशिक्षकांशी चॅट'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLessonListCard() {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(trLang(widget.lang, 'Course lessons', 'कोर्स पाठ', 'कोर्स धडे'),
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
          const SizedBox(height: 8),
          for (final e in _lessons)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                key: ValueKey('playerLesson_${strOf(e.lesson, ['id'])}'),
                onTap: () => _selectLesson(e.index),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: e.index == _index ? const Color(0xFFFFF7ED) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: e.index == _index ? _accent : const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _completedIds.contains(strOf(e.lesson, ['id']))
                            ? Icons.check_circle_rounded
                            : Icons.play_circle_outline_rounded,
                        size: 18,
                        color: _completedIds.contains(strOf(e.lesson, ['id'])) ? _green : const Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(strOf(e.lesson, ['title'], '—'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: e.index == _index ? const Color(0xFF9A3412) : const Color(0xFF334155))),
                      ),
                      Text('${(numOf(e.lesson, ['durationMinutes']) ?? 0).round()}m',
                          style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
