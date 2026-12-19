/// Minimal pure-Dart PDF writer for the Home Enterprise ledger export.
///
/// The backend only offers a CSV export (`GET /v1/women/home-enterprise/export`
/// — probed 2026-12-19), so the app generates the PDF itself. This writer
/// emits a standards-compliant single-/multi-page A4 PDF using the base-14
/// Helvetica fonts — no third-party dependency, no platform channels.
///
/// Notes:
///  - Base-14 fonts cover Latin-1 only: amounts are rendered as "Rs. 1,234"
///    (the ₹ glyph does not exist in WinAnsi) and the document body is
///    English-only; Devanagari cannot be embedded this way.
///  - Text width is approximated (0.5 × font size per char) — plenty for a
///    ledger table's right-aligned numeric columns.
library;

import 'dart:convert';
import 'dart:typed_data';

class LedgerPdf {
  final List<String> _ops = [];

  static const _pageW = 595.0; // A4 portrait, points
  static const _pageH = 842.0;
  static const _margin = 48.0;

  void _text(String font, double size, double x, double y, String s) {
    _ops.add('BT /$font ${size.toStringAsFixed(1)} Tf 1 0 0 1 '
        '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} Tm (${_esc(s)}) Tj ET');
  }

  void _line(double x1, double y1, double x2, double y2) {
    _ops.add('${x1.toStringAsFixed(1)} ${y1.toStringAsFixed(1)} m '
        '${x2.toStringAsFixed(1)} ${y2.toStringAsFixed(1)} l S');
  }

  String _esc(String s) =>
      s.replaceAll('\\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');

  double _width(String s, double size) => s.length * size * 0.5;

  void _right(String font, double size, double rightX, double y, String s) =>
      _text(font, size, rightX - _width(s, size), y, s);

  /// Builds the ledger document. [rows] are maps with product/month/paisa
  /// fields matching `GET /v1/women/home-enterprise/ledger`.
  static Uint8List build({
    required List<Map<String, dynamic>> rows,
    required int revenueTotalPaisa,
    required int costTotalPaisa,
    required int expenseTotalPaisa,
    required int totalProfitPaisa,
    String from = '',
    String to = '',
    DateTime? generatedAt,
  }) {
    final pdf = LedgerPdf();
    final at = generatedAt ?? DateTime.now();
    const xs = [48.0, 240.0, 320.0, 395.0, 470.0, 547.0]; // column rights
    const headers = ['Product', 'Month', 'Revenue', 'Cost', 'Expenses', 'Profit'];

    String money(dynamic paisa) =>
        'Rs. ${(((paisa is num ? paisa : 0) / 100)).round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',')}';

    pdf._beginPage();
    var y = pdf._header('Agrovercity — Home Enterprise Ledger', 'F2', 16,
        'Generated: ${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}');

    final range = from.isEmpty && to.isEmpty
        ? 'All records'
        : 'From ${from.isEmpty ? '—' : from}  To ${to.isEmpty ? '—' : to}';
    pdf._text('F1', 10, LedgerPdf._margin, y, range);
    y -= 10;
    pdf._line(LedgerPdf._margin, y, LedgerPdf._pageW - LedgerPdf._margin, y);
    y -= 16;

    void tableHeader() {
      pdf._text('F2', 9, xs[0], y, headers[0]);
      for (var i = 1; i < headers.length; i++) {
        pdf._right('F2', 9, xs[i], y, headers[i]);
      }
      y -= 5;
      pdf._line(LedgerPdf._margin, y, LedgerPdf._pageW - LedgerPdf._margin, y);
      y -= 13;
    }

    tableHeader();
    for (final r in rows) {
      if (y < 72) {
        pdf._endPage();
        pdf._beginPage();
        y = LedgerPdf._pageH - 60;
        tableHeader();
      }
      final product = (r['product'] ?? r['line'] ?? r['name'] ?? 'Line').toString();
      final month = (r['month'] ?? '').toString();
      pdf._text('F1', 9, xs[0], y, product.length > 34 ? '${product.substring(0, 33)}…' : product);
      pdf._text('F1', 9, 180, y, month);
      pdf._right('F1', 9, xs[2], y, money(r['revenuePaisa']));
      pdf._right('F1', 9, xs[3], y, money(r['costPaisa']));
      pdf._right('F1', 9, xs[4], y, money(r['expensesPaisa']));
      pdf._right('F1', 9, xs[5], y, money(r['profitPaisa']));
      y -= 14;
    }

    if (rows.isEmpty) {
      pdf._text('F1', 9, xs[0], y, 'No ledger rows for this range.');
      y -= 16;
    }

    y -= 4;
    pdf._line(LedgerPdf._margin, y + 10, LedgerPdf._pageW - LedgerPdf._margin, y + 10);
    pdf._text('F2', 10, xs[0], y - 4, 'TOTAL');
    pdf._right('F2', 10, xs[2], y - 4, money(revenueTotalPaisa));
    pdf._right('F2', 10, xs[3], y - 4, money(costTotalPaisa));
    pdf._right('F2', 10, xs[4], y - 4, money(expenseTotalPaisa));
    pdf._right('F2', 10, xs[5], y - 4, money(totalProfitPaisa));

    pdf._endPage();
    return pdf._assemble();
  }

  // ---- internals ------------------------------------------------------

  void _beginPage() {
    _ops.add('q 1 w'); // keep graphics state balanced per page
  }

  void _endPage() {
    _ops.add('Q');
  }

  double _header(String title, String font, double size, String subtitle) {
    _text(font, size, _margin, _pageH - 56, title);
    _text('F1', 9, _margin, _pageH - 70, subtitle);
    return _pageH - 96;
  }

  Uint8List _assemble() {
    final buf = BytesBuilder();
    final offsets = <int>[];
    void add(String s) => buf.add(utf8.encode(s));

    add('%PDF-1.4\n');
    // 1 catalog, 2 pages tree, then per page: page obj + content obj, then 2 fonts.
    offsets.add(buf.length);
    add('1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n');

    // Split recorded ops into per-page content streams ('Q' ends a page).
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
      contentObjs['$cNum'] = pageOps[i]; // raw stream data only
      nextObj += 2;
    }
    final font1 = nextObj;
    final font2 = nextObj + 1;

    offsets.add(buf.length);
    add('2 0 obj<</Type/Pages/Kids[${pageObjNums.map((n) => '$n 0 R').join(' ')}]/Count ${pageObjNums.length}>>endobj\n');
    final sortedNums = [...pageObjs.keys.map(int.parse), ...contentObjs.keys.map(int.parse)]..sort();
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
    add('$font2 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica-Bold>>endobj\n');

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
