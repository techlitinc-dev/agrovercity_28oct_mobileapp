// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Reports (routed extra)
// Web parity: /agriMarketSeller/reports (ReportsView.tsx) — revenue, daily/
// monthly tables, Top products, Order status breakdown, discounts/
// cancellations/returns.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsReportsPage extends StatefulWidget {
  final String lang;
  const AmsReportsPage({super.key, this.lang = 'en'});

  @override
  State<AmsReportsPage> createState() => _AmsReportsPageState();
}

class _AmsReportsPageState extends State<AmsReportsPage> {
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
    final d = await ApiService.getAmsSalesReport();
    if (!mounted) return;
    setState(() {
      _data = d;
      _loading = false;
    });
  }

  String _rupees(dynamic paisa) => '₹${((paisa is num ? paisa : 0) / 100).round()}';

  List<Map<String, dynamic>> _list(String key) => _data[key] is List
      ? List<Map<String, dynamic>>.from((_data[key] as List).whereType<Map>())
      : <Map<String, dynamic>>[];

  @override
  Widget build(BuildContext context) {
    final daily = _list('daily');
    final monthly = _list('monthly');
    final topProducts = _list('topProducts');
    final byStatus = _data['ordersByStatus'] is Map
        ? Map<String, dynamic>.from(_data['ordersByStatus'] as Map)
        : <String, dynamic>{};
    final hasSales = (_data['revenuePaisa'] is num && (_data['revenuePaisa'] as num) > 0) ||
        daily.isNotEmpty ||
        monthly.isNotEmpty;

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Reports', 'रिपोर्ट', 'अहवाल'),
      subtitle: trLang(
        widget.lang,
        'Sales report — revenue, top products & order breakdown',
        'बिक्री रिपोर्ट — आय, शीर्ष प्रोडक्ट और ऑर्डर विश्लेषण',
        'विक्री अहवाल — महसूल, टॉप प्रोडक्ट व ऑर्डर विश्लेषण',
      ),
      icon: Icons.bar_chart_rounded,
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
                Row(
                  children: [
                    Expanded(child: _tile(trLang(widget.lang, 'Revenue', 'आय', 'महसूल'), _rupees(_data['revenuePaisa']), const Color(0xFF047857))),
                    const SizedBox(width: 8),
                    Expanded(child: _tile(trLang(widget.lang, 'Discounts', 'छूट', 'सूट'), _rupees(_data['discountsPaisa']), const Color(0xFFB45309))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _tile(trLang(widget.lang, 'Cancellations', 'रद्दीकरण', 'रद्दकरणे'), '${_data['cancellations'] ?? 0}', const Color(0xFFE11D48))),
                    const SizedBox(width: 8),
                    Expanded(child: _tile(trLang(widget.lang, 'Returns', 'वापसी', 'परतावे'), '${_data['returns'] ?? 0}', const Color(0xFF0F172A))),
                  ],
                ),
                const SizedBox(height: 10),
                if (!hasSales)
                  farmerEmptyState(
                    Icons.bar_chart_outlined,
                    trLang(widget.lang, 'No sales yet.', 'अभी कोई बिक्री नहीं।', 'अजून विक्री नाही.'),
                    trLang(
                      widget.lang,
                      'Your sales report builds up as orders are delivered.',
                      'ऑर्डर डिलीवर होने पर आपकी बिक्री रिपोर्ट बनेगी।',
                      'ऑर्डर डिलिव्हर झाल्यावर तुमचा विक्री अहवाल तयार होईल.',
                    ),
                    _accent,
                  )
                else ...[
                  farmerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(trLang(widget.lang, 'Top products', 'शीर्ष प्रोडक्ट', 'टॉप प्रोडक्ट'),
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                        const SizedBox(height: 6),
                        if (topProducts.isEmpty)
                          Text(trLang(widget.lang, 'No data yet.', 'अभी कोई डेटा नहीं।', 'अजून डेटा नाही.'),
                              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                        else
                          ...topProducts.take(8).map((t) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(strOf(t, ['title', 'product', 'name'], '—'),
                                          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                    ),
                                    Text('${_rupees(t['revenuePaisa'])} · ${t['quantity'] ?? t['units'] ?? 0} ${trLang(widget.lang, 'units', 'यूनिट', 'युनिट')}',
                                        style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
                                  ],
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
                        Text(trLang(widget.lang, 'Order status breakdown', 'ऑर्डर स्थिति विश्लेषण', 'ऑर्डर स्थिती विश्लेषण'),
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                        const SizedBox(height: 6),
                        if (byStatus.isEmpty)
                          Text(trLang(widget.lang, 'No orders yet.', 'अभी कोई ऑर्डर नहीं।', 'अजून ऑर्डर नाहीत.'),
                              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                        else
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: byStatus.entries
                                .map((e) => farmerStatusChip('${e.key.replaceAll('_', ' ')}: ${e.value}', _accent))
                                .toList(),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  farmerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(trLang(widget.lang, 'Monthly revenue', 'मासिक आय', 'मासिक महसूल'),
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                        const SizedBox(height: 6),
                        if (monthly.isEmpty)
                          Text(trLang(widget.lang, 'No data yet.', 'अभी कोई डेटा नहीं।', 'अजून डेटा नाही.'),
                              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                        else
                          ...monthly.take(6).map((m) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(strOf(m, ['month', 'period'], '—'),
                                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569))),
                                    ),
                                    Text(_rupees(m['revenuePaisa']),
                                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w900, color: const Color(0xFF047857))),
                                  ],
                                ),
                              )),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _tile(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFFED7AA)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
          Text(value, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
