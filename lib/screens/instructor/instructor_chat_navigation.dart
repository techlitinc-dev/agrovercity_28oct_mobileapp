// ==========================================================================
// SHARED INSTRUCTOR ↔ STUDENT CHAT OPENER (gurukul instructor / Teacher persona)
// Opens a working ChatThreadPage for any entry point (All Services Chat block,
// Questions Desk, Enrollment Requests Chat button, Students Roster Chat icon).
// Room resolution against real server endpoints:
//   1. Given server roomId (from /teachers/chat/rooms or contact-request row):
//      use it directly — never re-call a locked endpoint when we already have
//      a working room (2026-12-21 fix).
//   2. Course context (Enrollment Requests — website parity): POST
//      /v1/courses/{courseId}/chat first, fallback POST /v1/teachers/chat/open
//      {studentId}.
//   3. Student context (Roster / Chat Desk): POST /v1/teachers/chat/open
//      {studentId} first, fallback POST /v1/courses/{courseId}/chat.
// Real server errors are surfaced verbatim (never swallowed); KYC_REQUIRED
// offers a Complete KYC shortcut and retries on return.
// Messages: GET/POST /v1/chat/rooms/{roomId}/messages (MessageIn text <= 500).
// ==========================================================================

import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';
import '../kyc_verification_screen.dart';

String extractChatRoomId(Map<String, dynamic> resp) {
  var roomId = strOf(resp, ['roomId', 'chatRoomId', 'id']);
  if (roomId.isEmpty) {
    for (final k in ['data', 'room', 'chat', 'request']) {
      final nested = resp[k];
      if (nested is Map) {
        roomId = strOf(Map<String, dynamic>.from(nested), ['roomId', 'chatRoomId', 'id']);
        if (roomId.isNotEmpty) return roomId;
      }
    }
  }
  return roomId;
}

typedef _ChatAttempt = ({String roomId, String? error, String? code});

Future<_ChatAttempt> _tryCourseChatRoom(String courseId) async {
  if (courseId.isEmpty) return (roomId: '', error: null, code: null);
  try {
    return (roomId: extractChatRoomId(await ApiService.openCourseInstructorChat(courseId)), error: null, code: null);
  } on ApiException catch (e) {
    return (roomId: '', error: e.message, code: e.code);
  } catch (_) {
    return (roomId: '', error: null, code: null);
  }
}

Future<_ChatAttempt> _tryTeacherOpenRoom(String studentId) async {
  if (studentId.isEmpty) return (roomId: '', error: null, code: null);
  try {
    return (roomId: extractChatRoomId(await ApiService.openTeacherChat({'studentId': studentId})), error: null, code: null);
  } on ApiException catch (e) {
    return (roomId: '', error: e.message, code: e.code);
  } catch (_) {
    return (roomId: '', error: null, code: null);
  }
}

Future<_ChatAttempt> _resolveInstructorChatRoom({
  required String roomId,
  required String courseId,
  required String studentId,
  required bool preferCourseChat,
}) async {
  if (roomId.isNotEmpty) return (roomId: roomId, error: null, code: null);
  _ChatAttempt first;
  _ChatAttempt second;
  if (preferCourseChat) {
    first = await _tryCourseChatRoom(courseId);
    if (first.roomId.isNotEmpty) return first;
    second = await _tryTeacherOpenRoom(studentId);
    if (second.roomId.isNotEmpty) return second;
  } else {
    first = await _tryTeacherOpenRoom(studentId);
    if (first.roomId.isNotEmpty) return first;
    second = await _tryCourseChatRoom(courseId);
    if (second.roomId.isNotEmpty) return second;
  }
  // Prefer a concrete server error from either attempt.
  final withError = first.error != null ? first : second;
  return (roomId: '', error: withError.error, code: withError.code);
}

Future<bool> openInstructorStudentChatWindow(
  BuildContext context, {
  required String title,
  String subtitle = '',
  String lang = 'en',
  String roomId = '',
  String courseId = '',
  String studentId = '',
  bool preferCourseChat = false,
  Color accent = const Color(0xFF0097A7),
}) async {
  var attempt = await _resolveInstructorChatRoom(
    roomId: roomId,
    courseId: courseId,
    studentId: studentId,
    preferCourseChat: preferCourseChat,
  );

  if (!context.mounted) return false;
  if (attempt.roomId.isEmpty) {
    final err = attempt.error ?? '';
    final isKyc = (attempt.code ?? '').toUpperCase().contains('KYC') ||
        err.toLowerCase().contains('kyc');
    if (isKyc) {
      final retry = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(lang, 'KYC verification required', 'KYC सत्यापन आवश्यक', 'KYC पडताळणी आवश्यक'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Text(
            err.isNotEmpty
                ? err
                : trLang(lang,
                    'Complete identity KYC to open this chat. If you already completed yours, the instructor also needs verified KYC.',
                    'यह चैट खोलने के लिए पहचान KYC पूरी करें। यदि आपने कर ली है, तो प्रशिक्षक का KYC भी सत्यापित होना चाहिए।',
                    'ही चॅट उघडण्यासाठी ओळख KYC पूर्ण करा. तुम्ही केली असल्यास, प्रशिक्षकाचे KYC देखील पडताळलेले असावे.'),
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF047857), foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.verified_user_outlined, size: 16),
              label: Text(trLang(lang, 'Complete KYC', 'KYC पूरी करें', 'KYC पूर्ण करा')),
            ),
          ],
        ),
      );
      if (retry != true || !context.mounted) return false;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const KycVerificationScreen(isStandalone: true, stepLabel: 'e-KYC'),
        ),
      );
      if (!context.mounted) return false;
      attempt = await _resolveInstructorChatRoom(
        roomId: '',
        courseId: courseId,
        studentId: studentId,
        preferCourseChat: preferCourseChat,
      );
      if (!context.mounted) return false;
    }
  }

  if (attempt.roomId.isEmpty) {
    farmerToast(
      context,
      attempt.error ??
          trLang(lang, 'Chat could not be opened for this user yet — please try again.',
              'इस उपयोगकर्ता के लिए चैट अभी नहीं खुल सकी — कृपया पुनः प्रयास करें।',
              'या वापरकर्त्यासाठी चॅट अजून उघडता आली नाही — पुन्हा प्रयत्न करा.'),
      const Color(0xFFB91C1C),
    );
    return false;
  }

  final String safeRoomId = attempt.roomId;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChatThreadPage(
        roomId: safeRoomId,
        title: title,
        subtitle: subtitle,
        lang: lang,
        accent: accent,
      ),
    ),
  );
  return true;
}
