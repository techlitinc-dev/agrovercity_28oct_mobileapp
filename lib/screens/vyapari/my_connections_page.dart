// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — My Connections
// 2026-12-25 (user decision): the web-parity Leads + Deals silos are REMOVED
// with their full functionality (broker-desk CRUD, deal detail/milestones/
// payments/contract/receipt, deal chat) — they rode the /v1/broker/* desk
// that the seller persona cannot use, so they rendered empty/broken. The
// page is now the single cross-persona All Connections view: every chat
// the vyapari account has, scoped to the seller persona's windows
// (GET /v1/chat/rooms?persona=seller, backend c0fce6d), badged by
// counterparty persona, tap → ChatThreadPage.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/all_connections_list.dart';
import '../farmer/farmer_page_common.dart';

class VyapariConnectionsPage extends StatefulWidget {
  final String lang;
  const VyapariConnectionsPage({super.key, this.lang = 'en'});

  @override
  State<VyapariConnectionsPage> createState() => _VyapariConnectionsPageState();
}

class _VyapariConnectionsPageState extends State<VyapariConnectionsPage> {
  static const Color _accent = Color(0xFFF57C00);

  // 2026-12-24/25: every chat room — the cross-persona All Connections view,
  // scoped to the seller persona's windows.
  List<Map<String, dynamic>> _rooms = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    // Pre-deploy servers ignore the persona filter and return everything
    // (live-verified); after backend c0fce6d deploys this is strict.
    final rooms = await ApiService.getChatRooms(persona: 'seller');
    if (!mounted) return;
    setState(() {
      _rooms = rooms;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Center(child: CircularProgressIndicator(color: _accent)),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    color: _accent,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              trLang(
                                widget.lang,
                                'Everyone you trade with — farmers, transporters, landlords — one tap to chat.',
                                'आपके सभी व्यापारी संपर्क — किसान, ट्रांसपोर्टर, मालिक — एक टैप पर चैट।',
                                'तुमचे सर्व व्यावसायिक संपर्क — शेतकरी, ट्रान्सपोर्टर, मालक — एक टॅपवर चॅट.',
                              ),
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                            ),
                          ),
                          AllConnectionsList(lang: widget.lang, accent: _accent, persona: 'seller'),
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
                child: const Icon(Icons.people_alt_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'My Connections', 'मेरे कनेक्शन', 'माझी कनेक्शन्स'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'All connections (${_rooms.length})', 'सभी संपर्क (${_rooms.length})', 'सर्व संपर्क (${_rooms.length})'),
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
