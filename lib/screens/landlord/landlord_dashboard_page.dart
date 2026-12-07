// ==========================================================================
// LANDLORD PAGE (docs/05) — Dashboard
// Web parity: /landlord — summary stat tiles (acres, leases, rent due,
// pending requests), profit dashboard card (income / expenses / net +
// monthly), dues list. /v1/land/analytics is premium-gated (402) and
// /v1/land/rent/dues is data-gated (403) on the dev server — both degrade
// gracefully instead of failing the page.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class LandlordDashboardPage extends StatefulWidget {
  final String lang;
  const LandlordDashboardPage({super.key, this.lang = 'en'});

  @override
  State<LandlordDashboardPage> createState() => _LandlordDashboardPageState();
}

class _LandlordDashboardPageState extends State<LandlordDashboardPage> {
  static const Color _accent = Color(0xFF00897B);

  bool _loading = true;
  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _profit = {};
  List<Map<String, dynamic>> _dues = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getLandlordSummary(),
      ApiService.getLandProfitDashboard(),
      ApiService.getLandlordRentDues(),
    ]);
    if (!mounted) return;
    setState(() {
      _summary = results[0] as Map<String, dynamic>;
      _profit = results[1] as Map<String, dynamic>;
      _dues = results[2] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  String _rupees(dynamic paisa) => '₹${((paisa is num ? paisa : 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final income = _profit['income'] is Map
        ? Map<String, dynamic>.from(_profit['income'] as Map)
        : <String, dynamic>{};
    final byMonth = _profit['byMonth'] is List
        ? List<Map<String, dynamic>>.from((_profit['byMonth'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Dashboard', 'डैशबोर्ड', 'डॅशबोर्ड'),
      subtitle: trLang(
        widget.lang,
        'Your land, leases & rental income at a glance',
        'आपकी ज़मीन, लीज़ और किराया आय एक नज़र में',
        'तुमची जमीन, लीज व भाडे उत्पन्न एका नजरेत',
      ),
      icon: Icons.landscape_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(
                  trLang(widget.lang, 'Loading dashboard…', 'डैशबोर्ड लोड हो रहा है…', 'डॅशबोर्ड लोड होत आहे…'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Summary stat tiles
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        trLang(widget.lang, 'LAND SUMMARY', 'भूमि सारांश', 'जमीन सारांश'),
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: const Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _tile(
                            trLang(widget.lang, 'Acres owned', 'स्वामित्व एकड़', 'मालकी एकर'),
                            '${_summary['acresOwned'] ?? 0}',
                            const Color(0xFF0F172A),
                          ),
                          _tile(
                            trLang(widget.lang, 'Active leases', 'सक्रिय लीज़', 'सक्रिय लीज'),
                            '${_summary['activeLeases'] ?? 0}',
                            const Color(0xFF047857),
                          ),
                          _tile(
                            trLang(widget.lang, 'Rent due this month', 'इस माह बकाया किराया', 'या महिन्यात थकबाकी भाडे'),
                            _rupees(_summary['rentDueThisMonthPaisa']),
                            (_summary['rentDueThisMonthPaisa'] is num && (_summary['rentDueThisMonthPaisa'] as num) > 0)
                                ? const Color(0xFFB45309)
                                : const Color(0xFF0F172A),
                          ),
                          _tile(
                            trLang(widget.lang, 'Pending requests', 'लंबित अनुरोध', 'प्रलंबित विनंत्या'),
                            '${_summary['pendingRequests'] ?? 0}',
                            (_summary['pendingRequests'] is num && (_summary['pendingRequests'] as num) > 0)
                                ? _accent
                                : const Color(0xFF0F172A),
                          ),
                          _tile(
                            trLang(widget.lang, 'Expiring leases', 'समाप्त होती लीज़', 'समाप्त होणारे लीज'),
                            '${_summary['expiringLeases'] ?? 0}',
                            const Color(0xFF64748B),
                          ),
                          _tile(
                            trLang(widget.lang, 'Total listings', 'कुल लिस्टिंग', 'एकूण लिस्टिंग'),
                            '${_summary['totalListings'] ?? 0}',
                            const Color(0xFF4338CA),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Profit dashboard
                farmerCard(
                  borderColor: const Color(0xFFB2DFDB),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        trLang(widget.lang, 'PROFIT DASHBOARD', 'लाभ डैशबोर्ड', 'नफा डॅशबोर्ड'),
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: const Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _profitTile(
                              trLang(widget.lang, 'Income', 'आय', 'उत्पन्न'),
                              '₹${((income['totalRupees'] ?? 0) as num).round()}',
                              const Color(0xFF047857),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _profitTile(
                              trLang(widget.lang, 'Expenses', 'खर्च', 'खर्च'),
                              '₹${((_profit['expensesRupees'] ?? 0) as num).round()}',
                              const Color(0xFFB45309),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _profitTile(
                              trLang(widget.lang, 'Net profit', 'शुद्ध लाभ', 'निव्वळ नफा'),
                              '₹${((_profit['netProfitRupees'] ?? 0) as num).round()}',
                              ((_profit['netProfitRupees'] ?? 0) is num && ((_profit['netProfitRupees'] ?? 0) as num) >= 0)
                                  ? const Color(0xFF047857)
                                  : const Color(0xFFE11D48),
                            ),
                          ),
                        ],
                      ),
                      if (byMonth.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          trLang(widget.lang, 'Monthly', 'मासिक', 'मासिक'),
                          style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                        ),
                        const SizedBox(height: 4),
                        for (final m in byMonth.reversed.take(6))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 52,
                                  child: Text(
                                    strOf(m, ['month']),
                                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    '${trLang(widget.lang, 'rent', 'किराया', 'भाडे')} ₹${((m['rentRupees'] ?? 0) as num).round()} · ${trLang(widget.lang, 'share', 'हिस्सा', 'हिस्सा')} ₹${((m['shareRupees'] ?? 0) as num).round()} · ${trLang(widget.lang, 'net', 'नेट', 'निव्वळ')} ₹${((m['netRupees'] ?? 0) as num).round()}',
                                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF475569)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),

                // Rent dues (403-gated server-side; only rendered with data)
                if (_dues.isNotEmpty)
                  farmerCard(
                    borderColor: const Color(0xFFFDE68A),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${trLang(widget.lang, 'Rent dues', 'किराया बकाया', 'भाडे थकबाकी')} (${_dues.length})',
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFFB45309)),
                        ),
                        const SizedBox(height: 6),
                        for (final d in _dues.take(8))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              [
                                strOf(d, ['tenantName', 'tenant', 'leaseId']),
                                if (d['amountPaisa'] is num) _rupees(d['amountPaisa']),
                                strOf(d, ['dueDate', 'month']),
                              ].where((e) => e.isNotEmpty).join(' · '),
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _tile(String label, String value, Color valueColor) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w900, color: valueColor),
          ),
        ],
      ),
    );
  }

  Widget _profitTile(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDFA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFB2DFDB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w900, color: color),
          ),
        ],
      ),
    );
  }
}
