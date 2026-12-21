// ==========================================================================
// GURUKUL INSTRUCTOR — QUESTIONS DESK (1:1 Student Doubt Chat)
// Replaces the old course Q&A list, Batches tab and New Batch screen per
// user decision (2026-12-21). Each enrolled student persona gets ONE stable
// 1:1 chat window with the instructor:
//   Instructor: POST /v1/teachers/chat/open {studentId} -> {roomId}
//   Student (any other persona): POST /v1/courses/{courseId}/chat -> same
//     `roomId` (dm_<student>_<instructor>, live-verified 2026-12-21), also
//     visible in student GET /v1/chat/rooms. Both open ChatThreadPage on
//     GET/POST /v1/chat/rooms/{roomId}/messages.
// Instructor can filter by student name and open that student's window.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'instructor_chat_navigation.dart';

class StudentChatDeskPage extends StatefulWidget {
  final String lang;
  const StudentChatDeskPage({super.key, this.lang = 'en'});

  @override
  State<StudentChatDeskPage> createState() => _StudentChatDeskPageState();
}

class _StudentChatDeskPageState extends State<StudentChatDeskPage> {
  static const Color _accent = Color(0xFF0097A7);

  final _filterCtrl = TextEditingController();
  bool _loading = true;
  String? _busyStudentId;
  List<Map<String, dynamic>> _studentRows = [];
  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> _contactRows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final results = await Future.wait<dynamic>([
      ApiService.getTeacherStudents(),
      ApiService.getTeacherChatRooms(),
      ApiService.getInstructorEnrollmentRequestsData().catchError(
          (Object _) => <String, dynamic>{'data': const []}),
    ]);
    if (!mounted) return;
    final reqData = results[2] is Map ? results[2] as Map : const <String, dynamic>{};
    setState(() {
      _studentRows = results[0] is List ? (results[0] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
      _rooms = results[1] is List ? (results[1] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
      _contactRows = reqData['data'] is List
          ? (reqData['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [];
      _loading = false;
    });
  }

  List<_ChatStudentEntry> _entries() {
    final byKey = <String, _ChatStudentEntry>{};
    final byStudentId = <String, _ChatStudentEntry>{};

    for (final r in _studentRows) {
      final sid = strOf(r, ['studentId', 'userId', 'id']);
      if (sid.isEmpty) continue;
      var e = byStudentId[sid];
      if (e == null) {
        e = _ChatStudentEntry(
          entryKey: 's_$sid',
          studentId: sid,
          name: strOf(r, ['studentName', 'name', 'learnerName'], 'Student'),
          phone: strOf(r, ['studentPhone', 'phone']),
          courseId: strOf(r, ['courseId']),
        );
        byStudentId[sid] = e;
        byKey[e.entryKey] = e;
      } else if (e.courseId.isEmpty) {
        e.courseId = strOf(r, ['courseId']);
      }
      final ct = strOf(r, ['courseTitle']);
      if (ct.isNotEmpty) e.courseTitles.add(ct);
      if (e.phone.isEmpty) e.phone = strOf(r, ['studentPhone', 'phone']);
      if (e.roomId.isEmpty) e.roomId = strOf(r, ['chatRoomId', 'roomId']);
    }

    // Merge paid-course contact request learners (contacted / not yet granted
    // access included) so contact-to-enroll conversations show up in the
    // same chat inbox even before course access is granted.
    for (final r in _contactRows) {
      if (strOf(r, ['requestStatus']).toLowerCase() == 'dismissed') continue;
      final sid = strOf(r, ['studentId', 'learnerId', 'userId']);
      final courseId = strOf(r, ['courseId']);
      final reqId = strOf(r, ['requestId', 'id'], '$courseId:${strOf(r, ['learnerName'])}');
      final key = sid.isNotEmpty ? 's_$sid' : 'c_$reqId';
      var e = (sid.isNotEmpty ? byStudentId[sid] : null) ?? byKey[key];
      if (e == null) {
        e = _ChatStudentEntry(
          entryKey: key,
          studentId: sid,
          name: strOf(r, ['learnerName', 'studentName', 'name'], 'Student'),
          phone: strOf(r, ['phone', 'studentPhone']),
          courseId: courseId,
          fromContact: true,
        );
        byKey[key] = e;
        if (sid.isNotEmpty) byStudentId[sid] = e;
      } else {
        e.fromContact = true;
        if (e.courseId.isEmpty) e.courseId = courseId;
      }
      final ct = strOf(r, ['courseTitle']);
      if (ct.isNotEmpty) e.courseTitles.add(ct);
      final cPhone = r['learnerContact'] is Map
          ? strOf(Map<String, dynamic>.from(r['learnerContact'] as Map), ['phone'])
          : '';
      if (e.phone.isEmpty && cPhone.isNotEmpty) e.phone = cPhone;
      if (e.roomId.isEmpty) e.roomId = strOf(r, ['chatRoomId', 'roomId']);
    }

    for (final r in _rooms) {
      final roomId = strOf(r, ['roomId', 'chatRoomId', 'id']);
      var sid = strOf(r, ['studentId']);
      if (sid.isEmpty && roomId.startsWith('dm_')) {
        final parts = roomId.substring(3).split('_');
        if (parts.length == 2) sid = parts[0];
      }
      if (sid.isEmpty) continue;
      var existing = byStudentId[sid];
      if (existing == null) {
        existing = _ChatStudentEntry(
          entryKey: 's_$sid',
          studentId: sid,
          name: strOf(r, ['studentName', 'name', 'title'], 'Student'),
          roomId: roomId,
        );
        byStudentId[sid] = existing;
        byKey[existing.entryKey] = existing;
      }
      final ct = strOf(r, ['courseTitle']);
      if (ct.isNotEmpty) existing.courseTitles.add(ct);
      if (existing.roomId.isEmpty) existing.roomId = roomId;
      existing.room ??= r;
    }

    final list = byKey.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final q = _filterCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return list;
    return list.where((e) => e.name.toLowerCase().contains(q)).toList();
  }

  Future<void> _openStudentChat(_ChatStudentEntry entry) async {
    if (_busyStudentId != null) return;
    setState(() => _busyStudentId = entry.entryKey);
    final courseLabel = entry.courseTitles.join(' · ');
    try {
      await openInstructorStudentChatWindow(
        context,
        title: entry.name,
        subtitle: courseLabel.isNotEmpty
            ? courseLabel
            : trLang(widget.lang, '1:1 student doubt chat', '1:1 छात्र चैट', '1:1 विद्यार्थी चॅट'),
        lang: widget.lang,
        roomId: entry.roomId,
        courseId: entry.courseId,
        studentId: entry.studentId,
        preferCourseChat: entry.studentId.isEmpty || (entry.fromContact && entry.roomId.isEmpty),
        accent: _accent,
      );
      if (mounted) await _load();
    } finally {
      if (mounted) setState(() => _busyStudentId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries();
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    farmerCard(
                      borderColor: _accent.withValues(alpha: 0.25),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _filterCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: farmerInputDeco(
                              trLang(widget.lang, 'Filter by student name', 'छात्र के नाम से फ़िल्टर', 'विद्यार्थी नावाने फिल्टर'),
                              icon: Icons.search_rounded,
                              hint: trLang(widget.lang, 'Enter student name to filter',
                                  'फ़िल्टर करने के लिए छात्र का नाम लिखें', 'फिल्टर करण्यासाठी विद्यार्थ्याचे नाव लिहा'),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            trLang(widget.lang,
                                'One separate chat window per student persona — open a student below to chat 1:1. Students find the same chat under Courses → My Learning → Chat with Instructor.',
                                'प्रत्येक छात्र के लिए अलग 1:1 चैट खिड़की — नीचे छात्र पर टैप करें। छात्र को यह चैट Courses → My Learning → Chat with Instructor में भी मिलती है।',
                                'प्रत्येक विद्यार्थ्यासाठी वेगळी 1:1 चॅट विंडो — खाली विद्यार्थ्यावर टॅप करा. विद्यार्थ्याला ही चॅट Courses → My Learning → Chat with Instructor मध्येही मिळते.'),
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B), height: 1.35),
                          ),
                        ],
                      ),
                    ),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.only(top: 48),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    else ...[
                      Text(
                        '${trLang(widget.lang, 'Students', 'छात्र', 'विद्यार्थी')} (${entries.length})',
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                      ),
                      const SizedBox(height: 8),
                      if (entries.isEmpty)
                        farmerEmptyState(
                          Icons.forum_outlined,
                          _filterCtrl.text.trim().isNotEmpty
                              ? trLang(widget.lang, 'No matching students', 'कोई मिलान छात्र नहीं', 'जुळणारे विद्यार्थी नाहीत')
                              : trLang(widget.lang, 'No students yet', 'अभी कोई छात्र नहीं', 'अजून विद्यार्थी नाहीत'),
                          _filterCtrl.text.trim().isNotEmpty
                              ? trLang(widget.lang, 'Try another name in the filter.', 'फ़िल्टर में कोई अन्य नाम लिखें।', 'फिल्टरमध्ये इतर नाव लिहा.')
                              : trLang(widget.lang,
                                  'Enrolled students appear here so you can open a 1:1 chat window with each of them.',
                                  'नामांकित छात्र यहाँ दिखेंगे ताकि आप प्रत्येक से 1:1 चैट कर सकें।',
                                  'प्रवेश घेतलेले विद्यार्थी येथे दिसतील जेणेकरून तुम्ही प्रत्येकाशी 1:1 चॅट करू शकाल.'),
                          _accent,
                        )
                      else
                        for (final e in entries) _studentCard(e),
                    ],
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
                child: const Icon(Icons.forum_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Questions Desk', 'प्रश्न डेस्क', 'प्रश्न डेस्क'),
                      style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, '1:1 student doubt chat', '1:1 छात्र संदेह चैट', '1:1 विद्यार्थी संशय चॅट'),
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Refresh', 'रिफ्रेश', 'रिफ्रेश'),
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _studentCard(_ChatStudentEntry e) {
    final unread = e.room != null &&
        (e.room!['unreadByInstructor'] == true || (numOf(e.room!, ['unreadCount']) ?? 0) > 0);
    final busy = _busyStudentId == e.entryKey;
    final courseLabel = e.courseTitles.join(' · ');
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _accent.withValues(alpha: 0.25)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: busy ? null : () => _openStudentChat(e),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: const Color(0xFFE0F7FA),
                    child: Text(
                      e.name.isNotEmpty ? e.name[0].toUpperCase() : '?',
                      style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: _accent),
                    ),
                  ),
                  if (unread)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name,
                        style: GoogleFonts.inter(
                            fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    if (courseLabel.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(courseLabel,
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ],
                    if (e.phone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(e.phone, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8))),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _accent),
                    )
                  : Icon(Icons.chat_bubble_rounded, size: 20, color: _accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatStudentEntry {
  final String entryKey;
  final String studentId;
  final String name;
  String phone;
  String courseId;
  String roomId;
  bool fromContact;
  Map<String, dynamic>? room;
  final Set<String> courseTitles = {};

  _ChatStudentEntry({
    required this.entryKey,
    required this.studentId,
    required this.name,
    this.phone = '',
    this.courseId = '',
    this.roomId = '',
    this.fromContact = false,
  });
}
