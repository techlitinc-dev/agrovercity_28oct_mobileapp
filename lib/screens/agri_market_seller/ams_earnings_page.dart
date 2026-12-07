// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Earnings (routed extra)
// Web parity: /agriMarketSeller/earnings (EarningsView.tsx) — sales revenue,
// commission, net payout + payout history.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsEarningsPage extends StatefulWidget {
  final String lang;
  const AmsEarningsPage({super.key, this.lang = 'en'});

  @override
  State<AmsEarningsPage> createState() => _AmsEarningsPageState();
}

class _AmsEarningsPageState extends State<AmsEarningsPage> {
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
    final d = await ApiService.getAmsEarnings();
    if (!mounted) return;
    setState(() {
      _data = d;
      _loading = false;
    });
  }

  String _rupees(dynamic paisa) => '₹${((paisa is num ? paisa : 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final history = _data['payoutHistory'] is List
        ? List<Map<String, dynamic>>.from((_data['payoutHistory'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Earnings', 'कमाई', 'कमाई'),
      subtitle: trLang(
        widget.lang,
        'Sales revenue, platform commission & net payout',
        'बिक्री आय, प्लेटफ़ॉर्म कमीशन और नेट पेआउट',
        'विक्री महसूल, प्लॅटफॉर्म कमिशन व नेट पेआउट',
      ),
      icon: Icons.payments_rounded,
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
                    Expanded(child: _tile(trLang(widget.lang, 'Sales revenue', 'बिक्री आय', 'विक्री महसूल'), _rupees(_data['salesRevenuePaisa']), const Color(0xFF0F172A))),
                    const SizedBox(width: 8),
                    Expanded(child: _tile('${trLang(widget.lang, 'Commission', 'कमीशन', 'कमिशन')} (${_data['commissionPct'] ?? 0}%)', '− ${_rupees(_data['commissionPaisa'])}', const Color(0xFFB45309))),
                    const SizedBox(width: 8),
                    Expanded(child: _tile(trLang(widget.lang, 'Net payout', 'नेट पेआउट', 'नेट पेआउट'), _rupees(_data['netPayoutPaisa']), const Color(0xFF047857))),
                  ],
                ),
                const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('${trLang(widget.lang, 'Payout history', 'पेआउट इतिहास', 'पेआउट इतिहास')} (${history.length})',
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      if (history.isEmpty)
                        Text(trLang(widget.lang, 'No payouts yet.', 'अभी कोई पेआउट नहीं।', 'अजून पेआउट नाही.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        ...history.map((h) => Container(
                              margin: const EdgeInsets.only(bottom: 5),
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${strOf(h, ['period', 'month', 'date'], '—')} · ${strOf(h, ['status'], 'processed')}',
                                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
                                    ),
                                  ),
                                  Text(_rupees(h['amountPaisa'] ?? h['netPayoutPaisa']),
                                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFF047857))),
                                ],
                              ),
                            )),
                    ],
                  ),
                ),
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
              style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(value, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
