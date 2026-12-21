/// Pure-Dart multi-page A4 PDF writer for the Milk Seller Customer Passbook
/// export. Same proven base-14 Helvetica assembly pattern as `ledger_pdf.dart`
/// (no third-party PDF dependency, no platform channels — client-side only).
///
/// Base-14 Latin-1 fonts: all strings are sanitized to printable ASCII before
/// rendering ("Rs." instead of the rupee glyph, non-ASCII characters mapped to
/// safe punctuation or omitted), so content-stream byte lengths are exact.
library;

import 'dart:convert';
import 'dart:typed_data';

class PdfTableSection {
  final String title;
  final List<String> headers;
  final List<double> widths; // must sum to content width (531.0)
  final List<bool> rightAlign;
  final List<List<String>> rows;
  final List<String>? footerRow;

  const PdfTableSection({
    required this.title,
    required this.headers,
    required this.widths,
    required this.rightAlign,
    required this.rows,
    this.footerRow,
  });
}

class PassbookPdf {
  final List<String> _ops = [];

  static const double _pageW = 595.0;
  static const double _pageH = 842.0;
  static const double _margin = 32.0;
  static const double _contentW = _pageW - 2 * _margin; // 531.0

  static Uint8List buildDocument({
    required String title,
    required List<String> headerLines,
    required List<PdfTableSection> sections,
    DateTime? generatedAt,
  }) {
    final pdf = PassbookPdf();
    pdf._beginPage();
    final at = generatedAt ?? DateTime.now();
    final genStr =
        '${at.year.toString().padLeft(4, '0')}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';

    pdf._text('F2', 14, _margin, _pageH - 42, pdf._ascii(title, maxChars: 70));
    pdf._text(
      'F1',
      8.5,
      _margin,
      _pageH - 55,
      pdf._ascii('Generated: $genStr', maxChars: 110),
    );
    var y = _pageH - 69;
    for (final line in headerLines) {
      if (line.trim().isEmpty) continue;
      pdf._text('F1', 8.5, _margin, y, pdf._ascii(line, maxChars: 118));
      y -= 11.5;
    }

    for (final section in sections) {
      y = pdf._ensureSpace(y, 40);
      y -= 6;
      pdf._text('F2', 10, _margin, y, pdf._ascii(section.title, maxChars: 100));
      y -= 15;
      y = pdf._drawTableHeader(y, section);
      for (final row in section.rows) {
        if (y - 14 < 44) {
          pdf._endPage();
          pdf._beginPage();
          pdf._text(
            'F2',
            10,
            _margin,
            _pageH - 44,
            pdf._ascii('${section.title} (continued)', maxChars: 100),
          );
          y = pdf._drawTableHeader(_pageH - 60, section);
        }
        pdf._drawRow(y, row, section, bold: false);
        y -= 14;
      }
      final footer = section.footerRow;
      if (footer != null) {
        if (y - 18 < 44) {
          pdf._endPage();
          pdf._beginPage();
          y = _pageH - 44;
          y = pdf._drawTableHeader(y, section);
        }
        pdf._line(_margin, y + 4, _margin + _contentW, y + 4);
        pdf._drawRow(y - 4, footer, section, bold: true);
        y -= 18;
      }
    }
    pdf._endPage();
    return pdf._assemble();
  }

  double _drawTableHeader(double y, PdfTableSection s) {
    _fillHeader(y);
    final cell = _cells(s.headers, s.widths, fontSize: 7.8);
    var x = _margin;
    for (var i = 0; i < s.headers.length; i++) {
      final t = cell[i];
      if (s.rightAlign[i]) {
        _right('F2', 7.8, x + s.widths[i] - 2, y - 3, t);
      } else {
        _text('F2', 7.8, x + 2, y - 3, t);
      }
      x += s.widths[i];
    }
    _line(_margin, y - 8, _margin + _contentW, y - 8);
    return y - 19;
  }

  void _fillHeader(double y) {
    _ops.add(
      '0.95 g ${(_margin).toStringAsFixed(1)} ${(y - 10).toStringAsFixed(1)} '
      '${_contentW.toStringAsFixed(1)} 14 re f 0 g',
    );
  }

  void _drawRow(
    double y,
    List<String> row,
    PdfTableSection s, {
    required bool bold,
  }) {
    final font = bold ? 'F2' : 'F1';
    final cell = _cells(row, s.widths, fontSize: 7.5);
    var x = _margin;
    for (var i = 0; i < s.headers.length; i++) {
      final t = cell[i];
      if (s.rightAlign[i]) {
        _right(font, 7.5, x + s.widths[i] - 2, y - 4, t);
      } else {
        _text(font, 7.5, x + 2, y - 4, t);
      }
      x += s.widths[i];
    }
  }

  List<String> _cells(
    List<String> row,
    List<double> widths, {
    required double fontSize,
  }) {
    final out = <String>[];
    for (var i = 0; i < widths.length; i++) {
      final raw = i < row.length ? row[i] : '';
      final width = widths[i];
      final maxChars = ((width - 5) / (fontSize * 0.5)).floor().clamp(1, 120);
      out.add(_ascii(raw, maxChars: maxChars));
    }
    return out;
  }

