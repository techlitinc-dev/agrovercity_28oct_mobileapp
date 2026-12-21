// ==========================================================================
// GURUKUL INSTRUCTOR PAGES (docs/10) — Certificates
// Assignments removed completely (2026-12-21, user decision).
// Certificates (Option 2, 2026-12-21 user decision):
// - Create Certificate form (Course, Student, auto-filled Student Name,
//   Course Name, Course Completed, Certificate ID + Full Date picker, note)
//   issues via POST /v1/teachers/courses/{id}/students/{sid}/certificate.
// - Issued list from GET /v1/teachers/students (non-empty certificateId on
//   live courses) with full details and real server verification status.
// - Strict Option 2 gate: certificates start as "Pending admin verification"
//   and PDF download / WhatsApp / Email sharing stay LOCKED until the server
//   verify payload explicitly returns an admin Verified flag/status (fail-
//   closed, never faked locally). Admin review/tag endpoint is not yet on
//   backend 8000 or admin panel 65.20.92.22:5272 (documented in gapmodule0 #48).
// - On-screen Certificate Preview is viewable in every state (clearly badged).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../../utils/certificate_pdf.dart';
import '../../utils/certificate_status.dart';
import '../../utils/file_download.dart';
import '../farmer/farmer_page_common.dart';
import 'certificate_preview_page.dart';
import 'student_chat_desk_page.dart';

class InstructorCertificatesPage extends StatefulWidget {
  final String lang;
  const InstructorCertificatesPage({super.key, this.lang = 'en'});

  @override
  State<InstructorCertificatesPage> createState() => _InstructorCertificatesPageState();
}

class _InstructorCertificatesPageState extends State<InstructorCertificatesPage> {
  static const Color _accent = Color(0xFF0097A7);

  final TextEditingController _idCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  bool _loading = true;
  bool _creating = false;
  bool _busyVerify = false;
  String? _busyCertAction;
  String? _selectedCourseId;
  String? _selectedStudentId;
  String? _lastCreatedCertId;
  late DateTime _chosenDate;

  List<Map<String, dynamic>> _courses = [];
  List<Map<String, dynamic>> _students = [];
  final Map<String, Map<String, dynamic>> _verifyByCert = {};
  final Map<String, Map<String, dynamic>> _downloadByCert = {};

  Map<String, dynamic>? _verifiedLookup;

