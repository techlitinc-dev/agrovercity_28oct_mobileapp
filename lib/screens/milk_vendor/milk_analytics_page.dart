// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Delivery Analytics
// Single-purpose page (user decision 2026-12-21): outer desk tabs
// (Clients / Deliveries / Bills / Analytics) and outer tab name `Analytics`
// removed. Standalone renders gold header `Delivery Analytics` + analytics
// body directly. API: GET /v1/milk-seller/analytics (MV2).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MilkAnalyticsPage extends StatefulWidget {
  final String lang;

  /// When true, renders only the analytics body (no desk) so the page can
  /// live as the Analytics tab inside the Punch Sheet desk.
  final bool embedded;
  const MilkAnalyticsPage({super.key, this.lang = 'en', this.embedded = false});

  @override
  State<MilkAnalyticsPage> createState() => _MilkAnalyticsPageState();
}

class _MilkAnalyticsPageState extends State<MilkAnalyticsPage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  Map<String, dynamic> _a = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final a = await ApiService.getMilkAnalytics();
    if (!mounted) return;
    setState(() {
      _a = a;
      _loading = false;
    });
  }

  /// money.* and top-client billed amounts come back in rupees (not paisa).
  String _inr(num? rupees) => '₹${(rupees ?? 0).round()}';

  @override
  Widget build(BuildContext context) {
    final mtd = _a['monthToDate'] is Map
        ? Map<String, dynamic>.from(_a['monthToDate'] as Map)
        : <String, dynamic>{};
    final money = _a['money'] is Map
        ? Map<String, dynamic>.from(_a['money'] as Map)
        : <String, dynamic>{};
    final clients = _a['clients'] is Map
        ? Map<String, dynamic>.from(_a['clients'] as Map)
        : <String, dynamic>{};
    final topClients = <Map<String, dynamic>>[
      if (_a['topClients'] is List)
        ...(_a['topClients'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      if (_a['topClients'] is! List && _a['perClient'] is List)
        ...(_a['perClient'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final trend = <Map<String, dynamic>>[
      if (_a['monthlyTrend'] is List)
        ...(_a['monthlyTrend'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      if (_a['monthlyTrend'] is! List && _a['trend'] is List)
        ...(_a['trend'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final maxTrend = trend.fold<num>(1, (m, t) {
      final v = numOf(t, ['liters', 'totalLiters']) ?? 0;
      return v > m ? v : m;
    });

    final body = RefreshIndicator(
      onRefresh: _load,
      color: _accent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: _loading
            ? const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator(color: _accent)),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  farmerCard(
                    borderColor: _accent.withValues(alpha: 0.25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trLang(widget.lang, 'Month Liters', 'माह के लीटर', 'महिन्याचे लिटर'),
                          style: GoogleFonts.inter(
                              fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${mtd['liters'] ?? mtd['totalLiters'] ?? 0}${trLang(widget.lang, 'L', 'ली', 'लि')}',
                          style: GoogleFonts.inter(
                              fontSize: 22, fontWeight: FontWeight.w800, color: _accent),
                        ),
                        Text(
                          '${mtd['deliveredDays'] ?? 0} ${trLang(widget.lang, 'delivered days', 'डिलीवर्ड दिन', 'डिलिव्हर दिवस')}',
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  farmerCard(
                    borderColor: _accent.withValues(alpha: 0.25),
                    child: Row(
                      children: [
                        _tile(trLang(widget.lang, 'Billed', 'बिल्ड', 'बिल्ड'),
                            _inr(numOf(money, ['billedRupees'])), const Color(0xFF1D4ED8)),
                        _tile(trLang(widget.lang, 'Collected', 'वसूली', 'वसुली'),
                            _inr(numOf(money, ['collectedRupees'])), const Color(0xFF047857)),
                        _tile(trLang(widget.lang, 'Outstanding', 'बाकी', 'थकबाकी'),
                            _inr(numOf(money, ['outstandingRupees'])), const Color(0xFFB45309)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  farmerCard(
                    child: Row(
                      children: [
                        _tile(trLang(widget.lang, 'Total clients', 'कुल ग्राहक', 'एकूण ग्राहक'),
                            '${clients['total'] ?? 0}', const Color(0xFF64748B)),
                        _tile(trLang(widget.lang, 'Active clients', 'सक्रिय ग्राहक', 'सक्रिय ग्राहक'),
                            '${clients['active'] ?? 0}', const Color(0xFF047857)),
                        _tile(trLang(widget.lang, 'New clients', 'नए ग्राहक', 'नवीन ग्राहक'),
                            '${clients['newThisMonth'] ?? 0}', const Color(0xFFB45309)),
                      ],
                    ),
                  ),
                  if (topClients.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _sectionTitle(Icons.emoji_events_outlined,
                        trLang(widget.lang, 'Top clients (billed)', 'टॉप ग्राहक (बिल्ड)', 'टॉप ग्राहक (बिल्ड)')),
                    for (final c in topClients.take(5))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: farmerCard(
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(strOf(c, ['name', 'clientName'], '—'),
                                    style: GoogleFonts.inter(
                                        fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                              ),
                              Text(_inr(numOf(c, ['billedRupees', 'billedPaisa', 'amountRupees'])),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF047857))),
                            ],
                          ),
                        ),
                      ),
                  ],
                  if (trend.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    _sectionTitle(Icons.bar_chart_rounded,
                        trLang(widget.lang, '6-month liters trend', '6-माह लीटर रुझान', '6-महिने लिटर ट्रेंड')),
                    farmerCard(
                      borderColor: _accent.withValues(alpha: 0.25),
                      child: Column(
                        children: [
                          for (final t in trend.take(6))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 64,
                                    child: Text(strOf(t, ['month'], '—'),
                                        style: GoogleFonts.inter(
                                            fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xFF64748B))),
                                  ),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: ((numOf(t, ['liters', 'totalLiters']) ?? 0) / maxTrend)
                                            .clamp(0.0, 1.0),
                                        minHeight: 10,
                                        backgroundColor: const Color(0xFFF1F5F9),
                                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFC68A00)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text('${numOf(t, ['liters', 'totalLiters']) ?? 0}${trLang(widget.lang, 'L', 'ली', 'लि')}',
                                      style: GoogleFonts.inter(
                                          fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xFF334155))),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (_a.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: Text(
                          trLang(widget.lang, 'Analytics data unavailable right now.',
                              'अभी एनालिटिक्स उपलब्ध नहीं।', 'सध्या विश्लेषण उपलब्ध नाही.'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _header(context),
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF8D6E00), Color(0xFFC68A00), Color(0xFFDAA520)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 14, 16),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.insights_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Delivery Analytics', 'डिलीवरी एनालिटिक्स', 'डिलिव्हरी ॲनालिटिक्स'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Monthly delivery summary', 'मासिक डिलीवरी सारांश', 'मासिक डिलिव्हरी सारांश'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: _accent),
          const SizedBox(width: 6),
          Text(title,
              style: GoogleFonts.inter(
                  fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155))),
        ],
      ),
    );
  }

  Widget _tile(String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
          const SizedBox(height: 3),
          Text(value,
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
