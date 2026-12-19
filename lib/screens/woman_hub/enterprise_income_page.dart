// ==========================================================================
// WOMAN HUB PAGE (docs/03) — Home Enterprise Income
// Web parity: /womenHub/enterprise (womenhub/EnterpriseIncomeView.tsx) —
// product lines with monthly entries (revenue − cost), expenses, from/to
// ledger, 6-month profit graph, one-tap export.
// 2026-12-19 (user decisions): the profit graph has its own From/To filter
// (client-side — the graph endpoint ignores from/to, probed live), and the
// ledger export is a client-generated PDF (the server export is CSV-only)
// via the pure-Dart writer in lib/utils/ledger_pdf.dart.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../utils/file_download.dart';
import '../../utils/ledger_pdf.dart';
import '../farmer/farmer_page_common.dart';

class EnterpriseIncomePage extends StatefulWidget {
  final String lang;
  const EnterpriseIncomePage({super.key, this.lang = 'en'});

  @override
  State<EnterpriseIncomePage> createState() => _EnterpriseIncomePageState();
}

class _EnterpriseIncomePageState extends State<EnterpriseIncomePage> {
  static const Color _accent = Color(0xFF059669);

  bool _loading = true;
  Map<String, dynamic> _enterprise = {};
  Map<String, dynamic> _ledger = {};
  List<Map<String, dynamic>> _graph = [];
  String fromDate = '';
  String toDate = '';
  // Graph-specific From/To filter (2026-12-19). The server graph endpoint
  // returns a fixed 6-month series and ignores from/to (live-probed), so
  // the filter slices the loaded monthly buckets client-side.
  String graphFrom = '';
  String graphTo = '';

  /// Monthly bars within [graphFrom, graphTo] (inclusive, 'YYYY-MM' keys).
  List<Map<String, dynamic>> get _filteredGraph => _graph.where((g) {
        final m = strOf(g, ['month']);
        final monthKey = m.length >= 7 ? m.substring(0, 7) : m;
        if (graphFrom.length >= 7 && monthKey.compareTo(graphFrom.substring(0, 7)) < 0) {
          return false;
        }
        if (graphTo.length >= 7 && monthKey.compareTo(graphTo.substring(0, 7)) > 0) {
          return false;
        }
        return true;
      }).toList();

