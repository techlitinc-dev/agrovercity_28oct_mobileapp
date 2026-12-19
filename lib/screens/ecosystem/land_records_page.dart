// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — My Land Records (7/12)
// Web parity: /farmer/712 (LandRecordsView.tsx) — Gat/Survey search, record
// cards (owner/area/crops), 7/12 PDF download, Import to Profile.
//
// 2026-12-19 — user-directed build-out: farmers can now UPLOAD their own
// land records (7/12 PDFs/scans) into the per-user document vault
// (POST /v1/vault/documents, docType "712"), add any number of records with
// place name + village/taluka/district (India), see them under a Record
// Holder card carrying their profile details, and download any uploaded
// PDF any time (vault download URLs are public). The vault upload API
// stores only file+docType, so record location travels in the file name
// (server/admin-visible) plus a per-user local metadata sidecar
// (StorageService, cleared on logout).
// ==========================================================================

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:google_fonts/google_fonts.dart';
import '../../models/profile_models.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../utils/file_download.dart';
import '../../utils/upload_guard.dart';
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

  // Uploaded land records (vault docType "712").
  List<VaultDocument> _uploaded = [];
  Map<String, Map<String, dynamic>> _uploadedMeta = {};
  UserModel? _holder;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _surveyCtrl.dispose();
    _districtCtrl.dispose();
    super.dispose();
  }

  /// Registry preload + the farmer's uploaded vault records + profile
  /// (record-holder card) — all in one refresh.
  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.searchLandRecordsWeb(),
      ApiService.getVaultDocuments(),
      StorageService.getAllLandRecordMeta(),
      ApiService.getUserProfile(),
    ]);
    if (!mounted) return;
    final docs = results[1] as List<VaultDocument>;
    setState(() {
      _records = results[0] as List<Map<String, dynamic>>;
      _uploaded = docs.where((d) => d.docType == '712').toList()
        ..sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
      _uploadedMeta = results[2] as Map<String, Map<String, dynamic>>;
      _holder = results[3] as UserModel;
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
    final saved = await saveBytesToDownloads(
        '7-12-gat-${strOf(rec, ['surveyNumber', 'gatNumber'], id)}.pdf', bytes,
        mimeType: 'application/pdf');
    if (!mounted) return;
    farmerToast(
      context,
      saved != null
          ? trLang(widget.lang, '7/12 PDF downloaded to your phone.',
              '7/12 PDF आपके फ़ोन में डाउनलोड हुआ।', '7/12 PDF तुमच्या फोनवर डाउनलोड झाला.')
          : trLang(widget.lang, 'Download cancelled — no file was saved.',
              'डाउनलोड रद्द — कोई फ़ाइल सहेजी नहीं गई।', 'डाउनलोड रद्द — फाइल सेव्ह झाली नाही.'),
      saved != null ? _accent : Colors.red.shade700,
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
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  // ------------------------------------------------------------------
  // Uploaded land records (vault docType "712")
  // ------------------------------------------------------------------

  Future<void> _downloadUploaded(VaultDocument doc) async {
    setState(() => _busyId = doc.id);
    final url = ApiService.absoluteMediaUrl(doc.downloadUrl ?? '');
    final bytes = url.isEmpty ? null : await ApiService.fetchFileBytes(url);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (bytes == null) {
      farmerToast(
        context,
        trLang(widget.lang, 'Could not download the record — please try again.',
            'रिकॉर्ड डाउनलोड नहीं हुआ — कृपया फिर प्रयास करें।',
            'अभिलेख डाउनलोड झाला नाही — कृपया पुन्हा प्रयत्न करा.'),
        Colors.red.shade700,
      );
      return;
    }
    final saved = await saveBytesToDownloads(doc.fileName, bytes,
        mimeType: doc.fileName.toLowerCase().endsWith('.pdf')
            ? 'application/pdf'
            : 'application/octet-stream');
    if (!mounted) return;
    farmerToast(
      context,
      saved != null
          ? trLang(widget.lang, 'Land record downloaded to your phone.',
              'भूमि रिकॉर्ड आपके फ़ोन में डाउनलोड हुआ।', 'जमीन अभिलेख तुमच्या फोनवर डाउनलोड झाला.')
          : trLang(widget.lang, 'Download cancelled — no file was saved.',
              'डाउनलोड रद्द — कोई फ़ाइल सहेजी नहीं गई।', 'डाउनलोड रद्द — फाइल सेव्ह झाली नाही.'),
      saved != null ? _accent : Colors.red.shade700,
    );
  }

  Future<void> _deleteUploaded(VaultDocument doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          trLang(widget.lang, 'Delete uploaded record "${doc.fileName}"? This cannot be undone.',
              'अपलोड किया रिकॉर्ड "${doc.fileName}" हटाएं? इसे वापस नहीं किया जा सकता।',
              'अपलोड केलेला अभिलेख "${doc.fileName}" हटवायचा? हे पूर्ववत होऊ शकत नाही.'),
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE11D48), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = doc.id);
    try {
      await ApiService.deleteVaultDocument(doc.id);
      await StorageService.removeLandRecordMeta(doc.id);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Land record deleted.', 'भूमि रिकॉर्ड हटाया गया।', 'जमीन अभिलेख हटवला.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _openUploadSheet() {
    final placeCtrl = TextEditingController();
    final gatCtrl = TextEditingController();
    final villageCtrl = TextEditingController();
    final talukaCtrl = TextEditingController();
    final districtCtrl = TextEditingController();
    _PickedUpload? picked;
    var busy = false;

    String sanitize(String s) => s
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9\u0900-\u097F._-]+'), '-')
        .replaceAll(RegExp(r'-+'), '-');

    Future<void> pickFile(StateSetter setSheet) async {
      try {
        // file_picker 13.x: static pickFiles, bytes via xFile (works on web
        // and mobile alike — never touch dart:io paths).
        final files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        );
        if (files.isEmpty) return;
        final f = files.first;
        final bytes = await f.xFile.readAsBytes();
        if (bytes.isEmpty) {
          if (mounted) {
            farmerToast(
              context,
              trLang(widget.lang, 'Could not read the picked file — try again.',
                  'चुनी गई फ़ाइल पढ़ी नहीं गई — फिर कोशिश करें।', 'निवडलेली फाइल वाचली गेली नाही — पुन्हा प्रयत्न करा.'),
              Colors.red.shade700,
            );
          }
          return;
        }
        picked = _PickedUpload(name: f.name, bytes: bytes, size: await f.xFile.length());
        if (isOversizedNonImage(picked!.size, picked!.name)) {
          // Server hard cap is 5 MB (413 FILE_TOO_LARGE, live-verified
          // 2026-12-19) and PDFs cannot be shrunk — reject up front with a
          // clear message instead of letting the server fail the upload.
          if (mounted) {
            farmerToast(
              context,
              trLang(widget.lang, 'This file is over 5 MB — please choose a smaller PDF (or a photo of the paper).',
                  'यह फ़ाइल 5 MB से बड़ी है — कृपया छोटा PDF चुनें (या कागज़ की फोटो)।',
                  'ही फाइल 5 MB पेक्षा मोठी आहे — छोटी PDF निवडा (किंवा कागदाचा फोटो).'),
              Colors.red.shade700,
            );
          }
          picked = null;
          setSheet(() {});
          return;
        }
        // Prefill location fields from a metadata-style file name
        // (712_Gat_Village_Taluka_District.ext), if present.
        final parts = (f.name.split('.').first).split('_');
        if (parts.length >= 4 && parts.first == '712') {
          if (parts[1] != '-') gatCtrl.text = parts[1];
          villageCtrl.text = parts[2];
          if (parts.length > 4) talukaCtrl.text = parts[3];
          districtCtrl.text = parts.length > 4 ? parts[4] : parts[3];
        }
        setSheet(() {});
      } catch (_) {
        // picker cancelled or unavailable
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44, height: 5,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(3)),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  trLang(widget.lang, 'Upload Land Record', 'भूमि रिकॉर्ड अपलोड करें', 'जमीन अभिलेख अपलोड करा'),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 4),
                Text(
                  trLang(widget.lang, '7/12 utara, sale deed, or a clear photo of the paper record (PDF/JPG/PNG).',
                      '7/12 उतारा, बिक्री विलेख या कागज़ी रिकॉर्ड की साफ़ फोटो (PDF/JPG/PNG)।',
                      '7/12 उतारा, विक्री पत्र किंवा कागदी अभिलेखाचा स्पष्ट फोटो (PDF/JPG/PNG).'),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: busy ? null : () => pickFile(setSheet),
                  icon: const Icon(Icons.attach_file_rounded, size: 16),
                  label: Text(
                    picked == null
                        ? trLang(widget.lang, 'Choose File (PDF / Image)', 'फ़ाइल चुनें (PDF / इमेज)', 'फाइल निवडा (PDF / प्रतिमा)')
                        : '${picked!.name} · ${(picked!.size / 1024).toStringAsFixed(0)} KB',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: const BorderSide(color: Color(0xFF80CBC4)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: placeCtrl,
                  onChanged: (_) => setSheet(() {}),
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Record place name (e.g. Home farm, river side)',
                        'रिकॉर्ड स्थान का नाम (जैसे घर का खेत, नदी किनारे)', 'अभिलेखाच्या जागेचे नाव (उदा. घरी शेत, नदीकाठचे)'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: gatCtrl,
                  onChanged: (_) => setSheet(() {}),
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Gat / Survey number (optional)', 'गट / सर्वे नंबर (वैकल्पिक)', 'गट / सर्व्हे नंबर (ऐच्छिक)'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: villageCtrl,
                  onChanged: (_) => setSheet(() {}),
                  decoration: farmerInputDeco(trLang(widget.lang, 'Village *', 'गांव *', 'गाव *')),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: talukaCtrl,
                        onChanged: (_) => setSheet(() {}),
                        decoration: farmerInputDeco(trLang(widget.lang, 'Taluka / Tehsil', 'तालुका / तहसील', 'तालुका / तहसील')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: districtCtrl,
                        onChanged: (_) => setSheet(() {}),
                        decoration: farmerInputDeco(trLang(widget.lang, 'District *', 'ज़िला *', 'जिल्हा *')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: (busy || picked == null || villageCtrl.text.trim().isEmpty || districtCtrl.text.trim().isEmpty)
                      ? null
                      : () async {
                          setSheet(() => busy = true);
                          try {
                            final gat = sanitize(gatCtrl.text);
                            // Keep the upload under the server's 5 MB cap
                            // (oversized photos are re-encoded smaller).
                            final prepared = await prepareUploadBytes(
                                picked!.bytes, picked!.name);
                            final ext = prepared.filename.contains('.')
                                ? prepared.filename.split('.').last.toLowerCase()
                                : 'pdf';
                            final name = '712_${gat.isEmpty ? '-' : gat}_'
                                '${sanitize(villageCtrl.text)}_'
                                '${sanitize(talukaCtrl.text)}_'
                                '${sanitize(districtCtrl.text)}.$ext';
                            final doc = await ApiService.uploadVaultDocument(
                              docType: '712',
                              fileName: name,
                              fileBytes: prepared.bytes,
                            );
                            await StorageService.saveLandRecordMeta(doc.id, {
                              if (placeCtrl.text.trim().isNotEmpty) 'place': placeCtrl.text.trim(),
                              if (gatCtrl.text.trim().isNotEmpty) 'gat': gatCtrl.text.trim(),
                              'village': villageCtrl.text.trim(),
                              if (talukaCtrl.text.trim().isNotEmpty) 'taluka': talukaCtrl.text.trim(),
                              'district': districtCtrl.text.trim(),
                            });
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              farmerToast(
                                context,
                                trLang(widget.lang, 'Land record uploaded.', 'भूमि रिकॉर्ड अपलोड हुआ।', 'जमीन अभिलेख अपलोड झाला.'),
                                _accent,
                              );
                            }
                            await _load();
                          } on ApiException catch (e) {
                            setSheet(() => busy = false);
                            if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                          }
                        },
                  icon: busy
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.cloud_upload_rounded, size: 16),
                  label: Text(
                    busy
                        ? trLang(widget.lang, 'Uploading…', 'अपलोड हो रहा है…', 'अपलोड होत आहे…')
                        : trLang(widget.lang, 'Upload Record', 'रिकॉर्ड अपलोड करें', 'अभिलेख अपलोड करा'),
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Build
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'My Land Records (7/12)', 'मेरे भूमि रिकॉर्ड (7/12)', 'माझे जमीन अभिलेख (7/12)'),
      subtitle: trLang(
        widget.lang,
        'Upload, search, verify & download your 7/12 utara',
        'अपना 7/12 उतारा अपलोड करें, खोजें, सत्यापित करें और डाउनलोड करें',
        'तुमचा 7/12 उतारा अपलोड करा, शोधा, पडताळा व डाउनलोड करा',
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
                if (_holder != null && _holder!.name.isNotEmpty) _holderCard(),
                if (_holder != null && _holder!.name.isNotEmpty) const SizedBox(height: 12),
                _uploadedSection(),
                const SizedBox(height: 12),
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
                if (_searched && _records.isEmpty && _uploaded.isEmpty)
                  farmerEmptyState(
                    Icons.description_outlined,
                    trLang(widget.lang, 'No 7/12 records matched your search.',
                        'आपकी खोज से कोई 7/12 रिकॉर्ड नहीं मिला।', 'तुमच्या शोधाशी कोणतेही 7/12 अभिलेख जुळले नाहीत.'),
                    trLang(widget.lang, 'Check the Gat number or district spelling, or upload your record above.',
                        'गट नंबर या ज़िले की वर्तनी जांचें, या ऊपर अपना रिकॉर्ड अपलोड करें।',
                        'गट नंबर किंवा जिल्ह्याची स्पेलिंग तपासा, किंवा वर तुमचा अभिलेख अपलोड करा.'),
                    _accent,
                  )
                else
                  ..._records.map(_recordCard),
              ],
            ),
    );
  }

  /// Record-holder identity card — every uploaded record belongs to this
  /// account's vault, so the farmer's profile details travel with them.
  Widget _holderCard() {
    final h = _holder!;
    final location = [
      strOf(h.toJson(), ['village']),
      strOf(h.toJson(), ['taluka']),
      strOf(h.toJson(), ['district']),
      strOf(h.toJson(), ['state']),
    ].where((e) => e.isNotEmpty).join(', ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF00695C), Color(0xFF00897B)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_circle_rounded, color: Colors.white, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Record Holder', 'रिकॉर्ड धारक', 'अभिलेख धारक').toUpperCase(),
                      style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFFB2DFDB)),
                    ),
                    Text(h.name,
                        style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w900, color: Colors.white)),
                    Text(
                      [h.phone, if (location.isNotEmpty) location].join(' · '),
                      style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFE0F2F1)),
                    ),
                  ],
                ),
              ),
              farmerStatusChip(
                trLang(widget.lang, '${_uploaded.length} uploaded', '${_uploaded.length} अपलोड किए', '${_uploaded.length} अपलोड केले'),
                Colors.white,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _uploadedSection() {
    return farmerCard(
      borderColor: const Color(0xFFB2DFDB),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.cloud_upload_rounded, size: 15, color: Color(0xFF00897B)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  trLang(widget.lang, 'My Uploaded Land Records', 'मेरे अपलोड किए भूमि रिकॉर्ड', 'माझे अपलोड केलेले जमीन अभिलेख'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
                ),
              ),
              Text('${_uploaded.length} ${trLang(widget.lang, 'records', 'रिकॉर्ड', 'अभिलेख')}',
                  style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _openUploadSheet,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(
                _uploaded.isEmpty
                    ? trLang(widget.lang, 'Upload Land Record', 'भूमि रिकॉर्ड अपलोड करें', 'जमीन अभिलेख अपलोड करा')
                    : trLang(widget.lang, 'Add More Records', 'और रिकॉर्ड जोड़ें', 'आणखी अभिलेख जोडा'),
                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00897B),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_uploaded.isEmpty)
            Text(
              trLang(
                widget.lang,
                'Upload your 7/12 utara or land papers once — download them any time, from anywhere.',
                'अपना 7/12 उतारा या जमीन के कागज़ एक बार अपलोड करें — कभी भी, कहीं से डाउनलोड करें।',
                'तुमचा 7/12 उतारा किंवा जमीन कागदपत्रे एकदा अपलोड करा — कधीही, कुठूनही डाउनलोड करा.',
              ),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
            )
          else
            ..._uploaded.map(_uploadedRow),
        ],
      ),
    );
  }

  Widget _uploadedRow(VaultDocument doc) {
    final meta = _uploadedMeta[doc.id] ?? {};
    final loc = [
      strOf(meta, ['gat']).isNotEmpty ? 'Gat ${strOf(meta, ['gat'])}' : '',
      strOf(meta, ['village']),
      strOf(meta, ['taluka']),
      strOf(meta, ['district']),
    ].where((e) => e.isNotEmpty).join(', ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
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
              Icon(doc.fileName.toLowerCase().endsWith('.pdf')
                  ? Icons.picture_as_pdf_rounded
                  : Icons.image_rounded, size: 18, color: const Color(0xFF00897B)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (strOf(meta, ['place']).isNotEmpty)
                      Text(strOf(meta, ['place']),
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                    Text(doc.fileName,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
                    Text(
                      '${(doc.sizeBytes / 1024).toStringAsFixed(0)} KB · ${doc.uploadedAt.toLocal().toString().split('.').first}',
                      style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (loc.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(loc, style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF0369A1))),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: _busyId == doc.id ? null : () => _downloadUploaded(doc),
                icon: const Icon(Icons.download_rounded, size: 13, color: Color(0xFF0369A1)),
                label: Text(trLang(widget.lang, 'Download', 'डाउनलोड', 'डाउनलोड')),
                style: _smallOutline(),
              ),
              OutlinedButton.icon(
                onPressed: _busyId == doc.id ? null : () => _deleteUploaded(doc),
                icon: const Icon(Icons.delete_outline_rounded, size: 13, color: Color(0xFFE11D48)),
                label: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
                style: _smallOutline(color: const Color(0xFFE11D48)),
              ),
            ],
          ),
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

  ButtonStyle _smallOutline({Color color = const Color(0xFF475569)}) {
    return OutlinedButton.styleFrom(
      foregroundColor: color,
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


/// A file chosen via file_picker with its bytes already in memory
/// (file_picker 13.x PlatformFile no longer carries them).
class _PickedUpload {
  final String name;
  final Uint8List bytes;
  final int size;

  const _PickedUpload({required this.name, required this.bytes, required this.size});
}
