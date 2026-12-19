// ==========================================================================
// FARMER PAGE (docs/02) — AI Doctor, web `/farmer/crop-doctor` parity
// 3-step diagnosis desk: scan mode → leaf photo → crop, live
// POST /v1/advisory/disease-scan, treatment plan, recent field scans.
// ==========================================================================

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../../utils/file_download.dart';
import 'farmer_page_common.dart';

const _kEmerald = Color(0xFF059669);
const _kEmeraldDark = Color(0xFF065F46);
const _kMaxPhotoBytes = 5 * 1024 * 1024; // web: JPEG/PNG up to 5 MB

class _ScanMode {
  final String id;
  final String label;
  final String hindi;
  final String hint;
  final IconData icon;
  const _ScanMode(this.id, this.label, this.hindi, this.hint, this.icon);
}

// Web SCAN_MODES verbatim (AiCropDoctorView.tsx)
const _scanModes = [
  _ScanMode('disease', 'Leaf Disease', 'पत्ती रोग', 'Spots, blight, rust, mildew', Icons.eco_rounded),
  _ScanMode('pest', 'Insect / Pest', 'कीट', 'Caterpillars, sucking pests, mites', Icons.bug_report_rounded),
  _ScanMode('nutrient', 'Nutrient Deficiency', 'पोषण कमी', 'Yellowing, stunted growth', Icons.grass_rounded),
  _ScanMode('weed', 'Weed', 'खरपतवार', 'Unwanted plants in the field', Icons.local_florist_rounded),
  _ScanMode('general', 'Full Checkup', 'सामान्य जांच', 'Overall plant health', Icons.monitor_heart_rounded),
];

// Web QUICK_CROPS verbatim
const _quickCrops = [
  'Soybean (JS 335)',
  'Onion (Garwa)',
  'Wheat (Lokwan)',
  'Cotton',
  'Tomato',
  'Maize',
  'Chickpea',
  'Sugarcane',
];

// Web SCAN_STEP_MESSAGES verbatim
const _stepMessages = <String, List<String>>{
  'disease': [
    'Inspecting leaf surface texture & pigmentation...',
    'Matching spots against the plant-pathology database...',
    'Formulating treatment prescription...',
  ],
  'pest': [
    'Scanning for insect bodies, eggs & feeding marks...',
    'Identifying pest species from damage pattern...',
    'Building an Integrated Pest Management plan...',
  ],
  'nutrient': [
    'Reading leaf colour, veins & growth pattern...',
    'Matching deficiency signature to nutrient charts...',
    'Calculating corrective dose & soil fix...',
  ],
  'weed': [
    'Separating crop rows from competing plants...',
    'Identifying dominant weed species...',
    'Estimating competition pressure & control plan...',
  ],
  'general': [
    'Running a full plant-health checkup...',
    'Screening diseases, pests & nutrient stress...',
    'Preparing a complete advisory report...',
  ],
};

class AiCropDoctorPage extends StatefulWidget {
  final String lang;
  const AiCropDoctorPage({super.key, this.lang = 'en'});

  @override
  State<AiCropDoctorPage> createState() => _AiCropDoctorPageState();
}

class _AiCropDoctorPageState extends State<AiCropDoctorPage> {
  final _picker = ImagePicker();
  final _cropCtrl = TextEditingController();
  final _cropFocus = FocusNode();

  String _scanMode = 'disease';
  Uint8List? _photoBytes;
  String _photoName = '';

  String _cropHint = 'Soybean (JS 335)';
  List<Map<String, dynamic>> _suggestions = [];
  Timer? _suggestTimer;
  bool _showSuggestions = false;

  bool _diagnosing = false;
  double _progress = 0;
  int _elapsed = 0;
  Timer? _progressTimer;
  Timer? _elapsedTimer;

  List<Map<String, dynamic>> _results = [];
  int _activeResult = 0;
  String _treatTab = 'all';
  String? _error;

  bool _loadingHistory = true;
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() {
    super.initState();
    _cropCtrl.text = _cropHint;
    _loadHistory();
  }

