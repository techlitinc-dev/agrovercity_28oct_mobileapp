// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Teacher Chat
// Web parity: /instructor/chat — chat rooms + open chat with a student.
// API: I8 (chat rooms / chat open) → generic ChatThreadPage.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';

class TeacherChatRoomsPage extends StatefulWidget {
  final String lang;
  const TeacherChatRoomsPage({super.key, this.lang = 'en'});

  @override
  State<TeacherChatRoomsPage> createState() => _TeacherChatRoomsPageState();
}

class _TeacherChatRoomsPageState extends State<TeacherChatRoomsPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  List<Map<String, dynamic>> _rooms = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rooms = await ApiService.getTeacherChatRooms();
    if (!mounted) return;
    setState(() {
      _rooms = rooms;
      _loading = false;
    });
  }

  Future<void> _open(Map<String, dynamic> r) async {
    final roomId = strOf(r, ['roomId', 'id', 'chatRoomId']);
    final title = strOf(r, ['title', 'name', 'studentName'], 'Chat');
    if (roomId.isNotEmpty) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatThreadPage(roomId: roomId, title: title, accent: _accent)),
      );
      return;
    }
    // No room yet — open one via the teacher chat endpoint.
    setState(() => _busyId = roomId);
    try {
      final room = await ApiService.openTeacherChat({
        if (strOf(r, ['studentId']).isNotEmpty) 'studentId': strOf(r, ['studentId']),
        if (strOf(r, ['courseId']).isNotEmpty) 'courseId': strOf(r, ['courseId']),
      });
      if (!mounted) return;
      final id = strOf(room, ['chatRoomId', 'roomId', 'id']);
      if (id.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat is unavailable for this contact yet.', 'इस संपर्क के लिए चैट अभी उपलब्ध नहीं।',
              'या संपर्कासाठी चॅट अजून उपलब्ध नाही.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatThreadPage(roomId: id, title: title, accent: _accent)),
      );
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
          _header(),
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
                    : _rooms.isEmpty
                        ? farmerEmptyState(
                            Icons.forum_outlined,
                            trLang(widget.lang, 'No chat rooms yet', 'अभी कोई चैट नहीं', 'अजून कोणतेही चॅट नाही'),
                            trLang(widget.lang, 'Open a chat from a student card or an enquiry.',
                                'छात्र कार्ड या पूछताछ से चैट खोलें।', 'विद्यार्थी कार्ड किंवा चौकशीतून चॅट उघडा.'),
                            _accent,
                          )
                        : Column(
                            children: [
                              for (final r in _rooms) _roomCard(r),
                            ],
                          ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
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
                    Text(
                      trLang(widget.lang, 'Teacher Chat', 'शिक्षक चैट', 'शिक्षक चॅट'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, '${_rooms.length} rooms', '${_rooms.length} रूम', '${_rooms.length} रूम'),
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
    );
  }

  Widget _roomCard(Map<String, dynamic> r) {
    final title = strOf(r, ['title', 'name', 'studentName'], 'Chat');
    final last = strOf(r, ['lastMessage', 'preview']);
    final unread = numOf(r, ['unreadCount', 'unread']) ?? 0;

    return farmerCard(
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFE0F7FA),
            child: Icon(Icons.forum_outlined, size: 18, color: _accent),
          ),
          title: Text(title,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          subtitle: last.isNotEmpty
              ? Text(last,
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis)
              : null,
          trailing: unread > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(10)),
                  child: Text('$unread',
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                )
              : const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          onTap: _busyId == null ? () => _open(r) : null,
        ),
      ),
    );
  }
}
