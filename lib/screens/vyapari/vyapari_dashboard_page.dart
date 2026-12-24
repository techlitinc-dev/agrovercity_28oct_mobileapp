// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Dashboard
// Web parity: /seller (SellerHome) — "Namaste" header + Refresh, stat cards
// New Applications & Active Requirements (→ demands), Recent Connections
// list (→ connections, latest 5 leads, View All). Broker widgets from the
// old /vyapari dashboard (deals, commission, trust, network, offers) removed
// per web menu "Vyapari Trade". API: GET /v1/demands?status=all,
// GET /v1/leads/mine?filter=sent (V4b, 12x).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'my_connections_page.dart';
import 'post_requirement_page.dart';

class VyapariDashboardPage extends StatefulWidget {
  final String lang;
  const VyapariDashboardPage({super.key, this.lang = 'en'});

  @override
  State<VyapariDashboardPage> createState() => _VyapariDashboardPageState();
}

class _VyapariDashboardPageState extends State<VyapariDashboardPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  List<Map<String, dynamic>> _demands = [];
  List<Map<String, dynamic>> _leads = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.listMyDemands(status: 'all'),
      ApiService.getLeadsMine(filter: 'sent'),
    ]);
    if (!mounted) return;
    setState(() {
      _demands = results[0];
      _leads = results[1];
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _activeRequirements =>
      _demands.where((d) => strOf(d, ['status'], 'open').toLowerCase() == 'open').toList();

  List<Map<String, dynamic>> get _newApplications => _leads
      .where((l) =>
          strOf(l, ['source']) == 'demand' &&
          strOf(l, ['status'], 'submitted').toLowerCase() == 'submitted')
      .toList();

  @override
  Widget build(BuildContext context) {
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
                              Expanded(
                                child: _statCard(
                                  label: trLang(widget.lang, 'New Applications', 'नए आवेदन',
                                      'नवीन अर्ज'),
                                  value: '${_newApplications.length}',
                                  icon: Icons.person_add_alt_outlined,
                                  onTap: () => _openPage(PostRequirementPage(lang: widget.lang)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _statCard(
                                  label: trLang(widget.lang, 'Active Requirements',
                                      'सक्रिय मांगें', 'सक्रिय मागण्या'),
                                  value: '${_activeRequirements.length}',
                                  icon: Icons.campaign_outlined,
                                  onTap: () => _openPage(PostRequirementPage(lang: widget.lang)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Icon(Icons.handshake_outlined, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  trLang(widget.lang, 'Recent Connections', 'हाल के संपर्क',
                                      'अलीकडचे संपर्क'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => _openPage(VyapariConnectionsPage(lang: widget.lang)),
                                child: Text(
                                  trLang(widget.lang, 'View All →', 'सभी देखें →', 'सर्व पहा →'),
                                  style: GoogleFonts.inter(
                                      fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_leads.isEmpty)
                            farmerCard(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 18),
                                child: Center(
                                  child: Text(
                                    trLang(
                                      widget.lang,
                                      'No connections yet. Find produce or post a requirement to start connecting with farmers.',
                                      'अभी कोई संपर्क नहीं। किसानों से जुड़ने के लिए उत्पाद खोजें या मांग पोस्ट करें।',
                                      'अजून कोणतेही संपर्क नाहीत. शेतकऱ्यांशी जोडणीसाठी उत्पादन शोधा किंवा मागणी पोस्ट करा.',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                                  ),
                                ),
                              ),
                            )
                          else
                            for (final lead in _leads.take(5)) _connectionTile(lead),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openPage(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page)).then((_) => _load());
  }

  String _leadName(Map<String, dynamic> lead) {
    final contact = lead['farmerContact'];
    if (contact is Map) {
      final n = (contact['fullName'] ?? contact['name'])?.toString() ?? '';
      if (n.isNotEmpty) return n;
    }
    final n = strOf(lead, ['name', 'fullName']);
    return n.isNotEmpty ? n : trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी');
  }

  Widget _connectionTile(Map<String, dynamic> lead) {
    final name = _leadName(lead);
    final crop = strOf(lead, ['lotCrop', 'demandCrop', 'crop']);
    final status = strOf(lead, ['status'], 'submitted').toLowerCase();
    final statusColor = switch (status) {
      'submitted' => const Color(0xFFB45309),
      'contact_unlocked' || 'contacted' => const Color(0xFF1D4ED8),
      'deal_done' => const Color(0xFF047857),
      'dismissed' => const Color(0xFF64748B),
      _ => const Color(0xFF64748B),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: farmerCard(
        borderColor: _accent.withValues(alpha: 0.25),
        child: InkWell(
          onTap: () => _openPage(VyapariConnectionsPage(lang: widget.lang)),
          borderRadius: BorderRadius.circular(12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.handshake_outlined, color: _accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      crop.isNotEmpty ? '$name · $crop' : name,
                      style: GoogleFonts.inter(
                          fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      status,
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              farmerStatusChip(status, statusColor),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statCard({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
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
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ],
        ),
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
                      trLang(widget.lang, 'Applications, requirements & connections',
                          'आवेदन, मांगें और संपर्क', 'अर्ज, मागण्या व संपर्क'),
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
}
