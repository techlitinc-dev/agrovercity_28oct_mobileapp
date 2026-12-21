// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Enrollment Requests
// Website EnrollmentRequestsPage parity (/instructor/enrollment-requests):
// paid-course learner contact requests from ANY user/student persona —
// GET /v1/instructor/enrollment-requests ({data, total, pendingCount}).
// Per card: learner name + identity badge, course & listed price at contact,
// requested date, access/request status chips, unlocked learner contact
// (Call / WhatsApp / Chat — Chat OPENS the chat window via
// POST /v1/courses/{courseId}/chat), and for contacted & ungranted requests:
// Grant Course Access (paymentReceivedAck + optional ref/note) & Dismiss.
// Earlier app version wrongly loaded /v1/teachers/enquiries here — replaced
// 2026-12-21 per user request.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';
import 'instructor_chat_navigation.dart';
import 'student_chat_desk_page.dart';

class EnrollmentRequestsPage extends StatefulWidget {
  final String lang;
  const EnrollmentRequestsPage({super.key, this.lang = 'en'});

  @override
  State<EnrollmentRequestsPage> createState() => _EnrollmentRequestsPageState();
}

class _EnrollmentRequestsPageState extends State<EnrollmentRequestsPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  List<Map<String, dynamic>> _requests = [];
  int _pendingCount = 0;
  String? _loadError;
  String? _busyId;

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
    try {
      final d = await ApiService.getInstructorEnrollmentRequestsData();
      final rows = <Map<String, dynamic>>[
        if (d['data'] is List)
          ...(d['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      ];
      if (!mounted) return;
      setState(() {
        _requests = rows;
        _pendingCount = (numOf(d, ['pendingCount']) ?? rows.where(_isEligible).length).round();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = trLang(widget.lang, 'Could not load enrollment requests.',
            'नामांकन अनुरोध लोड नहीं हो सके।', 'प्रवेश विनंत्या लोड होऊ शकल्या नाहीत.');
        _loading = false;
      });
    }
  }

  bool _isEligible(Map<String, dynamic> e) {
    return strOf(e, ['accessStatus'], 'none') == 'none' &&
        strOf(e, ['requestStatus']) == 'contacted';
  }

  Future<void> _openChat(Map<String, dynamic> e) async {
    final id = strOf(e, ['requestId', 'id']);
    setState(() => _busyId = id);
    final name = strOf(e, ['learnerName', 'name'], 'Learner');
    final course = strOf(e, ['courseTitle'], '');
    try {
      await openInstructorStudentChatWindow(
        context,
        title: name,
        subtitle: course,
        lang: widget.lang,
        roomId: strOf(e, ['chatRoomId', 'roomId']),
        courseId: strOf(e, ['courseId']),
        studentId: strOf(e, ['studentId', 'learnerId', 'userId']),
        preferCourseChat: true,
        accent: _accent,
      );
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
        await _load();
      }
    }
  }

  Future<void> _launchExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        farmerToast(context,
            trLang(widget.lang, 'Could not open external app.', 'बाहरी ऐप नहीं खुल सका।', 'बाह्य अॅप उघडता आले नाही.'),
            Colors.red.shade700);
      }
    }
  }

  Future<void> _grantDialog(Map<String, dynamic> e) async {
    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _GrantAccessDialog(lang: widget.lang, request: e),
    );
    if (res != null && mounted) {
      final name = strOf(e, ['learnerName', 'name'], 'Learner');
      final already = res['alreadyGranted'] == true;
      farmerToast(
        context,
        already
            ? '$name ${trLang(widget.lang, 'already has access — nothing changed.', 'को पहले से प्रवेश है — कुछ नहीं बदला।', 'ला आधीच प्रवेश आहे — काही बदलले नाही.')}'
            : trLang(widget.lang, 'Access granted to $name. The learner is notified and can start immediately.',
                '$name को प्रवेश दिया गया। शिक्षार्थी को सूचित किया गया है।', '$name ला प्रवेश दिला. विद्यार्थ्याला सूचित केले आहे.'),
        already ? const Color(0xFFB45309) : const Color(0xFF059669),
      );
      await _load();
    }
  }

  Future<void> _dismiss(Map<String, dynamic> e) async {
    final id = strOf(e, ['requestId', 'id']);
    if (id.isEmpty || _busyId != null) return;
    final name = strOf(e, ['learnerName', 'name'], 'Learner');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(trLang(widget.lang, 'Dismiss request?', 'विनंती रद्द करें?', 'विनंती रद्द करायची?'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text(trLang(widget.lang,
            'Dismiss the request from $name for "${strOf(e, ['courseTitle'])}"?',
            '$name की "${strOf(e, ['courseTitle'])}" के लिए विनंती रद्द करें?',
            '$name ची "${strOf(e, ['courseTitle'])}" विनंती रद्द करायची?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Dismiss', 'रद्द करें', 'रद्द करा')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busyId = id);
    try {
      await ApiService.dismissEnrollmentRequest(id);
      if (mounted) {
        farmerToast(context, trLang(widget.lang, 'Request dismissed.', 'विनंती रद्द की गई।', 'विनंती रद्द केली.'),
            _accent);
      }
      await _load();
    } on ApiException catch (e2) {
      if (mounted) farmerToast(context, e2.message, Colors.red.shade700);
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
                    : _loadError != null && _requests.isEmpty
                        ? LoadErrorState(
                            message: _loadError!,
                            onRetry: _load,
                            retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_pendingCount > 0)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFFBEB),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: const Color(0xFFFDE68A)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.hourglass_top_rounded, size: 18, color: Color(0xFFB45309)),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          trLang(widget.lang,
                                              '$_pendingCount request(s) waiting for you to grant access.',
                                              '$_pendingCount विनंती(याँ) आपके प्रवेश देने की प्रतीक्षा में हैं।',
                                              '$_pendingCount विनंती(यां) तुमच्या प्रवेश देण्याच्या प्रतीक्षेत आहेत.'),
                                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF92400E)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (_requests.isEmpty)
                                farmerEmptyState(
                                  Icons.how_to_reg_outlined,
                                  trLang(widget.lang, 'No enrollment requests', 'कोई नामांकन अनुरोध नहीं', 'कोणतीही प्रवेश विनंती नाही'),
                                  trLang(widget.lang,
                                      'No paid-course contact requests yet. When a learner contacts you about a paid course, they appear here with their contact details unlocked.',
                                      'अभी कोई पेड कोर्स संपर्क विनंती नहीं। जब कोई शिक्षार्थी पेड कोर्स के लिए संपर्क करता है तो वह यहाँ दिखेगा।',
                                      'अजून पेड कोर्स संपर्क विनंती नाही. शिक्षार्थी पेड कोर्ससाठी संपर्क केल्यास तो येथे दिसेल.'),
                                  _accent,
                                )
                              else
                                for (final e in _requests) _card(e),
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.how_to_reg_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Enrollment Requests', 'नामांकन अनुरोध', 'अ‍ॅडमिशन विनंत्या'),
                      style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Chat, grant access or dismiss', 'चैट, प्रवेश दें या रद्द करें', 'चॅट, प्रवेश द्या किंवा रद्द करा'),
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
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
                icon: const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 22),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> e) {
    final id = strOf(e, ['requestId', 'id']);
    final name = strOf(e, ['learnerName', 'name'], 'Learner');
    final course = strOf(e, ['courseTitle'], '');
    final currency = strOf(e, ['currency'], 'INR');
    final price = numOf(e, ['priceRupees'])?.round();
    final requestedAt = strOf(e, ['requestedAt']);
    final accessStatus = strOf(e, ['accessStatus'], 'none');
    final requestStatus = strOf(e, ['requestStatus']);
    final verified = e['learnerIdentityVerified'] == true;
    final contact = e['learnerContact'] is Map
        ? Map<String, dynamic>.from(e['learnerContact'] as Map)
        : <String, dynamic>{};
    final phone = strOf(contact, ['phone']);
    final whatsapp = strOf(contact, ['whatsapp'], phone);
    final waDigits = whatsapp.replaceAll(RegExp(r'\D'), '');

    String statusLabel;
    Color statusColor;
    if (accessStatus == 'accessGranted') {
      statusLabel = trLang(widget.lang, 'Access granted by you', 'आपके द्वारा प्रवेश दिया', 'तुमच्याकडून प्रवेश दिले');
      statusColor = const Color(0xFF6D28D9);
    } else if (accessStatus == 'accessRevoked') {
      statusLabel = trLang(widget.lang, 'Access revoked', 'प्रवेश रद्द', 'प्रवेश रद्द');
      statusColor = const Color(0xFFDC2626);
    } else if (requestStatus == 'dismissed') {
      statusLabel = trLang(widget.lang, 'Dismissed', 'रद्द किया गया', 'रद्द केले');
      statusColor = const Color(0xFF64748B);
    } else {
      statusLabel = trLang(widget.lang, 'Waiting for access grant', 'प्रवेश की प्रतीक्षा', 'प्रवेशाची प्रतीक्षा');
      statusColor = const Color(0xFFB45309);
    }

    final eligible = _isEligible(e);
    final chatBusy = _busyId == id;

    return farmerCard(
      borderColor: eligible ? Colors.amber.shade300 : _accent.withValues(alpha: 0.25),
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(name,
                              style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        if (verified) ...[
                          const SizedBox(width: 5),
                          const Icon(Icons.verified_rounded, size: 15, color: Color(0xFF059669)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (course.isNotEmpty) course,
                        if (price != null) '$currency $price at contact',
                        if (requestedAt.length >= 10) requestedAt.substring(0, 10),
                      ].join(' · '),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              farmerStatusChip(statusLabel, statusColor),
            ],
          ),
          if (requestStatus == 'contacted') ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (phone.isNotEmpty)
                  Text(phone, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF334155))),
                if (phone.isNotEmpty)
                  _smallBtn(
                    label: trLang(widget.lang, 'Call', 'कॉल', 'कॉल'),
                    icon: Icons.call_rounded,
                    color: const Color(0xFF047857),
                    onPressed: () => _launchExternal(Uri.parse('tel:$phone')),
                  ),
                if (whatsapp.isNotEmpty)
                  _smallBtn(
                    label: 'WhatsApp',
                    icon: Icons.chat_rounded,
                    color: const Color(0xFF16A34A),
                    onPressed: waDigits.isEmpty ? null : () => _launchExternal(Uri.parse('https://wa.me/$waDigits')),
                  ),
                _smallBtn(
                  label: trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
                  icon: Icons.chat_bubble_rounded,
                  color: _accent,
                  filled: true,
                  busy: chatBusy,
                  onPressed: chatBusy ? null : () => _openChat(e),
                ),
              ],
            ),
          ],
          if (eligible) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: _busyId == id ? null : () => _grantDialog(e),
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                    label: Text(trLang(widget.lang, 'Grant Course Access', 'कोर्स प्रवेश दें', 'कोर्स प्रवेश द्या'),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF64748B),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  onPressed: _busyId == id ? null : () => _dismiss(e),
                  child: Text(trLang(widget.lang, 'Dismiss', 'रद्द करें', 'रद्द करा'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _smallBtn({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
    bool filled = false,
    bool busy = false,
  }) {
    if (filled) {
      return ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          visualDensity: VisualDensity.compact,
        ),
        onPressed: onPressed,
        icon: busy
            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Icon(icon, size: 14),
        label: Text(label, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
      );
    }
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.45)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        visualDensity: VisualDensity.compact,
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 14),
      label: Text(label, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

class _GrantAccessDialog extends StatefulWidget {
  final String lang;
  final Map<String, dynamic> request;

  const _GrantAccessDialog({required this.lang, required this.request});

  @override
  State<_GrantAccessDialog> createState() => _GrantAccessDialogState();
}

class _GrantAccessDialogState extends State<_GrantAccessDialog> {
  final _refCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _ack = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _refCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_ack) return;
    final requestId = strOf(widget.request, ['requestId', 'id']);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ApiService.grantEnrollmentRequest(
        requestId,
        paymentReceivedAck: true,
        externalPaymentRef: _refCtrl.text,
        instructorNote: _noteCtrl.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(res);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = trLang(widget.lang, 'Could not grant access — please try again.',
              'प्रवेश नहीं दिया जा सका — पुनः प्रयास करें।', 'प्रवेश देता आले नाही — पुन्हा प्रयत्न करा.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final name = strOf(widget.request, ['learnerName', 'name'], 'Learner');
    final course = strOf(widget.request, ['courseTitle'], '');
    final currency = strOf(widget.request, ['currency'], 'INR');
    final price = numOf(widget.request, ['priceRupees'])?.round();
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(trLang(lang, 'Grant access — $name', 'प्रवेश दें — $name', 'प्रवेश द्या — $name'),
          style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$course${price != null ? ' · listed $currency $price at contact' : ''}',
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Text(
                trLang(lang,
                    'Only grant access after the learner has paid you directly, outside Agrovercity. Agrovercity does not verify the payment or provide refunds. The learner gets full course access immediately and is notified.',
                    'केवल तभी प्रवेश दें जब शिक्षार्थी ने आपको सीधे (Agrovercity के बाहर) भुगतान किया हो। Agrovercity भुगतान सत्यापित नहीं करता।',
                    'फक्त विद्यार्थीने तुम्हाला थेट (Agrovercity च्या बाहेर) पैसे दिले तरच प्रवेश द्या. Agrovercity पेमेंट पडताळत नाही.'),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF92400E), height: 1.35),
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: _busy ? null : () => setState(() => _ack = !_ack),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: _ack,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: _busy ? null : (v) => setState(() => _ack = v ?? false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        trLang(lang,
                            'I confirm the learner paid me directly for this course and I am granting course access manually.',
                            'मैं पुष्टि करता/करती हूँ कि शिक्षार्थी ने इस कोर्स के लिए सीधे भुगतान किया है और मैं मैन्युअल रूप से प्रवेश दे रहा/रही हूँ।',
                            'विद्यार्थीने या कोर्ससाठी थेट पैसे दिल्याची मी पुष्टी करतो आणि मी स्वहस्ते प्रवेश देत आहे.'),
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF334155), height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _refCtrl,
              maxLength: 120,
              decoration: farmerInputDeco(
                trLang(lang, 'External payment reference (optional)', 'बाहरी भुगतान संदर्भ (वैकल्पिक)', 'बाह्य पेमेंट संदर्भ (ऐच्छिक)'),
                hint: 'e.g. UPI transaction id',
              ).copyWith(counterText: ''),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              maxLength: 500,
              decoration: farmerInputDeco(
                trLang(lang, 'Private note (optional)', 'निजी नोट (वैकल्पिक)', 'खाजगी नोट (ऐच्छिक)'),
                hint: trLang(lang, 'Only visible to you', 'केवल आपको दिखे', 'फक्त तुम्हाला दिसेल'),
              ).copyWith(counterText: ''),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
          onPressed: _ack && !_busy ? _submit : null,
          child: Text(_busy
              ? trLang(lang, 'Granting…', 'दे रहे हैं…', 'देत आहोत…')
              : trLang(lang, 'Grant Course Access', 'कोर्स प्रवेश दें', 'कोर्स प्रवेश द्या')),
        ),
      ],
    );
  }
}
