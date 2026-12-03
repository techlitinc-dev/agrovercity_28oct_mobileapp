// ==========================================================================
// FARMER PAGE (docs/02) — converted from modal sheet to dedicated page
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

class AiCropDoctorPage extends StatefulWidget {
  final String lang;
  const AiCropDoctorPage({super.key, this.lang = 'en'});

  @override
  State<AiCropDoctorPage> createState() => _AiCropDoctorPageState();
}

class _AiCropDoctorPageState extends State<AiCropDoctorPage> {
  bool _isLoading = true;
  bool _isScanning = false;
  Map<String, dynamic> _doctorData = {};

  @override
  void initState() {
    super.initState();
    _loadDoctor();
  }

  Future<void> _loadDoctor() async {
    setState(() => _isLoading = true);
    final data = await ApiService.getAiCropDoctorData();
    if (mounted) {
      setState(() {
        _doctorData = data;
        _isLoading = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  Future<void> _startInstantLeafScan() async {
    setState(() => _isScanning = true);
    await Future.delayed(const Duration(milliseconds: 1200));
    final scanResult = await ApiService.diagnoseCropPhoto(
      cropName: 'Roma Tomato (टोमॅटो)',
      symptomNotes: 'Yellow spots with brown concentric halo on lower leaves',
    );
    if (mounted) {
      setState(() => _isScanning = false);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.verified_rounded, color: Color(0xFF16A34A), size: 24),
              const SizedBox(width: 8),
              Text(
                _t(en: 'AI Diagnostic Result', hi: 'AI निदान परिणाम', mr: 'AI रोग निदान अहवाल'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${scanResult['crop']} • ${scanResult['disease']}',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Confidence: ${scanResult['confidence']}% • ${scanResult['severity']}',
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF16A34A), fontWeight: FontWeight.bold),
              ),
              const Divider(height: 16),
              Text(
                _t(en: 'Prescribed Spray Dosage:', hi: 'अनुशंसित फवारणी:', mr: 'शिफारस केलेली फवारणी:'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(
                scanResult['prescribedSpray'] ?? '',
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF334155)),
              ),
              const SizedBox(height: 8),
              Text(
                _t(en: 'Organic Alternative:', hi: 'जैविक उपाय:', mr: 'जैविक / सेंद्रिय उपाय:'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF15803D)),
              ),
              const SizedBox(height: 2),
              Text(
                scanResult['organicAlternative'] ?? '',
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF15803D)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_t(en: 'Close', hi: 'बंद करें', mr: 'बंद करा')),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadDoctor,
      lang: widget.lang,
      title: _t(
        en: 'AI Crop Doctor (AI पीक डॉक्टर)',
        hi: 'AI फसल डॉक्टर (Crop Doctor)',
        mr: 'AI पीक डॉक्टर (Crop Doctor)',
      ),
      subtitle: _t(
        en: 'Instant leaf disease scan, diagnosis & prescription',
        hi: 'पत्तियों की फोटो से त्वरित रोग पहचान व उपचार',
        mr: 'पानांच्या फोटोवरून तत्काळ रोग निदान व औषध योजना',
      ),
      icon: Icons.health_and_safety_rounded,
      iconColor: const Color(0xFFBE123C),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Camera Scan Banner Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF991B1B), Color(0xFFDC2626)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t(
                          en: 'Take Crop Leaf Photo',
                          hi: 'फसल की पत्ती का फोटो लें',
                          mr: 'पिकाच्या बाधित पानाचा फोटो काढा',
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _t(
                          en: 'Detect 120+ pests & fungal blights in 3 seconds',
                          hi: '120+ कीट व रोगों की 3 सेकंड में पहचान',
                          mr: '१२०+ कीड व बुरशीजन्य रोगांचे ३ सेकंदात अचूक निदान',
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _isScanning ? null : _startInstantLeafScan,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF991B1B),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        child: _isScanning
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                _t(en: 'Scan Now (स्कॅन करा)', hi: 'अभी स्कैन करें', mr: 'आत्ता स्कॅन करा'),
                                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Text(
            _t(
              en: 'Recent Diagnostic Reports & Nashik Alerts',
              hi: 'हाल के निदान एवं नाशिक अलर्ट',
              mr: 'अलीकडील निदान अहवाल व नाशिक परिसर अलर्ट',
            ),
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 8),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(color: Color(0xFFDC2626)),
              ),
            )
          else if (_doctorData['recentScans'] != null)
            ...(_doctorData['recentScans'] as List).map((scan) {
              final color = Color(scan['severityColor'] ?? 0xFFE65100);
              final symptoms = widget.lang == 'mr' ? (scan['symptomsMr'] ?? scan['symptoms']) : scan['symptoms'];
              final organic = widget.lang == 'mr' ? (scan['organicRemedyMr'] ?? scan['organicRemedy']) : scan['organicRemedy'];
              final chemical = widget.lang == 'mr' ? (scan['chemicalRemedyMr'] ?? scan['chemicalRemedy']) : scan['chemicalRemedy'];

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          scan['cropName'] ?? '',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${scan['confidence']}% Match',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scan['detectedDisease'] ?? '',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_t(en: 'Symptoms', hi: 'लक्षण', mr: 'लक्षणे')}: $symptoms',
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569)),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🌿 ${_t(en: 'Bio Treatment', hi: 'जैविक उपचार', mr: 'सेंद्रिय / जैविक उपचार')}: $organic',
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF15803D)),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '🧪 ${_t(en: 'Prescription Spray', hi: 'कीटनाशक फवारणी', mr: 'शिफारस फवारणी')}: $chemical',
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF0F172A)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ==========================================
// 5. LIVE MANDI PRICES MODAL SHEET
// ==========================================
