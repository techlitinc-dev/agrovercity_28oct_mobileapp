// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — My Land Records (7/12)
// Web parity: /farmer/712 (LandRecordsView.tsx) — Gat/Survey search, record
// cards (owner/area/crops), 7/12 PDF download, Import to Profile.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../utils/file_download.dart';
import '../farmer/farmer_page_common.dart';

class LandRecordsPage extends StatefulWidget {
  final String lang;
  const LandRecordsPage({super.key, this.lang = 'en'});

  @override
  State<LandRecordsPage> createState() => _LandRecordsPageState();
}

class _LandRecordsPageState extends State<LandRecordsPage> {
  static const Color _accent = Color(0xFF00897B);

  // Empty by default (2026-12-15) — type the survey/gat number to search.
  final _surveyCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  bool _loading = true;
  bool _searching = false;
  bool _searched = false;
  List<Map<String, dynamic>> _records = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _preload();
  }

  @override
  void dispose() {
    _surveyCtrl.dispose();
    _districtCtrl.dispose();
    super.dispose();
  }

  /// Web preloads the farmer's already-imported records on first paint.
  Future<void> _preload() async {
    setState(() => _loading = true);
    final res = await ApiService.searchLandRecordsWeb();
    if (!mounted) return;
    setState(() {
      _records = res;
      _searched = true;
      _loading = false;
    });
  }

  Future<void> _search() async {
    setState(() {
      _searching = true;
    });
    final res = await ApiService.searchLandRecordsWeb(
      surveyNumber: _surveyCtrl.text.trim(),
      district: _districtCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _records = res;
      _searched = true;
      _searching = false;
    });
  }

  Future<void> _downloadPdf(Map<String, dynamic> rec) async {
    final id = strOf(rec, ['id', '_id']);
    setState(() => _busyId = id);
    final bytes = await ApiService.downloadLandRecordPdf(id);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (bytes == null) {
      farmerToast(
        context,
        trLang(widget.lang, 'Could not download the 7/12 PDF — please try again.',
            '7/12 PDF डाउनलोड नहीं हुआ — कृपया फिर प्रयास करें।',
            '7/12 PDF डाउनलोड झाला नाही — कृपया पुन्हा प्रयत्न करा.'),
        Colors.red.shade700,
      );
      return;
    }
    downloadBytes('7-12-gat-${strOf(rec, ['surveyNumber', 'gatNumber'], id)}.pdf', bytes,
        mimeType: 'application/pdf');
    farmerToast(
      context,
      trLang(widget.lang, '7/12 PDF downloaded.', '7/12 PDF डाउनलोड हुआ।', '7/12 PDF डाउनलोड झाला.'),
      _accent,
    );
  }

  Future<void> _import(Map<String, dynamic> rec) async {
    final id = strOf(rec, ['id', '_id']);
    setState(() => _busyId = id);
    try {
      await ApiService.importLandRecord(id);
      if (mounted) {
        farmerToast(
          context,
          trLang(
            widget.lang,
            'Gat ${strOf(rec, ['surveyNumber', 'gatNumber'])} imported into your Agrovercity profile.',
            'गट ${strOf(rec, ['surveyNumber', 'gatNumber'])} आपकी Agrovercity प्रोफ़ाइल में आयात हुआ।',
            'गट ${strOf(rec, ['surveyNumber', 'gatNumber'])} तुमच्या Agrovercity प्रोफाइलमध्ये आयात झाला.',
          ),
          _accent,
        );
      }
      await _preload();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _preload,
      lang: widget.lang,
      title: trLang(widget.lang, 'My Land Records (7/12)', 'मेरे भूमि रिकॉर्ड (7/12)', 'माझे जमीन अभिलेख (7/12)'),
      subtitle: trLang(
        widget.lang,
        'Search, verify & import your 7/12 utara',
        'अपना 7/12 उतारा खोजें, सत्यापित करें और आयात करें',
        'तुमचा 7/12 उतारा शोधा, पडताळा व आयात करा',
      ),
      icon: Icons.description_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Search bar (web verbatim placeholders)
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _surveyCtrl,
                        onSubmitted: (_) => _search(),
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Enter Gat / Survey Number (e.g. 312)...',
                              'गट / सर्वे नंबर डालें (जैसे 312)...', 'गट / सर्व्हे नंबर टाका (उदा. 312)...'),
                          icon: Icons.search_rounded,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _districtCtrl,
                              onSubmitted: (_) => _search(),
                              decoration: farmerInputDeco(
                                  trLang(widget.lang, 'District (optional)', 'ज़िला (वैकल्पिक)', 'जिल्हा (ऐच्छिक)')),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: _searching ? null : _search,
                            icon: _searching
                                ? const SizedBox(
                                    width: 13, height: 13,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.search_rounded, size: 15),
                            label: Text(_searching
                                ? trLang(widget.lang, 'Searching…', 'खोजा जा रहा है…', 'शोधत आहे…')
                                : trLang(widget.lang, 'Search Digital Record', 'डिजिटल रिकॉर्ड खोजें', 'डिजिटल अभिलेख शोधा')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_searched && _records.isEmpty)
                  farmerEmptyState(
                    Icons.description_outlined,
                    trLang(widget.lang, 'No 7/12 records matched your search.',
                        'आपकी खोज से कोई 7/12 रिकॉर्ड नहीं मिला।', 'तुमच्या शोधाशी कोणतेही 7/12 अभिलेख जुळले नाहीत.'),
                    trLang(widget.lang, 'Check the Gat number or district spelling.',
                        'गट नंबर या ज़िले की वर्तनी जांचें।', 'गट नंबर किंवा जिल्ह्याची स्पेलिंग तपासा.'),
                    _accent,
                  )
                else
                  ..._records.map(_recordCard),
              ],
            ),
    );
  }

  Widget _recordCard(Map<String, dynamic> rec) {
    final id = strOf(rec, ['id', '_id']);
    final gat = strOf(rec, ['surveyNumber', 'gatNumber'], '—');
    final hissa = strOf(rec, ['subDivision', 'khataNumber']);
    final village = strOf(rec, ['village'], '—');
    final taluka = strOf(rec, ['taluka']);
    final district = strOf(rec, ['district'], '—');
    final areaHa = rec['totalAreaHa'] ?? rec['totalAreaHectares'];
    final cultivable = rec['cultivableAreaHa'] ?? rec['cultivableAreaHectares'];
    final crops = rec['cropsRegistered'] is List
        ? (rec['cropsRegistered'] as List).join(', ')
        : strOf(rec, ['cropHistory']);
    return farmerCard(
      borderColor: const Color(0xFFB2DFDB),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Gat No. $gat${hissa.isNotEmpty ? ' (Hissa $hissa)' : ''}',
                          style: GoogleFonts.inter(
                              fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                        ),
                        if (rec['isVerified'] == true)
                          farmerStatusChip(
                              trLang(widget.lang, 'Revenue Verified', 'राजस्व सत्यापित', 'महसूल सत्यापित'),
                              const Color(0xFF059669)),
                      ],
                    ),
                    Text(
                      'Village: $village, ${taluka.isNotEmpty ? 'Taluka: $taluka, ' : ''}Dist: $district',
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: _busyId == id ? null : () => _downloadPdf(rec),
                icon: const Icon(Icons.download_rounded, size: 14, color: Color(0xFF0369A1)),
                label: Text(trLang(widget.lang, '7/12 PDF', '7/12 PDF', '7/12 PDF')),
                style: _smallOutline(),
              ),
              ElevatedButton.icon(
                onPressed: _busyId == id ? null : () => _import(rec),
                icon: const Icon(Icons.input_rounded, size: 14),
                label: Text(_busyId == id
                    ? trLang(widget.lang, 'Importing…', 'आयात हो रहा है…', 'आयात होत आहे…')
                    : trLang(widget.lang, 'Import to Profile', 'प्रोफ़ाइल में आयात करें', 'प्रोफाइलमध्ये आयात करा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _miniTile(trLang(widget.lang, 'Registered Owner', 'पंजीकृत मालिक', 'नोंदणीकृत मालक'),
                  strOf(rec, ['ownerName'], '—')),
              _miniTile(trLang(widget.lang, 'Total Area', 'कुल क्षेत्रफल', 'एकूण क्षेत्रफळ'),
                  areaHa is num ? '$areaHa ${trLang(widget.lang, 'Hectares', 'हेक्टेयर', 'हेक्टर')}' : '—'),
              _miniTile(trLang(widget.lang, 'Cultivable Area', 'उपजाऊ क्षेत्रफल', 'पीकक्षम क्षेत्रफळ'),
                  cultivable is num ? '$cultivable ${trLang(widget.lang, 'Hectares', 'हेक्टेयर', 'हेक्टर')}' : '—'),
              _miniTile(trLang(widget.lang, 'Recorded Crops', 'दर्ज फसलें', 'नोंदवलेली पिके'),
                  crops.isEmpty ? '—' : crops),
            ],
          ),
        ],
      ),
    );
  }

  ButtonStyle _smallOutline() {
    return OutlinedButton.styleFrom(
      foregroundColor: const Color(0xFF475569),
      side: const BorderSide(color: Color(0xFFE2E8F0)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    );
  }

  Widget _miniTile(String label, String value) {
    return Container(
      width: 160,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
          const SizedBox(height: 2),
          Text(value,
              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        ],
      ),
    );
  }
}
