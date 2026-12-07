// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Government Schemes
// Web parity: /farmer/schemes (GovtSchemesView.tsx) — matched scheme cards
// with Apply Now + State & National Agri Portals.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class GovernmentSchemesPage extends StatefulWidget {
  final String lang;
  const GovernmentSchemesPage({super.key, this.lang = 'en'});

  @override
  State<GovernmentSchemesPage> createState() => _GovernmentSchemesPageState();
}

class _GovernmentSchemesPageState extends State<GovernmentSchemesPage> {
  static const Color _accent = Color(0xFF059669);

  bool _loading = true;
  List<Map<String, dynamic>> _schemes = [];
  List<Map<String, dynamic>> _portals = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getGovtSchemesList(),
      ApiService.getSchemePortals(),
    ]);
    if (!mounted) return;
    setState(() {
      _schemes = results[0];
      _portals = results[1];
      _loading = false;
    });
  }

  Future<void> _apply(Map<String, dynamic> scheme, String title) async {
    final id = strOf(scheme, ['id', '_id']);
    setState(() => _busyId = id);
    try {
      await ApiService.applyToScheme(id);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Application for "$title" submitted.',
              '"$title" के लिए आवेदन सबमिट हुआ।', '"$title" साठी अर्ज सबमिट झाला.'),
          _accent,
        );
      }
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
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Government Schemes', 'सरकारी योजनाएं', 'शासकीय योजना'),
      subtitle: trLang(
        widget.lang,
        'Schemes matched to your profile + official agri portals',
        'आपकी प्रोफ़ाइल से मेल खाने वाली योजनाएं + आधिकारिक पोर्टल',
        'तुमच्या प्रोफाइलशी जुळणाऱ्या योजना + अधिकृत पोर्टल',
      ),
      icon: Icons.card_giftcard_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(
                  trLang(widget.lang, 'Loading schemes…', 'योजनाएं लोड हो रही हैं…', 'योजना लोड होत आहेत…'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_schemes.isEmpty)
                  farmerEmptyState(
                    Icons.card_giftcard_rounded,
                    trLang(widget.lang, 'No schemes matched to your profile yet.',
                        'अभी आपकी प्रोफ़ाइल से कोई योजना मेल नहीं खाती।',
                        'अजून तुमच्या प्रोफाइलशी कोणतीही योजना जुळत नाही.'),
                    trLang(widget.lang, 'Complete KYC and link your 7/12 records.',
                        'KYC पूरा करें और अपने 7/12 रिकॉर्ड जोड़ें।',
                        'KYC पूर्ण करा व तुमचे 7/12 उतारे जोडा.'),
                    _accent,
                  )
                else
                  ..._schemes.map((s) {
                    final id = strOf(s, ['id', '_id']);
                    final title = strOf(s, ['title', 'name'],
                        trLang(widget.lang, 'Government Scheme', 'सरकारी योजना', 'शासकीय योजना'));
                    final benefit = strOf(s, ['benefit', 'subsidy']);
                    return farmerCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              farmerStatusChip(
                                strOf(s, ['category', 'ministry'], 'Agriculture').toUpperCase(),
                                _accent,
                              ),
                              const Spacer(),
                              if (s['isEligible'] == true)
                                Row(
                                  children: [
                                    const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
                                    const SizedBox(width: 3),
                                    Text(
                                      trLang(widget.lang, 'You are eligible!', 'आप पात्र हैं!', 'तुम्ही पात्र आहात!'),
                                      style: GoogleFonts.inter(
                                          fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(title,
                              style: GoogleFonts.inter(
                                  fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                          if (benefit.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(benefit,
                                style: GoogleFonts.inter(
                                    fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF047857))),
                          ],
                          const SizedBox(height: 3),
                          Text(
                            '${trLang(widget.lang, 'Eligibility', 'पात्रता', 'पात्रता')}: ${strOf(s, ['eligibility', 'description'], trLang(widget.lang, 'All farmers', 'सभी किसान', 'सर्व शेतकरी'))}',
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                          ),
                          if (strOf(s, ['deadline']).isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              '${trLang(widget.lang, 'Deadline', 'अंतिम तिथि', 'अंतिम तारीख')}: ${strOf(s, ['deadline'])}',
                              style: GoogleFonts.inter(
                                  fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFFB45309)),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton(
                              onPressed: _busyId == id ? null : () => _apply(s, title),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _accent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: Text(_busyId == id
                                  ? trLang(widget.lang, 'Applying…', 'आवेदन हो रहा है…', 'अर्ज होत आहे…')
                                  : trLang(widget.lang, 'Apply Now', 'अभी आवेदन करें', 'आता अर्ज करा')),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                if (_portals.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  farmerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trLang(widget.lang, 'State & National Agri Portals', 'राज्य व राष्ट्रीय कृषि पोर्टल', 'राज्य व राष्ट्रीय कृषी पोर्टल'),
                          style: GoogleFonts.inter(
                              fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                        ),
                        const SizedBox(height: 8),
                        ..._portals.map((p) {
                          // Web reads name/title + url/link; the server sends
                          // schemeId/portalUrl — same fallbacks, plus the real
                          // fields so live data opens correctly.
                          final name = strOf(p, ['name', 'title', 'schemeId'], 'Portal');
                          final url = strOf(p, ['url', 'link', 'portalUrl']);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: InkWell(
                              onTap: url.isEmpty
                                  ? null
                                  : () async {
                                      try {
                                        await launchUrl(Uri.parse(url),
                                            mode: LaunchMode.externalApplication);
                                      } catch (_) {}
                                    },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(12),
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
                                          Text(name,
                                              style: GoogleFonts.inter(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: const Color(0xFF0F172A))),
                                          if (strOf(p, ['description']).isNotEmpty)
                                            Text(strOf(p, ['description']),
                                                style: GoogleFonts.inter(
                                                    fontSize: 9.5, color: const Color(0xFF94A3B8))),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.open_in_new_rounded, size: 15, color: Color(0xFF94A3B8)),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