  List<Map<String, dynamic>> get _lines => _enterprise['lines'] is List
      ? List<Map<String, dynamic>>.from((_enterprise['lines'] as List).whereType<Map>())
      : <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getHomeEnterprise(),
      ApiService.getEnterpriseLedger(from: fromDate, to: toDate),
      ApiService.getEnterpriseGraph(),
    ]);
    if (!mounted) return;
    setState(() {
      _enterprise = results[0] as Map<String, dynamic>;
      _ledger = results[1] as Map<String, dynamic>;
      _graph = results[2] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  String _rupees(dynamic paisa) => '₹${((paisa is num ? paisa : 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final ledgerLines = _ledger['lines'] is List
        ? List<Map<String, dynamic>>.from((_ledger['lines'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final maxProfit = _filteredGraph.fold<num>(
        1, (m, g) => (g['totalProfitPaisa'] is num && (g['totalProfitPaisa'] as num) > m) ? g['totalProfitPaisa'] as num : m);

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Home Enterprise Income', 'घरेलू उद्यम आय', 'घरेलू उद्यम उत्पन्न'),
      subtitle: trLang(
        widget.lang,
        'Product lines, monthly P&L, expenses & one-tap ledger export',
        'प्रोडक्ट लाइन, मासिक P&L, खर्च और एक-टैप लेज़र एक्सपोर्ट',
        'प्रोडक्ट लाइन, मासिक P&L, खर्च व एका-टॅप लेजर एक्सपोर्ट',
      ),
      icon: Icons.savings_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading ledger…', 'लेज़र लोड हो रहा है…', 'लेजर लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _openLineForm,
                        icon: const Icon(Icons.add_rounded, size: 15),
                        label: Text(trLang(widget.lang, 'Add Product Line', 'प्रोडक्ट लाइन जोड़ें', 'प्रोडक्ट लाइन जोडा')),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _export,
                        icon: const Icon(Icons.download_rounded, size: 15),
                        label: Text(trLang(widget.lang, 'Export Ledger (PDF)', 'लेज़र एक्सपोर्ट (PDF)', 'लेजर एक्सपोर्ट (PDF)')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF334155),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(trLang(widget.lang, 'TOTAL MONTHLY PROFIT', 'कुल मासिक लाभ', 'एकूण मासिक नफा'),
                          style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
                      Text(_rupees(_enterprise['totalMonthlyProfitPaisa']),
                          style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w900, color: const Color(0xFF047857))),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (_lines.isEmpty)
                  farmerEmptyState(
                    Icons.savings_outlined,
                    trLang(widget.lang, 'No product lines yet', 'अभी कोई प्रोडक्ट लाइन नहीं', 'अजून प्रोडक्ट लाइन नाहीत'),
                    trLang(
                      widget.lang,
                      'Add your first home-enterprise product (pickle, papad, ghee…) to start the ledger.',
                      'लेज़र शुरू करने के लिए अपना पहला घरेलू-उद्यम प्रोडक्ट (अचार, पापड़, घी…) जोड़ें।',
                      'लेजर सुरू करण्यासाठी तुमचा पहिला घरेलू-उद्यम प्रोडक्ट (लोणचे, पापड, तूप…) जोडा.',
                    ),
                    _accent,
                  )
                else
                  ..._lines.map(_lineCard),
                const SizedBox(height: 6),
                // Ledger (from/to)
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Ledger', 'लेज़र', 'लेजर'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _dateField(trLang(widget.lang, 'From', 'से', 'पासून'), fromDate, (v) => fromDate = v)),
                          const SizedBox(width: 8),
                          Expanded(child: _dateField(trLang(widget.lang, 'To', 'तक', 'पर्यंत'), toDate, (v) => toDate = v)),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _load,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                            child: Text(trLang(widget.lang, 'Apply', 'लागू करें', 'लागू करा')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _ledgerTile(trLang(widget.lang, 'Revenue', 'आय', 'महसूल'), _rupees(_ledger['revenueTotalPaisa'])),
                          _ledgerTile(trLang(widget.lang, 'Cost', 'लागत', 'खर्च'), _rupees(_ledger['costTotalPaisa'])),
                          _ledgerTile(trLang(widget.lang, 'Expenses', 'खर्चे', 'खर्च'), _rupees(_ledger['expenseTotalPaisa'])),
                          _ledgerTile(trLang(widget.lang, 'Total profit', 'कुल लाभ', 'एकूण नफा'), _rupees(_ledger['totalProfitPaisa'])),
                        ],
                      ),                      const SizedBox(height: 8),
                      if (ledgerLines.isEmpty)
                        Text(trLang(widget.lang, 'No ledger rows for this range.', 'इस अवधि के लिए कोई लेज़र पंक्ति नहीं।', 'या कालावधीसाठी लेजर नोंदी नाहीत.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        ...ledgerLines.map((l) => Container(
                              margin: const EdgeInsets.only(bottom: 5),
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${strOf(l, ['product', 'line', 'name'], trLang(widget.lang, 'Line', 'लाइन', 'लाइन'))}${strOf(l, ['month']).isNotEmpty ? ' · ${strOf(l, ['month'])}' : ''}',
                                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                                    ),
                                  ),
                                  Text(
                                    '${_rupees(l['revenuePaisa'])} − ${_rupees(l['costPaisa'])} = ${_rupees(l['profitPaisa'])}',
                                    style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF047857)),
                                  ),
                                ],
                              ),
                            )),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // 6-month profit graph (2026-12-19: From/To filter — the server
                // graph endpoint ignores from/to, so the filter slices the
                // loaded monthly buckets client-side)
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Profit graph (last 6 months)', 'लाभ ग्राफ (पिछले 6 माह)', 'नफा आलेख (मागील 6 महिने)'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _dateField(trLang(widget.lang, 'From', 'से', 'पासून'), graphFrom, (v) => setState(() => graphFrom = v))),
                          const SizedBox(width: 8),
                          Expanded(child: _dateField(trLang(widget.lang, 'To', 'तक', 'पर्यंत'), graphTo, (v) => setState(() => graphTo = v))),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => setState(() {}),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                            child: Text(trLang(widget.lang, 'Apply', 'लागू करें', 'लागू करा')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_graph.isEmpty)
                        Text(trLang(widget.lang, 'No profit data yet.', 'अभी कोई लाभ डेटा नहीं।', 'अजून नफ्याचा डेटा नाही.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else if (_filteredGraph.isEmpty)
                        Text(trLang(widget.lang, 'No bars in this date range.', 'इस तिथि सीमा में कोई स्तंभ नहीं।', 'या तारीख श्रेणीत कोणतीही रक्कम नाही.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: _filteredGraph.map((g) {
                            final v = g['totalProfitPaisa'] is num ? g['totalProfitPaisa'] as num : 0;
                            final h = 12.0 + (v / maxProfit) * 68.0;
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: Column(
                                  children: [
                                    Text(_rupees(v),
                                        style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.bold, color: const Color(0xFF047857)),
                                        overflow: TextOverflow.ellipsis),
                                    const SizedBox(height: 2),
                                    Container(
                                      height: h,
                                      decoration: BoxDecoration(
                                        color: v > 0 ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(strOf(g, ['month']).split('-').last,
                                        style: GoogleFonts.inter(fontSize: 8, color: const Color(0xFF94A3B8))),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _dateField(String label, String value, void Function(String) onPicked) {
    return Builder(
      builder: (ctx) => InkWell(
        onTap: () async {
          final now = DateTime.now();
          final d = await showDatePicker(
              context: ctx,
              initialDate: now,
              firstDate: DateTime(now.year - 3),
              lastDate: DateTime(now.year + 1));
          if (d != null) {
            onPicked(
                '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
            setState(() {});
          }
        },
        child: InputDecorator(
          decoration: farmerInputDeco(label),
          child: Text(value.isEmpty ? 'mm/dd/yyyy' : value,
              style: GoogleFonts.inter(
                  fontSize: 11, color: value.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF0F172A))),
        ),
      ),
    );
  }

  Widget _ledgerTile(String label, String value) {
    return Container(
      width: 78,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 7, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(value, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
        ],
      ),
    );
  }

  Widget _lineCard(Map<String, dynamic> line) {
    final id = strOf(line, ['id', 'lineId', '_id']);
    final entries = line['entries'] is List
        ? List<Map<String, dynamic>>.from((line['entries'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final expenses = line['expenses'] is List
        ? List<Map<String, dynamic>>.from((line['expenses'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    return farmerCard(
      borderColor: const Color(0xFFA7F3D0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(strOf(line, ['product', 'name'], trLang(widget.lang, 'Product line', 'प्रोडक्ट लाइन', 'प्रोडक्ट लाइन')),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              ),
              Text('${_rupees(line['monthlyProfitPaisa'])}/${trLang(widget.lang, 'mo', 'माह', 'महिना')}',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFF047857))),
            ],
          ),
          Text(
            [
              if (strOf(line, ['quantity']).isNotEmpty) strOf(line, ['quantity']),
              if (line['pricePaisa'] is num) '${_rupees(line['pricePaisa'])} ${trLang(widget.lang, 'per unit', 'प्रति यूनिट', 'प्रति युनिट')}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
          ),
          if (entries.isNotEmpty) ...[
            const SizedBox(height: 6),
            ...entries.take(3).map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '${strOf(e, ['month'])}: ${_rupees(e['revenuePaisa'])} − ${_rupees(e['costPaisa'])} = ${_rupees(e['profitPaisa'])}',
                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF475569)),
                  ),
                )),
          ],
          if (expenses.isNotEmpty) ...[
            const SizedBox(height: 4),
            ...expenses.take(3).map((e) => Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${trLang(widget.lang, 'Expense', 'खर्च', 'खर्च')}: ${strOf(e, ['note'], '—')} · ${_rupees(e['amountPaisa'])}',
                        style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFFB45309)),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _deleteExpense(strOf(e, ['id', 'expenseId', '_id'])),
                      child: const Icon(Icons.close_rounded, size: 13, color: Color(0xFF94A3B8)),
                    ),
                  ],
                )),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _smallAction(Icons.calendar_month_rounded, trLang(widget.lang, 'Monthly entry', 'मासिक एंट्री', 'मासिक नोंद'),
                  () => _openEntryForm(id)),
              _smallAction(Icons.receipt_outlined, trLang(widget.lang, 'Add expense', 'खर्च जोड़ें', 'खर्च जोडा'),
                  () => _openExpenseForm(id)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallAction(IconData icon, String label, VoidCallback onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 12),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF475569),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        textStyle: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  Future<void> _export() async {
    // 2026-12-19 (user decision): the ledger exports as a PDF. The backend
    // export endpoint is CSV-only (probed live), so the PDF is generated
    // in-app from the currently loaded (filter-applied) ledger.
    final ledgerLines = _ledger['lines'] is List
        ? List<Map<String, dynamic>>.from((_ledger['lines'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final bytes = LedgerPdf.build(
      rows: ledgerLines,
      revenueTotalPaisa: (_ledger['revenueTotalPaisa'] as num?)?.toInt() ?? 0,
      costTotalPaisa: (_ledger['costTotalPaisa'] as num?)?.toInt() ?? 0,
      expenseTotalPaisa: (_ledger['expenseTotalPaisa'] as num?)?.toInt() ?? 0,
      totalProfitPaisa: (_ledger['totalProfitPaisa'] as num?)?.toInt() ?? 0,
      from: fromDate,
      to: toDate,
    );
    final name = 'home-enterprise-ledger'
        '${fromDate.isNotEmpty ? '-from-$fromDate' : ''}'
        '${toDate.isNotEmpty ? '-to-$toDate' : ''}.pdf';
    final saved = await saveBytesToDownloads(name, bytes, mimeType: 'application/pdf');
    if (!mounted) return;
    farmerToast(
      context,
      saved != null
          ? trLang(widget.lang, 'Ledger PDF downloaded to your phone.',
              'लेज़र PDF आपके फ़ोन में डाउनलोड हुआ।', 'लेजर PDF तुमच्या फोनवर डाउनलोड झाला.')
          : trLang(widget.lang, 'Export cancelled — no file was saved.',
              'एक्सपोर्ट रद्द — कोई फ़ाइल सहेजी नहीं गई।', 'एक्सपोर्ट रद्द — फाइल सेव्ह झाली नाही.'),
      saved != null ? _accent : Colors.red.shade700,
    );
  }

  void _openLineForm() {
    final productCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final profitCtrl = TextEditingController();
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Add Product Line', 'प्रोडक्ट लाइन जोड़ें', 'प्रोडक्ट लाइन जोडा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: productCtrl,
                  onChanged: (_) => setDlg(() {}),
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Product *', 'प्रोडक्ट *', 'प्रोडक्ट *'),
                    hint: trLang(widget.lang, 'pickle, papad, ghee…', 'अचार, पापड़, घी…', 'लोणचे, पापड, तूप…'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      decoration: farmerInputDeco(trLang(widget.lang, 'Quantity', 'मात्रा', 'प्रमाण'), hint: '20 jars'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(trLang(widget.lang, 'Price (₹)', 'भाव (₹)', 'भाव (₹)')),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                TextField(
                  controller: profitCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Monthly profit (₹)', 'मासिक लाभ (₹)', 'मासिक नफा (₹)')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || productCtrl.text.trim().isEmpty)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.createEnterpriseLine({
                          'product': productCtrl.text.trim(),
                          'monthlyProfitPaisa':
                              ((double.tryParse(profitCtrl.text) ?? 0) * 100).round(),
                          if (qtyCtrl.text.trim().isNotEmpty) 'quantity': qtyCtrl.text.trim(),
                          if ((double.tryParse(priceCtrl.text) ?? 0) > 0)
                            'pricePaisa': ((double.tryParse(priceCtrl.text) ?? 0) * 100).round(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Product line added.', 'प्रोडक्ट लाइन जोड़ी गई।', 'प्रोडक्ट लाइन जोडली.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  void _openEntryForm(String lineId) {
    String month = DateTime.now().toIso8601String().substring(0, 7);
    final revenueCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Monthly entry', 'मासिक एंट्री', 'मासिक नोंद'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InputDecorator(
                decoration: farmerInputDeco(trLang(widget.lang, 'Month', 'माह', 'महिना')),
                child: Text(month, style: GoogleFonts.inter(fontSize: 12)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: revenueCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Revenue (₹)', 'आय (₹)', 'महसूल (₹)')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: costCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Cost (₹)', 'लागत (₹)', 'खर्च (₹)')),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.upsertEnterpriseEntry(lineId, {
                          'month': month,
                          'revenuePaisa': ((double.tryParse(revenueCtrl.text) ?? 0) * 100).round(),
                          'costPaisa': ((double.tryParse(costCtrl.text) ?? 0) * 100).round(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Monthly figures saved — profit = revenue − cost.',
                                'मासिक आंकड़े सहेजे गए — लाभ = आय − लागत।', 'मासिक आकडे जतन झाले — नफा = महसूल − खर्च.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  void _openExpenseForm(String lineId) {
    final noteCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Add expense', 'खर्च जोड़ें', 'खर्च जोडा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: noteCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Note', 'नोट', 'टीप'),
                  hint: trLang(widget.lang, 'jars & labels', 'जार और लेबल', 'जार व लेबल'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setDlg(() {}),
                decoration: farmerInputDeco(trLang(widget.lang, 'Amount (₹) *', 'राशि (₹) *', 'रक्कम (₹) *')),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || (double.tryParse(amountCtrl.text) ?? 0) <= 0)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.addEnterpriseExpense(lineId, {
                          // Server requires month (VALIDATION_ERROR otherwise).
                          'month': DateTime.now().toIso8601String().substring(0, 7),
                          if (noteCtrl.text.trim().isNotEmpty) 'note': noteCtrl.text.trim(),
                          'amountPaisa': ((double.tryParse(amountCtrl.text) ?? 0) * 100).round(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Expense added.', 'खर्च जोड़ा गया।', 'खर्च जोडला.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteExpense(String expenseId) async {
    try {
      await ApiService.deleteEnterpriseExpense(expenseId);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Expense removed.', 'खर्च हटाया गया।', 'खर्च हटवला.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    }
  }
}
