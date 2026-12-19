// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — AI Crop Scanner
// Web parity: /community/scan (DiseaseScanView.tsx) — upload canvas,
// multipart scan, confidence + action protocol card, Previous Scans
// history. (The farmer-menu AI Doctor desk is a separate, richer surface
// on the web.)
//
// 2026-12-19: the server persists every scan (POST stores, GET lists,
// DELETE removes — all live-verified). Result/history rendering was
// reading legacy key names, so cards showed "Unidentified pathogen" and
// rows looked un-stored; keys now match the API (diseaseName /
// chemicalTreatment / organicTreatment / dosage / severity), the Plot ID
// field and Scan ID line are removed, and the inline list gained a full
// Scan History view with per-scan delete.
// ==========================================================================

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import '../../services/api_service.dart';
import '../../utils/upload_guard.dart';
import '../farmer/farmer_page_common.dart';

class AiCropScannerPage extends StatefulWidget {
  final String lang;
  const AiCropScannerPage({super.key, this.lang = 'en'});

  @override
  State<AiCropScannerPage> createState() => _AiCropScannerPageState();
}

class _AiCropScannerPageState extends State<AiCropScannerPage> {
  static const Color _accent = Color(0xFFE11D48);

  XFile? _file;
  Uint8List? _bytes;
  bool _scanning = false;
  Map<String, dynamic>? _scan; // normalized result
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final rows = await ApiService.getDiseaseScans();
    if (!mounted) return;
    setState(() => _history = rows);
  }

  Future<void> _pickPhoto() async {
    // In-context source choice — the OS permission prompt fires here, at the
    // moment the user picks "Take Photo" (no upfront onboarding prompt).
    final choice = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(trLang(widget.lang, 'Choose from gallery', 'गैलरी से चुनें', 'गॅलरीतून निवडा')),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(trLang(widget.lang, 'Take Photo', 'फोटो खींचें', 'फोटो काढा')),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
          ],
        ),
      ),
    );
    if (choice == null) return;

    var source = ImageSource.gallery;
    if (choice == 'camera') {
      if (!kIsWeb) {
        final status = await ph.Permission.camera.request();
        if (!status.isGranted) {
          if (mounted) {
            farmerToast(
              context,
              status.isPermanentlyDenied
                  ? trLang(
                      widget.lang,
                      'Camera permission is blocked — enable it in Settings → Permissions & Privacy.',
                      'कैमरा अनुमति अवरुद्ध है — सेटिंग्स → Permissions & Privacy में सक्षम करें।',
                      'कॅमेरा परवानगी अवरुद्ध आहे — सेटिंग्ज → Permissions & Privacy मध्ये सक्षम करा.')
                  : trLang(widget.lang, 'Camera permission is required to take a photo.',
                      'फोटो खींचने के लिए कैमरा अनुमति आवश्यक है।', 'फोटो काढण्यासाठी कॅमेरा परवानगी आवश्यक आहे.'),
              Colors.red.shade700,
            );
          }
          return;
        }
      }
      source = ImageSource.camera;
    }

    final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _file = picked;
      _bytes = bytes;
      _scan = null;
    });
  }

  Future<void> _scanNow() async {
    if (_bytes == null || _scanning) return;
    setState(() => _scanning = true);
    try {
      // Keep the multipart under the server's 5 MB upload cap (photos are
      // re-encoded smaller when needed).
      final prepared = await prepareUploadBytes(_bytes!, _file?.name ?? 'leaf.jpg');
      final payload = await ApiService.scanLeafPhoto(
        bytes: prepared.bytes,
        filename: prepared.filename,
      );
      final gate = payload['gate'] is Map ? Map<String, dynamic>.from(payload['gate'] as Map) : <String, dynamic>{};
      final results = payload['results'] is List
          ? List<Map<String, dynamic>>.from((payload['results'] as List).whereType<Map>())
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _scan = {
          'passed': gate['passed'] == true || (gate.isEmpty && results.isNotEmpty),
          'retake': strOf(payload, ['retake']),
          'demo': payload['demo'] == true,
          'results': results,
        };
      });
      await _loadHistory();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _openHistory() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ScanHistoryPage(
          lang: widget.lang,
          initial: _history,
          onChanged: _loadHistory,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = _scan?['results'] is List
        ? List<Map<String, dynamic>>.from((_scan!['results'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final top = results.isNotEmpty ? results.first : null;
    final passed = _scan?['passed'] == true;

    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadHistory,
      lang: widget.lang,
      title: trLang(widget.lang, 'AI Crop Scanner', 'AI फसल स्कैनर', 'AI पीक स्कॅनर'),
      subtitle: trLang(
        widget.lang,
        'Upload a leaf photo — instant disease diagnosis & treatment protocol',
        'पत्ती की फोटो अपलोड करें — तुरंत रोग निदान और उपचार प्रोटोकॉल',
        'पानाचा फोटो अपलोड करा — झटपट रोग निदान व उपचार प्रोटोकॉल',
      ),
      icon: Icons.document_scanner_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Upload canvas (web verbatim states)
          Container(
            height: 230,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFCBD5E1), style: BorderStyle.solid),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (_bytes != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.memory(_bytes!, width: double.infinity, height: 230, fit: BoxFit.cover),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.photo_camera_rounded, size: 34, color: Color(0xFF64748B)),
                        const SizedBox(height: 8),
                        Text(
                          trLang(
                            widget.lang,
                            'Upload a clear close-up photo of the infected leaf',
                            'संक्रमित पत्ती की साफ़ क्लोज़-अप फोटो अपलोड करें',
                            'संसर्गित पानाचा स्पष्ट क्लोज-अप फोटो अपलोड करा',
                          ),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),
                if (_scanning)
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF022C22).withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.document_scanner_rounded, size: 40, color: Color(0xFF34D399)),
                        const SizedBox(height: 8),
                        Text(
                          trLang(widget.lang, 'Running Neural Vision Diagnostic...',
                              'न्यूरल विज़न डायग्नोस्टिक चल रहा है...', 'न्यूरल व्हिजन डायग्नोस्टिक चालू आहे...'),
                          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                  )
                else
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _pickPhoto,
                              icon: const Icon(Icons.add_photo_alternate_rounded, size: 15),
                              label: Text(_file != null
                                  ? trLang(widget.lang, 'Change Photo', 'फोटो बदलें', 'फोटो बदला')
                                  : trLang(widget.lang, 'Choose Photo', 'फोटो चुनें', 'फोटो निवडा')),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _file == null ? null : _scanNow,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: Text(_file != null
                                  ? trLang(widget.lang, 'Scan Leaf', 'पत्ती स्कैन करें', 'पान स्कॅन करा')
                                  : trLang(widget.lang, 'Select a photo first', 'पहले फोटो चुनें', 'आधी फोटो निवडा')),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Retake gate
          if (_scan != null && !passed)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                border: Border.all(color: const Color(0xFFFDE68A)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.warning_amber_rounded, size: 16, color: Color(0xFFB45309)),
                    const SizedBox(width: 6),
                    Text(trLang(widget.lang, 'Photo needs a retake', 'फोटो दोबारा लेना होगा', 'फोटो पुन्हा काढावा लागेल'),
                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF78350F))),
                  ]),
                  const SizedBox(height: 4),
                  Text(
                    strOf(_scan!, ['retake'],
                        trLang(
                          widget.lang,
                          'The image could not be analyzed. Please upload a sharper, well-lit close-up of a single leaf.',
                          'छवि का विश्लेषण नहीं हो सका। कृपया एक पत्ती की साफ़, अच्छी रोशनी वाली क्लोज़-अप फोटो अपलोड करें।',
                          'प्रतिमेचे विश्लेषण होऊ शकले नाही. कृपया एका पानाचा स्पष्ट, चांगल्या प्रकाशातील क्लोज-अप फोटो अपलोड करा.',
                        )),
                    style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF92400E)),
                  ),
                ],
              ),
            ),
          // Diagnosis result
          if (_scan != null && passed && top != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F2),
                border: Border.all(color: const Color(0xFFFECDD3)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  farmerStatusChip(
                    'Confidence: ${(((top['confidence'] is num ? top['confidence'] as num : 0) * 100) > 100 ? (top['confidence'] as num) : ((top['confidence'] is num ? top['confidence'] as num : 0) * 100)).toStringAsFixed(1)}% Match${_scan!['demo'] == true ? ' · Demo model' : ''}',
                    _accent,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strOf(top, ['diseaseName', 'disease', 'name', 'label', 'title'],
                        trLang(widget.lang, 'Unidentified pathogen', 'अज्ञात रोगजनक', 'अओळखीचा रोगजनक')),
                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
                  ),
                  if (strOf(top, ['crop']).isNotEmpty ||
                      strOf(top, ['severity']).isNotEmpty)
                    Text(
                      [
                        if (strOf(top, ['crop']).isNotEmpty) strOf(top, ['crop']),
                        if (strOf(top, ['severity']).isNotEmpty)
                          '${trLang(widget.lang, 'Severity', 'गंभीरता', 'गंभीरता')}: ${strOf(top, ['severity'])}',
                      ].join(' · '),
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                    ),
                  if (strOf(top, ['symptoms']).isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${trLang(widget.lang, 'Symptoms', 'लक्षण', 'लक्षणे')}: ${strOf(top, ['symptoms'])}',
                      style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF475569)),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFFFFE4E6)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.auto_awesome_rounded, size: 14, color: Color(0xFF059669)),
                          const SizedBox(width: 5),
                          Text(trLang(widget.lang, 'Recommended Action Protocol:', 'अनुशंसित कार्य प्रोटोकॉल:', 'शिफारस केलेला कृती प्रोटोकॉल:'),
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                        ]),
                        const SizedBox(height: 5),
                        if (strOf(top, ['organicTreatment', 'organic', 'organicControl', 'organicRemedy']).isNotEmpty)
                          _bullet('${trLang(widget.lang, 'Organic control', 'जैविक नियंत्रण', 'सेंद्रिय नियंत्रण')}: ${strOf(top, ['organicTreatment', 'organic', 'organicControl', 'organicRemedy'])}'),
                        if (strOf(top, ['chemicalTreatment', 'treatment', 'chemicalControl', 'chemical']).isNotEmpty)
                          _bullet('${trLang(widget.lang, 'Chemical spray', 'रासायनिक फवारणी', 'रासायनिक फवारणी')}: ${strOf(top, ['chemicalTreatment', 'treatment', 'chemicalControl', 'chemical'])}'),
                        if (strOf(top, ['dosage']).isNotEmpty)
                          _bullet('${trLang(widget.lang, 'Dosage', 'खुराक', 'मात्रा')}: ${strOf(top, ['dosage'])}'),
                        if (strOf(top, ['preventiveCare']).isNotEmpty)
                          _bullet('${trLang(widget.lang, 'Prevention', 'बचाव', 'प्रतिबंध')}: ${strOf(top, ['preventiveCare'])}'),
                        if (results.length > 1)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${trLang(widget.lang, 'Also matched', 'इससे भी मेल खाता', 'याशीही जुळणी')}: ${results.skip(1).map((r) => strOf(r, ['diseaseName', 'disease', 'name', 'label'])).join(', ')}',
                              style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          // Previous Scans
          farmerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  const Icon(Icons.history_rounded, size: 15, color: Color(0xFF94A3B8)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(trLang(widget.lang, 'Previous Scans', 'पिछले स्कैन', 'मागील स्कॅन'),
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                  ),
                  GestureDetector(
                    onTap: _openHistory,
                    child: Text(
                      trLang(widget.lang, 'View all', 'सभी देखें', 'सर्व पाहा'),
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF0369A1)),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                if (_history.isEmpty)
                  Text(
                    trLang(widget.lang, 'No scans yet — your diagnosis history will appear here.',
                        'अभी कोई स्कैन नहीं — आपका निदान इतिहास यहां दिखेगा।',
                        'अजून स्कॅन नाहीत — तुमचा निदान इतिहास येथे दिसेल.'),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                  )
                else
                  ..._history.take(3).map(_historyRow),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyRow(Map<String, dynamic> h) {
    final diagnosis = h['diagnosis'] is Map
        ? Map<String, dynamic>.from(h['diagnosis'] as Map)
        : h;
    final confidence = h['confidence'] is num
        ? h['confidence'] as num
        : (diagnosis['confidence'] is num ? diagnosis['confidence'] as num : 0);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strOf(diagnosis, ['diseaseName', 'disease', 'name', 'label'],
                        trLang(widget.lang, 'Scan result', 'स्कैन परिणाम', 'स्कॅन निकाल')),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                Text(
                  '${strOf(h, ['createdAt'], '—').replaceAll('T', ' ').split('.').first}${strOf(h, ['plotId']).isNotEmpty ? ' · Plot ${strOf(h, ['plotId'])}' : ''}',
                  style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
          Text('${(confidence * 100).toStringAsFixed(0)}%',
              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w900, color: _accent)),
        ],
      ),
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  ', style: TextStyle(fontSize: 11, color: Color(0xFF475569))),
          Expanded(
            child: Text(text, style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF475569))),
          ),
        ],
      ),
    );
  }
}

