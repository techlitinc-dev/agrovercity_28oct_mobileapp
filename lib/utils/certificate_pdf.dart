/// Rich branded Agrovercity Gurukul Certificate PDF generator (pure Dart —
/// no third-party PDF dependency). Landscape A4 (842 × 595 pt).
///
/// Embeds the bundled PNG logos with real alpha transparency via PDF SMask
/// image XObjects (decoded with Flutter's `dart:ui` codecs, uncompressed RGB +
/// DeviceGray alpha streams so no external codec is needed):
///   - Company logo: `assets/images/app_logo_horizontal.png` (wordmark + tagline)
///   - App logo:     `assets/images/app_logo_emblem.png` (header badge, seal
///                   medallion, and faint center watermark)
/// Plus ornate multi-border frame, corner ornaments, gold seal + ribbon tails,
/// instructor signature block, Team Agrovercity signature block, detail strip
/// (Certificate ID / Course Completed / Full Date / Verification Status),
/// public verification URL, disclaimer, SHA-256 tamper fingerprint and PDF
/// Title/Author metadata.
///
/// Called only when the certificate is admin-verified on the server (Option 2
/// gate enforced by the page; preview on screen is available while pending).
library;

import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import 'certificate_status.dart';

enum _Align { left, center, right }

class CertificateRenderData {
  final String certificateTitle;
  final String recipientName;
  final String courseTitle;
  final String instructorName;
  final String institution;
  final String platform;
  final String certificateId;
  final String issuedAt;
  final String fullDate;
  final String courseCompletedLabel;
  final String verificationUrl;
  final String fingerprintSha256;
  final String statusLabel;
  final bool isAdminVerified;
  final bool isValid;

  const CertificateRenderData({
    required this.certificateTitle,
    required this.recipientName,
    required this.courseTitle,
    required this.instructorName,
    required this.institution,
    required this.platform,
    required this.certificateId,
    required this.issuedAt,
    required this.fullDate,
    required this.courseCompletedLabel,
    required this.verificationUrl,
    required this.fingerprintSha256,
    required this.statusLabel,
    required this.isAdminVerified,
    required this.isValid,
  });

  factory CertificateRenderData.fromMaps({
    Map<String, dynamic> download = const {},
    Map<String, dynamic> verify = const {},
    Map<String, dynamic> courseCert = const {},
    Map<String, dynamic> studentRow = const {},
    required String statusLabel,
    required bool isAdminVerified,
  }) {
    String firstOf(List<String?> vals, String fallback) {
      for (final v in vals) {
        if (v != null && v.trim().isNotEmpty) return v.trim();
      }
      return fallback;
    }

    final certId = firstOf([
      download['certificateId']?.toString(),
      verify['certificateId']?.toString(),
      courseCert['certificateId']?.toString(),
      studentRow['certificateId']?.toString(),
    ], '');
    final courseTitle = firstOf([
      download['courseTitle']?.toString(),
      verify['courseTitle']?.toString(),
      courseCert['courseTitle']?.toString(),
      studentRow['courseTitle']?.toString(),
    ], 'Course');
    var rawTitle = firstOf([
      download['certificateTitle']?.toString(),
      courseCert['certificateTitle']?.toString(),
    ], 'Certificate of Completion');
    // Server titles often read "Certificate of Completion in <course>" — the
    // course name has its own large block below, so keep a clean main title.
    if (rawTitle.toLowerCase().startsWith('certificate of completion in ')) {
      rawTitle = 'Certificate of Completion';
    }
    final issuedAt = firstOf([
      download['issuedAt']?.toString(),
      verify['issuedAt']?.toString(),
      courseCert['issuedAt']?.toString(),
    ], '');
    var progress = num.tryParse('${studentRow['progressPercent'] ?? ''}')?.toDouble();
    final completed = studentRow['isCompleted'] == true ||
        (progress != null && progress >= 100) ||
        studentRow['learningStatus']?.toString().toLowerCase() == 'completed';
    final completedLabel = completed
        ? 'Completed (${(progress ?? 100).round()}%)'
        : progress != null
            ? '${progress.round()}% complete'
            : 'Completed';
    var verifyUrl = firstOf([
      download['verificationUrl']?.toString(),
      courseCert['verificationUrl']?.toString(),
    ], '');
    if (verifyUrl.isEmpty && download['qrPayload'] != null) {
      try {
        final q = jsonDecode(download['qrPayload'].toString());
        if (q is Map && q['v'] != null) verifyUrl = q['v'].toString();
      } catch (_) {}
    }
    final revoked = verify['revoked'] != null || verify['isValid'] == false;
    return CertificateRenderData(
      certificateTitle: rawTitle,
      recipientName: firstOf([
        download['recipientName']?.toString(),
        verify['recipientName']?.toString(),
        courseCert['studentName']?.toString(),
        studentRow['studentName']?.toString(),
      ], 'Student'),
      courseTitle: courseTitle,
      instructorName: firstOf([
        download['instructorName']?.toString(),
        courseCert['instructorName']?.toString(),
        studentRow['instructorName']?.toString(),
      ], 'Agrovercity Gurukul Faculty'),
      institution: firstOf([
        download['institution']?.toString(),
        courseCert['institution']?.toString(),
      ], 'GyanSetu Digital Krishi Gurukul'),
      platform: firstOf([download['platform']?.toString()], 'Agrovercity'),
      certificateId: certId,
      issuedAt: issuedAt,
      fullDate: formatCertificateFullDate(issuedAt),
      courseCompletedLabel: completedLabel,
      verificationUrl: verifyUrl,
      fingerprintSha256: firstOf([download['fingerprintSha256']?.toString()], ''),
      statusLabel: revoked ? certificateRevokedStatusLabel : statusLabel,
      isAdminVerified: isAdminVerified && !revoked,
      isValid: !revoked,
    );
  }
}

