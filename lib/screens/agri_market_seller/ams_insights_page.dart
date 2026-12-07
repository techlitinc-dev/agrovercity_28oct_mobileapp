// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Insights (routed extra)
// Web parity: /agriMarketSeller/insights (InsightsView.tsx) — demand
// forecast ("Sell for a month to unlock…"), pricing suggestions, sales
// insights.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsInsightsPage extends StatefulWidget {
  final String lang;
  const AmsInsightsPage({super.key, this.lang = 'en'});

  @override
  State<AmsInsightsPage> createState() => _AmsInsightsPageState();
}

class _AmsInsightsPageState extends State<AmsInsightsPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = await ApiService.getAmsInsights();
    if (!mounted) return;
    setState(() {
      _data = d;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final forecast = _data['demandForecast'];
    final suggestions = _data['pricingSuggestions'] is List
        ? List<Map<String, dynamic>>.from((_data['pricingSuggestions'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final salesInsights = _data['salesInsights'];

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Insights', 'इनसाइट्स', 'इनसाइट्स'),
      subtitle: trLang(
        widget.lang,
        'Demand forecast, pricing suggestions & sales insights',
        'डिमांड पूर्वानुमान, प्राइसिंग सुझाव और बिक्री इनसाइट्स',
        'डिमांड अंदाज, प्राइसिंग सूचना व विक्री इनसाइट्स',
      ),
      icon: Icons.insights_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Demand forecast', 'डिमांड पूर्वानुमान', 'डिमांड अंदाज'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      forecast == null
                          ? Text(
                              trLang(
                                widget.lang,
                                'Sell for a month to unlock the demand forecast.',
                                'डिमांड पूर्वानुमान अनलॉक करने के लिए एक महीना बिक्री करें।',
                                'डिमांड अंदाज अनलॉक करण्यासाठी एक महिना विक्री करा.',
                              ),
                              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                            )
                          : Text(
                              forecast is Map
                                  ? forecast.entries.map((e) => '${e.key}: ${e.value}').join(' · ')
                                  : '$forecast',
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
                            ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Pricing suggestions', 'प्राइसिंग सुझाव', 'प्राइसिंग सूचना'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      if (suggestions.isEmpty)
                        Text(
                          trLang(widget.lang, 'No sales data yet.', 'अभी कोई बिक्री डेटा नहीं।', 'अजून विक्री डेटा नाही.'),
                          style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                        )
                      else
                        ...suggestions.map((s) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '• ${strOf(s, ['title', 'product'], '')}${strOf(s, ['suggestion', 'message']).isNotEmpty ? ' — ${strOf(s, ['suggestion', 'message'])}' : ''}',
                                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
                              ),
                            )),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Sales insights', 'बिक्री इनसाइट्स', 'विक्री इनसाइट्स'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      salesInsights == null
                          ? Text(
                              trLang(widget.lang, 'No sales data yet.', 'अभी कोई बिक्री डेटा नहीं।', 'अजून विक्री डेटा नाही.'),
                              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                            )
                          : Text(
                              salesInsights is Map
                                  ? salesInsights.entries.map((e) => '${e.key}: ${e.value}').join(' · ')
                                  : '$salesInsights',
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
                            ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
