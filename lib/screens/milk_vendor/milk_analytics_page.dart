// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Delivery Analytics
// Web parity: /milkSeller/analytics — collection vs payment summary tiles
// and delivery trend. API: GET /v1/milk-seller/analytics (MV2).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MilkAnalyticsPage extends StatefulWidget {
  final String lang;
  const MilkAnalyticsPage({super.key, this.lang = 'en'});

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

  @override
  Widget build(BuildContext context) {
    final today = _a['today'] is Map ? Map<String, dynamic>.from(_a['today'] as Map) : <String, dynamic>{};
    final mtd = _a['monthToDate'] is Map ? Map<String, dynamic>.from(_a['monthToDate'] as Map) : <String, dynamic>{};
    final clients = _a['clients'] is Map ? Map<String, dynamic>.from(_a['clients'] as Map) : <String, dynamic>{};
    final collections = _a['collections'] is Map ? Map<String, dynamic>.from(_a['collections'] as Map) : <String, dynamic>{};
    final payments = _a['payments'] is Map ? Map<String, dynamic>.from(_a['payments'] as Map) : <String, dynamic>{};

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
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
                                  '${trLang(widget.lang, 'Delivery analytics', 'डिलीवरी एनालिटिक्स', 'डिलिव्हरी ॲनालिटिक्स')} · ${strOf(_a, ['month'], '')}',
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _tile(trLang(widget.lang, 'Expected', 'अपेक्षित', 'अपेक्षित'),
                                        '${today['expectedDeliveries'] ?? 0}', const Color(0xFF1D4ED8)),
                                    _tile(trLang(widget.lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर'),
                                        '${today['deliveredCount'] ?? 0}', const Color(0xFF047857)),
                                    _tile(trLang(widget.lang, 'Missed', 'छूटे', 'चुकले'),
                                        '${today['missedCount'] ?? 0}', const Color(0xFFB91C1C)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          farmerCard(
                            borderColor: _accent.withValues(alpha: 0.25),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  trLang(widget.lang, 'Collections vs payments', 'वसूली बनाम भुगतान', 'वसुली विरुद्ध देयके'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _tile(trLang(widget.lang, 'Litres (MTD)', 'लीटर (MTD)', 'लिटर (MTD)'),
                                        '${mtd['liters'] ?? mtd['totalLiters'] ?? 0}', _accent),
                                    _tile(trLang(widget.lang, 'Collected', 'वसूली', 'वसुली'),
                                        '₹${(numOf(collections, ['totalRupees', 'amountRupees']) ?? 0).round()}', const Color(0xFF047857)),
                                    _tile(trLang(widget.lang, 'Paid', 'भुगतान', 'देयके'),
                                        '₹${(numOf(payments, ['totalRupees', 'amountRupees']) ?? 0).round()}', const Color(0xFF1D4ED8)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          farmerCard(
                            child: Row(
                              children: [
                                _tile(trLang(widget.lang, 'Clients', 'ग्राहक', 'ग्राहक'),
                                    '${clients['total'] ?? 0}', const Color(0xFF64748B)),
                                _tile(trLang(widget.lang, 'Active', 'सक्रिय', 'सक्रिय'),
                                    '${clients['active'] ?? 0}', const Color(0xFF047857)),
                                _tile(trLang(widget.lang, 'New', 'नए', 'नवीन'),
                                    '${clients['newThisMonth'] ?? 0}', const Color(0xFFB45309)),
                              ],
                            ),
                          ),
                          if (_a.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(
                                  trLang(widget.lang, 'Complete vendor KYC to see analytics.',
                                      'एनालिटिक्स देखने के लिए विक्रेता KYC पूरा करें।', 'ॲनालिटिक्ससाठी विक्रेता KYC पूर्ण करा.'),
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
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
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Trends & collections', 'रुझान व वसूली', 'ट्रेंड व वसुली'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
