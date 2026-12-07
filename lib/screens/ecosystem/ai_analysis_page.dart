// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — AI Analysis
// Web parity: /ai-analysis (AiAnalysisView.tsx) — Overall AI analysis stat
// tiles + priority-tagged Suggestions, computed from the user's own data.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AiAnalysisPage extends StatefulWidget {
  final String lang;
  const AiAnalysisPage({super.key, this.lang = 'en'});

  @override
  State<AiAnalysisPage> createState() => _AiAnalysisPageState();
}

class _AiAnalysisPageState extends State<AiAnalysisPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = await ApiService.getAiAnalysis(persona: 'farmer');
    if (!mounted) return;
    setState(() {
      _data = d;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final overall = _data['overall'] is List
        ? List<Map<String, dynamic>>.from((_data['overall'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final suggestions = _data['suggestions'] is List
        ? List<Map<String, dynamic>>.from((_data['suggestions'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final generatedAt = strOf(_data, ['generatedAt']).replaceAll('T', ' ');
    final personaLabel = strOf(_data, ['personaLabel'],
        trLang(widget.lang, 'persona', 'पर्सोना', 'पर्सोना'));

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'AI Analysis', 'AI विश्लेषण', 'AI विश्लेषण'),
      subtitle: trLang(
        widget.lang,
        'Overall analysis of your $personaLabel work with suggestions — computed from your own platform data.',
        'आपके $personaLabel कार्य का समग्र विश्लेषण और सुझाव — आपके अपने प्लेटफ़ॉर्म डेटा से।',
        'तुमच्या $personaLabel कामाचे एकूण विश्लेषण व सूचना — तुमच्या स्वतःच्या प्लॅटफॉर्म डेटावरून.',
      ),
      icon: Icons.auto_awesome_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(
                  trLang(widget.lang, 'Analysing your work…', 'आपके कार्य का विश्लेषण हो रहा है…', 'तुमच्या कामाचे विश्लेषण होत आहे…'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Overall AI analysis
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.trending_up_rounded, size: 15, color: Color(0xFF059669)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              trLang(widget.lang, 'Overall AI analysis', 'समग्र AI विश्लेषण', 'एकूण AI विश्लेषण'),
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                            ),
                          ),
                          if (generatedAt.isNotEmpty)
                            Text(
                              '${trLang(widget.lang, 'updated', 'अपडेटेड', 'अपडेटेड')} ${generatedAt.length > 16 ? generatedAt.substring(0, 16) : generatedAt} UTC',
                              style: GoogleFonts.inter(fontSize: 8.5, color: const Color(0xFF94A3B8)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (overall.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            trLang(widget.lang, 'No data to analyse yet.', 'अभी विश्लेषण के लिए कोई डेटा नहीं।', 'अजून विश्लेषणासाठी डेटा नाही.'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: overall.map((o) {
                            return Container(
                              width: 160,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                border: Border.all(color: const Color(0xFFF1F5F9)),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(strOf(o, ['label']).toUpperCase(),
                                      style: GoogleFonts.inter(
                                          fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
                                  Text(strOf(o, ['value'], '—'),
                                      style: GoogleFonts.inter(
                                          fontSize: 16, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                                  if (strOf(o, ['hint']).isNotEmpty)
                                    Text(strOf(o, ['hint']),
                                        style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B))),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Suggestions
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        const Icon(Icons.lightbulb_rounded, size: 15, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 6),
                        Text(
                          trLang(widget.lang, 'Suggestions on your work', 'आपके कार्य पर सुझाव', 'तुमच्या कामावरील सूचना'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      if (suggestions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            trLang(widget.lang, 'No suggestions right now — keep up the good work!',
                                'अभी कोई सुझाव नहीं — अच्छा काम जारी रखें!', 'सध्या कोणत्याही सूचना नाहीत — चांगले काम सुरू ठेवा!'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ...suggestions.map((s) {
                          final priority = strOf(s, ['priority'], 'medium');
                          final (bg, border, fg) = switch (priority) {
                            'high' => (const Color(0xFFFFF1F2), const Color(0xFFFECDD3), const Color(0xFF9F1239)),
                            'low' => (const Color(0xFFF8FAFC), const Color(0xFFE2E8F0), const Color(0xFF475569)),
                            _ => (const Color(0xFFFFFBEB), const Color(0xFFFDE68A), const Color(0xFF92400E)),
                          };
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: bg,
                              border: Border.all(color: border),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(strOf(s, ['title']),
                                          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: fg)),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.7),
                                        border: Border.all(color: border),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(priority.toUpperCase(),
                                          style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.w900, color: fg)),
                                    ),
                                  ],
                                ),
                                if (strOf(s, ['detail']).isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(strOf(s, ['detail']),
                                        style: GoogleFonts.inter(fontSize: 10, color: fg.withValues(alpha: 0.9))),
                                  ),
                              ],
                            ),
                          );
                        }),
                      const SizedBox(height: 4),
                      Text(
                        trLang(
                          widget.lang,
                          'The AI Advisor chatbot (floating button, bottom-right) answers agriculture questions anytime.',
                          'AI सलाहकार चैटबॉट (फ्लोटिंग बटन, नीचे दाएं) कभी भी कृषि प्रश्नों का उत्तर देता है।',
                          'AI सल्लागार चॅटबॉट (फ्लोटिंग बटण, खाली उजवीकडे) कधीही कृषी प्रश्नांची उत्तरे देते.',
                        ),
                        style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
