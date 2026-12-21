import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:agrovercity_mobile/utils/certificate_pdf.dart';
import 'package:agrovercity_mobile/utils/certificate_status.dart';

void main() {
  group('Option 2 certificate admin-verification gate (real server fields only)', () {
    test('issued-but-not-admin-tagged server verify payload is NOT admin verified', () {
      final liveVerifyShape = <String, dynamic>{
        'isValid': true,
        'certificateId': 'CERT-GS-ABC-123',
        'recipientName': 'Dev farmer',
        'courseTitle': 'Agronomy',
        'issuedAt': '2026-12-21T06:34:28Z',
        'credential': null,
        'revoked': null,
      };
      expect(isAdminVerifiedCertificate(liveVerifyShape), isFalse);
      expect(canShareCertificate(liveVerifyShape), isFalse);
      expect(certificateVerificationStatusLabel(liveVerifyShape),
          certificatePendingAdminStatusLabel);
      // Generic string status 'valid' must never be mistaken for admin Verified.
      expect(isAdminVerifiedCertificate({'status': 'valid', 'isValid': true}), isFalse);
    });

    test('explicit admin verified flag/status unlocks only while still valid', () {
      for (final flag in <Map<String, dynamic>>[
        {'adminVerified': true},
        {'verificationStatus': 'verified'},
        {'credential': {'status': 'verified'}},
        {'status': 'verified'},
      ]) {
        final m = {'isValid': true, ...flag};
        expect(isAdminVerifiedCertificate(m), isTrue, reason: '$flag');
        expect(canShareCertificate(m), isTrue);
      }
      expect(
          canShareCertificate({'isValid': true, 'adminVerified': true, 'revoked': {'reason': 'bad'}}),
          isFalse);
      expect(canShareCertificate({'isValid': false, 'adminVerified': true}), isFalse);
    });

    test('full date formatting uses full month name without UTC shift', () {
      expect(formatCertificateFullDate('2026-12-21T06:34:28.604461+00:00'), '21 December 2026');
      expect(formatCertificateFullDate('2026-12-01'), '1 December 2026');
      expect(fullDateOf(DateTime(2026, 1, 5)), '5 January 2026');
      expect(ymdOf(DateTime(2026, 12, 3)), '2026-12-03');
    });

    test('WhatsApp & mailto URIs normalize numbers and encode body safely', () {
      expect(normalizeWhatsAppNumber('+91 98765 43210'), '919876543210');
      expect(normalizeWhatsAppNumber('9876543210'), '919876543210');
      expect(isValidWhatsAppInput('9876543210'), isTrue);
      expect(isValidWhatsAppInput('123'), isFalse);

      const msg = 'Line 1 & details?\nCourse: Tomato (100%)';
      final wa = buildWhatsAppCertificateUri(phone: '9876543210', message: msg);
      expect(wa.host, 'wa.me');
      expect(wa.path, '/919876543210');
      expect(wa.queryParameters['text'], msg);

      final mail = buildEmailCertificateUri(
        email: 'student@example.com',
        subject: 'Certificate — Course & Batch',
        body: msg,
      );
      expect(mail.scheme, 'mailto');
      expect(mail.path, 'student@example.com');
      expect(mail.queryParameters['subject'], 'Certificate — Course & Batch');
      expect(mail.queryParameters['body'], msg);
      expect(isValidEmailInput('student@example.com'), isTrue);
      expect(isValidEmailInput('not-an-email'), isFalse);
    });
  });

  testWidgets('rich certificate PDF builds, passes poppler pdfinfo/pdftotext checks',
      (tester) async {
    const sha =
        '9bd60e552ba66dae3c8524c275bb1d9711779631b0709190f9b6aafeb7ad2676';
    final data = CertificateRenderData.fromMaps(
      download: {
        'certificateId': 'CERT-GS-F539-80FA8B',
        'recipientName': 'Ramesh Chandra Patil',
        'courseTitle': 'Integrated Tomato Protection & Organic Nutrient Masterclass',
        'instructorName': 'Dr. Shraddha Kathe',
        'issuedAt': '2026-12-21T06:34:28.604461+00:00',
        'institution': 'GyanSetu Digital Krishi Gurukul',
        'platform': 'Agrovercity',
        'certificateTitle': 'Certificate of Completion in Integrated Tomato Protection',
        'fingerprintSha256': sha,
        'verificationUrl': 'https://agrovercity.com/verify/cert/CERT-GS-F539-80FA8B',
      },
      verify: {'isValid': true, 'certificateId': 'CERT-GS-F539-80FA8B'},
      studentRow: {'progressPercent': 100.0, 'isCompleted': true},
      statusLabel: certificateAdminVerifiedStatusLabel,
      isAdminVerified: true,
    );

    late final List<int> bytes;
    await tester.runAsync(() async {
      bytes = await CertificatePdf.buildCertificatePdf(data);
    });

    expect(bytes.length, greaterThan(50000)); // Embedded logo streams present.
    expect(String.fromCharCodes(bytes.take(8)), startsWith('%PDF-1.4'));
    expect(String.fromCharCodes(bytes.sublist(bytes.length - 7)), contains('%%EOF'));

    final dir = Directory.systemTemp.createTempSync('cert_pdf_test_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final pdfFile = File('${dir.path}/certificate.pdf');
    pdfFile.writeAsBytesSync(bytes, flush: true);

    final outOverride = const String.fromEnvironment('CERT_PDF_OUT');
    if (outOverride.isNotEmpty) {
      File(outOverride).writeAsBytesSync(bytes, flush: true);
    }

    final info = Process.runSync('pdfinfo', [pdfFile.path]);
    expect(info.exitCode, 0, reason: '${info.stderr}');
    expect(info.stdout, contains('Pages:           1'));
    expect(info.stdout, contains('Author:          Team Agrovercity'));

    final text = Process.runSync('pdftotext', [pdfFile.path, '-']);
    expect(text.exitCode, 0, reason: '${text.stderr}');
    final out = text.stdout as String;
    for (final expected in [
      'AGROVERCITY GURUKUL',
      'Certificate of Completion',
      'Ramesh Chandra Patil',
      'Integrated Tomato Protection',
      'Dr. Shraddha Kathe',
      'Team Agrovercity',
      'Authorized Signatory',
      'Course Instructor',
      'CERT-GS-F539-80FA8B',
      'Completed (100%)',
      '21 December 2026',
      'Admin Verified',
      'GyanSetu Digital Krishi Gurukul',
      'SHA-256',
      sha,
      'agrovercity.com/verify/cert/CERT-GS-F539-80FA8B',
    ]) {
      expect(out, contains(expected), reason: 'missing text: $expected');
    }
    expect(out, isNot(contains('PENDING ADMIN VERIFICATION')));
  });
}
