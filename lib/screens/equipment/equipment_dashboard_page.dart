// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — Dashboard
// Web parity: /equipment — Add Equipment / View Requests action cards,
// Availability Summary (View Calendar →, verified & under-review machines),
// pending strip (quote banner + Review rows, View All →), machines +
// utilization, weekly income, damage claims, next payout/service cards.
// (No maintenance or TDS sections — the web dashboard has neither.)
// API: GET /v1/equipment/owner/dashboard (E1), owner/requests?status=pending
// (E8), demand-posts (E18), owner/fleet (E4).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'booking_requests_page.dart';
import 'equipment_schedule_page.dart';
import 'my_equipment_page.dart';

class EquipmentDashboardPage extends StatefulWidget {
  final String lang;
  const EquipmentDashboardPage({super.key, this.lang = 'en'});

  @override
  State<EquipmentDashboardPage> createState() => _EquipmentDashboardPageState();
}

class _EquipmentDashboardPageState extends State<EquipmentDashboardPage> {
  static const Color _accent = Color(0xFF7B1FA2);

  bool _loading = true;
  Map<String, dynamic> _dashboard = {};
  List<Map<String, dynamic>> _pending = [];
  List<Map<String, dynamic>> _demandPosts = [];
  List<Map<String, dynamic>> _fleet = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getEquipmentOwnerDashboard(),
      ApiService.getEquipmentOwnerRequests(status: 'pending'),
      ApiService.getEquipmentDemandPosts(),
      ApiService.getEquipmentFleet(),
    ]);
    if (!mounted) return;
    setState(() {
      _dashboard = results[0] as Map<String, dynamic>;
      _pending = results[1] as List<Map<String, dynamic>>;
      _demandPosts = results[2] as List<Map<String, dynamic>>;
      _fleet = results[3] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  String _rupeesPaisa(num? paisa) => '₹${((paisa ?? 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final machines = _dashboard['machines'] is Map
        ? Map<String, dynamic>.from(_dashboard['machines'] as Map)
        : <String, dynamic>{};
    final outNow = _dashboard['machinesOutNow'] is Map
        ? Map<String, dynamic>.from(_dashboard['machinesOutNow'] as Map)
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
                                trLang(widget.lang, 'Machines', 'मशीनें', 'यंत्रे'),
                                '${machines['count'] ?? 0}',
                                Icons.agriculture_rounded,
                              ),
                              _stat(
                                trLang(widget.lang, 'Out Now', 'बाहर', 'बाहेर'),
                                '${outNow['count'] ?? 0}',
                                Icons.precision_manufacturing_rounded,
                              ),
                              _stat(
                                trLang(widget.lang, 'Pending', 'लंबित', 'प्रलंबित'),
                                '${_dashboard['pendingApprovals'] ?? 0}',
                                Icons.assignment_late_rounded,
                              ),
                            ].expand((w) => [Expanded(child: w), const SizedBox(width: 8)]).toList()
                              ..removeLast(),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _actionCard(
                                  icon: Icons.add_rounded,
                                  title: trLang(widget.lang, 'Add Equipment', 'उपकरण जोड़ें', 'उपकरण जोडा'),
                                  subtitle: trLang(
                                    widget.lang,
                                    'List a machine with pricing, operator option and photos.',
                                    'मूल्य, ऑपरेटर विकल्प और फोटो के साथ मशीन सूचीबद्ध करें।',
                                    'किंमत, ऑपरेटर पर्याय आणि फोटोसह यंत्र नोंदवा.',
                                  ),
                                  filled: true,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => MyEquipmentPage(lang: widget.lang)),
                                  ).then((_) => _load()),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _actionCard(
                                  icon: Icons.fact_check_outlined,
                                  title: trLang(widget.lang, 'View Requests', 'अनुरोध देखें', 'विनंत्या पहा'),
                                  subtitle: trLang(
                                    widget.lang,
                                    '${_pending.length + _demandPosts.length} pending — '
                                        '${_pending.length} bookings · ${_demandPosts.length} equipment requests',
                                    '${_pending.length + _demandPosts.length} लंबित — '
                                        '${_pending.length} बुकिंग · ${_demandPosts.length} उपकरण अनुरोध',
                                    '${_pending.length + _demandPosts.length} प्रलंबित — '
                                        '${_pending.length} बुकिंग · ${_demandPosts.length} उपकरण विनंत्या',
                                  ),
                                  filled: false,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => EquipmentBookingRequestsPage(lang: widget.lang)),
                                  ).then((_) => _load()),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          farmerCard(
                            borderColor: _accent.withValues(alpha: 0.25),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.calendar_month_rounded, size: 15, color: _accent),
                                    const SizedBox(width: 6),
                                    Text(
                                      trLang(widget.lang, 'Availability Summary', 'उपलब्धता सारांश',
                                          'उपलब्धता सारांश'),
                                      style: GoogleFonts.inter(
                                          fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => EquipmentSchedulePage(lang: widget.lang)),
                                      ).then((_) => _load()),
                                      child: Text(
                                        trLang(widget.lang, 'View Calendar →', 'कैलेंडर देखें →', 'कॅलेंडर पहा →'),
                                        style: GoogleFonts.inter(
                                            fontSize: 11, fontWeight: FontWeight.w800, color: const Color(0xFF047857)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _availCount(
                                      trLang(widget.lang, 'Verified machines', 'सत्यापित मशीनें', 'सत्यापित यंत्रे'),
                                      _verifiedMachines,
                                      const Color(0xFF047857),
                                      Icons.verified_outlined,
                                    ),
                                    const SizedBox(width: 8),
                                    _availCount(
                                      trLang(widget.lang, 'Documents under review', 'दस्तावेज़ समीक्षाधीन',
                                          'दस्तऐवज समीक्षाधीन'),
                                      _reviewMachines,
                                      const Color(0xFFB45309),
                                      Icons.hourglass_top_rounded,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(Icons.work_outline_rounded, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'Booking Requests', 'बुकिंग अनुरोध', 'बुकिंग विनंत्या'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => EquipmentBookingRequestsPage(lang: widget.lang)),
                                ).then((_) => _load()),
                                child: Text(
                                  trLang(widget.lang, 'View All →', 'सभी देखें →', 'सर्व पहा →'),
                                  style: GoogleFonts.inter(
                                      fontSize: 11, fontWeight: FontWeight.w800, color: const Color(0xFF047857)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_pending.isEmpty && _demandPosts.isEmpty)
                            farmerCard(
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Text(
                                    trLang(widget.lang, 'No pending requests right now.', 'अभी कोई लंबित अनुरोध नहीं।',
                                        'सध्या कोणतीही प्रलंबित विनंती नाही.'),
                                    style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                                  ),
                                ),
                              ),
                            )
                          else ...[
                            if (_demandPosts.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _stripRow(
                                  color: const Color(0xFFE7F6EE),
                                  border: const Color(0xFF9FD8BB),
                                  title: trLang(
                                    widget.lang,
                                    '${_demandPosts.length} farmer equipment '
                                        '${_demandPosts.length == 1 ? "request" : "requests"} waiting for your quote',
                                    'आपके उद्धरण की प्रतीक्षा में ${_demandPosts.length} किसान उपकरण अनुरोध',
                                    'तुमच्या कोटाच्या प्रतीक्षेत ${_demandPosts.length} शेतकरी उपकरण विनंत्या',
                                  ),
                                  pill: trLang(widget.lang, 'Quote', 'उद्धरण', 'कोटा'),
                                  pillColor: const Color(0xFF047857),
                                  pillBorderOnly: false,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => EquipmentBookingRequestsPage(lang: widget.lang)),
                                  ).then((_) => _load()),
                                ),
                              ),
                            for (final r in _pending.take(5))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _stripRow(
                                  color: Colors.white,
                                  border: const Color(0xFFE2E8F0),
                                  title:
                                      '${strOf(r, ['farmerName', 'farmer'], 'Farmer')} · ${strOf(r, ['equipmentName', 'machineName'], 'Equipment')}',
                                  subtitle: '${strOf(r, ['date'])} ${strOf(r, ['slotName'])}'.trim(),
                                  pill: trLang(widget.lang, 'Review', 'समीक्षा', 'आढावा'),
                                  pillColor: const Color(0xFFB45309),
                                  pillBorderOnly: true,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => EquipmentBookingRequestsPage(lang: widget.lang)),
                                  ).then((_) => _load()),
                                ),
                              ),
                          ],
                          const SizedBox(height: 4),
                          farmerCard(
                            borderColor: _accent.withValues(alpha: 0.25),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  trLang(widget.lang, 'Earnings', 'कमाई', 'कमाई'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _money(
                                      trLang(widget.lang, 'This week', 'इस सप्ताह', 'या आठवड्यात'),
                                      _rupeesPaisa(numOf(_dashboard, ['weeklyIncomePaisa'])),
                                      const Color(0xFF047857),
                                    ),
                                    _money(
                                      trLang(widget.lang, 'Next payout', 'अगला भुगतान', 'पुढील देयक'),
                                      strOf(_dashboard, ['nextPayout']).isEmpty
                                          ? '—'
                                          : _rupeesPaisa(numOf(_dashboard, ['nextPayout'])),
                                      _accent,
                                    ),
                                    _money(
                                      trLang(widget.lang, 'Damage claims', 'नुकसान दावे', 'नुकसानी दावे'),
                                      '${_dashboard['damageClaimsOpen'] ?? 0}',
                                      const Color(0xFFB91C1C),
                                    ),
                                  ],
                                ),
                                const Divider(height: 18),
                                Row(
                                  children: [
                                    _money(
                                      trLang(widget.lang, 'Utilization', 'उपयोग', 'वापर'),
                                      '${(numOf(machines, ['todayUtilizationPct']) ?? 0).toStringAsFixed(0)}%',
                                      const Color(0xFF1D4ED8),
                                    ),
                                    _money(
                                      trLang(widget.lang, 'Next service', 'अगली सर्विस', 'पुढील सेवा'),
                                      strOf(_dashboard, ['nextServiceDue']).isEmpty
                                          ? '—'
                                          : strOf(_dashboard, ['nextServiceDue']),
                                      const Color(0xFFB45309),
                                    ),
                                  ],
                                ),
                              ],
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
          colors: [Color(0xFF6A1B9A), Color(0xFF7B1FA2), Color(0xFF8E24AA)],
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
                child: const Icon(Icons.agriculture_rounded, color: Colors.white, size: 22),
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
                      trLang(widget.lang, 'Fleet, income & bookings', 'फ़्लीट, आय व बुकिंग',
                          'फ्लीट, उत्पन्न व बुकिंग'),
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
                    FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
                    const SizedBox(width: 8),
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

  // Web /equipment: verified = docStatus === "verified"; everything else
  // (incl. missing docStatus) counts as "Documents under review".
  int get _verifiedMachines =>
      _fleet.where((f) => strOf(f, ['docStatus']).toLowerCase() == 'verified').length;

  int get _reviewMachines => _fleet.length - _verifiedMachines;

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool filled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 128,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: filled ? const Color(0xFF047857) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: filled ? const Color(0xFF047857) : _accent.withValues(alpha: 0.4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: filled ? Colors.white : const Color(0xFF047857)),
            const SizedBox(height: 6),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: filled ? Colors.white : const Color(0xFF065F46),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Expanded(
              child: Text(
                subtitle,
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  color: filled ? Colors.white.withValues(alpha: 0.85) : const Color(0xFF64748B),
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _availCount(String label, int count, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$count',
                      style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
                  Text(label,
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stripRow({
    required Color color,
    required Color border,
    required String title,
    String subtitle = '',
    required String pill,
    required Color pillColor,
    required bool pillBorderOnly,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  if (subtitle.isNotEmpty)
                    Text(subtitle,
                        style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: pillBorderOnly ? pillColor.withValues(alpha: 0.08) : pillColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: pillColor.withValues(alpha: pillBorderOnly ? 0.4 : 1)),
              ),
              child: Text(
                pill,
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: pillBorderOnly ? pillColor : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