  @override
  void dispose() {
    _suggestTimer?.cancel();
    _progressTimer?.cancel();
    _elapsedTimer?.cancel();
    _cropCtrl.dispose();
    _cropFocus.dispose();
    super.dispose();
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  Future<void> _loadHistory() async {
    setState(() => _loadingHistory = true);
    final list = await ApiService.getDiseaseScans();
    if (!mounted) return;
    setState(() {
      _history = list;
      _loadingHistory = false;
      // Web parity: reopen the newest diagnosis when nothing is on the desk
      if (_results.isEmpty && list.isNotEmpty && list.first['diagnosis'] is Map) {
        _results = [Map<String, dynamic>.from(list.first['diagnosis'] as Map)];
        _activeResult = 0;
      }
    });
  }

  // ---------------- Step 2: photo ----------------

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final x = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _kMaxPhotoBytes) {
        setState(() => _error = _t(
          en: 'Photo is larger than 5 MB — please pick a smaller JPEG/PNG.',
          hi: 'फोटो 5 MB से बड़ा है — कृपया छोटा JPEG/PNG चुनें।',
          mr: 'फोटो 5 MB पेक्षा मोठा आहे — कृपया छोटा JPEG/PNG निवडा.',
        ));
        return;
      }
      setState(() {
        _photoBytes = bytes;
        _photoName = x.name.isNotEmpty ? x.name : 'leaf.jpg';
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = _t(
          en: 'Could not open the camera / gallery. Please try again.',
          hi: 'कैमरा / गैलरी नहीं खुल सकी। कृपया पुनः प्रयास करें।',
          mr: 'कॅमेरा / गॅलरी उघडता आली नाही. कृपया पुन्हा प्रयत्न करा.',
        ));
      }
    }
  }

  // ---------------- Step 3: crop ----------------

  void _onCropQuery(String q) {
    _cropHint = q;
    _showSuggestions = true;
    _suggestTimer?.cancel();
    _suggestTimer = Timer(const Duration(milliseconds: 250), () async {
      if (q.trim().isEmpty) {
        if (mounted) setState(() => _suggestions = []);
        return;
      }
      final items = await ApiService.cropSuggest(q.trim());
      if (mounted && _cropHint == q) {
        setState(() => _suggestions = items.take(8).toList());
      }
    });
    setState(() {});
  }

  void _pickCrop(String name) {
    setState(() {
      _cropHint = name;
      _cropCtrl.text = name;
      _cropCtrl.selection = TextSelection.collapsed(offset: name.length);
      _showSuggestions = false;
    });
  }

  bool get _canUseManualCrop =>
      _cropHint.trim().isNotEmpty &&
      !_suggestions.any((s) => (s['name'] ?? '').toString().toLowerCase() == _cropHint.trim().toLowerCase());

  // ---------------- Diagnose ----------------

  String get _stepText {
    if (_progress < 30) return 'Uploading photo securely / फोटो अपलोड हो रहा है…';
    final steps = _stepMessages[_scanMode] ?? _stepMessages['general']!;
    if (_progress < 60) return steps[0];
    if (_progress < 85) return steps[1];
    return steps[2];
  }

  Future<void> _diagnose() async {
    if (_photoBytes == null) {
      setState(() => _error = _t(
        en: 'Please take or upload a clear leaf photo first.',
        hi: 'कृपया पहले पत्ती का साफ फोटो लें या अपलोड करें।',
        mr: 'कृपया आधी पानाचा स्पष्ट फोटो काढा किंवा अपलोड करा.',
      ));
      return;
    }
    setState(() {
      _diagnosing = true;
      _error = null;
      _results = [];
      _activeResult = 0;
      _progress = 0;
      _elapsed = 0;
    });
    _progressTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      if (!mounted) return;
      setState(() => _progress = _progress < 30
          ? (_progress + 3).clamp(0, 30)
          : (_progress + 1).clamp(0, 92));
    });
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsed++);
    });
    try {
      final res = await ApiService.scanCropDisease(
        imageBytes: _photoBytes!,
        filename: _photoName,
        cropHint: _cropHint.trim(),
        scanMode: _scanMode,
        plotId: 'Gat_312_Main_Plot',
      );
      if (!mounted) return;
      setState(() => _progress = 100);
      final retake = res['retake'];
      final results = res['results'];
      final diagnosis = res['diagnosis'];
      if (retake is Map && (retake['en'] != null || retake['hi'] != null)) {
        setState(() => _error = (retake['en'] ?? retake['hi']).toString());
      } else if (results is List && results.isNotEmpty) {
        setState(() {
          _results = results.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _activeResult = 0;
        });
      } else if (diagnosis is Map) {
        setState(() {
          _results = [Map<String, dynamic>.from(diagnosis)];
          _activeResult = 0;
        });
      } else {
        setState(() => _error = _t(
          en: 'No diagnosis returned — please try a clearer photo.',
          hi: 'निदान नहीं मिला — कृपया अधिक साफ फोटो से प्रयास करें।',
          mr: 'निदान मिळाले नाही — कृपया अधिक स्पष्ट फोटोने प्रयत्न करा.',
        ));
      }
      await _loadHistory();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = _t(
          en: 'Diagnosis scan could not be completed. Please try again.',
          hi: 'निदान स्कैन पूरा नहीं हो सका। कृपया पुनः प्रयास करें।',
          mr: 'निदान स्कॅन पूर्ण होऊ शकले नाही. कृपया पुन्हा प्रयत्न करा.',
        ));
      }
    } finally {
      _progressTimer?.cancel();
      _progressTimer = null;
      _elapsedTimer?.cancel();
      _elapsedTimer = null;
      if (mounted) setState(() => _diagnosing = false);
    }
  }

  // ---------------- Prescription share / download ----------------

  Map<String, dynamic>? get _result =>
      _results.isEmpty ? null : _results[_activeResult.clamp(0, _results.length - 1)];

  String _prescriptionText(Map<String, dynamic> r) {
    final conf = _confidencePct(r);
    final lines = <String>[
      'AI Crop Doctor — Prescription',
      'Crop: ${r['crop'] ?? ''}',
      'Diagnosis: ${r['diseaseName'] ?? ''}',
      'Causal agent: ${r['pathogen'] ?? ''}',
      'Confidence: $conf% (Severity: ${r['severity'] ?? 'moderate'})',
      '',
      'Symptoms: ${r['symptoms'] ?? ''}',
      '',
      'Chemical treatment: ${r['chemicalTreatment'] ?? ''}',
      'Dosage: ${r['dosage'] ?? ''}',
      'Estimated cost: ~₹${r['estimatedCost'] ?? '—'} / acre',
      '',
      'Organic remedy: ${r['organicTreatment'] ?? ''}',
    ];
    if ((r['biologicalControl'] ?? '').toString().isNotEmpty) {
      lines.add('Biological control: ${r['biologicalControl']}');
    }
    if ((r['preventiveCare'] ?? '').toString().isNotEmpty) {
      lines.add('Preventive care: ${r['preventiveCare']}');
    }
    if ((r['safetyPrecautions'] ?? '').toString().isNotEmpty) {
      lines.add('Safety: ${r['safetyPrecautions']}');
    }
    return lines.join('\n');
  }

  Future<void> _downloadPrescription() async {
    final r = _result;
    if (r == null) return;
    final saved = await saveTextFileToDownloads(
      'crop-doctor-prescription-${DateTime.now().millisecondsSinceEpoch}.txt',
      _prescriptionText(r),
    );
    if (!mounted) return;
    farmerToast(
      context,
      saved != null
          ? _t(en: 'Prescription downloaded to your phone', hi: 'पर्चा आपके फ़ोन में डाउनलोड हुआ', mr: 'प्रिस्क्रिप्शन तुमच्या फोनवर डाउनलोड झाले')
          : _t(en: 'Download cancelled — no file was saved', hi: 'डाउनलोड रद्द — कोई फ़ाइल सहेजी नहीं गई', mr: 'डाउनलोड रद्द — फाइल सेव्ह झाली नाही'),
      saved != null ? _kEmerald : const Color(0xFFB45309),
    );
  }

  Future<void> _shareWhatsApp() async {
    final r = _result;
    if (r == null) return;
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(_prescriptionText(r))}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        farmerToast(context, _t(en: 'Could not open WhatsApp', hi: 'WhatsApp नहीं खुल सका', mr: 'WhatsApp उघडता आला नाही'), Colors.red);
      }
    }
  }

  int _confidencePct(Map<String, dynamic> r) {
    final c = (r['confidence'] as num?)?.toDouble() ?? 0;
    return (c <= 1 ? c * 100 : c).round();
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadHistory,
      lang: widget.lang,
      title: _t(
        en: 'AI Crop Doctor (AI पीक डॉक्टर)',
        hi: 'AI फसल डॉक्टर (Crop Doctor)',
        mr: 'AI पीक डॉक्टर (Crop Doctor)',
      ),
      subtitle: 'Smart Leaf Clinic • ICAR Verified Protocols',
      icon: Icons.health_and_safety_rounded,
      iconColor: const Color(0xFFBE123C),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildScanModeCard(),
          const SizedBox(height: 12),
          _buildPhotoCard(),
          const SizedBox(height: 12),
          _buildCropCard(),
          const SizedBox(height: 14),
          _buildDiagnoseButton(),
          if (_diagnosing) ...[
            const SizedBox(height: 12),
            _buildProgressCard(),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            _buildErrorBox(),
          ],
          const SizedBox(height: 14),
          if (_result != null) _buildResultCard(_result!) else if (!_diagnosing) _buildDeskReady(),
          const SizedBox(height: 16),
          _buildHistory(),
        ],
      ),
    );
  }

  Widget _stepHeader(String number, String title) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _kEmerald.withValues(alpha: 0.12),
            shape: BoxShape.circle,
            border: Border.all(color: _kEmerald.withValues(alpha: 0.4)),
          ),
          child: Text(
            number,
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: _kEmeraldDark),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
        ),
      ],
    );
  }

  Widget _buildScanModeCard() {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader('1', 'What do you want to check? / क्या जांचना है?'),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.6,
            children: _scanModes.map((m) {
              final active = m.id == _scanMode;
              return InkWell(
                onTap: () => setState(() => _scanMode = m.id),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: active ? _kEmerald.withValues(alpha: 0.08) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: active ? _kEmerald : const Color(0xFFE2E8F0),
                      width: active ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(m.icon, size: 18, color: active ? _kEmeraldDark : const Color(0xFF64748B)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${m.label} / ${m.hindi}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: active ? _kEmeraldDark : const Color(0xFF334155),
                              ),
                            ),
                            Text(
                              m.hint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCard() {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader('2', 'Add a clear photo / फोटो लें'),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCBD5E1), style: BorderStyle.solid),
            ),
            child: _photoBytes == null
                ? Column(
                    children: [
                      const Icon(Icons.image_outlined, size: 34, color: Color(0xFF94A3B8)),
                      const SizedBox(height: 6),
                      Text(
                        'No photo yet — take or upload a clear leaf photo below (JPEG/PNG, up to 5 MB)',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          _photoBytes!,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(Icons.broken_image_rounded, size: 40),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _photoName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
                            ),
                          ),
                          IconButton(
                            tooltip: _t(en: 'Remove photo', hi: 'फोटो हटाएं', mr: 'फोटो काढा'),
                            onPressed: () => setState(() {
                              _photoBytes = null;
                              _photoName = '';
                            }),
                            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_rounded, size: 16),
                  label: Text('Take Photo', style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _kEmeraldDark,
                    side: const BorderSide(color: _kEmerald),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.upload_rounded, size: 16),
                  label: Text('Upload File', style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _kEmeraldDark,
                    side: const BorderSide(color: _kEmerald),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline_rounded, size: 14, color: Color(0xFFB45309)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Tip: hold the phone steady, fill the frame with one leaf or plant, and shoot in daylight. A blurry or dark photo will be rejected.',
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF92400E)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCropCard() {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader('3', 'Which crop? / कौन सी फसल?'),
          const SizedBox(height: 10),
          TextField(
            controller: _cropCtrl,
            focusNode: _cropFocus,
            onChanged: _onCropQuery,
            onTap: () => setState(() => _showSuggestions = true),
            decoration: farmerInputDeco(
              'Search crop — e.g. soybean, कपास, tomato...',
              icon: Icons.search_rounded,
            ).copyWith(
              suffixIcon: _cropCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () {
                        _cropCtrl.clear();
                        _onCropQuery('');
                      },
                    ),
            ),
          ),
          if (_showSuggestions && (_suggestions.isNotEmpty || _canUseManualCrop))
            Container(
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ..._suggestions.map((s) {
                    final name = (s['name'] ?? '').toString();
                    return InkWell(
                      onTap: () => _pickCrop(name),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        child: Text(name, style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF334155))),
                      ),
                    );
                  }),
                  if (_canUseManualCrop)
                    InkWell(
                      onTap: () => _pickCrop(_cropHint.trim()),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                        ),
                        child: Text(
                          '✏️ "${_cropHint.trim()}" — Others / अन्य',
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: _kEmeraldDark),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ..._quickCrops.map((c) {
                final active = _cropHint == c;
                return GestureDetector(
                  onTap: () => _pickCrop(c),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: active ? _kEmerald : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: active ? _kEmerald : const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      c,
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : const Color(0xFF475569),
                      ),
                    ),
                  ),
                );
              }),
              GestureDetector(
                onTap: () {
                  setState(() => _showSuggestions = true);
                  _cropFocus.requestFocus();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    '✏️ Others / अन्य',
                    style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF475569)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDiagnoseButton() {
    final enabled = _photoBytes != null && !_diagnosing;
    return ElevatedButton.icon(
      onPressed: enabled ? _diagnose : null,
      icon: const Icon(Icons.biotech_rounded, size: 18),
      label: Text(
        'Diagnose / निदान करें',
        style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: _kEmerald,
        disabledBackgroundColor: const Color(0xFFCBD5E1),
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
    );
  }

  Widget _buildProgressCard() {
    return farmerCard(
      borderColor: _kEmerald.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: _kEmerald),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _stepText,
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: _kEmeraldDark),
                ),
              ),
              Text(
                '${_elapsed}s',
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF64748B)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (_progress / 100).clamp(0, 1),
              minHeight: 6,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: const AlwaysStoppedAnimation<Color>(_kEmerald),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBox() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, size: 16, color: Color(0xFFDC2626)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error!,
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF991B1B)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeskReady() {
    return farmerCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _kEmerald.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.medical_services_rounded, size: 30, color: _kEmeraldDark),
            ),
            const SizedBox(height: 10),
            Text(
              'Doctor Desk Ready',
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
            ),
            const SizedBox(height: 4),
            Text(
              'Take or upload a clear photo of the affected leaf, pick the crop, and tap Diagnose — your diagnosis and full treatment plan will appear here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B), height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  (Color, Color, String) _severityStyle(String severity) {
    switch (severity.toLowerCase()) {
      case 'low':
        return (const Color(0xFFECFDF5), const Color(0xFF047857), 'Low Risk');
      case 'high':
        return (const Color(0xFFFFF1F2), const Color(0xFFBE123C), 'High Risk');
      default:
        return (const Color(0xFFFFFBEB), const Color(0xFFB45309), 'Moderate Risk');
    }
  }

  Widget _buildResultCard(Map<String, dynamic> r) {
    final (sevBg, sevFg, sevLabel) = _severityStyle((r['severity'] ?? 'moderate').toString());
    final showChemical = _treatTab == 'all' || _treatTab == 'chemical';
    final showOrganic = _treatTab == 'all' || _treatTab == 'organic';
    final showBio = _treatTab == 'all' || _treatTab == 'bio';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_results.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(_results.length, (i) {
                final active = i == _activeResult;
                return GestureDetector(
                  onTap: () => setState(() => _activeResult = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: active ? _kEmerald : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      (_results[i]['diseaseName'] ?? 'Result ${i + 1}').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : const Color(0xFF475569),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        farmerCard(
          borderColor: _kEmerald.withValues(alpha: 0.5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: sevBg, borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      sevLabel,
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w800, color: sevFg),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_confidencePct(r)}% ${_t(en: 'confidence', hi: 'विश्वास', mr: 'विश्वास')}',
                    style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: _kEmeraldDark),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                (r['diseaseName'] ?? '').toString(),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
              ),
              const SizedBox(height: 3),
              Text(
                '${r['crop'] ?? _cropHint}  •  ${_t(en: 'Causal Agent', hi: 'कारक', mr: 'कारक')}: ${(r['pathogen'] ?? '—').toString().isEmpty ? '—' : r['pathogen']}',
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              if ((r['symptoms'] ?? '').toString().isNotEmpty) ...[
                Text(
                  _t(en: 'Symptoms', hi: 'लक्षण', mr: 'लक्षणे'),
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                ),
                const SizedBox(height: 3),
                Text(
                  r['symptoms'].toString(),
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569), height: 1.4),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                _t(en: 'Treatment Plan (उपचार)', hi: 'उपचार योजना', mr: 'उपचार योजना'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
              ),
              const SizedBox(height: 6),
              farmerTabPills(
                tabs: const ['All', 'Biological', 'Chemical', 'Organic'],
                selected: const ['all', 'bio', 'chemical', 'organic'].indexOf(_treatTab).clamp(0, 3),
                color: _kEmerald,
                onTap: (i) => setState(() => _treatTab = const ['all', 'bio', 'chemical', 'organic'][i]),
              ),
              const SizedBox(height: 10),
              if (showChemical && (r['chemicalTreatment'] ?? '').toString().isNotEmpty)
                _treatmentTile(
                  icon: Icons.science_rounded,
                  color: const Color(0xFF0369A1),
                  title: _t(en: 'Chemical Treatment', hi: 'रासायनिक उपचार', mr: 'रासायनिक उपचार'),
                  body: r['chemicalTreatment'].toString(),
                  extra: [
                    if ((r['dosage'] ?? '').toString().isNotEmpty)
                      '${_t(en: 'Dosage', hi: 'मात्रा', mr: 'प्रमाण')}: ${r['dosage']}',
                    if (r['estimatedCost'] != null)
                      '${_t(en: 'Estimated cost', hi: 'अनुमानित लागत', mr: 'अंदाजे खर्च')}: ~₹${r['estimatedCost']} / ${_t(en: 'acre', hi: 'एकड़', mr: 'एकर')}',
                  ],
                ),
              if (showOrganic && (r['organicTreatment'] ?? '').toString().isNotEmpty)
                _treatmentTile(
                  icon: Icons.eco_rounded,
                  color: const Color(0xFF15803D),
                  title: _t(en: 'Organic / Natural Remedy', hi: 'जैविक / प्राकृतिक उपाय', mr: 'सेंद्रिय / नैसर्गिक उपाय'),
                  body: r['organicTreatment'].toString(),
                ),
              if (showBio && (r['biologicalControl'] ?? '').toString().isNotEmpty)
                _treatmentTile(
                  icon: Icons.bug_report_rounded,
                  color: const Color(0xFF7C3AED),
                  title: _t(en: 'Biological Control / IPM', hi: 'जैविक नियंत्रण / IPM', mr: 'जैविक नियंत्रण / IPM'),
                  body: r['biologicalControl'].toString(),
                ),
              if (showChemical && showOrganic && showBio && (r['chemicalTreatment'] ?? '').toString().isEmpty &&
                  (r['organicTreatment'] ?? '').toString().isEmpty &&
                  (r['biologicalControl'] ?? '').toString().isEmpty)
                Text(
                  _t(en: 'No treatment lines returned.', hi: 'कोई उपचार नहीं मिला।', mr: 'उपचार मिळाला नाही.'),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
                ),
              if ((r['preventiveCare'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 4),
                _infoBox(
                  color: const Color(0xFF0F766E),
                  bg: const Color(0xFFF0FDFA),
                  title: _t(en: 'Preventive Care', hi: 'निवारक देखभाल', mr: 'प्रतिबंधक काळजी'),
                  body: r['preventiveCare'].toString(),
                ),
              ],
              if ((r['safetyPrecautions'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 8),
                _infoBox(
                  color: const Color(0xFFC2410C),
                  bg: const Color(0xFFFFF7ED),
                  title: _t(en: 'Safety Precautions', hi: 'सुरक्षा सावधानियां', mr: 'सुरक्षा खबरदारी'),
                  body: r['safetyPrecautions'].toString(),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _downloadPrescription,
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: Text(
                        _t(en: 'Download', hi: 'डाउनलोड', mr: 'डाउनलोड'),
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _kEmeraldDark,
                        side: const BorderSide(color: _kEmerald),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _shareWhatsApp,
                      icon: const Icon(Icons.share_rounded, size: 16),
                      label: Text(
                        'WhatsApp',
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _treatmentTile({
    required IconData icon,
    required Color color,
    required String title,
    required String body,
    List<String> extra = const [],
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(title, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w800, color: color)),
            ],
          ),
          const SizedBox(height: 4),
          Text(body, style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF334155), height: 1.4)),
          ...extra.map(
            (e) => Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(e, style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: color)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoBox({required Color color, required Color bg, required String title, required String body}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 3),
          Text(body, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569), height: 1.4)),
        ],
      ),
    );
  }

  Widget _buildHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _t(en: 'Recent Field Scans', hi: 'हाल के फील्ड स्कैन', mr: 'अलीकडील फील्ड स्कॅन'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
              ),
            ),
            Text(
              '${_history.length} ${_t(en: 'Record(s)', hi: 'रिकॉर्ड', mr: 'नोंदी')}',
              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF94A3B8)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loadingHistory)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: _kEmerald),
            ),
          )
        else if (_history.isEmpty)
          farmerEmptyState(
            Icons.document_scanner_outlined,
            _t(en: 'No scans yet', hi: 'अभी कोई स्कैन नहीं', mr: 'अजून स्कॅन नाही'),
            _t(
              en: 'Your diagnosed leaf reports will appear here.',
              hi: 'आपकी निदान रिपोर्टें यहां दिखेंगी।',
              mr: 'तुमच्या निदान अहवाल येथे दिसतील.',
            ),
            _kEmerald,
          )
        else
          ..._history.map((h) {
            final diag = h['diagnosis'] is Map ? Map<String, dynamic>.from(h['diagnosis'] as Map) : <String, dynamic>{};
            final (_, sevFg, sevLabel) = _severityStyle((diag['severity'] ?? 'moderate').toString());
            final scanId = (h['scanId'] ?? h['id'] ?? '').toString();
            final date = strOf(h, ['createdAt', 'scannedAt', 'date']);
            return farmerCard(
              child: InkWell(
                onTap: diag.isEmpty
                    ? null
                    : () => setState(() {
                          _results = [diag];
                          _activeResult = 0;
                          _error = null;
                        }),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (diag['diseaseName'] ?? h['crop'] ?? '—').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A)),
                          ),
                        ),
                        if (scanId.isNotEmpty)
                          IconButton(
                            tooltip: _t(en: 'Delete report', hi: 'रिपोर्ट हटाएं', mr: 'अहवाल हटवा'),
                            onPressed: () => _deleteScan(scanId),
                            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                          ),
                      ],
                    ),
                    Row(
                      children: [
                        farmerStatusChip(sevLabel, sevFg),
                        const SizedBox(width: 8),
                        if (diag['crop'] != null)
                          Expanded(
                            child: Text(
                              diag['crop'].toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                            ),
                          ),
                        if (_confidencePct(diag) > 0)
                          Text(
                            '${_confidencePct(diag)}%',
                            style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: _kEmeraldDark),
                          ),
                      ],
                    ),
                    if (date.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        date,
                        style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _deleteScan(String scanId) async {
    final ok = await ApiService.deleteDiseaseScan(scanId);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _history.removeWhere((h) => (h['scanId'] ?? h['id'] ?? '').toString() == scanId);
      });
      farmerToast(
        context,
        _t(en: 'Report deleted', hi: 'रिपोर्ट हटाई गई', mr: 'अहवाल हटवला'),
        _kEmerald,
      );
    } else {
      farmerToast(
        context,
        _t(en: 'Could not delete the report. Please try again.', hi: 'रिपोर्ट नहीं हट सकी। पुनः प्रयास करें।', mr: 'अहवाल हटवता आला नाही. पुन्हा प्रयत्न करा.'),
        Colors.red,
      );
    }
  }
}
