// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Dashboard
// Vendor Desk cockpit: today's expected vs delivered litres, month-to-date
// tiles, active clients, quick links. API: GET /v1/milk-vendor/today (MV1),
// /v1/milk-seller/analytics (MV2), profile (MV3). KYC-gated on pendingKyc
// accounts → degrade to zeros.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MilkDashboardPage extends StatefulWidget {
  final String lang;
  const MilkDashboardPage({super.key, this.lang = 'en'});

  @override
  State<MilkDashboardPage> createState() => _MilkDashboardPageState();
}

class _MilkDashboardPageState extends State<MilkDashboardPage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  Map<String, dynamic> _today = {};
  Map<String, dynamic> _analytics = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getMilkToday(),
      ApiService.getMilkAnalytics(),
    ]);
    if (!mounted) return;
    setState(() {
      _today = results[0];
      _analytics = results[1];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final aToday = _analytics['today'] is Map
        ? Map<String, dynamic>.from(_analytics['today'] as Map)
        : <String, dynamic>{};
    final mtd = _analytics['monthToDate'] is Map
        ? Map<String, dynamic>.from(_analytics['monthToDate'] as Map)
        : <String, dynamic>{};
    final clients = _analytics['clients'] is Map
        ? Map<String, dynamic>.from(_analytics['clients'] as Map)
        : <String, dynamic>{};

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
                          Row(
                            children: [
                              _stat(
                                trLang(widget.lang, 'Expected', 'अपेक्षित', 'अपेक्षित'),
                                '${aToday['expectedLiters'] ?? 0}${trLang(widget.lang, 'L', 'ली', 'लि')}',
                                Icons.water_drop_outlined,
                              ),
                              _stat(
                                trLang(widget.lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर'),
                                '${aToday['liters'] ?? 0}${trLang(widget.lang, 'L', 'ली', 'लि')}',
                                Icons.check_circle_outline_rounded,
                              ),
                              _stat(
                                trLang(widget.lang, 'Missed', 'छूटे', 'चुकले'),
                                '${aToday['missedCount'] ?? 0}',
                                Icons.cancel_outlined,
                              ),
                            ].expand((w) => [Expanded(child: w), const SizedBox(width: 8)]).toList()
                              ..removeLast(),
                          ),
                          const SizedBox(height: 12),
                          farmerCard(
                            borderColor: _accent.withValues(alpha: 0.25),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  trLang(widget.lang, 'Month to date', 'माह तक', 'महिन्यात आजपर्यंत'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _money(trLang(widget.lang, 'Delivered days', 'डिलीवर्ड दिन', 'डिलिव्हर दिवस'),
                                        '${mtd['deliveredDays'] ?? 0}', const Color(0xFF047857)),
                                    _money(trLang(widget.lang, 'Missed days', 'छूटे दिन', 'चुकले दिवस'),
                                        '${mtd['missedDays'] ?? 0}', const Color(0xFFB91C1C)),
                                    _money(trLang(widget.lang, 'Litres', 'लीटर', 'लिटर'),
                                        '${mtd['liters'] ?? mtd['totalLiters'] ?? 0}', _accent),
                                  ],
                                ),
                                const Divider(height: 18),
                                Row(
                                  children: [
                                    _money(trLang(widget.lang, 'Clients', 'ग्राहक', 'ग्राहक'),
                                        '${clients['total'] ?? 0}', const Color(0xFF1D4ED8)),
                                    _money(trLang(widget.lang, 'Active', 'सक्रिय', 'सक्रिय'),
                                        '${clients['active'] ?? 0}', const Color(0xFF047857)),
                                    _money(trLang(widget.lang, 'New this month', 'नए इस माह', 'या महिन्यात नवीन'),
                                        '${clients['newThisMonth'] ?? 0}', const Color(0xFF64748B)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (_today.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(
                                  trLang(widget.lang, 'Complete vendor KYC to see today’s run.',
                                      'आज की डिलीवरी देखने के लिए विक्रेता KYC पूरा करें।',
                                      'आजची डिलिव्हरी पाहण्यासाठी विक्रेता KYC पूर्ण करा.'),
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
                child: const Icon(Icons.water_drop_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Dashboard', 'डैशबोर्ड', 'डॅशबोर्ड'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Doodh Vala desk', 'दूध वाला डेस्क', 'दूध वाला डेस्क'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: Color(0xFF00E676), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text('Live',
                        style: GoogleFonts.inter(
                            fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value, IconData icon) {
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _accent),
          const SizedBox(height: 6),
          Text(value,
              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
          const SizedBox(height: 2),
          Text(label,
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _money(String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
          const SizedBox(height: 3),
          Text(value,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
