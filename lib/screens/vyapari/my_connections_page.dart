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
  // 2026-12-26 (user request): Leads & Deals sections with working remove —
  // leads withdraw via PATCH outcome; deals (offers) withdraw via
  // POST /v1/offers/{id}/withdraw.
  List<Map<String, dynamic>> _leads = [];
  List<Map<String, dynamic>> _deals = [];
  String? _busyId;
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
    final results = await Future.wait([
      ApiService.getChatRooms(persona: 'seller'),
      ApiService.getMyLeads(),
      ApiService.getMyOffers(filter: 'sent'),
    ]);
    if (!mounted) return;
    setState(() {
      _rooms = results[0] as List<Map<String, dynamic>>;
      final leadsMap = results[1] as Map<String, List<Map<String, dynamic>>>;
      _leads = leadsMap['sent'] ?? [];
      _deals = results[2] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  Future<void> _withdrawLead(Map<String, dynamic> lead) async {
    final id = strOf(lead, ['id', 'leadId']);
    if (id.isEmpty) return;
    setState(() => _busyId = id);
    try {
      await ApiService.patchLeadOutcome(id, 'withdrawn');
      if (!mounted) return;
      farmerToast(
        context,
        trLang(widget.lang, 'Lead withdrawn.', 'लीड वापस ली गई।', 'लीड मागे घेतली.'),
        const Color(0xFF15803D),
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _withdrawDeal(Map<String, dynamic> offer) async {
    final id = strOf(offer, ['id', 'offerId']);
    if (id.isEmpty) return;
    setState(() => _busyId = id);
    try {
      await ApiService.offerAction(id, 'withdraw');
      if (!mounted) return;
      farmerToast(
        context,
        trLang(widget.lang, 'Offer withdrawn.', 'ऑफर वापस लिया गया।', 'ऑफर मागे घेतला.'),
        const Color(0xFF15803D),
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  String _leadStatusLabel(String s) => switch (s) {
        'submitted' || 'new' => trLang(widget.lang, 'Submitted', 'सबमिट किया', 'सबमिट केले'),
        'contacted' => trLang(widget.lang, 'In contact', 'संपर्क में', 'संपर्कात'),
        'dealDone' || 'sold' => trLang(widget.lang, 'Deal completed', 'सौदा पूरा', 'करार पूर्ण'),
        'dismissed' => trLang(widget.lang, 'Did not happen', 'हुआ नहीं', 'झाले नाही'),
        'withdrawn' => trLang(widget.lang, 'Withdrawn', 'वापस लिया', 'मागे घेतले'),
        'rejected' => trLang(widget.lang, 'Rejected', 'अस्वीकृत', 'नाकारलेले'),
        _ => s,
      };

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
                          _buildLeadsSection(),
                          const SizedBox(height: 10),
                          _buildDealsSection(),
                          const SizedBox(height: 10),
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

  Widget _buildLeadsSection() {
    final active = _leads.where((l) => !const ['dealDone', 'dismissed', 'withdrawn', 'rejected', 'sold'].contains(strOf(l, ['status']))).toList();
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${trLang(widget.lang, 'Leads', 'लीड्स', 'लीड्स')} (${_leads.length})',
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
          ),
          if (_leads.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                trLang(widget.lang, 'No leads yet — tap "Contact Farmer" on a produce lot.',
                    'अभी कोई लीड नहीं — किसी प्रोड्यूस लॉट पर "किसान से संपर्क करें" दबाएं।',
                    'अजून लीड नाहीत — कोणत्याही लॉटवर "शेतकऱ्याशी संपर्क करा" दाबा.'),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
              ),
            )
          else ...[
            for (final l in _leads.take(5)) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [strOf(l, ['crop']), strOf(l, ['farmerName', 'farmer', 'name'])].where((e) => e.isNotEmpty).join(' · '),
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          _leadStatusLabel(strOf(l, ['status'], 'submitted')),
                          style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),
                  if (active.contains(l))
                    TextButton(
                      onPressed: _busyId == strOf(l, ['id', 'leadId']) ? null : () => _withdrawLead(l),
                      child: Text(
                        trLang(widget.lang, 'Withdraw', 'वापस लें', 'मागे घ्या'),
                        style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.red.shade600),
                      ),
                    ),
                ],
              ),
            ],
            if (_leads.length > 5)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('+${_leads.length - 5} more',
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildDealsSection() {
    final active = _deals.where((o) => strOf(o, ['status'], 'pending') == 'pending').toList();
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${trLang(widget.lang, 'Deals (offers placed)', 'सौदे (भेजे गए ऑफर)', 'सौदे (पाठवलेले ऑफर)')} (${_deals.length})',
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
          ),
          if (_deals.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                trLang(widget.lang, 'No offers placed yet — find produce and place an offer.',
                    'अभी कोई ऑफर नहीं — उपज खोजें और ऑफर दें।',
                    'अजून ऑफर नाहीत — उपज शोधा आणि ऑफर द्या.'),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
              ),
            )
          else ...[
            for (final o in _deals.take(5)) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '₹${(numOf(o, ['pricePerUnit']) ?? 0).round()}/${strOf(o, ['unit'], 'quintal')} · ${strOf(o, ['toName'], '')}',
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          strOf(o, ['status'], 'pending').toUpperCase(),
                          style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),
                  if (active.contains(o))
                    TextButton(
                      onPressed: _busyId == strOf(o, ['id', 'offerId']) ? null : () => _withdrawDeal(o),
                      child: Text(
                        trLang(widget.lang, 'Withdraw', 'वापस लें', 'मागे घ्या'),
                        style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.red.shade600),
                      ),
                    ),
                ],
              ),
            ],
            if (_deals.length > 5)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('+${_deals.length - 5} more',
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
              ),
          ],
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
