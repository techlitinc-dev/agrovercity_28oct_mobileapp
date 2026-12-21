/// Option 2 certificate admin-verification gate (user decision 2026-12-21).
///
/// Server truth (live-verified 2026-12-21):
/// - Issuing a certificate immediately sets public `verify/{id}` `isValid: true`
///   and returns `credential: null`, `revoked: null` plus `certificateId`,
///   `recipientName`, `courseTitle`, `issuedAt`.
/// - Neither backend `8000` nor superadmin `65.20.92.22:5272` currently exposes
///   an admin certificate approve / "Verified" tag endpoint (gapmodule0 #48).
///
/// Therefore certificates start as **Pending admin verification** in the app.
/// Download PDF / WhatsApp / Email stay locked until the server explicitly
/// returns an admin-verified flag/status. We never fake this tag locally
/// (no SharedPreferences/local flag). The check below recognizes the standard
/// forward-compatible server fields so once the backend/admin adds one of them,
/// the app unlocks automatically without another app update.
library;

const String certificateAdminVerifiedStatusLabel = 'Admin Verified';
const String certificatePendingAdminStatusLabel = 'Pending admin verification';
const String certificateRevokedStatusLabel = 'Revoked / Invalid';

bool _isVerifiedWord(dynamic v) {
  if (v == null) return false;
  final s = v.toString().trim().toLowerCase().replaceAll('_', '').replaceAll(' ', '');
  return s == 'verified' || s == 'approved' || s == 'adminverified';
}

bool isCertificateServerValid(Map<String, dynamic> verifyOrCert) {
  if (verifyOrCert['isValid'] == false) return false;
  if (verifyOrCert['revoked'] != null) return false;
  return true;
}

bool _mapHasAdminVerifiedFlag(Map<String, dynamic> m) {
  for (final k in ['adminVerified', 'isAdminVerified', 'verifiedByAdmin', 'adminApproved']) {
    if (m[k] == true) return true;
  }
  for (final k in [
    'adminVerificationStatus',
    'verificationStatus',
    'reviewStatus',
    'approvalStatus',
  ]) {
    if (_isVerifiedWord(m[k])) return true;
  }
  final st = m['status']?.toString().trim().toLowerCase();
  if (st == 'verified' || st == 'adminverified' || st == 'admin_verified') return true;
  final cred = m['credential'];
  if (cred is Map) {
    final cm = Map<String, dynamic>.from(cred);
    if (cm['verified'] == true || cm['adminVerified'] == true || _isVerifiedWord(cm['status'])) {
      return true;
    }
  } else if (cred is String && _isVerifiedWord(cred)) {
    return true;
  }
  return false;
}

bool isAdminVerifiedCertificate(
  Map<String, dynamic> verifyOrCert, {
  Map<String, dynamic>? extra,
}) {
  if (!isCertificateServerValid(verifyOrCert)) return false;
  if (extra != null && !isCertificateServerValid(extra)) return false;
  if (_mapHasAdminVerifiedFlag(verifyOrCert)) return true;
  if (extra != null && _mapHasAdminVerifiedFlag(extra)) return true;
  return false;
}

bool canShareCertificate(
  Map<String, dynamic> verifyOrCert, {
  Map<String, dynamic>? extra,
}) =>
    isAdminVerifiedCertificate(verifyOrCert, extra: extra) &&
    isCertificateServerValid(verifyOrCert) &&
    (extra == null || isCertificateServerValid(extra));

String certificateVerificationStatusLabel(
  Map<String, dynamic> verifyOrCert, {
  Map<String, dynamic>? extra,
}) {
  if (!isCertificateServerValid(verifyOrCert) ||
      (extra != null && !isCertificateServerValid(extra))) {
    return certificateRevokedStatusLabel;
  }
  return isAdminVerifiedCertificate(verifyOrCert, extra: extra)
      ? certificateAdminVerifiedStatusLabel
      : certificatePendingAdminStatusLabel;
}

const List<String> _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Full date label like `21 December 2026` from an ISO timestamp or YYYY-MM-DD
/// string. Uses the calendar date prefix directly (no UTC shift surprises).
String formatCertificateFullDate(String? raw) {
  final s = (raw ?? '').trim();
  if (s.isEmpty) return '—';
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(s);
  if (m != null) {
    final y = m.group(1);
    final mo = int.tryParse(m.group(2) ?? '') ?? 0;
    final d = int.tryParse(m.group(3) ?? '') ?? 0;
    if (mo >= 1 && mo <= 12 && d >= 1) {
      return '$d ${_monthNames[mo - 1]} $y';
    }
  }
  final dt = DateTime.tryParse(s);
  if (dt != null) {
    return '${dt.day} ${_monthNames[dt.month - 1]} ${dt.year}';
  }
  return s;
}

/// Formats `DateTime` as `YYYY-MM-DD` for APIs and `D Month YYYY` for display.
String ymdOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String fullDateOf(DateTime d) => formatCertificateFullDate(ymdOf(d));

/// Normalizes a phone number for WhatsApp wa.me links (Indian 10-digit → 91...).
String normalizeWhatsAppNumber(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.length == 12 && digits.startsWith('91')) return digits;
  if (digits.length == 10) return '91$digits';
  return digits;
}

bool isValidWhatsAppInput(String raw) {
  final n = normalizeWhatsAppNumber(raw);
  return n.length >= 10 && n.length <= 15;
}

Uri buildWhatsAppCertificateUri({
  required String phone,
  required String message,
}) {
  final num = normalizeWhatsAppNumber(phone);
  final base = num.isEmpty ? 'https://wa.me/' : 'https://wa.me/$num';
  return Uri.parse('$base?text=${Uri.encodeComponent(message)}');
}

Uri buildEmailCertificateUri({
  required String email,
  required String subject,
  required String body,
}) {
  final addr = email.trim();
  return Uri.parse(
    'mailto:$addr?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
}

bool isValidEmailInput(String raw) {
  final s = raw.trim();
  return RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$').hasMatch(s);
}

String buildCertificateShareMessage({
  required String studentName,
  required String courseTitle,
  required String certificateId,
  required String fullDate,
  required String verificationUrl,
  required String statusLabel,
}) {
  return [
    'Agrovercity Gurukul Certificate',
    'Student: $studentName',
    'Course: $courseTitle',
    'Certificate ID: $certificateId',
    'Course Completed: Completed',
    'Full date: $fullDate',
    'Status: $statusLabel',
    if (verificationUrl.isNotEmpty) 'Verify online: $verificationUrl',
  ].join('\n');
}
