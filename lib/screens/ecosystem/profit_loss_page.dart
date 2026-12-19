// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Profit & Loss
// Web parity: /farmer/pnl (PnlDashboardView.tsx) — income/expense/net cards,
// Crop-wise Economics, Break-even Calculator, Diary Analytics, Add Expense,
// Season Report.
//
// 2026-12-18 persona-aware rebuild:
// - The active persona drives the Add Expense form (farmer = crop expense,
//   transporter = trip expense, women hub = enterprise expense). The backend
//   has no expense endpoint for the remaining personas — they get a clear
//   "not available yet" state (docs/gapmodule0.md).
// - Farmer expenses post to /v1/diary/entries (the working store) because
//   /v1/pnl/crops/{crop_id}/expenses rejects every id upstream (CROP_NOT_FOUND
//   for crop-cycle ids, crop names, everything — nothing can register a PnL
//   crop). Farmer summary/crop economics read the diary analytics feed, and
//   the Season Report downloads /v1/diary/report.csv.
// - Break-even is computed locally (price = cost ÷ yield) — no server round
//   trip, no 5s timeout.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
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
  String _persona = 'farmer';
  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _diary = {};
  List<Map<String, dynamic>> _myCrops = [];
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _enterpriseLines = [];

  // Break-even — computed locally (2026-12-18): break-even price = cost/yield.
  final _beCostsCtrl = TextEditingController();
  final _beYieldCtrl = TextEditingController();
  final _bePriceCtrl = TextEditingController();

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
    _bePriceCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = await StorageService.getUser();
    final persona = user?.activeProfile ?? 'farmer';
    try {
      switch (persona) {
        case 'farmer':
          final results = await Future.wait([
            ApiService.getPnlSummary(),
            ApiService.getMyCropsData(),
            ApiService.getDiaryAnalyticsSummary(),
          ]);
          _summary = results[0] as Map<String, dynamic>;
          _myCrops = results[1] as List<Map<String, dynamic>>;
          _diary = results[2] as Map<String, dynamic>;
        case 'transporter':
          final results = await Future.wait([
            ApiService.getPnlSummary(),
            ApiService.getTransportBookings(),
          ]);
          _summary = results[0] as Map<String, dynamic>;
          _bookings = results[1] as List<Map<String, dynamic>>;
        case 'womenShg':
          final results = await Future.wait([
            ApiService.getPnlSummary(),
            ApiService.getHomeEnterprise(),
          ]);
          _summary = results[0];
          final ent = results[1];
          _enterpriseLines = ent['lines'] is List
              ? List<Map<String, dynamic>>.from((ent['lines'] as List).whereType<Map>())
              : [];
        default:
          _summary = await ApiService.getPnlSummary();
      }
    } catch (_) {
      // Keep the last good data — the getters fall back to empty maps/lists.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    _persona = persona;
  }

  // Farmer summary cards read the diary analytics totals — the /v1/pnl store
  // is disconnected upstream (always zero, docs/gapmodule0.md).
  num get _totalIncome {
    final t = _diary['totals'];
    if (t is Map && t['income'] is num) return t['income'] as num;
    return _summary['totalIncome'] is num
        ? _summary['totalIncome'] as num
        : (_summary['income'] is num
            ? _summary['income'] as num
            : (_summary['grossIncome'] is num ? _summary['grossIncome'] as num : 0));
  }

  num get _totalExpense {
    final t = _diary['totals'];
    if (t is Map && t['expense'] is num) return t['expense'] as num;
    return _summary['totalExpense'] is num
        ? _summary['totalExpense'] as num
        : (_summary['expenses'] is num
            ? _summary['expenses'] as num
            : (_summary['productionCost'] is num ? _summary['productionCost'] as num : 0));
  }

  List<Map<String, dynamic>> get _byCrop => _diary['byCrop'] is List
      ? List<Map<String, dynamic>>.from((_diary['byCrop'] as List).whereType<Map>())
      : [];

  Map<String, dynamic>? _breakEvenResult() {
    final cost = double.tryParse(_beCostsCtrl.text) ?? 0;
    final yieldQ = double.tryParse(_beYieldCtrl.text) ?? 0;
    final price = double.tryParse(_bePriceCtrl.text) ?? 0;
    if (cost <= 0 || yieldQ <= 0) return null;
    return {
      'price': cost / yieldQ,
      if (price > 0) 'yield': cost / price,
      if (price > 0) 'margin': price - (cost / yieldQ),
    };
  }

  Future<void> _downloadReport() async {
    if (_persona != 'farmer') {
      farmerToast(
        context,
        trLang(widget.lang, 'Season report is available for the farmer persona.',
            'सीज़न रिपोर्ट किसान पर्सोना के लिए उपलब्ध है।', 'हंगाम अहवाल शेतकरी व्यक्तिमत्वासाठी उपलब्ध आहे.'),
        Colors.red.shade700,
      );
      return;
    }
    final bytes = await ApiService.downloadDiaryReportCsv();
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
    final saved = await saveBytesToDownloads('season-report.csv', bytes,
        mimeType: 'text/csv');
    if (!mounted) return;
    farmerToast(
      context,
      saved != null
          ? trLang(widget.lang, 'Season report downloaded to your phone.',
              'सीज़न रिपोर्ट आपके फ़ोन में डाउनलोड हुई।', 'हंगाम अहवाल तुमच्या फोनवर डाउनलोड झाला.')
          : trLang(widget.lang, 'Download cancelled — no file was saved.',
              'डाउनलोड रद्द — कोई फ़ाइल सहेजी नहीं गई।', 'डाउनलोड रद्द — फाइल सेव्ह झाली नाही.'),
      saved != null ? const Color(0xFF059669) : Colors.red.shade700,
    );
  }

  @override
  Widget build(BuildContext context) {
    final netProfit = _totalIncome - _totalExpense;
    final isFarmer = _persona == 'farmer';
    final beResult = _breakEvenResult();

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
                        label: Text(_addExpenseLabel()),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                      ),
                    ),
                    if (isFarmer) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _downloadReport,
                          icon: const Icon(Icons.download_rounded, size: 15),
                          label: Text(trLang(widget.lang, 'Season Report', 'सीज़न रिपोर्ट', 'हंगाम अहवाल')),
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
                  ],
                ),
                const SizedBox(height: 12),
                // Summary cards
                _summaryCard(
                  trLang(widget.lang, 'Total Income', 'कुल आय', 'एकूण उत्पन्न'),
                  _inr(_totalIncome),
                  trLang(widget.lang, 'Crop sales, subsidies & other income', 'फसल बिक्री, सब्सिडी और अन्य आय', 'पीक विक्री, सबसिडी व इतर उत्पन्न'),
                  const Color(0xFF047857),
                  Icons.north_east_rounded,
                ),
                const SizedBox(height: 8),
                _summaryCard(
                  trLang(widget.lang, 'Total Expenses', 'कुल खर्च', 'एकूण खर्च'),
                  _inr(_totalExpense),
                  trLang(widget.lang, 'Inputs, labor, machinery & diesel', 'इनपुट, मजदूरी, मशीनरी और डीज़ल', 'इनपुट, मजुरी, यंत्रसामग्री व डिझेल'),
                  const Color(0xFFBE123C),
                  Icons.trending_down_rounded,
                ),
                const SizedBox(height: 8),
                _summaryCard(
                  trLang(widget.lang, 'Net Profit', 'निव्वळ लाभ', 'निव्वळ नफा'),
                  _inr(netProfit),
                  trLang(widget.lang, 'Across all recorded activity', 'सभी दर्ज गतिविधि में', 'सर्व नोंदवलेल्या क्रियाकलापांमध्ये'),
                  netProfit >= 0 ? const Color(0xFF0F172A) : const Color(0xFFBE123C),
                  Icons.trending_up_rounded,
                ),
                const SizedBox(height: 12),
                // Crop-wise Economics (farmer — diary byCrop feed)
                if (isFarmer)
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
                        if (_byCrop.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              trLang(
                                widget.lang,
                                'Add expenses against your crops to see per-crop profit.',
                                'प्रति-फसल लाभ देखने के लिए अपनी फसलों पर खर्च जोड़ें।',
                                'प्रति-पीक नफा पाहण्यासाठी आपल्या पिकांवर खर्च जोडा.',
                              ),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                            ),
                          )
                        else
                          ..._byCrop.map((c) {
                            final income = c['income'] is num ? c['income'] as num : 0;
                            final expense = c['expense'] is num ? c['expense'] as num : 0;
                            final profit = c['net'] is num ? c['net'] as num : income - expense;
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
                                        child: Text(strOf(c, ['cropName', 'crop', 'name'], trLang(widget.lang, 'Crop', 'फसल', 'पीक')),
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
                                    '${trLang(widget.lang, 'Income', 'आय', 'उत्पन्न')} ${_inr(income)} · ${trLang(widget.lang, 'Expense', 'खर्च', 'खर्च')} ${_inr(expense)}',
                                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                if (isFarmer) const SizedBox(height: 12),
                // Break-even Calculator (local math — no server round trip)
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
                      TextField(
                        controller: _beCostsCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: farmerInputDeco(trLang(widget.lang, 'Total Cost (₹)', 'कुल लागत (₹)', 'एकूण खर्च (₹)'), hint: trLang(widget.lang, 'e.g. 60000', 'जैसे 60000', 'उदा. 60000')),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _beYieldCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: farmerInputDeco(trLang(widget.lang, 'Expected Yield (q)', 'अपेक्षित उपज (q)', 'अपेक्षित उत्पादन (q)'), hint: trLang(widget.lang, 'e.g. 20', 'जैसे 20', 'उदा. 20')),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _bePriceCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: farmerInputDeco(trLang(widget.lang, 'Expected Price (₹/q)', 'अपेक्षित भाव (₹/q)', 'अपेक्षित भाव (₹/q)'), hint: trLang(widget.lang, 'e.g. 3500 (optional)', 'जैसे 3500 (वैकल्पिक)', 'उदा. 3500 (ऐच्छिक)')),
                            ),
                          ),
                        ],
                      ),
                      if (beResult != null) ...[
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
                                      '${_inr(beResult['price'] as num)}/q',
                                    ),
                                  ),
                                  if (beResult['yield'] is num)
                                    Expanded(
                                      child: _beTile(
                                        trLang(widget.lang, 'Break-even Yield', 'ब्रेक-ईवन उपज', 'ब्रेक-ईव्हन उत्पादन'),
                                        '${(beResult['yield'] as num).toStringAsFixed(1)} q',
                                      ),
                                    ),
                                ],
                              ),
                              if (beResult['margin'] is num) ...[
                                const SizedBox(height: 6),
                                _beTile(
                                  trLang(widget.lang, 'Margin at Expected Price', 'अपेक्षित भाव पर मार्जिन', 'अपेक्षित भावावर मार्जिन'),
                                  '${beResult['margin'] as num >= 0 ? '+' : ''}${_inr(beResult['margin'] as num)}/q',
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (isFarmer) ...[
                        const Divider(height: 20, color: Color(0xFFF1F5F9)),
                        Text(trLang(widget.lang, 'Diary Analytics', 'डायरी एनालिटिक्स', 'डायरी ॲनालिटिक्स'),
                            style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                        const SizedBox(height: 6),
                        _diary['totals'] is Map
                            ? Row(
                                children: [
                                  Expanded(
                                      child: _beTile(
                                          trLang(widget.lang, 'Entries', 'एंट्री', 'नोंदी'),
                                          '${_diary['totals']['entryCount'] ?? 0}')),
                                  Expanded(
                                      child: _beTile(
                                          trLang(widget.lang, 'Updated', 'अपडेटेड', 'अपडेटेड'),
                                          strOf(_diary, ['asOf', 'generatedAt'], '—').split('T').first)),
                                ],
                              )
                            : Text(
                                trLang(widget.lang, 'Diary analytics unavailable.', 'डायरी एनालिटिक्स उपलब्ध नहीं।', 'डायरी ॲनालिटिक्स उपलब्ध नाही.'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                              ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  String _addExpenseLabel() {
    return switch (_persona) {
      'farmer' => trLang(widget.lang, 'Add Crop Expense', 'फसल खर्च जोड़ें', 'पीक खर्च जोडा'),
      'transporter' => trLang(widget.lang, 'Add Trip Expense', 'ट्रिप खर्च जोड़ें', 'ट्रिप खर्च जोडा'),
      'womenShg' => trLang(widget.lang, 'Add Expense', 'खर्च जोड़ें', 'खर्च जोडा'),
      _ => trLang(widget.lang, 'Add Expense', 'खर्च जोड़ें', 'खर्च जोडा'),
    };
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
    switch (_persona) {
      case 'farmer':
        _openFarmerExpenseDialog();
      case 'transporter':
        _openTransporterExpenseDialog();
      case 'womenShg':
        _openWomenExpenseDialog();
      default:
        farmerToast(
          context,
          trLang(
            widget.lang,
            'Expense entry is not available for this persona yet.',
            'इस पर्सोना के लिए खर्च एंट्री अभी उपलब्ध नहीं है।',
            'या व्यक्तिमत्वासाठी खर्च नोंद अद्याप उपलब्ध नाही.',
          ),
          Colors.red.shade700,
        );
    }
  }

  // Farmer — crop expense stored as a diary expense entry (the working
  // backend store) against a crop the farmer actually added in My Crops.
  void _openFarmerExpenseDialog() {
    String cropId = '';
    String category = 'Fertilizers';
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
                if (_myCrops.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      trLang(widget.lang, 'No crops yet — add a crop in My Crops first, then attach expenses here.',
                          'अभी कोई फसल नहीं — पहले My Crops में फसल जोड़ें, फिर यहाँ खर्च जोड़ें।',
                          'अद्याप पीक नाही — आधी My Crops मध्ये पीक जोडा, मग येथे खर्च जोडा.'),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFFB45309)),
                    ),
                  )
                else ...[
                  Text(
                    trLang(widget.lang, 'Attach an expense to one of your crops for accurate per-crop P&L',
                        'सटीक प्रति-फसल P&L के लिए खर्च को अपनी फसल से जोड़ें', 'अचूक प्रति-पीक P&L साठी खर्च आपल्या पीकाशी जोडा'),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: cropId.isEmpty ? null : cropId,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Crop', 'फसल', 'पीक')),
                    hint: Text(trLang(widget.lang, 'Select crop…', 'फसल चुनें…', 'पीक निवडा…'), style: const TextStyle(fontSize: 12)),
                    items: _myCrops
                        .map((c) => DropdownMenuItem(
                              value: strOf(c, ['id', 'cycleId', 'cropCycleId']),
                              child: Text(strOf(c, ['crop', 'name'], trLang(widget.lang, 'Crop', 'फसल', 'पीक')),
                                  style: const TextStyle(fontSize: 12)),
                            ))
                        .where((i) => (i.value ?? '').isNotEmpty)
                        .toList(),
                    onChanged: (v) => setDlg(() => cropId = v ?? ''),
                  ),
                  const SizedBox(height: 10),
                ],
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
              onPressed: (busy || _myCrops.isEmpty)
                  ? null
                  : () async {
                      if (cropId.isEmpty) {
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
                        final cropName = strOf(
                            _myCrops.firstWhere((c) => strOf(c, ['id', 'cycleId', 'cropCycleId']) == cropId),
                            ['crop', 'name'],
                            'Crop');
                        await ApiService.createDiaryEntry({
                          'title': '$category · $cropName',
                          'category': category,
                          'type': 'expense',
                          'amount': double.tryParse(amountCtrl.text) ?? 0,
                          'date': DateTime.now().toIso8601String().substring(0, 10),
                          'cropName': cropName,
                          if (noteCtrl.text.trim().isNotEmpty) 'notes': noteCtrl.text.trim(),
                        });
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

  // Transporter — expense booked against one of the transporter's trips.
  void _openTransporterExpenseDialog() {
    String bookingId = '';
    String category = 'Diesel';
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var busy = false;
    final categories = ['Diesel', 'Tolls', 'Driver Batta', 'Maintenance', 'Tyre & Repairs', 'Loading/Unloading', 'Other'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Add Trip Expense', 'ट्रिप खर्च जोड़ें', 'ट्रिप खर्च जोडा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_bookings.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      trLang(widget.lang, 'No trips yet — expenses can be attached once you have bookings.',
                          'अभी कोई ट्रिप नहीं — बुकिंग मिलने के बाद खर्च जोड़े जा सकते हैं।',
                          'अद्याप ट्रिप नाही — बुकिंग मिळाल्यावर खर्च जोडता येतो.'),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFFB45309)),
                    ),
                  )
                else ...[
                  Text(
                    trLang(widget.lang, 'Attach an expense to one of your trips.',
                        'अपनी एक ट्रिप पर खर्च जोड़ें।', 'आपल्या एका ट्रिपवर खर्च जोडा.'),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: bookingId.isEmpty ? null : bookingId,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Trip', 'ट्रिप', 'ट्रिप')),
                    hint: Text(trLang(widget.lang, 'Select trip…', 'ट्रिप चुनें…', 'ट्रिप निवडा…'), style: const TextStyle(fontSize: 12)),
                    items: _bookings
                        .map((b) => DropdownMenuItem(
                              value: strOf(b, ['id', 'bookingId']),
                              child: Text(
                                '${strOf(b, ['pickup', 'pickupLocation', 'from'], '—')} ➔ ${strOf(b, ['drop', 'dropLocation', 'to'], '—')}',
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .where((i) => (i.value ?? '').isNotEmpty)
                        .toList(),
                    onChanged: (v) => setDlg(() => bookingId = v ?? ''),
                  ),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<String>(
                  initialValue: category,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Category', 'श्रेणी', 'श्रेणी')),
                  items: categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => setDlg(() => category = v ?? category),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Amount (₹)', 'राशि (₹)', 'रक्कम (₹)'), hint: trLang(widget.lang, 'e.g. 1500', 'जैसे 1500', 'उदा. 1500')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Note', 'नोट', 'टीप'),
                    hint: trLang(widget.lang, 'e.g. diesel at pump near toll', 'जैसे टोल के पास पंप पर डीज़ल', 'उदा. टोलजवळ पंपावर डिझेल'),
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
              onPressed: (busy || _bookings.isEmpty)
                  ? null
                  : () async {
                      if (bookingId.isEmpty) {
                        farmerToast(
                          ctx,
                          trLang(widget.lang, 'Pick a trip to attach the expense to.',
                              'खर्च जोड़ने के लिए एक ट्रिप चुनें।', 'खर्च जोडण्यासाठी एक ट्रिप निवडा.'),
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
                        await ApiService.addTransportExpense(bookingId, {
                          'category': category,
                          'amount': double.tryParse(amountCtrl.text) ?? 0,
                          if (noteCtrl.text.trim().isNotEmpty) 'notes': noteCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Trip expense added.', 'ट्रिप खर्च जोड़ा गया।', 'ट्रिप खर्च जोडला.'),
                            const Color(0xFF059669),
                          );
                        }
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

  // Women Hub — expense booked against one of the SHG's enterprise product
  // lines (POST /v1/women/home-enterprise/{line_id}/expenses).
  void _openWomenExpenseDialog() {
    String lineId = '';
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Add Expense', 'खर्च जोड़ें', 'खर्च जोडा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_enterpriseLines.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      trLang(widget.lang, 'No enterprise lines yet — create a product line in Woman Hub first.',
                          'अभी कोई एंटरप्राइज़ लाइन नहीं — पहले Woman Hub में प्रोडक्ट लाइन बनाएँ।',
                          'अद्याप एंटरप्राइझ लाइन नाही — आधी Woman Hub मध्ये प्रोडक्ट लाइन बनवा.'),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFFB45309)),
                    ),
                  )
                else ...[
                  Text(
                    trLang(widget.lang, 'Attach an expense to one of your enterprise product lines.',
                        'अपनी एक एंटरप्राइज़ प्रोडक्ट लाइन पर खर्च जोड़ें।', 'आपल्या एका एंटरप्राइझ प्रोडक्ट लाइनवर खर्च जोडा.'),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: lineId.isEmpty ? null : lineId,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Product line', 'प्रोडक्ट लाइन', 'प्रोडक्ट लाइन')),
                    hint: Text(trLang(widget.lang, 'Select product line…', 'प्रोडक्ट लाइन चुनें…', 'प्रोडक्ट लाइन निवडा…'), style: const TextStyle(fontSize: 12)),
                    items: _enterpriseLines
                        .map((l) => DropdownMenuItem(
                              value: strOf(l, ['id', 'lineId', '_id']),
                              child: Text(strOf(l, ['product', 'name'], trLang(widget.lang, 'Product line', 'प्रोडक्ट लाइन', 'प्रोडक्ट लाइन')),
                                  style: const TextStyle(fontSize: 12)),
                            ))
                        .where((i) => (i.value ?? '').isNotEmpty)
                        .toList(),
                    onChanged: (v) => setDlg(() => lineId = v ?? ''),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Amount (₹)', 'राशि (₹)', 'रक्कम (₹)'), hint: trLang(widget.lang, 'e.g. 800', 'जैसे 800', 'उदा. 800')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Note', 'नोट', 'टीप'),
                    hint: trLang(widget.lang, 'e.g. jars & labels', 'जार और लेबल', 'जार व लेबल'),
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
              onPressed: (busy || _enterpriseLines.isEmpty)
                  ? null
                  : () async {
                      if (lineId.isEmpty) {
                        farmerToast(
                          ctx,
                          trLang(widget.lang, 'Pick a product line to attach the expense to.',
                              'खर्च जोड़ने के लिए एक प्रोडक्ट लाइन चुनें।', 'खर्च जोडण्यासाठी एक प्रोडक्ट लाइन निवडा.'),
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
                            const Color(0xFF059669),
                          );
                        }
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(busy
                  ? trLang(widget.lang, 'Saving…', 'सहेजा जा रहा है…', 'जतन होत आहे…')
                  : trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }
}