class _PdfImage {
  final String name;
  final int objNum;
  const _PdfImage(this.name, this.objNum);
}

class _PdfColor {
  final double r, g, b;
  const _PdfColor(this.r, this.g, this.b);
  String get fillRgb => '${r.toStringAsFixed(3)} ${g.toStringAsFixed(3)} ${b.toStringAsFixed(3)} rg';
  String get strokeRgb => '${r.toStringAsFixed(3)} ${g.toStringAsFixed(3)} ${b.toStringAsFixed(3)} RG';
}

const _emerald = _PdfColor(0.05, 0.34, 0.22);
const _darkGreen = _PdfColor(0.05, 0.27, 0.17);
const _gold = _PdfColor(0.80, 0.62, 0.22);
const _goldFill = _PdfColor(0.95, 0.84, 0.52);
const _ink = _PdfColor(0.11, 0.17, 0.45);
const _slate = _PdfColor(0.22, 0.28, 0.36);
const _muted = _PdfColor(0.42, 0.47, 0.53);
const _cream = _PdfColor(1.0, 0.985, 0.94);
const _white = _PdfColor(1, 1, 1);
const _amber = _PdfColor(0.72, 0.42, 0.04);
const _red = _PdfColor(0.75, 0.15, 0.15);

class CertificatePdf {
  static const double _w = 842.0;
  static const double _h = 595.0;

  final List<String> _ops = [];
  final Map<int, List<int>> _objects = {};
  int _nextObj = 1;
  int? _pagesObj;
  int? _pageObj;
  final List<_PdfImage> _images = [];

  static const _fHelvetica = <int>[
    278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278,
    556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556,
    1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778,
    667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556,
    333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556,
    556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584,
  ];

  static const _fHelveticaBold = <int>[
    278, 333, 474, 556, 556, 889, 722, 238, 333, 333, 389, 584, 278, 333, 278, 278,
    556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 333, 333, 584, 584, 584, 611,
    975, 722, 722, 722, 722, 667, 611, 778, 722, 278, 556, 722, 611, 833, 722, 778,
    667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 333, 278, 333, 584, 556,
    333, 556, 611, 556, 611, 556, 333, 611, 611, 278, 278, 556, 278, 889, 611, 611,
    611, 611, 389, 556, 333, 611, 556, 778, 556, 556, 500, 389, 280, 389, 584,
  ];

  static const _fTimesBold = <int>[
    250, 333, 555, 500, 500, 1000, 833, 278, 333, 333, 500, 570, 250, 333, 250, 278,
    500, 500, 500, 500, 500, 500, 500, 500, 500, 500, 333, 333, 540, 540, 540, 500,
    930, 722, 667, 722, 722, 667, 611, 778, 778, 389, 500, 778, 667, 944, 722, 778,
    611, 778, 722, 556, 667, 722, 722, 1000, 722, 722, 667, 333, 278, 333, 581, 500,
    333, 500, 556, 444, 556, 444, 333, 500, 556, 278, 333, 556, 278, 833, 556, 500,
    556, 556, 444, 389, 333, 556, 500, 722, 500, 500, 444, 394, 220, 394, 520,
  ];

  int _alloc() => _nextObj++;

  void _setObj(int num, List<int> bytes) => _objects[num] = bytes;