// ==========================================================================
// Full scan history — every stored scan with its protocol, deletable.
// ==========================================================================
class _ScanHistoryPage extends StatefulWidget {
  final String lang;
  final List<Map<String, dynamic>> initial;
  final Future<void> Function() onChanged;
  const _ScanHistoryPage({required this.lang, required this.initial, required this.onChanged});

  @override
  State<_ScanHistoryPage> createState() => _ScanHistoryPageState();
}

class _ScanHistoryPageState extends State<_ScanHistoryPage> {
  late List<Map<String, dynamic>> _rows;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _rows = List<Map<String, dynamic>>.from(widget.initial);
  }

  Future<void> _refresh() async {
    final rows = await ApiService.getDiseaseScans();
    if (!mounted) return;
    setState(() => _rows = rows);
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final id = strOf(row, ['scanId', 'id']);
    if (id.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          trLang(widget.lang, 'Delete this scan report?', 'यह स्कैन रिपोर्ट हटाएं?', 'ही स्कॅन अहवाल हटवायची?'),
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE11D48), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = id);
    try {
      await ApiService.deleteDiseaseScan(id);
      if (!mounted) return;
      farmerToast(
        context,
        trLang(widget.lang, 'Scan report deleted.', 'स्कैन रिपोर्ट हटाया गया।', 'स्कॅन अहवाल हटवला.'),
        const Color(0xFF059669),
      );
      await _refresh();
      await widget.onChanged();
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _openDetail(Map<String, dynamic> row) {
    final diagnosis = row['diagnosis'] is Map
        ? Map<String, dynamic>.from(row['diagnosis'] as Map)
        : row;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44, height: 5,
                  decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(3)),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                strOf(diagnosis, ['diseaseName', 'disease', 'name', 'label'],
                    trLang(widget.lang, 'Scan result', 'स्कैन परिणाम', 'स्कॅन निकाल')),
                style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
              ),
              const SizedBox(height: 2),
              Text(
                strOf(row, ['createdAt'], '—').replaceAll('T', ' ').split('.').first,
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
              ),
              const SizedBox(height: 10),
              for (final entry in [
                (trLang(widget.lang, 'Crop', 'फसल', 'पीक'), strOf(diagnosis, ['crop'])),
                (trLang(widget.lang, 'Confidence', 'विश्वास', 'विश्वास'), diagnosis['confidence'] is num
                    ? '${((diagnosis['confidence'] as num) * 100).toStringAsFixed(0)}%'
                    : ''),
                (trLang(widget.lang, 'Symptoms', 'लक्षण', 'लक्षणे'), strOf(diagnosis, ['symptoms'])),
                (trLang(widget.lang, 'Organic control', 'जैविक नियंत्रण', 'सेंद्रिय नियंत्रण'), strOf(diagnosis, ['organicTreatment', 'organic', 'organicControl'])),
                (trLang(widget.lang, 'Chemical spray', 'रासायनिक फवारणी', 'रासायनिक फवारणी'), strOf(diagnosis, ['chemicalTreatment', 'treatment', 'chemicalControl'])),
                (trLang(widget.lang, 'Dosage', 'खुराक', 'मात्रा'), strOf(diagnosis, ['dosage'])),
                (trLang(widget.lang, 'Prevention', 'बचाव', 'प्रतिबंध'), strOf(diagnosis, ['preventiveCare'])),
              ])
                if (entry.$2.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 110,
                          child: Text(entry.$1,
                              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF64748B))),
                        ),
                        Expanded(child: Text(entry.$2, style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF1E293B)))),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const BackButton(color: Color(0xFF0F172A)),
        title: Text(trLang(widget.lang, 'Scan History', 'स्कैन इतिहास', 'स्कॅन इतिहास'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: _rows.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 120),
                  Icon(Icons.history_rounded, size: 40, color: Colors.grey.shade300),
                  const SizedBox(height: 10),
                  Text(
                    trLang(widget.lang, 'No scans yet — scan a leaf to build your history.',
                        'अभी कोई स्कैन नहीं — इतिहास बनाने के लिए पत्ती स्कैन करें।',
                        'अजून स्कॅन नाहीत — इतिहास तयार करण्यासाठी पान स्कॅन करा.'),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: _rows.length,
                itemBuilder: (ctx, i) {
                  final row = _rows[i];
                  final diagnosis = row['diagnosis'] is Map
                      ? Map<String, dynamic>.from(row['diagnosis'] as Map)
                      : row;
                  final confidence = row['confidence'] is num
                      ? row['confidence'] as num
                      : (diagnosis['confidence'] is num ? diagnosis['confidence'] as num : 0);
                  final id = strOf(row, ['scanId', 'id']);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFFF1F5F9)),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: ListTile(
                        onTap: () => _openDetail(row),
                      title: Text(
                        strOf(diagnosis, ['diseaseName', 'disease', 'name', 'label'],
                            trLang(widget.lang, 'Scan result', 'स्कैन परिणाम', 'स्कॅन निकाल')),
                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                      ),
                      subtitle: Text(
                        '${strOf(row, ['createdAt'], '—').replaceAll('T', ' ').split('.').first}${strOf(diagnosis, ['crop']).isNotEmpty ? ' · ${strOf(diagnosis, ['crop'])}' : ''}',
                        style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${(confidence * 100).toStringAsFixed(0)}%',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFFE11D48))),
                          const SizedBox(width: 4),
                          if (_busyId == id)
                            const SizedBox(
                              width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE11D48)),
                            )
                          else
                            GestureDetector(
                              onTap: () => _delete(row),
                              child: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFF94A3B8)),
                            ),
                        ],
                      ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