  @override
  void initState() {
    super.initState();
    _chosenDate = DateTime.now();
    _load();
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTeacherCourses(),
      ApiService.getTeacherStudents(),
    ]);
    if (!mounted) return;
    final courses = results[0];
    final students = results[1];
    setState(() {
      _courses = courses;
      _students = students;
      _loading = false;
    });
    await _refreshVerifyMaps();
  }

  List<Map<String, dynamic>> get _issuedRows {
    final liveIds = <String>{
      for (final c in _courses) strOf(c, ['id', 'courseId']),
    }..remove('');
    final seenCert = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final r in _students) {
      final certId = strOf(r, ['certificateId']);
      if (certId.isEmpty || !seenCert.add(certId)) continue;
      final courseId = strOf(r, ['courseId']);
      if (courseId.isNotEmpty && liveIds.isNotEmpty && !liveIds.contains(courseId)) {
        continue; // Skip orphan enrollment rows of hard-deleted courses.
      }
      out.add(r);
    }
    return out;
  }

  /// Only students who COMPLETED the selected course (isCompleted == true or
  /// progressPercent >= 100), without an existing certificate and not revoked,
  /// may be listed in Create Certificate (2026-12-21 user requirement).
  List<Map<String, dynamic>> _studentsWithoutCertForCourse(String? courseId) {
    if (courseId == null || courseId.isEmpty) return const [];
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final r in _students) {
      if (strOf(r, ['courseId']) != courseId) continue;
      if (strOf(r, ['certificateId']).isNotEmpty) continue;
      if (strOf(r, ['accessStatus']).toLowerCase() == 'revoked') continue;
      final prog = numOf(r, ['progressPercent', 'progressPct']) ?? 0;
      final completed = r['isCompleted'] == true || prog >= 100;
      if (!completed) continue;
      final sid = strOf(r, ['studentId', 'userId', 'id']);
      if (sid.isEmpty || !seen.add(sid)) continue;
      out.add(r);
    }
    return out;
  }

  Map<String, dynamic>? _rowForCert(String? certId) {
    if (certId == null) return null;
    for (final r in _issuedRows) {
      if (strOf(r, ['certificateId']) == certId) return r;
    }
    return null;
  }

  Future<void> _refreshVerifyMaps() async {
    final ids = _issuedRows.map((r) => strOf(r, ['certificateId'])).toList();
    await Future.wait([
      for (final certId in ids) _fetchVerifyAndPayload(certId),
    ]);
    if (mounted) setState(() {});
  }

  Future<void> _fetchVerifyAndPayload(String certId) async {
    final verifyMap = <String, dynamic>{};
    final downloadMap = <String, dynamic>{};
    try {
      verifyMap.addAll(await ApiService.verifyTeacherCertificate(certId));
    } catch (_) {}
    try {
      downloadMap.addAll(await ApiService.downloadTeacherCertificate(certId));
    } catch (_) {}
    _verifyByCert[certId] = verifyMap;
    _downloadByCert[certId] = downloadMap;
  }

  bool _isRevokedRow(Map<String, dynamic> row) {
    final v = _verifyByCert[strOf(row, ['certificateId'])];
    if (v == null || v.isEmpty) return false;
    return !isCertificateServerValid(v);
  }

  bool _canShareRow(Map<String, dynamic> row) {
    final certId = strOf(row, ['certificateId']);
    final v = _verifyByCert[certId];
    // Fail-closed: never unlock on student row alone or missing verify data.
    if (v == null || v.isEmpty) return false;
    return canShareCertificate(v, extra: row);
  }

  String _statusLabelForRow(Map<String, dynamic> row) {
    if (_isRevokedRow(row)) return certificateRevokedStatusLabel;
    final v = _verifyByCert[strOf(row, ['certificateId'])];
    if (_canShareRow(row)) return certificateAdminVerifiedStatusLabel;
    if (v != null && v.isNotEmpty && !isCertificateServerValid(v)) return certificateRevokedStatusLabel;
    return certificatePendingAdminStatusLabel;
  }

  Future<void> _createCertificate() async {
    final courseId = _selectedCourseId;
    final studentId = _selectedStudentId;
    if (courseId == null || studentId == null || _creating) return;
    setState(() {
      _creating = true;
    });
    try {
      final note = _noteCtrl.text.trim();
      final customNote = [
        'Certificate date: ${fullDateOf(_chosenDate)}',
        if (note.isNotEmpty) note,
      ].join(' — ');
      final res = await ApiService.issueStudentCertificate(
        courseId,
        studentId,
        customNote: customNote,
      );
      final certId = strOf(res, ['certificateId', 'id']);
      if (!mounted) return;
      setState(() {
        _lastCreatedCertId = certId.isNotEmpty ? certId : null;
        _selectedStudentId = null;
        _noteCtrl.clear();
      });
      await _load();
      if (!mounted) return;
      final row = _rowForCert(_lastCreatedCertId);
      final verified = row != null && _canShareRow(row);
      farmerToast(
        context,
        verified
            ? trLang(widget.lang, 'Certificate created and Admin Verified on server.',
                'प्रमाणपत्र बन गया और सर्वर पर Admin Verified है।', 'प्रमाणपत्र तयार आणि सर्वरवर Admin Verified आहे.')
            : trLang(widget.lang,
                'Certificate created — Pending admin verification. Sharing and PDF download stay locked until server admin tag.',
                'प्रमाणपत्र बन गया — व्यवस्थापक सत्यापन बाकी। सर्वर पर admin टैग मिलने तक साझाकरण और PDF डाउनलोड बंद रहेंगे।',
                'प्रमाणपत्र तयार — प्रशासक सत्यापन बाकी. सर्वरवर admin टॅग मिळेपर्यंत शेअरिंग आणि PDF डाउनलोड बंद राहतील.'),
        verified ? const Color(0xFF059669) : const Color(0xFFB45309),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } catch (_) {
      if (mounted) {
        farmerToast(
            context,
            trLang(widget.lang, 'Could not create certificate — please try again.',
                'प्रमाणपत्र नहीं बन सका — कृपया पुनः प्रयास करें।', 'प्रमाणपत्र तयार होऊ शकले नाही — पुन्हा प्रयत्न करा.'),
            Colors.red.shade700);
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<CertificateRenderData> _buildRenderData(Map<String, dynamic> row) async {
    final certId = strOf(row, ['certificateId']);
    final courseId = strOf(row, ['courseId']);
    Map<String, dynamic> download = Map<String, dynamic>.from(_downloadByCert[certId] ?? {});
    Map<String, dynamic> verify = Map<String, dynamic>.from(_verifyByCert[certId] ?? {});
    final courseCert = <String, dynamic>{};
    try {
      if (download.isEmpty) download = await ApiService.downloadTeacherCertificate(certId);
    } catch (_) {}
    try {
      if (verify.isEmpty) verify = await ApiService.verifyTeacherCertificate(certId);
    } catch (_) {}
    try {
      if (courseId.isNotEmpty) courseCert.addAll(await ApiService.getCourseCertificateInfo(courseId));
    } catch (_) {}
    final verified = verify.isNotEmpty && canShareCertificate(verify, extra: row);
    final statusLabel = verify.isNotEmpty
        ? certificateVerificationStatusLabel(verify, extra: row)
        : certificatePendingAdminStatusLabel;
    return CertificateRenderData.fromMaps(
      download: download,
      verify: verify,
      courseCert: courseCert,
      studentRow: row,
      statusLabel: statusLabel,
      isAdminVerified: verified,
    );
  }

  void _notifyLockedOrRevoked({required String actionLabel}) {
    final message = trLang(widget.lang,
        '$actionLabel is locked — certificate is Pending admin verification. A real admin Verified tag from the server is required (admin certificate review endpoint is not yet available on backend / 65.20.92.22:5272).',
        '$actionLabel लॉक है — प्रमाणपत्र व्यवस्थापक सत्यापन बाकी है। सर्वर से वास्तविक admin Verified टैग आवश्यक है (backend / 65.20.92.22:5272 पर admin सत्यापन endpoint अभी उपलब्ध नहीं है)।',
        '$actionLabel लॉक आहे — प्रमाणपत्र प्रशासक सत्यापन बाकी आहे. सर्वरकडून वास्तविक admin Verified टॅग आवश्यक आहे (backend / 65.20.92.22:5272 वर admin endpoint अजून उपलब्ध नाही).');
    farmerToast(context, message, const Color(0xFFB45309));
  }

  Future<void> _viewCertificate(Map<String, dynamic> row) async {
    final data = await _buildRenderData(row);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CertificatePreviewPage(data: data, lang: widget.lang)),
    );
  }

  Future<void> _downloadPdf(Map<String, dynamic> row) async {
    if (!_canShareRow(row)) {
      _notifyLockedOrRevoked(actionLabel: 'PDF download');
      return;
    }
    final certId = strOf(row, ['certificateId']);
    if (_busyCertAction != null) return;
    setState(() => _busyCertAction = certId);
    try {
      final data = await _buildRenderData(row);
      final bytes = await CertificatePdf.buildCertificatePdf(data);
      final safeId = certId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final fileName = 'Agrovercity_Certificate_${safeId.isEmpty ? 'file' : safeId}.pdf';
      final saved = await saveBytesToDownloads(fileName, bytes, mimeType: 'application/pdf');
      if (!mounted) return;
      farmerToast(
        context,
        saved != null
            ? trLang(widget.lang, 'PDF downloaded: $fileName', 'PDF डाउनलोड हुआ: $fileName', 'PDF डाउनलोड झाले: $fileName')
            : trLang(widget.lang, 'PDF download cancelled or could not be saved.', 'PDF डाउनलोड रद्द या सहेजा नहीं जा सका।', 'PDF डाउनलोड रद्द किंवा जतन होऊ शकले नाही.'),
        saved != null ? const Color(0xFF059669) : const Color(0xFFB45309),
      );
    } catch (e) {
      if (mounted) {
        farmerToast(
          context,
          e is ApiException ? e.message : trLang(widget.lang, 'PDF could not be generated.', 'PDF नहीं बन सका।', 'PDF तयार होऊ शकले नाही.'),
          Colors.red.shade700,
        );
      }
    } finally {
      if (mounted) setState(() => _busyCertAction = null);
    }
  }

  String _shareTextForRow(Map<String, dynamic> row, CertificateRenderData data) {
    return buildCertificateShareMessage(
      studentName: data.recipientName,
      courseTitle: data.courseTitle,
      certificateId: data.certificateId,
      fullDate: data.fullDate,
      verificationUrl: data.verificationUrl,
      statusLabel: data.statusLabel,
    );
  }

  Future<void> _shareWhatsApp(Map<String, dynamic> row) async {
    if (!_canShareRow(row)) {
      _notifyLockedOrRevoked(actionLabel: 'WhatsApp sharing');
      return;
    }
    final prefill = strOf(row, ['studentPhone', 'phone']);
    final phone = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: trLang(widget.lang, 'Share via WhatsApp', 'WhatsApp से साझा करें', 'WhatsApp ने शेअर करा'),
        label: trLang(widget.lang, 'WhatsApp number *', 'WhatsApp नंबर *', 'WhatsApp क्रमांक *'),
        hint: trLang(widget.lang, 'Enter WhatsApp number', 'WhatsApp नंबर दर्ज करें', 'WhatsApp क्रमांक टाका'),
        initialValue: prefill,
        icon: Icons.chat_rounded,
        confirmLabel: trLang(widget.lang, 'Share via WhatsApp', 'WhatsApp पर भेजें', 'WhatsApp वर पाठवा'),
        lang: widget.lang,
        validator: (v) => isValidWhatsAppInput(v)
            ? null
            : trLang(widget.lang, 'Enter a valid 10-digit mobile number.', 'मान्य 10 अंकों का मोबाइल नंबर दर्ज करें।', 'वैध 10 अंकी मोबाईल क्रमांक टाका.'),
      ),
    );
    if (phone == null || phone.trim().isEmpty || !mounted) return;
    try {
      final data = await _buildRenderData(row);
      final msg = '${_shareTextForRow(row, data)}\nInstitution: ${data.institution}\nInstructor: ${data.instructorName}';
      final uri = buildWhatsAppCertificateUri(phone: phone, message: msg);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!mounted) return;
      farmerToast(
        context,
        ok
            ? trLang(widget.lang, 'Opening WhatsApp with certificate details…', 'WhatsApp खुल रहा है…', 'WhatsApp उघडत आहे…')
            : trLang(widget.lang, 'Could not open WhatsApp on this device.', 'इस डिवाइस पर WhatsApp नहीं खुल सका।', 'या डिवाइसवर WhatsApp उघडता आला नाही.'),
        ok ? const Color(0xFF059669) : Colors.red.shade700,
      );
    } catch (_) {
      if (mounted) {
        farmerToast(context,
            trLang(widget.lang, 'Could not open WhatsApp on this device.', 'इस डिवाइस पर WhatsApp नहीं खुल सका।', 'या डिवाइसवर WhatsApp उघडता आला नाही.'),
            Colors.red.shade700);
      }
    }
  }

  Future<void> _shareEmail(Map<String, dynamic> row) async {
    if (!_canShareRow(row)) {
      _notifyLockedOrRevoked(actionLabel: 'Email sharing');
      return;
    }
    final prefill = strOf(row, ['email', 'studentEmail']);
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: trLang(widget.lang, 'Share via Email', 'Email से साझा करें', 'Email ने शेअर करा'),
        label: trLang(widget.lang, 'Email address *', 'ईमेल पता *', 'ईमेल पत्ता *'),
        hint: trLang(widget.lang, 'Enter email address', 'ईमेल पता दर्ज करें', 'ईमेल पत्ता टाका'),
        initialValue: prefill,
        icon: Icons.email_outlined,
        confirmLabel: trLang(widget.lang, 'Share via Email', 'Email भेजें', 'Email पाठवा'),
        lang: widget.lang,
        validator: (v) => isValidEmailInput(v)
            ? null
            : trLang(widget.lang, 'Enter a valid email address.', 'मान्य ईमेल पता दर्ज करें।', 'वैध ईमेल पत्ता टाका.'),
      ),
    );
    if (email == null || email.trim().isEmpty || !mounted) return;
    try {
      final data = await _buildRenderData(row);
      final body = '${_shareTextForRow(row, data)}\nInstitution: ${data.institution}\nInstructor: ${data.instructorName}';
      final subject = 'Agrovercity Gurukul Certificate — ${data.courseTitle} (${data.certificateId})';
      final uri = buildEmailCertificateUri(email: email, subject: subject, body: body);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!mounted) return;
      farmerToast(
        context,
        ok
            ? trLang(widget.lang, 'Opening email app with certificate details…', 'ईमेल ऐप खुल रहा है…', 'ईमेल ऍप उघडत आहे…')
            : trLang(widget.lang, 'Could not open an email app on this device.', 'इस डिवाइस पर ईमेल ऐप नहीं खुल सका।', 'या डिवाइसवर ईमेल ऍप उघडता आला नाही.'),
        ok ? const Color(0xFF059669) : Colors.red.shade700,
      );
    } catch (_) {
      if (mounted) {
        farmerToast(context,
            trLang(widget.lang, 'Could not open an email app on this device.', 'इस डिवाइस पर ईमेल ऐप नहीं खुल सका।', 'या डिवाइसवर ईमेल ऍप उघडता आला नाही.'),
            Colors.red.shade700);
      }
    }
  }

  Future<void> _revokeCertificateId(String certId, {VoidCallback? onDone}) async {
    if (certId.isEmpty) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: trLang(widget.lang, 'Revoke certificate', 'प्रमाणपत्र रद्द करें', 'प्रमाणपत्र रद्द करा'),
        label: trLang(widget.lang, 'Reason *', 'कारण *', 'कारण *'),
        hint: trLang(widget.lang, 'Enter reason (min 3 characters)', 'कारण लिखें (कम से कम 3 अक्षर)', 'कारण लिहा (किमान 3 अक्षरे)'),
        icon: Icons.block_rounded,
        confirmLabel: trLang(widget.lang, 'Revoke', 'रद्द करें', 'रद्द करा'),
        lang: widget.lang,
        validator: (v) => v.trim().length >= 3
            ? null
            : trLang(widget.lang, 'Reason must be at least 3 characters.', 'कारण कम से कम 3 अक्षर का होना चाहिए।', 'कारण किमान 3 अक्षरांचे असावे.'),
      ),
    );
    if (reason == null || reason.trim().length < 3 || !mounted) return;
    setState(() => _busyCertAction = certId);
    try {
      await ApiService.revokeTeacherCertificate(certId, reason: reason.trim());
      if (!mounted) return;
      farmerToast(context,
          trLang(widget.lang, 'Certificate revoked.', 'प्रमाणपत्र रद्द किया गया।', 'प्रमाणपत्र रद्द केले.'), const Color(0xFFDC2626));
      await _load();
      onDone?.call();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyCertAction = null);
    }
  }

  Future<void> _verifyById() async {
    final id = _idCtrl.text.trim();
    if (id.isEmpty || _busyVerify) return;
    setState(() {
      _busyVerify = true;
      _verifiedLookup = null;
    });
    try {
      final d = await ApiService.verifyTeacherCertificate(id);
      if (!mounted) return;
      setState(() => _verifiedLookup = d);
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyVerify = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final availableStudents = _studentsWithoutCertForCourse(_selectedCourseId);
    Map<String, dynamic>? selectedStudentRow;
    for (final r in availableStudents) {
      if (strOf(r, ['studentId', 'userId', 'id']) == _selectedStudentId) {
        selectedStudentRow = r;
      }
    }
    Map<String, dynamic>? selectedCourse;
    for (final c in _courses) {
      if (strOf(c, ['id', 'courseId']) == _selectedCourseId) selectedCourse = c;
    }

    final createdRow = _rowForCert(_lastCreatedCertId);
    final issued = _issuedRows;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _header(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : RefreshIndicator(
                    onRefresh: _load,
                    color: _accent,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildCreateCard(
                            availableStudents: availableStudents,
                            selectedStudentRow: selectedStudentRow,
                            selectedCourse: selectedCourse,
                            createdRow: createdRow,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.workspace_premium_rounded, size: 16, color: _accent),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'Issued Certificates (${issued.length})',
                                    'जारी किए गए प्रमाणपत्र (${issued.length})', 'जारी केलेली प्रमाणपत्रे (${issued.length})'),
                                style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (issued.isEmpty)
                            farmerEmptyState(
                              Icons.workspace_premium_outlined,
                              trLang(widget.lang, 'No certificates issued yet', 'अभी कोई प्रमाणपत्र जारी नहीं', 'अजून प्रमाणपत्रे जारी केलेली नाहीत'),
                              trLang(widget.lang, 'Select a course and student above and tap Create Certificate.',
                                  'ऊपर कोर्स और छात्र चुनें और Create Certificate दबाएं।', 'वर कोर्स आणि विद्यार्थी निवडा आणि Create Certificate दाबा.'),
                              _accent,
                            )
                          else
                            for (final row in issued) _certificateCard(row),
                          const SizedBox(height: 8),
                          _buildVerifyByIdCard(),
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
                child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(trLang(widget.lang, 'Certificates', 'प्रमाणपत्र', 'प्रमाणपत्र'),
                        style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text(
                      trLang(widget.lang, 'Create · Admin verification · Share & Download', 'बनाएं · सत्यापन · साझा और डाउनलोड', 'बनवा · सत्यापन · शेअर आणि डाउनलोड'),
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
                icon: const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 21),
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

  Widget _buildCreateCard({
    required List<Map<String, dynamic>> availableStudents,
    required Map<String, dynamic>? selectedStudentRow,
    required Map<String, dynamic>? selectedCourse,
    required Map<String, dynamic>? createdRow,
  }) {
    final studentName = selectedStudentRow != null
        ? strOf(selectedStudentRow, ['studentName', 'name'], '—')
        : '—';
    final courseName = selectedCourse != null ? strOf(selectedCourse, ['title', 'name'], '—') : '—';
    String completedText = '—';
    if (selectedStudentRow != null) {
      final prog = numOf(selectedStudentRow, ['progressPercent', 'progressPct']) ?? 0;
      completedText = selectedStudentRow['isCompleted'] == true || prog >= 100
          ? 'Completed (${prog.round()}%)'
          : '${prog.round()}% complete';
    }

    final canCreate = !_creating &&
        _selectedCourseId != null &&
        _selectedStudentId != null &&
        selectedStudentRow != null;

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.add_card_rounded, size: 18, color: _accent),
              const SizedBox(width: 6),
              Text(trLang(widget.lang, 'Create Certificate', 'प्रमाणपत्र बनाएं', 'प्रमाणपत्र बनवा'),
                  style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: ValueKey('cert_course_${_selectedCourseId ?? 'none'}'),
            initialValue: _selectedCourseId != null &&
                    _courses.any((c) => strOf(c, ['id', 'courseId']) == _selectedCourseId)
                ? _selectedCourseId
                : null,
            isExpanded: true,
            decoration: farmerInputDeco(trLang(widget.lang, 'Course *', 'कोर्स *', 'कोर्स *')),
            hint: Text(trLang(widget.lang, 'Select course', 'कोर्स चुनें', 'कोर्स निवडा'),
                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF94A3B8))),
            items: [
              for (final c in _courses)
                DropdownMenuItem(
                  value: strOf(c, ['id', 'courseId']),
                  child: Text(strOf(c, ['title', 'name'], '—'),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 12)),
                ),
            ],
            onChanged: _creating
                ? null
                : (v) => setState(() {
                      _selectedCourseId = v;
                      _selectedStudentId = null;
                      _lastCreatedCertId = null;
                    }),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: ValueKey('cert_student_${_selectedCourseId ?? 'none'}_${_selectedStudentId ?? 'none'}'),
            initialValue: selectedStudentRow != null ? _selectedStudentId : null,
            isExpanded: true,
            decoration: farmerInputDeco(trLang(widget.lang, 'Student *', 'छात्र *', 'विद्यार्थी *')),
            hint: Text(
              _selectedCourseId == null
                  ? trLang(widget.lang, 'Select a course first', 'पहले कोर्स चुनें', 'आधी कोर्स निवडा')
                  : (availableStudents.isEmpty
                      ? trLang(widget.lang, 'No completed students to issue', 'कोई पूर्ण छात्र शेष नहीं', 'कोणतेही पूर्ण विद्यार्थी शिल्लक नाहीत')
                      : trLang(widget.lang, 'Select completed student', 'पूर्ण छात्र चुनें', 'पूर्ण विद्यार्थी निवडा')),
              style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF94A3B8)),
            ),
            items: [
              for (final s in availableStudents)
                DropdownMenuItem(
                  value: strOf(s, ['studentId', 'userId', 'id']),
                  child: Text(
                    '${strOf(s, ['studentName', 'name'], 'Student')} (${(numOf(s, ['progressPercent', 'progressPct']) ?? 100).round()}%)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 12),
                  ),
                ),
            ],
            onChanged: _creating || _selectedCourseId == null
                ? null
                : (v) => setState(() {
                      _selectedStudentId = v;
                      _lastCreatedCertId = null;
                    }),
          ),
          if (_selectedCourseId != null) ...[
            const SizedBox(height: 4),
            Text(
              trLang(
                widget.lang,
                'Only students who completed 100% of this course (and have no certificate yet) are listed.',
                'केवल वे छात्र सूचीबद्ध हैं जिन्होंने यह कोर्स 100% पूरा किया है (और जिनका प्रमाणपत्र अभी नहीं है)।',
                'फक्त ज्या विद्यार्थ्यांनी हा कोर्स 100% पूर्ण केला आहे (आणि ज्यांचे प्रमाणपत्र अजून नाही) तेच येथे दिसतात.',
              ),
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _infoBox(trLang(widget.lang, 'Student Name', 'छात्र का नाम', 'विद्यार्थ्याचे नाव'), studentName)),
              const SizedBox(width: 10),
              Expanded(child: _infoBox(trLang(widget.lang, 'Course Name', 'कोर्स का नाम', 'कोर्सचे नाव'), courseName)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _infoBox(trLang(widget.lang, 'Course Completed', 'कोर्स पूर्ण', 'कोर्स पूर्ण'), completedText)),
              const SizedBox(width: 10),
              Expanded(
                child: _infoBox(
                  trLang(widget.lang, 'Full date', 'पूर्ण तारीख', 'संपूर्ण तारीख'),
                  fullDateOf(_chosenDate),
                  trailingIcon: Icons.calendar_today_rounded,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _chosenDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null && mounted) setState(() => _chosenDate = picked);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _infoBox(
            trLang(widget.lang, 'Certificate ID', 'प्रमाणपत्र आईडी', 'प्रमाणपत्र आयडी'),
            _lastCreatedCertId ?? trLang(widget.lang, 'Assigned by server on Create', 'बनाने पर सर्वर द्वारा निर्धारित', 'तयार केल्यावर सर्वरने दिलेले'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _noteCtrl,
            decoration: farmerInputDeco(
              trLang(widget.lang, 'Notes (optional)', 'नोट्स (वैकल्पिक)', 'टिपा (ऐच्छिक)'),
              hint: trLang(widget.lang, 'Enter certificate note', 'प्रमाणपत्र नोट लिखें', 'प्रमाणपत्र नोट लिहा'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            trLang(widget.lang,
                'Issuing records official issue date and marks completion on the server. New certificates start as Pending admin verification; PDF download and WhatsApp/Email sharing unlock only when the server returns an admin Verified tag (admin tag endpoint not yet on backend / 65.20.92.22:5272).',
                'जारी करने पर सर्वर आधिकारिक तिथि दर्ज करता है और पाठ्यक्रम पूर्ण चिह्नित करता है। नए प्रमाणपत्र व्यवस्थापक सत्यापन बाकी अवस्था में रहते हैं; सर्वर से admin Verified टैग मिलने पर ही PDF डाउनलोड और साझाकरण खुलते हैं।',
                'जारी केल्यावर सर्वर अधिकृत तारीख नोंदवतो आणि कोर्स पूर्ण चिन्हांकित करतो. नवीन प्रमाणपत्रे प्रशासक सत्यापन बाकी स्थितीत राहतात; सर्वरकडून admin Verified टॅग मिळाल्यावरच PDF डाउनलोड आणि शेअरिंग उघडते (admin टॅग endpoint backend / 65.20.92.22:5272 वर अजून उपलब्ध नाही).'),
            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B), height: 1.35),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: canCreate ? _createCertificate : null,
            icon: _creating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.workspace_premium_rounded, size: 18),
            label: Text(trLang(widget.lang, 'Create Certificate', 'प्रमाणपत्र बनाएं', 'प्रमाणपत्र बनवा'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800)),
          ),
          if (createdRow != null) ...[
            const SizedBox(height: 12),
            _createdSummaryBox(createdRow),
          ],
        ],
      ),
    );
  }

  Widget _infoBox(String label, String value, {IconData? trailingIcon, VoidCallback? onTap}) {
    final box = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
              ),
              if (trailingIcon != null) Icon(trailingIcon, size: 13, color: _accent),
            ],
          ),
          const SizedBox(height: 4),
          Text(value,
              style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
    if (onTap == null) return box;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12), child: box);
  }

  Widget _createdSummaryBox(Map<String, dynamic> row) {
    final certId = strOf(row, ['certificateId']);
    final v = _verifyByCert[certId] ?? const <String, dynamic>{};
    final issuedAt = strOf(v, ['issuedAt'], strOf(row, ['issuedAt', 'enrolledAt']));
    final prog = numOf(row, ['progressPercent']) ?? 100;
    final statusLabel = _statusLabelForRow(row);
    final verified = _canShareRow(row);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: verified ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: verified ? const Color(0xFFA7F3D0) : const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(trLang(widget.lang, 'Certificate created', 'प्रमाणपत्र बन गया', 'प्रमाणपत्र तयार झाले'),
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
              ),
              farmerStatusChip(statusLabel, verified ? const Color(0xFF047857) : const Color(0xFFB45309)),
            ],
          ),
          const SizedBox(height: 8),
          _kvLine('Student Name', strOf(row, ['studentName', 'name'], '—')),
          _kvLine('Course Name', strOf(row, ['courseTitle'], '—')),
          _kvLine('Certificate ID', certId),
          _kvLine('Course Completed', 'Completed (${prog.round()}%)'),
          _kvLine('Full date', formatCertificateFullDate(issuedAt)),
        ],
      ),
    );
  }

  Widget _kvLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(label, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
          ),
          Expanded(
            child: Text(value,
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
          ),
        ],
      ),
    );
  }

  Widget _certificateCard(Map<String, dynamic> row) {
    final certId = strOf(row, ['certificateId']);
    final v = _verifyByCert[certId] ?? const <String, dynamic>{};
    final dl = _downloadByCert[certId] ?? const <String, dynamic>{};
    final statusLabel = _statusLabelForRow(row);
    final verified = _canShareRow(row);
    final revoked = _isRevokedRow(row);
    final chipColor = verified
        ? const Color(0xFF047857)
        : revoked
            ? const Color(0xFFDC2626)
            : const Color(0xFFB45309);
    final issuedAt = strOf(v, ['issuedAt'], strOf(dl, ['issuedAt'], strOf(row, ['issuedAt'])));
    final prog = numOf(row, ['progressPercent']) ?? 0;
    final completedText = row['isCompleted'] == true || prog >= 100
        ? 'Completed (${prog.round()}%)'
        : '${prog.round()}% complete';
    final name = strOf(dl, ['recipientName'], strOf(v, ['recipientName'], strOf(row, ['studentName', 'name'], '—')));
    final courseTitle = strOf(dl, ['courseTitle'], strOf(v, ['courseTitle'], strOf(row, ['courseTitle'], '—')));
    final highlight = certId == _lastCreatedCertId;

    return farmerCard(
      borderColor: highlight ? _accent : (verified ? const Color(0xFF86EFAC) : _accent.withValues(alpha: 0.2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.workspace_premium_rounded, size: 20, color: chipColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(certId,
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)).copyWith(fontFamily: 'monospace'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 6),
              farmerStatusChip(statusLabel, chipColor),
            ],
          ),
          const Divider(height: 16),
          _kvLine('Student Name', name),
          _kvLine('Course Name', courseTitle),
          _kvLine('Certificate ID', certId),
          _kvLine('Course Completed', completedText),
          _kvLine('Full date', formatCertificateFullDate(issuedAt)),
          if (strOf(dl, ['institution']).isNotEmpty) _kvLine('Institution', strOf(dl, ['institution'])),
          if (revoked && v['revoked'] is Map) ...[
            const SizedBox(height: 4),
            Text(
              'Revoked: ${strOf(Map<String, dynamic>.from(v['revoked'] as Map), ['reason'])}',
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFFDC2626)),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _actionBtn(
                  label: trLang(widget.lang, 'View', 'देखें', 'पाहा'),
                  icon: Icons.visibility_outlined,
                  color: _accent,
                  busy: false,
                  onPressed: () => _viewCertificate(row),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionBtn(
                  label: trLang(widget.lang, 'Download PDF', 'PDF डाउनलोड', 'PDF डाउनलोड'),
                  icon: verified ? Icons.download_rounded : Icons.lock_rounded,
                  color: verified ? const Color(0xFF047857) : const Color(0xFF94A3B8),
                  busy: _busyCertAction == certId,
                  onPressed: () => _downloadPdf(row),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _actionBtn(
                  label: 'WhatsApp',
                  icon: verified ? Icons.chat_rounded : Icons.lock_rounded,
                  color: verified ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                  busy: false,
                  onPressed: () => _shareWhatsApp(row),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionBtn(
                  label: trLang(widget.lang, 'Email', 'ईमेल', 'ईमेल'),
                  icon: verified ? Icons.email_outlined : Icons.lock_rounded,
                  color: verified ? const Color(0xFF0284C7) : const Color(0xFF94A3B8),
                  busy: false,
                  onPressed: () => _shareEmail(row),
                ),
              ),
            ],
          ),
          if (!revoked)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _busyCertAction == certId ? null : () => _revokeCertificateId(certId),
                icon: Icon(Icons.block_rounded, size: 14, color: Colors.red.shade600),
                label: Text(trLang(widget.lang, 'Revoke', 'रद्द करें', 'रद्द करा'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.red.shade600)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionBtn({
    required String label,
    required IconData icon,
    required Color color,
    required bool busy,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.45)),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: busy ? null : onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
          ),
        ],
      ),
    );
  }

  Widget _buildVerifyByIdCard() {
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(trLang(widget.lang, 'Public Certificate Verification', 'सार्वजनिक प्रमाणपत्र सत्यापन', 'सार्वजनिक प्रमाणपत्र सत्यापन'),
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _idCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Certificate ID', 'प्रमाणपत्र आईडी', 'प्रमाणपत्र आयडी'),
                    icon: Icons.workspace_premium_outlined,
                    hint: trLang(widget.lang, 'Enter certificate id', 'प्रमाणपत्र आईडी दर्ज करें', 'प्रमाणपत्र आयडी टाका'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                onPressed: _busyVerify ? null : _verifyById,
                child: Text(trLang(widget.lang, 'Verify', 'सत्यापित', 'तपासा')),
              ),
            ],
          ),
          if (_busyVerify)
            const Padding(
              padding: EdgeInsets.only(top: 18),
              child: Center(child: CircularProgressIndicator(color: _accent)),
            )
          else if (_verifiedLookup != null) ...[
            const SizedBox(height: 12),
            _verifyLookupResult(_verifiedLookup!),
          ],
        ],
      ),
    );
  }

  Widget _verifyLookupResult(Map<String, dynamic> v) {
    final isValid = v['isValid'] == true && v['revoked'] == null;
    final certId = strOf(v, ['certificateId']);
    final adminVerified = isAdminVerifiedCertificate(v);
    final adminLabel = !isValid
        ? certificateRevokedStatusLabel
        : adminVerified
            ? certificateAdminVerifiedStatusLabel
            : certificatePendingAdminStatusLabel;
    final revokedReason = v['revoked'] is Map
        ? strOf(Map<String, dynamic>.from(v['revoked'] as Map), ['reason'])
        : '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isValid ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isValid ? const Color(0xFFA7D7B5) : const Color(0xFFFECACA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(isValid ? Icons.verified_rounded : Icons.cancel_rounded,
                  color: isValid ? const Color(0xFF047857) : const Color(0xFFDC2626), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isValid
                      ? trLang(widget.lang, 'Valid Certificate', 'मान्य प्रमाणपत्र', 'वैध प्रमाणपत्र')
                      : trLang(widget.lang, 'Revoked / Invalid', 'रद्द / अमान्य', 'रद्द / अवैध'),
                  style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isValid ? const Color(0xFF047857) : const Color(0xFFDC2626)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: farmerStatusChip(adminLabel,
                adminVerified ? const Color(0xFF047857) : (isValid ? const Color(0xFFB45309) : const Color(0xFFDC2626))),
          ),
          const Divider(height: 14),
          if (certId.isNotEmpty) _kvLine('Certificate ID', certId),
          if (strOf(v, ['recipientName']).isNotEmpty) _kvLine('Recipient', strOf(v, ['recipientName'])),
          if (strOf(v, ['courseTitle']).isNotEmpty) _kvLine('Course', strOf(v, ['courseTitle'])),
          if (strOf(v, ['issuedAt']).isNotEmpty) _kvLine('Issued date', formatCertificateFullDate(strOf(v, ['issuedAt']))),
          if (revokedReason.isNotEmpty) _kvLine('Revoke reason', revokedReason),
          if (isValid && certId.isNotEmpty) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _revokeCertificateId(certId, onDone: () {
                  if (mounted) setState(() => _verifiedLookup = null);
                }),
                icon: Icon(Icons.block_rounded, size: 14, color: Colors.red.shade600),
                label: Text(trLang(widget.lang, 'Revoke', 'रद्द करें', 'रद्द करा'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.red.shade600)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Modal text prompt that owns and disposes its own TextEditingController
/// inside State.dispose (never disposes during exit animation).
class _TextPromptDialog extends StatefulWidget {
  final String title;
  final String label;
  final String hint;
  final String initialValue;
  final IconData icon;
  final String confirmLabel;
  final String lang;
  final String? Function(String) validator;

  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.hint,
    this.initialValue = '',
    required this.icon,
    required this.confirmLabel,
    required this.validator,
    this.lang = 'en',
  });

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController ctrl;
  String? error;

  @override
  void initState() {
    super.initState();
    ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(widget.title, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: ctrl,
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
            decoration: farmerInputDeco(widget.label, icon: widget.icon, hint: widget.hint),
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0097A7), foregroundColor: Colors.white),
          onPressed: () {
            final err = widget.validator(ctrl.text);
            if (err != null) {
              setState(() => error = err);
              return;
            }
            Navigator.pop(context, ctrl.text.trim());
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
