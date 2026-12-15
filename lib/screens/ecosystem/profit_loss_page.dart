// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Profit & Loss
// Web parity: /farmer/pnl (PnlDashboardView.tsx) — income/expense/net cards,
// Crop-wise Economics, Break-even Calculator, Diary Analytics, Add Crop
// Expense modal, Season Report (PDF).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../utils/file_download.dart';
import '../farmer/farmer_page_common.dart';

class ProfitLossPage extends StatefulWidget {
  final String lang;
  const ProfitLossPage({super.key, this.lang = 'en'});

  @override
  State<ProfitLossPage> createState() => _ProfitLossPageState();
}

class _ProfitLossPageState extends State<ProfitLossPage> {
  static const Color _accent = Color(0xFFFB8C00);

  bool _loading = true;
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _crops = [];
  Map<String, dynamic> _diarySummary = {};

  // Break-even (2026-12-15: empty by default — type your own figures)
  final _beCostsCtrl = TextEditingController();
  final _beYieldCtrl = TextEditingController();
  Map<String, dynamic>? _beResult;
  bool _beBusy = false;

  String _inr(num v) {
    final s = v.round().abs().toString();
    final sign = v < 0 ? '-' : '';
    if (s.length <= 3) return '$sign₹$s';
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final buf = StringBuffer();
    while (rest.length > 2) {
      buf.write('${rest.substring(0, rest.length - 2)},');
      rest = rest.substring(rest.length - 2);
    }
    return '$sign₹$buf$rest,$last3';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _beCostsCtrl.dispose();
    _beYieldCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getPnlSummary(),
      ApiService.getPnlCrops(),
      ApiService.getDiaryAnalyticsSummary(),
    ]);
    if (!mounted) return;
    setState(() {
      _summary = results[0] as Map<String, dynamic>;
      _crops = results[1] as List<Map<String, dynamic>>;
      _diarySummary = results[2] as Map<String, dynamic>;
      _loading = false;
    });
  }

  Future<void> _runBreakEven() async {
    if ((double.tryParse(_beCostsCtrl.text) ?? 0) <= 0 ||
        (double.tryParse(_beYieldCtrl.text) ?? 0) <= 0) {
      farmerToast(context,
          trLang(widget.lang, 'Enter cost and yield above zero.', 'लागत और उपज शून्य से अधिक लिखें।', 'खर्च व उत्पादन शून्याहून जास्त लिहा.'), Colors.red.shade700);
      return;
    }
    setState(() => _beBusy = true);
    try {
      final res = await ApiService.computeBreakEven(
        totalCost: double.tryParse(_beCostsCtrl.text) ?? 0,
        expectedYieldQuintals: double.tryParse(_beYieldCtrl.text) ?? 0,
      );
      if (mounted) setState(() => _beResult = res);
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _beBusy = false);
    }
  }

  Future<void> _downloadReport() async {
    final bytes = await ApiService.downloadPnlReport();
    if (!mounted) return;
    if (bytes == null) {
      farmerToast(
        context,
        trLang(widget.lang, 'Could not download the report — please try again.',
            'रिपोर्ट डाउनलोड नहीं हुई — फिर प्रयास करें।', 'अहवाल डाउनलोड झाला नाही — पुन्हा प्रयत्न करा.'),
        Colors.red.shade700,
      );
      return;
    }
    downloadBytes('farm-pnl-report.pdf', bytes, mimeType: 'application/pdf');
    farmerToast(
      context,
      trLang(widget.lang, 'Season report downloaded.', 'सीज़न रिपोर्ट डाउनलोड हुई।', 'हंगाम अहवाल डाउनलोड झाला.'),
      const Color(0xFF059669),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalIncome = _summary['totalIncome'] is num
        ? _summary['totalIncome'] as num
        : (_summary['income'] is num ? _summary['income'] as num : 0);
    final totalExpense = _summary['totalExpense'] is num
        ? _summary['totalExpense'] as num
        : (_summary['expenses'] is num ? _summary['expenses'] as num : 0);
    final netProfit = _summary['netProfit'] is num
        ? _summary['netProfit'] as num
        : (_summary['profit'] is num ? _summary['profit'] as num : totalIncome - totalExpense);

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Profit & Loss', 'नफा और हानि', 'नफा व तोटा'),
      subtitle: trLang(
        widget.lang,
        'Season P&L, crop-wise economics & break-even calculator',
        'सीज़न P&L, फसल-वार economics और ब्रेक-ईवन कैलकुलेटर',
        'हंगाम P&L, पीक-वार गणित व ब्रेक-ईव्हन कॅल्क्युलेटर',
      ),
      icon: Icons.trending_up_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading P&L…', 'P&L लोड हो रहा है…', 'P&L लोड होत आहे…'),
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
                        onPressed: _openAddExpense,
                        icon: const Icon(Icons.add_rounded, size: 15),
                        label: Text(trLang(widget.lang, 'Add Expense', 'खर्च जोड़ें', 'खर्च जोडा')),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _downloadReport,
                        icon: const Icon(Icons.download_rounded, size: 15),
                        label: Text(trLang(widget.lang, 'Season Report (PDF)', 'सीज़न रिपोर्ट (PDF)', 'हंगाम अहवाल (PDF)')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF334155),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Summary cards (web verbatim)
                _summaryCard(
                  trLang(widget.lang, 'Total Income', 'कुल आय', 'एकूण उत्पन्न'),
                  _inr(totalIncome),
                  trLang(widget.lang, 'Crop sales, subsidies & other income', 'फसल बिक्री, सब्सिडी और अन्य आय', 'पीक विक्री, सबसिडी व इतर उत्पन्न'),
                  const Color(0xFF047857),
                  Icons.north_east_rounded,
                ),
                const SizedBox(height: 8),
                _summaryCard(
                  trLang(widget.lang, 'Total Expenses', 'कुल खर्च', 'एकूण खर्च'),
                  _inr(totalExpense),
                  trLang(widget.lang, 'Inputs, labor, machinery & diesel', 'इनपुट, मजदूरी, मशीनरी और डीज़ल', 'इनपुट, मजुरी, यंत्रसामग्री व डिझेल'),
                  const Color(0xFFBE123C),
                  Icons.trending_down_rounded,
                ),
                const SizedBox(height: 8),
                _summaryCard(
                  trLang(widget.lang, 'Net Profit', 'निव्वळ लाभ', 'निव्वळ नफा'),
                  _inr(netProfit),
                  _summary.isNotEmpty
                      ? '${trLang(widget.lang, 'Season', 'सीज़न', 'हंगाम')}: ${strOf(_summary, ['season', 'period'], trLang(widget.lang, 'Current', 'वर्तमान', 'सध्याचा'))}'
                      : trLang(widget.lang, 'Across all recorded activity', 'सभी दर्ज गतिविधि में', 'सर्व नोंदवलेल्या क्रियाकलापांमध्ये'),
                  netProfit >= 0 ? const Color(0xFF0F172A) : const Color(0xFFBE123C),
                  Icons.trending_up_rounded,
                ),
                const SizedBox(height: 12),
                // Crop-wise Economics
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        const Icon(Icons.grass_rounded, size: 16, color: Color(0xFF059669)),
                        const SizedBox(width: 6),
                        Text(trLang(widget.lang, 'Crop-wise Economics', 'फसल-वार गणित', 'पीक-वार गणित'),
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      ]),
                      const SizedBox(height: 8),
                      if (_crops.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            trLang(
                              widget.lang,
                              'Record diary entries and sales to see per-crop profit.',
                              'प्रति-फसल लाभ देखने के लिए डायरी एंट्री और बिक्री दर्ज करें।',
                              'प्रति-पीक नफा पाहण्यासाठी डायरी नोंदी व विक्री नोंदवा.',
                            ),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ..._crops.map((c) {
                          final income = c['income'] is num
                              ? c['income'] as num
                              : (c['totalIncome'] is num ? c['totalIncome'] as num : 0);
                          final expense = c['expense'] is num
                              ? c['expense'] as num
                              : (c['totalExpense'] is num ? c['totalExpense'] as num : 0);
                          final profit = c['netProfit'] is num
                              ? c['netProfit'] as num
                              : (c['profit'] is num ? c['profit'] as num : income - expense);
                          final breakEven = c['breakEvenPerQuintal'];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              border: Border.all(color: const Color(0xFFF1F5F9)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(strOf(c, ['crop', 'name'], trLang(widget.lang, 'Crop', 'फसल', 'पीक')),
                                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                                    ),
                                    Text(_inr(profit),
                                        style: GoogleFonts.inter(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w900,
                                            color: profit >= 0 ? const Color(0xFF047857) : const Color(0xFFBE123C))),
                                  ],
                                ),
                                Text(
                                  '${trLang(widget.lang, 'Income', 'आय', 'उत्पन्न')} ${_inr(income)} · ${trLang(widget.lang, 'Expense', 'खर्च', 'खर्च')} ${_inr(expense)} · ${trLang(widget.lang, 'Yield', 'उपज', 'उत्पादन')} ${c['yieldQuintal'] ?? c['yield'] ?? 0} q',
                                  style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                                ),
                                if (breakEven is num && breakEven > 0)
                                  Text(
                                    '${trLang(widget.lang, 'Break-even', 'ब्रेक-ईवन', 'ब्रेक-ईव्हन')} ${_inr(breakEven)}/q',
                                    style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFFB45309)),
                                  ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Break-even Calculator
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        const Icon(Icons.calculate_rounded, size: 16, color: Color(0xFF059669)),
                        const SizedBox(width: 6),
                        Text(trLang(widget.lang, 'Break-even Calculator', 'ब्रेक-ईवन कैलकुलेटर', 'ब्रेक-ईव्हन कॅल्क्युलेटर'),
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      ]),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _beCostsCtrl,
                              keyboardType: TextInputType.number,
                              decoration: farmerInputDeco(trLang(widget.lang, 'Total Cost (₹)', 'कुल लागत (₹)', 'एकूण खर्च (₹)'), hint: trLang(widget.lang, 'e.g. 60000', 'जैसे 60000', 'उदा. 60000')),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _beYieldCtrl,
                              keyboardType: TextInputType.number,
                              decoration: farmerInputDeco(trLang(widget.lang, 'Expected Yield (q)', 'अपेक्षित उपज (q)', 'अपेक्षित उत्पादन (q)'), hint: trLang(widget.lang, 'e.g. 20', 'जैसे 20', 'उदा. 20')),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: _beBusy ? null : _runBreakEven,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(_beBusy
                            ? trLang(widget.lang, 'Calculating…', 'गिनती हो रही है…', 'मोजमाप होत आहे…')
                            : trLang(widget.lang, 'Compute Break-even', 'ब्रेक-ईवन निकालें', 'ब्रेक-ईव्हन काढा')),
                      ),
                      if (_beResult != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _beTile(
                                      trLang(widget.lang, 'Break-even Price', 'ब्रेक-ईवन भाव', 'ब्रेक-ईव्हन भाव'),
                                      '${_inr([_beResult!['breakEvenPerQuintal'], _beResult!['breakEvenPrice'], _beResult!['minSafePricePerQuintal']].firstWhere((v) => v is num, orElse: () => 0) as num)}/q',
                                    ),
                                  ),
                                  Expanded(
                                    child: _beTile(
                                      trLang(widget.lang, 'Break-even Yield', 'ब्रेक-ईवन उपज', 'ब्रेक-ईव्हन उत्पादन'),
                                      '${(_beResult!['breakEvenQuintals'] ?? _beResult!['breakEvenYield'] ?? _beYieldCtrl.text) ?? 0} q',
                                    ),
                                  ),
                                ],
                              ),
                              if ((_beResult!['marginPerQuintal'] ?? _beResult!['margin']) is num) ...[
                                const SizedBox(height: 6),
                                _beTile(
                                  trLang(widget.lang, 'Margin at Expected Price', 'अपेक्षित भाव पर मार्जिन', 'अपेक्षित भावावर मार्जिन'),
                                  '${_inr((_beResult!['marginPerQuintal'] ?? _beResult!['margin']) as num)}/q',
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const Divider(height: 20, color: Color(0xFFF1F5F9)),
                      Text(trLang(widget.lang, 'Diary Analytics', 'डायरी एनालिटिक्स', 'डायरी ॲनालिटिक्स'),
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      _diarySummary.isNotEmpty
                          ? Row(
                              children: [
                                Expanded(
                                    child: _beTile(
                                        trLang(widget.lang, 'Entries', 'एंट्री', 'नोंदी'),
                                        '${_diarySummary['totalEntries'] ?? _diarySummary['entries'] ?? 0}')),
                                Expanded(
                                    child: _beTile(
                                        trLang(widget.lang, 'Top Expense', 'शीर्ष खर्च', 'प्रमुख खर्च'),
                                        strOf(_diarySummary, ['topExpenseCategory'], '—'))),
                                Expanded(
                                    child: _beTile(
                                        trLang(widget.lang, 'Updated', 'अपडेटेड', 'अपडेटेड'),
                                        strOf(_diarySummary, ['generatedAt', 'asOf'], '—').split('T').first)),
                              ],
                            )
                          : Text(
                              trLang(widget.lang, 'Diary analytics unavailable.', 'डायरी एनालिटिक्स उपलब्ध नहीं।', 'डायरी ॲनालिटिक्स उपलब्ध नाही.'),
                              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                            ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _summaryCard(String label, String value, String subtitle, Color color, IconData icon) {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label.toUpperCase(),
                  style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              const Spacer(),
              Icon(icon, size: 15, color: color),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: GoogleFonts.inter(fontSize: 19, fontWeight: FontWeight.w900, color: color)),
          Text(subtitle, style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8))),
        ],
      ),
    );
  }

  Widget _beTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(8),
      margin: const EdgeInsets.only(right: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.bold, color: const Color(0xFF047857))),
          Text(value, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFF065F46))),
        ],
      ),
    );
  }

  void _openAddExpense() {
    String crop = '';
    String category = 'Fertilizers';
    // Empty by default (2026-12-15) — no demo amount gets submitted.
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var busy = false;
    final categories = ['Seeds', 'Fertilizers', 'Pesticides', 'Labor', 'Diesel/Machinery', 'Other'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Add Crop Expense', 'फसल खर्च जोड़ें', 'पीक खर्च जोडा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  trLang(widget.lang, 'Attach an expense to a crop for accurate per-crop P&L',
                      'सटीक प्रति-फसल P&L के लिए खर्च को फसल से जोड़ें', 'अचूक प्रति-पीक P&L साठी खर्च पीकाशी जोडा'),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: crop.isEmpty ? null : crop,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Crop', 'फसल', 'पीक')),
                  hint: Text(trLang(widget.lang, 'Select crop…', 'फसल चुनें…', 'पीक निवडा…'), style: const TextStyle(fontSize: 12)),
                  items: [
                    if (_crops.isEmpty) ...[
                      const DropdownMenuItem(value: 'soybean', child: Text('Soybean', style: TextStyle(fontSize: 12))),
                      const DropdownMenuItem(value: 'wheat', child: Text('Wheat', style: TextStyle(fontSize: 12))),
                      const DropdownMenuItem(value: 'onion', child: Text('Onion', style: TextStyle(fontSize: 12))),
                    ] else
                      ..._crops.map((c) => DropdownMenuItem(
                            value: strOf(c, ['cropId', 'crop']),
                            child: Text(strOf(c, ['crop', 'name'], 'Crop'), style: const TextStyle(fontSize: 12)),
                          )),
                  ],
                  onChanged: (v) => setDlg(() => crop = v ?? ''),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Category', 'श्रेणी', 'श्रेणी')),
                  items: categories
                      .map((c) => DropdownMenuItem(
                          value: c,
                          child: Text(c == 'Diesel/Machinery' ? 'Diesel / Machinery' : c, style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => setDlg(() => category = v ?? category),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Amount (₹)', 'राशि (₹)', 'रक्कम (₹)'), hint: trLang(widget.lang, 'e.g. 2000', 'जैसे 2000', 'उदा. 2000')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Note', 'नोट', 'टीप'),
                    hint: trLang(widget.lang, 'e.g. 2 bags DAP + 1 bag MOP', 'जैसे 2 बैग DAP + 1 बैग MOP', 'उदा. 2 पोती DAP + 1 पोती MOP'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      if (crop.isEmpty) {
                        farmerToast(
                          ctx,
                          trLang(widget.lang, 'Pick a crop to attach the expense to.',
                              'खर्च जोड़ने के लिए एक फसल चुनें।', 'खर्च जोडण्यासाठी एक पीक निवडा.'),
                          Colors.red.shade700,
                        );
                        return;
                      }
                      if ((double.tryParse(amountCtrl.text) ?? 0) <= 0) {
                        farmerToast(
                          ctx,
                          trLang(widget.lang, 'Enter an amount above zero.', 'शून्य से अधिक राशि लिखें।', 'शून्याहून जास्त रक्कम लिहा.'),
                          Colors.red.shade700,
                        );
                        return;
                      }
                      setDlg(() => busy = true);
                      try {
                        await ApiService.addPnlCropExpense(
                          crop,
                          category: category,
                          amount: double.tryParse(amountCtrl.text) ?? 0,
                          note: noteCtrl.text.trim(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Expense added to crop P&L.', 'खर्च फसल P&L में जोड़ा गया।', 'खर्च पीक P&L मध्ये जोडला.'),
                            const Color(0xFF059669),
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(busy
                  ? trLang(widget.lang, 'Saving…', 'सहेजा जा रहा है…', 'जतन होत आहे…')
                  : trLang(widget.lang, 'Add Expense', 'खर्च जोड़ें', 'खर्च जोडा')),
            ),
          ],
        ),
      ),
    );
  }
}
