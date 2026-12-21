// ==========================================================================
// GURUKUL CERTIFICATE PREVIEW — on-screen certificate artwork with company
// logo, app logo, ornate borders, gold seal, instructor signature and
// Team Agrovercity signature. Mirrors certificate_pdf.dart layout 1:1 on an
// 842 × 595 logical canvas scaled with FittedBox.
// Per Option 2: on-screen preview is viewable while Pending admin verification
// (clearly badged), while PDF download & WhatsApp/Email sharing stay locked
// until a real server-side admin Verified tag exists.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../utils/certificate_pdf.dart';
import '../farmer/farmer_page_common.dart';

class CertificatePreviewPage extends StatelessWidget {
  final CertificateRenderData data;
  final String lang;

  const CertificatePreviewPage({
    super.key,
    required this.data,
    this.lang = 'en',
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0097A7),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          trLang(lang, 'Certificate Preview', 'प्रमाणपत्र पूर्वावलोकन', 'प्रमाणपत्र पूर्वावलोकन'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 842 / 595,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: const [
                    BoxShadow(color: Color(0x22000000), blurRadius: 12, offset: Offset(0, 4)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: CertificateArtwork(data: data),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: data.isAdminVerified && data.isValid
                    ? const Color(0xFFECFDF5)
                    : (!data.isValid ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB)),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: data.isAdminVerified && data.isValid
                      ? const Color(0xFFA7F3D0)
                      : (!data.isValid ? const Color(0xFFFECACA) : const Color(0xFFFDE68A)),
                ),
              ),
              child: Text(
                !data.isValid
                    ? trLang(lang,
                        'This certificate is revoked / invalid. Sharing and PDF download are disabled.',
                        'यह प्रमाणपत्र रद्द / अमान्य है। साझा करना और PDF डाउनलोड अक्षम हैं।',
                        'हे प्रमाणपत्र रद्द / अवैध आहे. शेअर करणे आणि PDF डाउनलोड बंद आहेत.')
                    : data.isAdminVerified
                        ? trLang(lang,
                            'Admin Verified on server — PDF download, WhatsApp and Email sharing are available on the Certificates page.',
                            'सर्वर पर व्यवस्थापक द्वारा सत्यापित — PDF डाउनलोड, WhatsApp और Email साझाकरण Certificates पृष्ठ पर उपलब्ध है।',
                            'सर्वरवर प्रशासकाने सत्यापित — PDF डाउनलोड, WhatsApp आणि Email शेअरिंग Certificates पृष्ठावर उपलब्ध आहे.')
                        : trLang(lang,
                            'Pending admin verification — you can view this preview, but PDF download and WhatsApp/Email sharing unlock only after an admin Verified tag is returned by the server (admin review endpoint not yet available on backend / 65.20.92.22:5272).',
                            'व्यवस्थापक सत्यापन बाकी — आप यह पूर्वावलोकन देख सकते हैं, लेकिन PDF डाउनलोड और WhatsApp/Email साझाकरण सर्वर से admin Verified टैग मिलने के बाद ही खुलेगा (backend / 65.20.92.22:5272 पर admin सत्यापन endpoint अभी उपलब्ध नहीं है)।',
                            'प्रशासक सत्यापन बाकी — तुम्ही हे पूर्वावलोकन पाहू शकता, पण PDF डाउनलोड आणि WhatsApp/Email शेअरिंग सर्वरवरून admin Verified टॅग मिळाल्यावरच उघडेल (backend / 65.20.92.22:5272 वर admin endpoint अजून उपलब्ध नाही).'),
                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF334155), height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CertificateArtwork extends StatelessWidget {
  final CertificateRenderData data;
  const CertificateArtwork({super.key, required this.data});

  static const _cream = Color(0xFFFFFBF0);
  static const _darkGreen = Color(0xFF0D452B);
  static const _emerald = Color(0xFF0D5738);
  static const _gold = Color(0xFFCC9E38);
  static const _goldFill = Color(0xFFF2D685);
  static const _slate = Color(0xFF384757);
  static const _muted = Color(0xFF6B7885);

  @override
  Widget build(BuildContext context) {
    final borderColor = data.isAdminVerified && data.isValid
        ? _emerald
        : (!data.isValid ? const Color(0xFFB91C1C) : const Color(0xFFB45309));
    return SizedBox(
      width: 842,
      height: 595,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: _cream)),
          Positioned(
            left: 12,
            top: 12,
            right: 12,
            bottom: 12,
            child: Container(decoration: BoxDecoration(border: Border.all(color: _darkGreen, width: 3.2))),
          ),
          Positioned(
            left: 18,
            top: 18,
            right: 18,
            bottom: 18,
            child: Container(decoration: BoxDecoration(border: Border.all(color: _gold, width: 1.4))),
          ),
          Positioned(
            left: 23,
            top: 23,
            right: 23,
            bottom: 23,
            child: Container(decoration: BoxDecoration(border: Border.all(color: _darkGreen, width: 0.7))),
          ),
          _corner(23, 23),
          _corner(807, 23),
          _corner(23, 560),
          _corner(807, 560),

          // Watermark app emblem.
          Positioned(
            left: 286,
            top: 140,
            width: 270,
            height: 270,
            child: Opacity(
              opacity: 0.06,
              child: Image.asset('assets/images/app_logo_emblem.png', fit: BoxFit.contain),
            ),
          ),

          // Company logo (top-left) + app logo badge (top-right).
          Positioned(
            left: 44,
            top: 36,
            width: 224,
            height: 57.6,
            child: Image.asset(
              'assets/images/app_logo_horizontal.png',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => Text('Agrovercity',
                  style: GoogleFonts.inter(fontSize: 26, fontWeight: FontWeight.w900, color: _darkGreen)),
            ),
          ),
          Positioned(
            left: 46,
            top: 99,
            child: Text('${data.platform} · Digital Agri Operating System',
                style: GoogleFonts.inter(fontSize: 8, color: _muted)),
          ),
          Positioned(
            left: 734,
            top: 35,
            width: 64,
            height: 64,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _gold, width: 1.4),
              ),
              child: Image.asset('assets/images/app_logo_emblem.png', fit: BoxFit.contain),
            ),
          ),
          Positioned(
            left: 714,
            top: 103,
            width: 104,
            child: Text('AGROVERCITY APP',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 6.5, fontWeight: FontWeight.w800, color: _emerald, letterSpacing: 0.6)),
          ),
          Positioned(
            left: 280,
            right: 280,
            top: 36,
            child: Column(
              children: [
                Text('AGROVERCITY GURUKUL',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: _emerald, letterSpacing: 2.8)),
                const SizedBox(height: 8),
                Text(data.institution,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 9, color: _muted)),
              ],
            ),
          ),

          // Flowing center body between header and detail strip.
          Positioned(
            left: 44,
            right: 44,
            top: 102,
            height: 246,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(data.certificateTitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontFamily: 'serif', fontSize: 29, fontWeight: FontWeight.bold, color: _darkGreen, height: 1.1)),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(width: 100, height: 1.2, color: _gold),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Transform.rotate(
                        angle: 0.785,
                        child: Container(width: 7, height: 7, color: _gold),
                      ),
                    ),
                    Container(width: 100, height: 1.2, color: _gold),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('This certificate is proudly presented to',
                    style: TextStyle(fontSize: 11, color: _muted)),
                const SizedBox(height: 6),
                Text(data.recipientName,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontFamily: 'serif', fontSize: 29, fontWeight: FontWeight.bold, color: _emerald, height: 1.15)),
                const SizedBox(height: 4),
                Container(width: 300, height: 1.2, color: _gold),
                const SizedBox(height: 8),
                const Text('for successfully completing the course',
                    style: TextStyle(fontSize: 11, color: _slate)),
                const SizedBox(height: 5),
                Text(data.courseTitle,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800, color: _darkGreen, height: 1.2)),
                const SizedBox(height: 6),
                Text('Conducted by ${data.instructorName}  •  ${data.institution}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: _slate)),
                const SizedBox(height: 5),
                Text(
                  data.isAdminVerified
                      ? 'Awarded under the Agrovercity Gurukul completion programme with tamper-evident verification.'
                      : (data.isValid
                          ? 'Preview record — awaiting admin verification before official download or sharing.'
                          : 'This certificate has been revoked and is no longer valid for verification.'),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9, fontStyle: FontStyle.italic, color: _muted),
                ),
              ],
            ),
          ),

          // Detail strip box — exact match to PDF rect x=56, y=166, w=730, h=66.
          Positioned(
            left: 56,
            top: 363,
            width: 730,
            height: 66,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _gold, width: 0.9),
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: 34,
                    child: Row(
                      children: [
                        _detailCol('Certificate ID', data.certificateId.isEmpty ? '—' : data.certificateId,
                            mono: true),
                        _vSep(),
                        _detailCol('Course Completed', data.courseCompletedLabel,
                            valueColor: _emerald, bold: true),
                        _vSep(),
                        _detailCol('Full Date (Issued)', data.fullDate, bold: true),
                        _vSep(),
                        _detailCol('Verification Status', data.statusLabel,
                            valueColor: borderColor, bold: true),
                      ],
                    ),
                  ),
                  Container(height: 0.7, color: const Color(0xFFE6DBBF)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          const Text('SHA-256',
                              style: TextStyle(fontSize: 7, fontWeight: FontWeight.w800, color: _emerald)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              data.fingerprintSha256.isEmpty ? '—' : data.fingerprintSha256,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontFamily: 'monospace', fontSize: 7.5, color: _slate),
                            ),
                          ),
                          const Text('Tamper-evident verification fingerprint',
                              style: TextStyle(fontSize: 7, color: _muted)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Left signature — Instructor.
          Positioned(
            left: 76,
            top: 455,
            width: 240,
            child: _SignatureBlock(
              signatureText: data.instructorName,
              signatureFontSize: 16,
              title: data.instructorName,
              role: 'Course Instructor',
              org: data.institution,
            ),
          ),

          // Right signature — Team Agrovercity.
          const Positioned(
            left: 526,
            top: 455,
            width: 240,
            child: _SignatureBlock(
              signatureText: 'Team Agrovercity',
              signatureFontSize: 18,
              title: 'Team Agrovercity',
              role: 'Authorized Signatory',
              org: 'Agrovercity · Digital Agri Operating System',
            ),
          ),

          // Gold seal medallion with ribbons + app logo emblem.
          Positioned(
            left: 387,
            top: 450,
            width: 68,
            height: 80,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _SealRibbonPainter()),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 1),
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _goldFill,
                    border: Border.all(color: _gold, width: 2),
                  ),
                  child: Container(
                    margin: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: _darkGreen, width: 1.4),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Image.asset('assets/images/app_logo_emblem.png', fit: BoxFit.contain),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Status ribbon banner on top for pending / revoked previews.
          if (!data.isAdminVerified || !data.isValid)
            Positioned(
              left: 291,
              top: 15,
              width: 260,
              height: 17,
              child: Container(
                decoration: BoxDecoration(
                  color: data.isValid ? const Color(0xFFB8680A) : const Color(0xFFB91C1C),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(data.statusLabel.toUpperCase(),
                    style: GoogleFonts.inter(
                        fontSize: 8, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.8)),
              ),
            ),

          // Footer.
          Positioned(
            left: 44,
            right: 44,
            top: 537,
            child: Text(
              'Verify online: ${data.verificationUrl.isNotEmpty ? data.verificationUrl : 'certificate id ${data.certificateId}'}',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8, color: _emerald),
            ),
          ),
          Positioned(
            left: 44,
            right: 44,
            top: 551,
            child: Text(
              'A course completion record — not a professional or government accreditation.  |  ${data.platform} Gurukul',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 7.5, fontStyle: FontStyle.italic, color: _muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _corner(double left, double top) {
    return Positioned(
      left: left - 6,
      top: top - 6,
      width: 12,
      height: 12,
      child: Center(
        child: Transform.rotate(
          angle: 0.785,
          child: Container(
            width: 8,
            height: 8,
            color: _gold,
            child: Center(child: Container(width: 3, height: 3, color: _darkGreen)),
          ),
        ),
      ),
    );
  }

  Widget _vSep() => Container(width: 0.6, height: 24, color: const Color(0xFFE2E8F0));

  Widget _detailCol(String label, String value, {bool mono = false, bool bold = false, Color valueColor = _slate}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(fontSize: 7.5, color: _muted), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(
              value,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: mono ? 'monospace' : null,
                fontSize: mono ? 9 : 9.5,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: valueColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignatureBlock extends StatelessWidget {
  final String signatureText;
  final double signatureFontSize;
  final String title;
  final String role;
  final String org;

  const _SignatureBlock({
    required this.signatureText,
    required this.signatureFontSize,
    required this.title,
    required this.role,
    required this.org,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 23,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                bottom: 2,
                left: 26,
                right: 26,
                child: Container(height: 1.1, color: const Color(0x881C2B73)),
              ),
              Text(
                signatureText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontStyle: FontStyle.italic,
                  fontSize: signatureFontSize,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1C2B73),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        Container(height: 0.9, color: const Color(0xFF384757)),
        const SizedBox(height: 4),
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
        const SizedBox(height: 2),
        Text(role, style: const TextStyle(fontSize: 8.5, color: Color(0xFF64748B))),
        const SizedBox(height: 2),
        Text(org, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 7.5, color: Color(0xFF64748B))),
      ],
    );
  }
}

class _SealRibbonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final green = Paint()..color = const Color(0xFF0D5738);
    final gold = Paint()..color = const Color(0xFFCC9E38);
    final pLeft = Path()
      ..moveTo(cx - 14, 56)
      ..lineTo(cx - 3, 56)
      ..lineTo(cx - 10, 80)
      ..lineTo(cx - 22, 74)
      ..close();
    final pRight = Path()
      ..moveTo(cx + 3, 56)
      ..lineTo(cx + 14, 56)
      ..lineTo(cx + 22, 74)
      ..lineTo(cx + 10, 80)
      ..close();
    canvas.drawPath(pLeft, green);
    canvas.drawPath(pRight, gold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
