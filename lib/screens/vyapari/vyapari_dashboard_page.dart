// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Dashboard
// Web parity: /vyapari — pipeline counts, offers awaiting action, commission
// summary (earned/pending/paid), network (farmers/buyers), trust-tier card,
// settlements list. API: /v1/broker/dashboard, trust-tier, commissions,
// settlements (V1-V4). Role-gated: 403 → empty states, no crash.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class VyapariDashboardPage extends StatefulWidget {
  final String lang;
  const VyapariDashboardPage({super.key, this.lang = 'en'});

  @override
  State<VyapariDashboardPage> createState() => _VyapariDashboardPageState();
}

class _VyapariDashboardPageState extends State<VyapariDashboardPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  Map<String, dynamic> _dashboard = {};
  Map<String, dynamic> _trust = {};
  Map<String, dynamic> _commissions = {};
  List<Map<String, dynamic>> _settlements = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getVyapariDashboard(),
      ApiService.getVyapariTrustTier(),
      ApiService.getVyapariCommissions(),
      ApiService.getVyapariSettlements(),
    ]);
    if (!mounted) return;
    setState(() {
      _dashboard = results[0] as Map<String, dynamic>;
      _trust = results[1] as Map<String, dynamic>;
      _commissions = results[2] as Map<String, dynamic>;
      _settlements = results[3] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  String _rupees(num? paisa) => '₹${((paisa ?? 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final commission = _dashboard['commission'] is Map
        ? Map<String, dynamic>.from(_dashboard['commission'] as Map)
        : <String, dynamic>{};
    final network = _dashboard['network'] is Map
        ? Map<String, dynamic>.from(_dashboard['network'] as Map)
        : <String, dynamic>{};
    final offersAwaiting = _dashboard['offersAwaiting'] is Map
        ? Map<String, dynamic>.from(_dashboard['offersAwaiting'] as Map)
        : <String, dynamic>{};
    final awaiting = <Map<String, dynamic>>[
      if (offersAwaiting['data'] is List)
        ...(offersAwaiting['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final proven = _trust['proven'] == true;
    final caseStatus = strOf(_trust, ['caseStatus'], 'missing');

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
                          _buildStatRow([
                            _stat(
                              trLang(widget.lang, 'Active Deals', 'सक्रिय सौदे', 'सक्रिय सौदे'),
                              '${_dashboard['activeDeals'] ?? 0}',
                              Icons.handshake_outlined,
                            ),
                            _stat(
                              trLang(widget.lang, 'New Leads', 'नवीन लीड्स', 'नवीन लीड्स'),
                              '${_dashboard['newLeads'] ?? 0}',
                              Icons.person_add_alt_outlined,
                            ),
                            _stat(
                              trLang(widget.lang, 'Need Evidence', 'पुरावा आवश्यक', 'पुरावा आवश्यक'),
                              '${_dashboard['dealsNeedingEvidence'] ?? 0}',
                              Icons.fact_check_outlined,
                            ),
                          ]),
                          const SizedBox(height: 12),
                          farmerCard(
                            borderColor: _accent.withValues(alpha: 0.25),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  trLang(widget.lang, 'Commission', 'कमीशन', 'कमीशन'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _moneyItem(trLang(widget.lang, 'Earned', 'कमाई', 'कमाई'),
                                        _rupees(numOf(commission, ['earnedPaisa'])), const Color(0xFF047857)),
                                    _moneyItem(trLang(widget.lang, 'Pending', 'लंबित', 'प्रलंबित'),
                                        _rupees(numOf(commission, ['pendingPaisa'])), _accent),
                                    _moneyItem(trLang(widget.lang, 'Paid', 'चुकता', 'भरले'),
                                        _rupees(numOf(commission, ['paidPaisa'])), const Color(0xFF64748B)),
                                  ],
                                ),
                                const Divider(height: 18),
                                Row(
                                  children: [
                                    _moneyItem(
                                        trLang(widget.lang, 'Completed', 'पूर्ण सौदे', 'पूर्ण सौदे'),
                                        '${_commissions['completedDealsCount'] ?? 0}',
                                        const Color(0xFF1D4ED8)),
                                    _moneyItem(
                                        trLang(widget.lang, 'Payout Due', 'देय भुगतान', 'देय देयक'),
                                        _rupees(numOf(_commissions, ['pendingPayout'])), const Color(0xFFB45309)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          _buildTrustCard(proven, caseStatus),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.people_alt_outlined, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'My Network', 'मेरा नेटवर्क', 'माझे नेटवर्क'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          farmerCard(
                            child: Row(
                              children: [
                                _moneyItem(trLang(widget.lang, 'Farmers', 'किसान', 'शेतकरी'),
                                    '${network['farmers'] ?? 0}', const Color(0xFF047857)),
                                _moneyItem(trLang(widget.lang, 'Buyers', 'खरीदार', 'खरेदीदार'),
                                    '${network['buyers'] ?? 0}', _accent),
                                _moneyItem(
                                    trLang(widget.lang, 'Settlements', 'सेटलमेंट', 'सेटलमेंट'),
                                    '${_settlements.length}',
                                    const Color(0xFF64748B)),
                              ],
                            ),
                          ),
                          if (awaiting.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.notifications_active_outlined, size: 15, color: _accent),
                                const SizedBox(width: 6),
                                Text(
                                  trLang(widget.lang, 'Offers awaiting (${awaiting.length})',
                                      'लंबित ऑफर (${awaiting.length})', 'प्रलंबित ऑफर (${awaiting.length})'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            for (final o in awaiting)
                              farmerCard(
                                borderColor: _accent.withValues(alpha: 0.25),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF3E0),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Icons.local_offer_outlined, color: _accent, size: 18),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        [
                                          strOf(o, ['commodity', 'crop'], '—'),
                                          if (numOf(o, ['quantityQuintals']) != null)
                                            '${numOf(o, ['quantityQuintals'])!.toStringAsFixed(0)} q',
                                          if (numOf(o, ['pricePerUnit', 'amount']) != null)
                                            '₹${numOf(o, ['pricePerUnit', 'amount'])!.round()}/q',
                                        ].join(' · '),
                                        style: GoogleFonts.inter(
                                            fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ] else
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              child: Center(
                                child: Text(
                                  trLang(widget.lang, 'No offers awaiting action.',
                                      'कोई लंबित ऑफर नहीं।', 'कोणतेही प्रलंबित ऑफर नाही.'),
                                  style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF94A3B8)),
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
          colors: [Color(0xFFEF6C00), Color(0xFFF57C00), Color(0xFFFB8C00)],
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
                child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 22),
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
                      trLang(widget.lang, 'Deals, commissions & network', 'सौदे, कमीशन व नेटवर्क',
                          'सौदे, कमिशन व नेटवर्क'),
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

  Widget _buildStatRow(List<Widget> items) {
    return Row(children: items.expand((w) => [Expanded(child: w), const SizedBox(width: 8)]).toList()
      ..removeLast());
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
              style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
          const SizedBox(height: 2),
          Text(label,
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _moneyItem(String label, String value, Color color) {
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

  Widget _buildTrustCard(bool proven, String caseStatus) {
    return farmerCard(
      borderColor: proven ? const Color(0xFFA5D6A7) : const Color(0xFFFFE082),
      child: Row(
        children: [
          Icon(
            proven ? Icons.verified_rounded : Icons.gpp_maybe_rounded,
            color: proven ? const Color(0xFF2E7D32) : const Color(0xFFB45309),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trLang(widget.lang, 'Trust & Verification', 'विश्वास व सत्यापन', 'विश्वास व सत्यापन'),
                  style: GoogleFonts.inter(
                      fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                ),
                Text(
                  '${trLang(widget.lang, 'Status', 'स्थिति', 'स्थिती')}: $caseStatus'
                  '${numOf(_trust, ['slaHours']) != null ? ' · SLA ${numOf(_trust, ['slaHours'])!.round()}h' : ''}',
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          farmerStatusChip(
            proven
                ? trLang(widget.lang, 'Proven', 'सिद्ध', 'सिद्ध')
                : trLang(widget.lang, 'Unproven', 'असिद्ध', 'असिद्ध'),
            proven ? const Color(0xFF047857) : const Color(0xFFB45309),
          ),
        ],
      ),
    );
  }
}
