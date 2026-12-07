// ==========================================================================
// LANDLORD PAGE (docs/05) — Land Verification
// Web parity: /landlord/verification — pick one of my listings, search the
// 7/12 record (GET /v1/land-records/search), import it, submit the document
// URLs (POST …/documents {urls}) and run the verification
// (POST …/verify-documents {approved, reason?}).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class LandVerificationPage extends StatefulWidget {
  final String lang;
  const LandVerificationPage({super.key, this.lang = 'en'});

  @override
  State<LandVerificationPage> createState() => _LandVerificationPageState();
}

class _LandVerificationPageState extends State<LandVerificationPage> {
  static const Color _accent = Color(0xFF00897B);

  bool _loadingListings = true;
  List<Map<String, dynamic>> _listings = [];
  Map<String, dynamic>? _selected;
  bool _busy = false;

  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _records = [];
  bool _searching = false;
  bool _searched = false;

  final _urlsCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  bool _approved = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _urlsCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadingListings = true);
    final rows = await ApiService.getMyLandListings();
    if (!mounted) return;
    setState(() {
      _listings = rows;
      _loadingListings = false;
    });
  }

  Future<void> _searchRecords() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 2) {
      farmerToast(
        context,
        trLang(widget.lang, 'Type a village, owner name or gat number.',
            'गांव, मालिक का नाम या गाट नंबर लिखें।', 'गाव, मालकाचे नाव वा गाट क्रमांक लिहा.'),
        const Color(0xFF0369A1),
      );
      return;
    }
    setState(() {
      _searching = true;
      _searched = false;
    });
    try {
      final rows = await ApiService.searchLandRecords(query: q);
      if (!mounted) return;
      setState(() {
        _records = rows;
        _searching = false;
        _searched = true;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _searching = false);
        farmerToast(context, e.message, Colors.red.shade700);
      }
    }
  }

  Future<void> _importRecord(Map<String, dynamic> rec) async {
    final id = strOf(rec, ['id', 'recordId']);
    setState(() => _busy = true);
    try {
      await ApiService.importLandRecord(id);
      if (!mounted) return;
      farmerToast(
        context,
        trLang(
          widget.lang,
          '7/12 record "${strOf(rec, ['gatNumber'])}" imported — add its document URL below and submit.',
          '7/12 रिकॉर्ड "${strOf(rec, ['gatNumber'])}" इम्पोर्ट हुआ — नीचे उसका दस्तावेज़ URL जोड़कर सबमिट करें।',
          '7/12 रेकॉर्ड "${strOf(rec, ['gatNumber'])}" इम्पोर्ट झाले — खाली त्याचे दस्तावेज URL टाकून सबमिट करा.',
        ),
        const Color(0xFF0369A1),
      );
      final pdfUrl = '/v1/land-records/$id/pdf';
      if (_urlsCtrl.text.trim().isEmpty) _urlsCtrl.text = pdfUrl;
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<String> get _urls => _urlsCtrl.text
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  Future<void> _submitDocuments() async {
    if (_selected == null) return;
    if (_urls.isEmpty) {
      farmerToast(
        context,
        trLang(widget.lang, 'Add at least one document URL.', 'कम से कम एक दस्तावेज़ URL जोड़ें।', 'किमान एक दस्तावेज URL जोडा.'),
        Colors.red.shade700,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.submitLandDocuments(
          strOf(_selected!, ['id', 'listingId', '_id']), _urls);
      if (!mounted) return;
      farmerToast(
        context,
        trLang(widget.lang, 'Documents submitted for verification.', 'सत्यापन हेतु दस्तावेज़ सबमिट हुए।', 'पडताळणीसाठी दस्तावेजे सबमिट झाली.'),
        const Color(0xFF059669),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_selected == null) return;
    if (!_approved && _reasonCtrl.text.trim().isEmpty) {
      farmerToast(
        context,
        trLang(widget.lang, 'Give a reason when not approving.', 'अस्वीकृति पर कारण दें।', 'नाकारताना कारण द्या.'),
        Colors.red.shade700,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.verifyLandDocuments(
        strOf(_selected!, ['id', 'listingId', '_id']),
        approved: _approved,
        reason: _reasonCtrl.text.trim().isEmpty ? null : _reasonCtrl.text.trim(),
      );
      if (!mounted) return;
      farmerToast(
        context,
        trLang(
          widget.lang,
          _approved ? 'Land documents approved — listing Verified.' : 'Verification rejected.',
          _approved ? 'भूमि दस्तावेज़ स्वीकृत — लिस्टिंग सत्यापित।' : 'सत्यापन अस्वीकृत।',
          _approved ? 'जमीन दस्तावेजे मान्य — लिस्टिंग पडताळलेली.' : 'पडताळणी नाकारले.',
        ),
        _approved ? const Color(0xFF059669) : Colors.red.shade700,
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedId =
        _selected == null ? '' : strOf(_selected!, ['id', 'listingId', '_id']);
    final verified = _selected != null &&
        (strOf(_selected!, ['landDocumentsStatus']).toLowerCase() == 'verified' ||
            _selected!['verified'] == true);

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Land Verification', 'भूमि सत्यापन', 'जमीन पडताळणी'),
      subtitle: trLang(
        widget.lang,
        'Verify plot ownership with 7/12 records',
        '7/12 रिकॉर्ड से स्वामित्व सत्यापित करें',
        '7/12 रेकॉर्डने मालकी पडताळा',
      ),
      icon: Icons.verified_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Step 1 — pick a listing
          farmerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '1. ${trLang(widget.lang, 'Choose your listing', 'अपनी लिस्टिंग चुनें', 'तुमची लिस्टिंग निवडा')}',
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                ),
                const SizedBox(height: 6),
                if (_loadingListings)
                  Text(trLang(widget.lang, 'Loading listings…', 'लिस्टिंग लोड हो रही हैं…', 'लिस्टिंग लोड होत आहेत…'),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)))
                else if (_listings.isEmpty)
                  Text(
                    trLang(widget.lang, 'No listings yet — post a land request first.',
                        'अभी कोई लिस्टिंग नहीं — पहले भूमि अनुरोध पोस्ट करें।', 'अजून लिस्टिंग नाहीत — आधी जमीन विनंती पोस्ट करा.'),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: selectedId.isEmpty ? null : selectedId,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Listing', 'लिस्टिंग', 'लिस्टिंग')),
                    items: _listings
                        .map((l) => DropdownMenuItem(
                              value: strOf(l, ['id', 'listingId', '_id']),
                              child: Text(
                                [
                                  strOf(l, ['village']),
                                  '${l['areaAcres'] ?? l['acres'] ?? '—'} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')}',
                                ].join(' · '),
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() {
                      _selected = _listings.firstWhere(
                          (l) => strOf(l, ['id', 'listingId', '_id']) == v);
                    }),
                  ),
                if (_selected != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      farmerStatusChip(
                        verified
                            ? trLang(widget.lang, 'VERIFIED', 'सत्यापित', 'पडताळलेले')
                            : trLang(widget.lang, 'UNVERIFIED', 'असत्यापित', 'न पडताळलेले'),
                        verified ? const Color(0xFF059669) : const Color(0xFFB45309),
                      ),
                      const SizedBox(width: 6),
                      if (strOf(_selected!, ['landDocumentsStatus']).isNotEmpty &&
                          strOf(_selected!, ['landDocumentsStatus']).toLowerCase() != 'verified')
                        farmerStatusChip(
                          strOf(_selected!, ['landDocumentsStatus']).toUpperCase(),
                          const Color(0xFF64748B),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Step 2 — 7/12 search + import
          farmerCard(
            borderColor: const Color(0xFFB2DFDB),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '2. ${trLang(widget.lang, 'Find your 7/12 record', 'अपना 7/12 रिकॉर्ड खोजें', 'तुमचा 7/12 रेकॉर्ड शोधा')}',
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onSubmitted: (_) => _searchRecords(),
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Village / owner / gat no…', 'गांव / मालिक / गाट नं…', 'गाव / मालक / गाट क्र…'),
                          icon: Icons.search_rounded,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _searching ? null : _searchRecords,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text(_searching
                          ? trLang(widget.lang, '…', '…', '…')
                          : trLang(widget.lang, 'Search', 'खोजें', 'शोधा')),
                    ),
                  ],
                ),
                if (_searched && _records.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      trLang(widget.lang, 'No 7/12 records match that search.', 'इस खोज से कोई 7/12 रिकॉर्ड नहीं मिला।', 'या शोधाशी कोणतेही 7/12 रेकॉर्ड जुळले नाही.'),
                      style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                    ),
                  ),
                ..._records.take(4).map((r) => Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${trLang(widget.lang, 'Gat', 'गाट', 'गाट')} ${strOf(r, ['gatNumber'])} · ${strOf(r, ['village'])}',
                                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                                ),
                                Text(
                                  [
                                    strOf(r, ['ownerName']),
                                    if (r['totalAreaHectares'] is num)
                                      '${((r['totalAreaHectares'] as num) * 2.471).toStringAsFixed(2)} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')}',
                                  ].where((e) => e.isNotEmpty).join(' · '),
                                  style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _busy ? null : () => _importRecord(r),
                            style: TextButton.styleFrom(
                              foregroundColor: _accent,
                              textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                            ),
                            child: Text(trLang(widget.lang, 'Import', 'इम्पोर्ट', 'इम्पोर्ट')),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),

          // Step 3 — submit documents
          farmerCard(
            borderColor: const Color(0xFFB2DFDB),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '3. ${trLang(widget.lang, 'Submit documents', 'दस्तावेज़ सबमिट करें', 'दस्तावेजे सबमिट करा')}',
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _urlsCtrl,
                  minLines: 2,
                  maxLines: 3,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Document URLs (comma-separated)', 'दस्तावेज़ URLs (कॉमा-अलग)', 'दस्तावेज URLs (स्वल्पविराम-विभक्त)'),
                    hint: '/v1/land-records/rec-312/pdf',
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: (_busy || _selected == null) ? null : _submitDocuments,
                    icon: const Icon(Icons.upload_file_rounded, size: 15),
                    label: Text(trLang(widget.lang, 'Submit Documents', 'दस्तावेज़ सबमिट करें', 'दस्तावेजे सबमिट करा')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Step 4 — verify
          farmerCard(
            borderColor: const Color(0xFFB2DFDB),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '4. ${trLang(widget.lang, 'Run verification', 'सत्यापन चलाएं', 'पडताळणी चालवा')}',
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _approved,
                    activeThumbColor: const Color(0xFF059669),
                    title: Text(
                      trLang(widget.lang, 'Documents approved', 'दस्तावेज़ स्वीकृत', 'दस्तावेजे मान्य'),
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    onChanged: (v) => setState(() => _approved = v),
                  ),
                ),
                if (!_approved)
                  TextField(
                    controller: _reasonCtrl,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Rejection reason', 'अस्वीकृति कारण', 'नाकारण्याचे कारण')),
                  ),
                if (!_approved) const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: (_busy || _selected == null) ? null : _verify,
                    icon: Icon(_approved ? Icons.verified_user_rounded : Icons.cancel_outlined, size: 15),
                    label: Text(_approved
                        ? trLang(widget.lang, 'Approve & Mark Verified', 'स्वीकृत करें व सत्यापित करें', 'मान्य करा व पडताळा')
                        : trLang(widget.lang, 'Reject Verification', 'सत्यापन अस्वीकृत करें', 'पडताळणी नाकारा')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _approved ? const Color(0xFF059669) : const Color(0xFFE11D48),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
