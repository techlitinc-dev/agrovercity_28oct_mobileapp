// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Climate
// Web parity: /farmer/water (WaterClimateView.tsx) — Optimal Spray Window
// stat + Micro-Climate Spray Window Advice card.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class ClimatePage extends StatefulWidget {
  final String lang;
  const ClimatePage({super.key, this.lang = 'en'});

  @override
  State<ClimatePage> createState() => _ClimatePageState();
}

class _ClimatePageState extends State<ClimatePage> {
  static const Color _accent = Color(0xFF0288D1);

  bool _loading = true;
  Map<String, dynamic> _schedule = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final s = await ApiService.getWaterSchedule();
    if (!mounted) return;
    setState(() {
      _schedule = s;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sprayWindow = strOf(_schedule, ['sprayWindow', 'sprayWindowTime'], '—');
    final sprayAdvice = strOf(
      _schedule,
      ['sprayAdvice'],
      trLang(
        widget.lang,
        'Wind and humidity within safe spraying limits',
        'हवा और नमी सुरक्षित फवारणी सीमा के भीतर',
        'वारा व आर्द्रता सुरक्षित फवारणी मर्यादेत',
      ),
    );
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Climate', 'जलवायु', 'हवामान'),
      subtitle: trLang(
        widget.lang,
        'Micro-climate spray window advisory for your farm',
        'आपके खेत के लिए माइक्रो-क्लाइमेट फवारणी सलाह',
        'तुमच्या शेतासाठी मायक्रो-क्लायमेट फवारणी सल्ला',
      ),
      icon: Icons.air_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(
                  trLang(widget.lang, 'Loading climate advisory…', 'जलवायु सलाह लोड हो रही है…', 'हवामान सल्ला लोड होत आहे…'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // StatCard "Optimal Spray Window" (web verbatim)
                farmerCard(
                  borderColor: const Color(0xFFFDE68A),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.air_rounded, color: Color(0xFFB45309), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              trLang(widget.lang, 'OPTIMAL SPRAY WINDOW', 'इष्टतम फवारणी समय', 'योग्य फवारणी वेळ'),
                              style: GoogleFonts.inter(
                                  fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                            ),
                            Text(
                              sprayWindow,
                              style: GoogleFonts.inter(
                                  fontSize: 17, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
                            ),
                            Text(
                              sprayAdvice,
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // "Micro-Climate Spray Window Advice" card (web verbatim)
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trLang(widget.lang, 'Micro-Climate Spray Window Advice', 'माइक्रो-क्लाइमेट फवारणी सलाह', 'मायक्रो-क्लायमेट फवारणी सल्ला'),
                        style: GoogleFonts.inter(
                            fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF059669)),
                                const SizedBox(width: 6),
                                Text(
                                  trLang(widget.lang, 'Safe Foliar Spray Window Active',
                                      'सुरक्षित पर्णीय फवारणी समय सक्रिय', 'सुरक्षित पर्णीय फवारणी वेळ सक्रिय'),
                                  style: GoogleFonts.inter(
                                      fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF065F46)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              strOf(
                                _schedule,
                                ['sprayAdvice'],
                                trLang(
                                  widget.lang,
                                  'Relative humidity and wind speed are within safe limits for spraying bio-pesticides or water-soluble NPK.',
                                  'जैव-कीटनाशक या जल-घुलनशील NPK फवारने के लिए सापेक्ष नमी और हवा की गति सुरक्षित सीमा में है।',
                                  'जैव-कीटकनाशके किंवा पाण्यात विरघळणारे NPK फवारण्यासाठी सापेक्ष आर्द्रता व वाऱ्याचा वेग सुरक्षित मर्यादेत आहे.',
                                ),
                              ),
                              style: GoogleFonts.inter(fontSize: 11, height: 1.4, color: const Color(0xFF065F46)),
                            ),
                          ],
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