  static int _winAnsiCode(int rune) {
    if (rune >= 32 && rune <= 126) return rune;
    if (rune >= 160 && rune <= 255) return rune;
    switch (rune) {
      case 0x20AC:
        return 128;
      case 0x201A:
        return 130;
      case 0x0192:
        return 131;
      case 0x201E:
        return 132;
      case 0x2026:
        return 133;
      case 0x2020:
        return 134;
      case 0x2021:
        return 135;
      case 0x02C6:
        return 136;
      case 0x2030:
        return 137;
      case 0x0160:
        return 138;
      case 0x2039:
        return 139;
      case 0x0152:
        return 140;
      case 0x017D:
        return 142;
      case 0x2018:
        return 145;
      case 0x2019:
        return 146;
      case 0x201C:
        return 147;
      case 0x201D:
        return 148;
      case 0x2022:
        return 149;
      case 0x2013:
        return 150;
      case 0x2014:
        return 151;
      case 0x02DC:
        return 152;
      case 0x2122:
        return 153;
      case 0x0161:
        return 154;
      case 0x203A:
        return 155;
      case 0x0153:
        return 156;
      case 0x017E:
        return 158;
      case 0x0178:
        return 159;
      default:
        return -1;
    }
  }

  String _pdfString(String input) {
    final clean = input.replaceAll('₹', 'Rs.');
    final buf = StringBuffer();
    for (final rune in clean.runes) {
      final code = _winAnsiCode(rune);
      if (code == 40 || code == 41 || code == 92) {
        buf.write('\\${String.fromCharCode(code)}');
      } else if (code >= 32 && code <= 126) {
        buf.writeCharCode(code);
      } else if (code >= 128) {
        buf.write('\\${code.toRadixString(8).padLeft(3, '0')}');
      } else {
        buf.write('?');
      }
    }
    return buf.toString();
  }

  double _charWidth(String font, int winCode) {
    if (font == 'F6') return 600;
    final idx = winCode - 32;
    if (idx < 0 || idx >= 95) return 560;
    if (font == 'F2') return _fHelveticaBold[idx].toDouble();
    if (font == 'F4' || font == 'F7') return _fTimesBold[idx].toDouble();
    return _fHelvetica[idx].toDouble();
  }

  double _textWidth(String font, String text, double size, [double charSpace = 0]) {
    final clean = text.replaceAll('₹', 'Rs.');
    var sum = 0.0;
    var count = 0;
    for (final rune in clean.runes) {
      final c = _winAnsiCode(rune);
      sum += _charWidth(font, c < 0 ? 63 : c) * size / 1000.0;
      count++;
    }
    if (count > 1 && charSpace != 0) sum += charSpace * (count - 1);
    return sum;
  }

  double _fitFontSize(String font, String text, double preferred, double maxWidth,
      {double minSize = 6.5, double charSpace = 0}) {
    var s = preferred;
    while (s > minSize && _textWidth(font, text, s, charSpace) > maxWidth) {
      s -= 0.5;
    }
    return s;
  }