  double _ensureSpace(double y, double needed) {
    if (y - needed >= 44) return y;
    _endPage();
    _beginPage();
    _text(
      'F1',
      8,
      _margin,
      _pageH - 40,
      _ascii('Customer Passbook (continued)', maxChars: 110),
    );
    return _pageH - 56;
  }

  String _ascii(String input, {int maxChars = 120}) {
    final sb = StringBuffer();
    var count = 0;
    for (final rune in input.runes) {
      if (count >= maxChars) break;
      String ch;
      if (rune == 0x20B9) {
        ch = 'Rs.';
      } else if (rune == 0x00B7 || rune == 0x2013 || rune == 0x2014) {
        ch = '-';
      } else if (rune == 0x2026) {
        ch = '...';
      } else if (rune >= 32 && rune <= 126) {
        ch = String.fromCharCode(rune);
      } else {
        ch = '';
      }
      sb.write(ch);
      count += ch.length;
      if (count > maxChars) {
        // Trim any overflow from expansion like "Rs." cleanly below.
        break;
      }
    }
    var out = sb.toString();
    if (out.length > maxChars) out = out.substring(0, maxChars);
    return out.trimRight();
  }

  void _text(String font, double size, double x, double y, String s) {
    _ops.add(
      'BT /$font ${size.toStringAsFixed(1)} Tf 1 0 0 1 '
      '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} Tm (${_esc(s)}) Tj ET',
    );
  }

  void _right(String font, double size, double rightX, double y, String s) {
    final w = s.length * size * 0.5;
    _text(font, size, rightX - w, y, s);
  }

  void _line(double x1, double y1, double x2, double y2) {
    _ops.add(
      '${x1.toStringAsFixed(1)} ${y1.toStringAsFixed(1)} m '
      '${x2.toStringAsFixed(1)} ${y2.toStringAsFixed(1)} l S',
    );
  }

  String _esc(String s) =>
      s.replaceAll('\\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');

  void _beginPage() {
    _ops.add('q 1 w');
  }

  void _endPage() {
    _ops.add('Q');
  }

  Uint8List _assemble() {
    final buf = BytesBuilder();
    final offsets = <int>[];
    void add(String s) => buf.add(utf8.encode(s));

    add('%PDF-1.4\n');
    offsets.add(buf.length);
    add('1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n');

    final pageOps = <String>[];
    var current = <String>[];
    for (final op in _ops) {
      current.add(op);
      if (op == 'Q') {
        pageOps.add(current.join('\n'));
        current = [];
      }
    }
    if (current.isNotEmpty) pageOps.add(current.join('\n'));
    if (pageOps.isEmpty) pageOps.add('q 1 w\nQ');

    final pageObjNums = <int>[];
    var nextObj = 3;
    final pageObjs = <String, String>{};
    final contentObjs = <String, String>{};
    for (var i = 0; i < pageOps.length; i++) {
      final pNum = nextObj;
      final cNum = nextObj + 1;
      pageObjNums.add(pNum);
      pageObjs['$pNum'] =
          '<</Type/Page/Parent 2 0 R/MediaBox[0 0 ${_pageW.toInt()} ${_pageH.toInt()}]/Resources<</Font<</F1 ${3 + pageOps.length * 2} 0 R/F2 ${4 + pageOps.length * 2} 0 R>>>>/Contents $cNum 0 R>>';
      contentObjs['$cNum'] = pageOps[i];
      nextObj += 2;
    }
    final font1 = nextObj;
    final font2 = nextObj + 1;

    offsets.add(buf.length);
    add(
      '2 0 obj<</Type/Pages/Kids[${pageObjNums.map((n) => '$n 0 R').join(' ')}]/Count ${pageObjNums.length}>>endobj\n',
    );
    final sortedNums = [
      ...pageObjs.keys.map(int.parse),
      ...contentObjs.keys.map(int.parse),
    ]..sort();
    for (final n in sortedNums) {
      offsets.add(buf.length);
      if (pageObjs.containsKey('$n')) {
        add('$n 0 obj${pageObjs['$n']}endobj\n');
      } else {
        final data = contentObjs['$n']!;
        final raw = utf8.encode(data);
        add('$n 0 obj<</Length ${raw.length}>>\nstream\n');
        buf.add(raw);
        add('\nendstream\nendobj\n');
      }
    }
    offsets.add(buf.length);
    add('$font1 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj\n');
    offsets.add(buf.length);
    add(
      '$font2 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica-Bold>>endobj\n',
    );

    final xrefPos = buf.length;
    final totalObjs = font2 + 1;
    add('xref\n0 $totalObjs\n');
    add('0000000000 65535 f \n');
    for (final off in offsets) {
      add('${off.toString().padLeft(10, '0')} 00000 n \n');
    }
    add('trailer<</Size $totalObjs/Root 1 0 R>>\nstartxref\n$xrefPos\n%%EOF\n');
    return buf.toBytes();
  }
}
