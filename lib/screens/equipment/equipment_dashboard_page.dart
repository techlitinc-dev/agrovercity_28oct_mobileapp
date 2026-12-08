// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — Dashboard
// Web parity: /equipment — machines + utilization, weekly income, pending
// approvals, damage claims, next payout/service, maintenance & TDS cards.
// API: GET /v1/equipment/owner/dashboard (E1), analytics/maintenance (402 →
// degrade, E2-E3), tds-statements (E17).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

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
  List<Map<String, dynamic>> _maintenance = [];
  Map<String, dynamic> _tds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getEquipmentOwnerDashboard(),
      ApiService.getEquipmentOwnerMaintenance(),
      ApiService.getEquipmentTdsStatements(),
    ]);
    if (!mounted) return;
    setState(() {
      _dashboard = results[0] as Map<String, dynamic>;
      _maintenance = results[1] as List<Map<String, dynamic>>;
      _tds = results[2] as Map<String, dynamic>;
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
                                    _money(
                                      trLang(widget.lang, 'TDS (194-O)', 'TDS (194-O)', 'TDS (194-O)'),
                                      _rupeesPaisa(numOf(_tds, ['totalTdsPaisa'])),
                                      const Color(0xFF64748B),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (_maintenance.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.build_rounded, size: 15, color: _accent),
                                const SizedBox(width: 6),
                                Text(
                                  trLang(widget.lang, 'Maintenance', 'रखरखाव', 'देखभाल'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            for (final m in _maintenance.take(5))
                              farmerCard(
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF3E5F5),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Icons.build_outlined, color: _accent, size: 18),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        strOf(m, ['title', 'machineName', 'description'], '—'),
                                        style: GoogleFonts.inter(
                                            fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      strOf(m, ['dueDate', 'date', 'status'], ''),
                                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                          ] else
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Center(
                                child: Text(
                                  trLang(
                                    widget.lang,
                                    'Maintenance suite is a Pro feature — entries appear after upgrade.',
                                    'रखरखाव सुइट प्रो सुविधा है — अपग्रेड के बाद प्रविष्टियाँ दिखेंगी।',
                                    'देखभाल सूट प्रो सुविधा आहे — अपग्रेडनंतर नोंदी दिसतील.',
                                  ),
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
                      trLang(widget.lang, 'Fleet, income & upkeep', 'फ़्लीट, आय व रखरखाव',
                          'फ्लीट, उत्पन्न व देखभाल'),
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
}