  List<String> _wrapLines(String font, String text, double size, double maxWidth, int maxLines) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return [''];
    final lines = <String>[];
    var current = '';
    var i = 0;
    while (i < words.length) {
      final candidate = current.isEmpty ? words[i] : '$current ${words[i]}';
      if (_textWidth(font, candidate, size) <= maxWidth || current.isEmpty) {
        current = candidate;
        i++;
      } else {
        lines.add(current);
        current = '';
        if (lines.length >= maxLines - 1) break;
      }
    }
    if (i < words.length && lines.length >= maxLines - 1) {
      var last = current.isEmpty ? '' : current;
      var rest = words.sublist(i).join(' ');
      if (last.isNotEmpty) rest = '$last $rest';
      while (rest.isNotEmpty && _textWidth(font, '$rest…', size) > maxWidth && rest.length > 3) {
        rest = rest.substring(0, rest.length - 1);
      }
      lines.add('$rest…'.replaceAll('…', '...'));
      return lines.take(maxLines).toList();
    }
    if (current.isNotEmpty) lines.add(current);
    return lines.take(maxLines).toList();
  }

  void _text(String font, double size, double x, double y, String text,
      {_PdfColor color = _slate, _Align align = _Align.left, double charSpace = 0}) {
    final w = _textWidth(font, text, size, charSpace);
    var tx = x;
    if (align == _Align.center) tx = x - w / 2;
    if (align == _Align.right) tx = x - w;
    _ops.add('BT /$font ${size.toStringAsFixed(2)} Tf ${color.fillRgb} ${charSpace.toStringAsFixed(2)} Tc ${tx.toStringAsFixed(2)} ${y.toStringAsFixed(2)} Td (${_pdfString(text)}) Tj ET');
  }

  void _rect(double x, double y, double w, double h,
      {_PdfColor? fill, _PdfColor? stroke, double lw = 1}) {
    if (fill != null) _ops.add(fill.fillRgb);
    if (stroke != null) {
      _ops.add('${stroke.strokeRgb} $lw w');
    }
    final op = fill != null && stroke != null ? 'B' : fill != null ? 'f' : 'S';
    _ops.add('${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re $op');
  }

  void _roundedRect(double x, double y, double w, double h, double r,
      {_PdfColor? fill, _PdfColor? stroke, double lw = 1}) {
    const k = 0.55228475;
    final rr = r.clamp(0, w / 2 < h / 2 ? w / 2 : h / 2).toDouble();
    final p = <String>[];
    void num2(double a, double b, String cmd) =>
        p.add('${a.toStringAsFixed(2)} ${b.toStringAsFixed(2)} $cmd');
    num2(x + rr, y, 'm');
    num2(x + w - rr, y, 'l');
    p.add('${(x + w - rr + k * rr).toStringAsFixed(2)} ${y.toStringAsFixed(2)} ${(x + w).toStringAsFixed(2)} ${(y + rr - k * rr).toStringAsFixed(2)} ${(x + w).toStringAsFixed(2)} ${(y + rr).toStringAsFixed(2)} c');
    num2(x + w, y + h - rr, 'l');
    p.add('${(x + w).toStringAsFixed(2)} ${(y + h - rr + k * rr).toStringAsFixed(2)} ${(x + w - rr + k * rr).toStringAsFixed(2)} ${(y + h).toStringAsFixed(2)} ${(x + w - rr).toStringAsFixed(2)} ${(y + h).toStringAsFixed(2)} c');
    num2(x + rr, y + h, 'l');
    p.add('${(x + rr - k * rr).toStringAsFixed(2)} ${(y + h).toStringAsFixed(2)} ${x.toStringAsFixed(2)} ${(y + h - rr + k * rr).toStringAsFixed(2)} ${x.toStringAsFixed(2)} ${(y + h - rr).toStringAsFixed(2)} c');
    num2(x, y + rr, 'l');
    p.add('${x.toStringAsFixed(2)} ${(y + rr - k * rr).toStringAsFixed(2)} ${(x + rr - k * rr).toStringAsFixed(2)} ${y.toStringAsFixed(2)} ${(x + rr).toStringAsFixed(2)} ${y.toStringAsFixed(2)} c');
    p.add('h');
    if (fill != null) _ops.add(fill.fillRgb);
    if (stroke != null) _ops.add('${stroke.strokeRgb} $lw w');
    _ops.add('${p.join(' ')} ${fill != null && stroke != null ? 'B' : fill != null ? 'f' : 'S'}');
  }

  void _circle(double cx, double cy, double r, {_PdfColor? fill, _PdfColor? stroke, double lw = 1}) {
    const k = 0.55228475;
    final d = r * k;
    final p = <String>[
      '${(cx + r).toStringAsFixed(2)} ${cy.toStringAsFixed(2)} m',
      '${(cx + r).toStringAsFixed(2)} ${(cy + d).toStringAsFixed(2)} ${(cx + d).toStringAsFixed(2)} ${(cy + r).toStringAsFixed(2)} ${cx.toStringAsFixed(2)} ${(cy + r).toStringAsFixed(2)} c',
      '${(cx - d).toStringAsFixed(2)} ${(cy + r).toStringAsFixed(2)} ${(cx - r).toStringAsFixed(2)} ${(cy + d).toStringAsFixed(2)} ${(cx - r).toStringAsFixed(2)} ${cy.toStringAsFixed(2)} c',
      '${(cx - r).toStringAsFixed(2)} ${(cy - d).toStringAsFixed(2)} ${(cx - d).toStringAsFixed(2)} ${(cy - r).toStringAsFixed(2)} ${cx.toStringAsFixed(2)} ${(cy - r).toStringAsFixed(2)} c',
      '${(cx + d).toStringAsFixed(2)} ${(cy - r).toStringAsFixed(2)} ${(cx + r).toStringAsFixed(2)} ${(cy - d).toStringAsFixed(2)} ${(cx + r).toStringAsFixed(2)} ${cy.toStringAsFixed(2)} c',
      'h',
    ];
    if (fill != null) _ops.add(fill.fillRgb);
    if (stroke != null) _ops.add('${stroke.strokeRgb} $lw w');
    _ops.add('${p.join(' ')} ${fill != null && stroke != null ? 'B' : fill != null ? 'f' : 'S'}');
  }

  void _line(double x1, double y1, double x2, double y2, _PdfColor color, double lw) {
    _ops.add('${color.strokeRgb} $lw w ${x1.toStringAsFixed(2)} ${y1.toStringAsFixed(2)} m ${x2.toStringAsFixed(2)} ${y2.toStringAsFixed(2)} l S');
  }

  void _poly(List<List<double>> pts, _PdfColor color) {
    final b = StringBuffer('${color.fillRgb} ${pts[0][0].toStringAsFixed(2)} ${pts[0][1].toStringAsFixed(2)} m ');
    for (var i = 1; i < pts.length; i++) {
      b.write('${pts[i][0].toStringAsFixed(2)} ${pts[i][1].toStringAsFixed(2)} l ');
    }
    b.write('h f');
    _ops.add(b.toString());
  }

  void _diamond(double cx, double cy, double r, _PdfColor color) {
    _poly([
      [cx, cy + r],
      [cx + r, cy],
      [cx, cy - r],
      [cx - r, cy],
    ], color);
  }

  void _drawImage(_PdfImage img, double x, double y, double w, double h) {
    _ops.add('q ${w.toStringAsFixed(2)} 0 0 ${h.toStringAsFixed(2)} ${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} cm /${img.name} Do Q');
  }

  Future<_PdfImage> _loadImage(String path, int targetWidth,
      {String prefix = 'Im', double alphaScale = 1.0}) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetWidth: targetWidth,
    );
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final rgbaData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final w = img.width;
    final h = img.height;
    img.dispose();
    codec.dispose();
    if (rgbaData == null) throw StateError('Could not decode image $path');
    final rgba = rgbaData.buffer.asUint8List();
    final rgb = Uint8List(w * h * 3);
    final alpha = Uint8List(w * h);
    final pixels = w * h;
    for (var i = 0, k = 0; i < pixels; i++, k += 4) {
      final a = rgba[k + 3];
      final af = a / 255.0;
      final inv = 1.0 - af;
      rgb[i * 3] = (rgba[k] * af + 255 * inv).round();
      rgb[i * 3 + 1] = (rgba[k + 1] * af + 255 * inv).round();
      rgb[i * 3 + 2] = (rgba[k + 2] * af + 255 * inv).round();
      alpha[i] = (a * alphaScale).round().clamp(0, 255);
    }

    final smaskObj = _alloc();
    _setObj(smaskObj, _streamBytes({
      '/Type': '/XObject',
      '/Subtype': '/Image',
      '/Width': '$w',
      '/Height': '$h',
      '/ColorSpace': '/DeviceGray',
      '/BitsPerComponent': '8',
    }, alpha));

    final imgObj = _alloc();
    _setObj(imgObj, _streamBytes({
      '/Type': '/XObject',
      '/Subtype': '/Image',
      '/Width': '$w',
      '/Height': '$h',
      '/ColorSpace': '/DeviceRGB',
      '/BitsPerComponent': '8',
      '/SMask': '$smaskObj 0 R',
    }, rgb));

    final wrapped = _PdfImage('${prefix}_$imgObj', imgObj);
    _images.add(wrapped);
    return wrapped;
  }

  static List<int> _streamBytes(Map<String, String> dict, List<int> data) {
    final header = StringBuffer('<< ');
    dict.forEach((k, v) => header.write('$k $v '));
    header.write('/Length ${data.length} >>\nstream\n');
    final headBytes = latin1.encode(header.toString());
    final tailBytes = latin1.encode('\nendstream');
    final out = BytesBuilder();
    out.add(headBytes);
    out.add(data);
    out.add(tailBytes);
    return out.toBytes();
  }

  void _signatureFlourish(double cx, double baseY, double span) {
    _ops.add(
      '${_ink.strokeRgb} 0.85 w 1 J 1 j '
      '${(cx - span * 0.44).toStringAsFixed(1)} ${(baseY - 3).toStringAsFixed(1)} m '
      '${(cx - span * 0.2).toStringAsFixed(1)} ${(baseY - 8).toStringAsFixed(1)} '
      '${(cx + span * 0.15).toStringAsFixed(1)} ${(baseY - 8).toStringAsFixed(1)} '
      '${(cx + span * 0.38).toStringAsFixed(1)} ${(baseY - 2.5).toStringAsFixed(1)} c '
      '${(cx + span * 0.46).toStringAsFixed(1)} ${(baseY + 1).toStringAsFixed(1)} '
      '${(cx + span * 0.36).toStringAsFixed(1)} ${(baseY + 4).toStringAsFixed(1)} '
      '${(cx + span * 0.28).toStringAsFixed(1)} ${(baseY + 1.5).toStringAsFixed(1)} c S',
    );
  }

  void _cornerOrnament(double x, double y) {
    _diamond(x, y, 6, _gold);
    _diamond(x, y, 3.2, _darkGreen);
    _circle(x, y, 1.1, fill: _goldFill);
  }

  Future<Uint8List> build(CertificateRenderData d) async {
    _ops.clear();
    _objects.clear();
    _images.clear();
    _nextObj = 1;

    // Reserve Pages and Page objects up front so they can cross-reference.
    _pagesObj = _alloc();
    _pageObj = _alloc();

    // Base-14 fonts with WinAnsi encoding (bullets, dashes, trademark, etc.).
    final fonts = <String, int>{};
    const fontDefs = <String, String>{
      'F1': 'Helvetica',
      'F2': 'Helvetica-Bold',
      'F3': 'Helvetica-Oblique',
      'F4': 'Times-Bold',
      'F5': 'Times-Italic',
      'F6': 'Courier',
      'F7': 'Times-BoldItalic',
    };
    fontDefs.forEach((key, base) {
      final obj = _alloc();
      _setObj(obj, latin1.encode(
          '<< /Type /Font /Subtype /Type1 /BaseFont /$base /Encoding /WinAnsiEncoding >>'));
      fonts[key] = obj;
    });

    // Logos (decoded once, reused across placements).
    final brandLogo = await _loadImage('assets/images/app_logo_horizontal.png', 700, prefix: 'Brand');
    final appEmblem = await _loadImage('assets/images/app_logo_emblem.png', 256, prefix: 'App');
    final watermark = await _loadImage('assets/images/app_logo_emblem.png', 300,
        prefix: 'Wm', alphaScale: 0.055);

    // Background + ornate triple border + corner ornaments.
    _rect(0, 0, _w, _h, fill: _cream);
    _rect(12, 12, _w - 24, _h - 24, stroke: _darkGreen, lw: 3.2);
    _rect(18, 18, _w - 36, _h - 36, stroke: _gold, lw: 1.4);
    _rect(23, 23, _w - 46, _h - 46, stroke: _darkGreen, lw: 0.6);
    _cornerOrnament(23, _h - 23);
    _cornerOrnament(_w - 23, _h - 23);
    _cornerOrnament(23, 23);
    _cornerOrnament(_w - 23, 23);

    // Subtle emblem watermark in the center background.
    _drawImage(watermark, 286, 185, 270, 270);

    // Top-left company logo, top-right app logo badge, center brand header.
    _drawImage(brandLogo, 44, 502, 224, 224 * 180.0 / 700.0);
    _text('F1', 8, 46, 490, '${d.platform} · Digital Agri Operating System',
        color: _muted, charSpace: 0.2);

    _roundedRect(734, 496, 64, 64, 12, fill: _white, stroke: _gold, lw: 1.2);
    _drawImage(appEmblem, 740, 502, 52, 52);
    _text('F2', 6.5, 766, 486, 'AGROVERCITY APP', color: _emerald, align: _Align.center, charSpace: 0.6);

    _text('F2', 13, 421, 542, 'AGROVERCITY GURUKUL', color: _emerald, align: _Align.center, charSpace: 3.0);
    _text('F1', 9, 421, 524, d.institution, color: _muted, align: _Align.center);

    // Title block.
    final titleSize = _fitFontSize('F4', d.certificateTitle, 30, 560, minSize: 20);
    _text('F4', titleSize, 421, 480, d.certificateTitle, color: _darkGreen, align: _Align.center);

    _line(310, 464, 409, 464, _gold, 1.1);
    _line(433, 464, 532, 464, _gold, 1.1);
    _diamond(421, 464, 5.5, _gold);
    _circle(415, 464, 1.4, fill: _emerald);
    _circle(427, 464, 1.4, fill: _emerald);

    _text('F1', 11, 421, 444, 'This certificate is proudly presented to', color: _muted, align: _Align.center);

    final nameSize = _fitFontSize('F4', d.recipientName, 31, 580, minSize: 18);
    _text('F4', nameSize, 421, 408, d.recipientName, color: _emerald, align: _Align.center);
    final nameHalf = (_textWidth('F4', d.recipientName, nameSize) / 2 + 28).clamp(70, 260).toDouble();
    _line(421 - nameHalf, 398, 421 + nameHalf, 398, _gold, 1.2);

    _text('F1', 11.5, 421, 379, 'for successfully completing the course', color: _slate, align: _Align.center);

    final courseLines = _wrapLines('F2', d.courseTitle, 19, 650, 2);
    double afterCourseY;
    if (courseLines.length == 1) {
      _text('F2', 19, 421, 353, courseLines[0], color: _darkGreen, align: _Align.center);
      afterCourseY = 353;
    } else {
      _text('F2', 19, 421, 355, courseLines[0], color: _darkGreen, align: _Align.center);
      _text('F2', 19, 421, 333, courseLines[1], color: _darkGreen, align: _Align.center);
      afterCourseY = 333;
    }

    final instructorLine = 'Conducted by ${d.instructorName}  •  ${d.institution}';
    final instSize = _fitFontSize('F1', instructorLine, 10.5, 660, minSize: 8);
    _text('F1', instSize, 421, afterCourseY - 26, instructorLine, color: _slate, align: _Align.center);

    final programmeNote = d.isAdminVerified
        ? 'Awarded under the Agrovercity Gurukul completion programme with tamper-evident verification.'
        : d.isValid
            ? 'Preview record — awaiting admin verification before official download or sharing.'
            : 'This certificate has been revoked and is no longer valid for verification.';
    _text('F5', 9, 421, afterCourseY - 44, programmeNote, color: _muted, align: _Align.center);

    // Detail strip box (4 aligned columns + SHA-256 fingerprint sub-row).
    _roundedRect(56, 166, 730, 66, 10, fill: _white, stroke: _gold, lw: 0.9);
    _line(64, 194, 778, 194, const _PdfColor(0.90, 0.86, 0.76), 0.7);
    for (var k = 1; k <= 3; k++) {
      final sx = 56 + (730 / 4) * k;
      _line(sx, 199, sx, 227, const _PdfColor(0.88, 0.88, 0.88), 0.6);
    }
    final colLabels = ['Certificate ID', 'Course Completed', 'Full Date (Issued)', 'Verification Status'];
    final colVals = [d.certificateId, d.courseCompletedLabel, d.fullDate, d.statusLabel];
    for (var k = 0; k < 4; k++) {
      final cx = 56 + (730 / 4) * (k + 0.5);
      _text('F1', 7.5, cx, 220, colLabels[k], color: _muted, align: _Align.center);
      final font = k == 0 ? 'F6' : 'F2';
      final val = colVals[k].isEmpty ? '—' : colVals[k];
      final sz = _fitFontSize(font, val, k == 2 ? 9 : 9.5, 166, minSize: 6.5);
      final col = k == 3 ? (d.isAdminVerified ? _emerald : (!d.isValid ? _red : _amber)) : _slate;
      _text(font, sz, cx, 202, val, color: col, align: _Align.center);
    }
    _text('F2', 6.5, 72, 176, 'SHA-256', color: _emerald);
    final fp = d.fingerprintSha256.isEmpty ? '—' : d.fingerprintSha256;
    _text('F6', _fitFontSize('F6', fp, 7, 430, minSize: 5), 116, 176, fp, color: _slate);
    _text('F1', 6.5, 770, 176, 'Tamper-evident verification fingerprint',
        color: _muted, align: _Align.right);

    // Left signature block — Course Instructor.
    const cxL = 196.0;
    final signName = _fitFontSize('F3', d.instructorName, 17, 200, minSize: 11);
    _text('F3', signName, cxL, 116, d.instructorName, color: _ink, align: _Align.center);
    _signatureFlourish(cxL, 114, 170);
    _line(86, 99, 306, 99, _slate, 0.8);
    _text('F2', 10, cxL, 86, d.instructorName,
        color: _slate, align: _Align.center);
    _text('F1', 8.5, cxL, 74, 'Course Instructor', color: _muted, align: _Align.center);
    _text('F1', 7.5, cxL, 63, d.institution, color: _muted, align: _Align.center);

    // Right signature block — Team Agrovercity.
    const cxR = 646.0;
    _text('F3', 18, cxR, 116, 'Team Agrovercity', color: _ink, align: _Align.center);
    _signatureFlourish(cxR, 114, 170);
    _line(536, 99, 756, 99, _slate, 0.8);
    _text('F2', 10, cxR, 86, 'Team Agrovercity', color: _slate, align: _Align.center);
    _text('F1', 8.5, cxR, 74, 'Authorized Signatory', color: _muted, align: _Align.center);
    _text('F1', 7.5, cxR, 63, '${d.platform} · Digital Agri Operating System',
        color: _muted, align: _Align.center);

    // Gold seal medallion with ribbon tails and app emblem center.
    _poly([
      [406, 90],
      [416, 88],
      [408, 58],
      [399, 64],
    ], _emerald);
    _poly([
      [426, 88],
      [436, 90],
      [443, 64],
      [434, 58],
    ], _gold);
    _circle(421, 111, 33, fill: _goldFill, stroke: _gold, lw: 1.2);
    _circle(421, 111, 29, fill: _white, stroke: _darkGreen, lw: 1.4);
    _drawImage(appEmblem, 404, 94, 34, 34);

    // Pending / Revoked banner ribbon on non-verified previews (honest stamp).
    if (!d.isAdminVerified || !d.isValid) {
      final bannerColor = d.isValid ? _amber : _red;
      _roundedRect(291, 562, 260, 17, 8.5, fill: bannerColor);
      _text('F2', 8, 421, 567, d.statusLabel.toUpperCase(),
          color: _white, align: _Align.center, charSpace: 0.8);
    }

    // Footer: public verification URL + disclaimer.
    final vUrl = d.verificationUrl.isNotEmpty
        ? d.verificationUrl
        : 'Verify via public certificate endpoint (${d.certificateId})';
    final vLine = 'Verify online: $vUrl';
    _text('F1', _fitFontSize('F1', vLine, 8, 720, minSize: 6), 421, 46, vLine,
        color: _emerald, align: _Align.center);
    _text('F5', 7.5, 421, 33,
        'A course completion record — not a professional or government accreditation.  |  ${d.platform} Gurukul',
        color: _muted, align: _Align.center);

    return _assemble(fonts);
  }

  Uint8List _assemble(Map<String, int> fonts) {
    final fontEntries = StringBuffer();
    fonts.forEach((k, obj) => fontEntries.write('/$k $obj 0 R '));
    final xobjEntries = StringBuffer();
    for (final im in _images) {
      xobjEntries.write('/${im.name} ${im.objNum} 0 R ');
    }

    final contentStream = latin1.encode('${_ops.join('\n')}\n');
    final contentObj = _alloc();
    _setObj(contentObj, _streamBytes({'/Length': '${contentStream.length}'}, contentStream));

    _setObj(_pageObj!, latin1.encode(
        '<< /Type /Page /Parent $_pagesObj 0 R /MediaBox [0 0 ${_w.toInt()} ${_h.toInt()}] '
        '/Resources << /Font << $fontEntries>> /XObject << $xobjEntries>> >> '
        '/Contents $contentObj 0 R >>'));

    _setObj(_pagesObj!, latin1.encode(
        '<< /Type /Pages /Kids [$_pageObj 0 R] /Count 1 >>'));

    final infoObj = _alloc();
    _setObj(infoObj, latin1.encode(
        '<< /Title (${_pdfString('Agrovercity Gurukul Certificate')}) '
        '/Author (${_pdfString('Team Agrovercity')}) '
        '/Creator (${_pdfString('Agrovercity Mobile App')}) '
        '/Subject (${_pdfString('Certificate of Completion')}) >>'));

    final catObj = _alloc();
    _setObj(catObj, latin1.encode('<< /Type /Catalog /Pages $_pagesObj 0 R >>'));

    final out = BytesBuilder();
    out.add(latin1.encode('%PDF-1.4\n'));
    out.add(const [0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

    final offsets = <int, int>{};
    for (var n = 1; n < _nextObj; n++) {
      final body = _objects[n];
      if (body == null) continue;
      offsets[n] = out.length;
      out.add(latin1.encode('$n 0 obj\n'));
      out.add(body);
      out.add(latin1.encode('\nendobj\n'));
    }

    final xrefPos = out.length;
    out.add(latin1.encode('xref\n0 $_nextObj\n'));
    out.add(latin1.encode('0000000000 65535 f \n'));
    for (var n = 1; n < _nextObj; n++) {
      final off = offsets[n] ?? 0;
      out.add(latin1.encode('${off.toString().padLeft(10, '0')} 00000 n \n'));
    }
    out.add(latin1.encode(
        'trailer\n<< /Size $_nextObj /Root $catObj 0 R /Info $infoObj 0 R >>\nstartxref\n$xrefPos\n%%EOF\n'));
    return out.toBytes();
  }

  static Future<Uint8List> buildCertificatePdf(CertificateRenderData data) =>
      CertificatePdf().build(data);
}
