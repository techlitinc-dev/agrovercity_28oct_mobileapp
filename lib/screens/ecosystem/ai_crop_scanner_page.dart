// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — AI Crop Scanner
// Web parity: /community/scan (DiseaseScanView.tsx) — upload canvas,
// optional Plot ID, multipart scan, confidence + action protocol card,
// Previous Scans history. (The farmer-menu AI Doctor desk is a separate,
// richer surface on the web.)
// ==========================================================================

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import '../../services/api_service.dart';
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
  final _plotCtrl = TextEditingController();
  bool _scanning = false;
  Map<String, dynamic>? _scan; // normalized result
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _plotCtrl.dispose();
    super.dispose();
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
      final payload = await ApiService.scanLeafPhoto(
        bytes: _bytes!,
        filename: _file?.name ?? 'leaf.jpg',
        plotId: _plotCtrl.text,
      );
      final gate = payload['gate'] is Map ? Map<String, dynamic>.from(payload['gate'] as Map) : <String, dynamic>{};
      final results = payload['results'] is List
          ? List<Map<String, dynamic>>.from((payload['results'] as List).whereType<Map>())
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _scan = {
          'scanId': strOf(payload, ['scanId', 'id']),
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
          // Optional plot tag
          TextField(
            controller: _plotCtrl,
            decoration: farmerInputDeco(
              trLang(
                widget.lang,
                'Plot ID (optional — links the scan to your farm plot)',
                'प्लॉट ID (वैकल्पिक — स्कैन को आपके खेत से जोड़ता है)',
                'प्लॉट ID (ऐच्छिक — स्कॅन तुमच्या शेताशी जोडते)',
              ),
              hint: 'e.g. plot_8f31',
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
                    strOf(top, ['disease', 'name', 'label', 'title'],
                        trLang(widget.lang, 'Unidentified pathogen', 'अज्ञात रोगजनक', 'अओळखीचा रोगजनक')),
                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
                  ),
                  if (strOf(_scan!, ['scanId']).isNotEmpty)
                    Text('Scan ID: ${strOf(_scan!, ['scanId'])}',
                        style: GoogleFonts.robotoMono(fontSize: 9.5, color: const Color(0xFF94A3B8))),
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
                        if (strOf(top, ['organic', 'organicControl', 'organicRemedy']).isNotEmpty)
                          _bullet('${trLang(widget.lang, 'Organic control', 'जैविक नियंत्रण', 'सेंद्रिय नियंत्रण')}: ${strOf(top, ['organic', 'organicControl', 'organicRemedy'])}'),
                        if (strOf(top, ['treatment', 'chemicalControl', 'chemical']).isNotEmpty)
                          _bullet('${trLang(widget.lang, 'Chemical spray', 'रासायनिक फवारणी', 'रासायनिक फवारणी')}: ${strOf(top, ['treatment', 'chemicalControl', 'chemical'])}'),
                        if (strOf(top, ['remedy', 'recommendation', 'advice']).isNotEmpty)
                          _bullet(strOf(top, ['remedy', 'recommendation', 'advice'])),
                        if (strOf(top, ['organic', 'organicControl', 'organicRemedy']).isEmpty &&
                            strOf(top, ['treatment', 'chemicalControl', 'chemical']).isEmpty &&
                            strOf(top, ['remedy', 'recommendation', 'advice']).isEmpty)
                          _bullet(trLang(
                            widget.lang,
                            'Consult a local agronomist for a spray schedule matched to your crop stage.',
                            'अपनी फसल अवस्था के अनुसार फवारणी कार्यक्रम के लिए स्थानीय कृषि विशेषज्ञ से सलाह लें।',
                            'तुमच्या पीक अवस्थेनुसार फवारणी वेळापत्रकासाठी स्थानिक कृषी तज्ज्ञांचा सल्ला घ्या.',
                          )),
                        if (results.length > 1)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${trLang(widget.lang, 'Also matched', 'इससे भी मेल खाता', 'याशीही जुळणी')}: ${results.skip(1).map((r) => strOf(r, ['disease', 'name', 'label'])).join(', ')}',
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
                  Text(trLang(widget.lang, 'Previous Scans', 'पिछले स्कैन', 'मागील स्कॅन'),
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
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
                  ..._history.take(8).map((h) {
                    final diagnosis = h['diagnosis'] is Map
                        ? Map<String, dynamic>.from(h['diagnosis'] as Map)
                        : <String, dynamic>{};
                    final confidence = h['confidence'] is num ? h['confidence'] as num : 0;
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
                                Text(strOf(diagnosis, ['disease', 'name', 'label'],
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
                  }),
              ],
            ),
          ),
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
