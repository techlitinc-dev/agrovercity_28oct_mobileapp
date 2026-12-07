// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Dashboard
// Web parity: /agriMarketSeller (agrimarketseller/DashboardView.tsx) —
// revenue / orders / product stats / ad performance / status breakdown.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsDashboardPage extends StatefulWidget {
  final String lang;
  const AmsDashboardPage({super.key, this.lang = 'en'});

  @override
  State<AmsDashboardPage> createState() => _AmsDashboardPageState();
}

class _AmsDashboardPageState extends State<AmsDashboardPage> {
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
    final d = await ApiService.getAmsDashboard();
    if (!mounted) return;
    setState(() {
      _data = d;
      _loading = false;
    });
  }

  String _rupees(dynamic paisa) => '₹${((paisa is num ? paisa : 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final productStats =
        _data['productStats'] is Map ? Map<String, dynamic>.from(_data['productStats'] as Map) : {};
    final adPerf =
        _data['adPerformance'] is Map ? Map<String, dynamic>.from(_data['adPerformance'] as Map) : {};
    final byStatus =
        _data['ordersByStatus'] is Map ? Map<String, dynamic>.from(_data['ordersByStatus'] as Map) : {};

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Seller Dashboard', 'विक्रेता डैशबोर्ड', 'विक्रेता डॅशबोर्ड'),
      subtitle: trLang(
        widget.lang,
        'Shop performance at a glance — revenue, orders & stock alerts',
        'दुकान का प्रदर्शन एक नज़र में — आय, ऑर्डर और स्टॉक अलर्ट',
        'दुकानाची कामगिरी एका नजरेत — महसूल, ऑर्डर व स्टॉक अलर्ट',
      ),
      icon: Icons.dashboard_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading dashboard…', 'डैशबोर्ड लोड हो रहा है…', 'डॅशबोर्ड लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: _stat(trLang(widget.lang, 'Revenue', 'आय', 'महसूल'), _rupees(_data['revenuePaisa']), const Color(0xFF047857))),
                    const SizedBox(width: 8),
                    Expanded(child: _stat(trLang(widget.lang, 'Orders received', 'प्राप्त ऑर्डर', 'प्राप्त ऑर्डर'), '${_data['ordersReceived'] ?? 0}', const Color(0xFF0F172A))),
                    const SizedBox(width: 8),
                    Expanded(child: _stat(trLang(widget.lang, 'Products', 'प्रोडक्ट', 'प्रोडक्ट'), '${productStats['count'] ?? 0}', const Color(0xFF0F172A))),
                  ],
                ),
                const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Alerts', 'अलर्ट', 'अलर्ट'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _alertTile(trLang(widget.lang, 'Low stock', 'कम स्टॉक', 'कमी स्टॉक'), '${productStats['lowStock'] ?? 0}', const Color(0xFFB45309)),
                          _alertTile(trLang(widget.lang, 'Out of stock', 'स्टॉक खत्म', 'स्टॉक संपला'), '${productStats['outOfStock'] ?? 0}', const Color(0xFFE11D48)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Ad performance', 'विज्ञापन प्रदर्शन', 'जाहिरात कामगिरी'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _alertTile(trLang(widget.lang, 'Campaigns', 'अभियान', 'मोहिमा'), '${adPerf['campaigns'] ?? 0}', const Color(0xFF0F172A)),
                          _alertTile(trLang(widget.lang, 'Impressions', 'इम्प्रेशन', 'इम्प्रेशन'), '${adPerf['impressions'] ?? 0}', const Color(0xFF0369A1)),
                          _alertTile(trLang(widget.lang, 'Clicks', 'क्लिक', 'क्लिक'), '${adPerf['clicks'] ?? 0}', const Color(0xFF4338CA)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Orders by status', 'स्थिति अनुसार ऑर्डर', 'स्थितीनुसार ऑर्डर'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 8),
                      if (byStatus.isEmpty)
                        Text(trLang(widget.lang, 'No orders yet.', 'अभी कोई ऑर्डर नहीं।', 'अजून ऑर्डर नाहीत.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: byStatus.entries
                              .map((e) => farmerStatusChip('${e.key}: ${e.value}', _accent))
                              .toList(),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFFED7AA)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(value, style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }

  Widget _alertTile(String label, String value, Color color) {
    return Container(
      width: 100,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
          Text(value, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
