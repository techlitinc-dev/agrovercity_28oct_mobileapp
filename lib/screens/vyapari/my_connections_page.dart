// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — My Connections
// Web parity: /vyapari/connections — leads (add/edit/delete) + deals with
// chat (POST /v1/broker/deals/{id}/chat-room → generic ChatThreadPage) and a
// deal detail (milestones, payment-capture, release-payout, contract,
// receipt). API V13-V15.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/all_connections_list.dart';
import '../../widgets/rating_dialog.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';
import 'deal_detail_page.dart';

class VyapariConnectionsPage extends StatefulWidget {
  final String lang;
  const VyapariConnectionsPage({super.key, this.lang = 'en'});

  @override
  State<VyapariConnectionsPage> createState() => _VyapariConnectionsPageState();
}

class _VyapariConnectionsPageState extends State<VyapariConnectionsPage> {
  static const Color _accent = Color(0xFFF57C00);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _leads = [];
  List<Map<String, dynamic>> _deals = [];
  // 2026-12-24: every chat room — the cross-persona All Connections tab.
  List<Map<String, dynamic>> _rooms = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getVyapariLeads(),
      ApiService.getVyapariDeals(),
      ApiService.getChatRooms(),
    ]);
    if (!mounted) return;
    setState(() {
      _leads = results[0];
      _deals = results[1];
      _rooms = results[2];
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
          farmerTabPills(
            tabs: [
              // 2026-12-24: first pill is the cross-persona view — everyone
              // the vyapari has ever connected with, badged by persona.
              trLang(widget.lang, 'All connections (${_rooms.length})', 'सभी संपर्क (${_rooms.length})', 'सर्व संपर्क (${_rooms.length})'),
              trLang(widget.lang, 'Leads (${_leads.length})', 'लीड्स (${_leads.length})', 'लीड्स (${_leads.length})'),
              trLang(widget.lang, 'Deals (${_deals.length})', 'सौदे (${_deals.length})', 'सौदे (${_deals.length})'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : _tab == 0
                        ? AllConnectionsList(lang: widget.lang, accent: _accent)
                        : _tab == 1
                            ? _buildLeads()
                            : _buildDeals(),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _tab == 1
          ? FloatingActionButton.extended(
              backgroundColor: _accent,
              icon: const Icon(Icons.person_add_alt_rounded, color: Colors.white),
              label: Text(
                trLang(widget.lang, 'Add Lead', 'लीड जोड़ें', 'लीड जोडा'),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              onPressed: () => _showLeadForm(),
            )
          : null,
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
                      trLang(widget.lang, 'Leads & deals with chat', 'लीड्स व चैट सह सौदे', 'लीड्स व चॅटसह सौदे'),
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

  // ==========================================
  // LEADS
  // ==========================================
  Widget _buildLeads() {
    if (_leads.isEmpty) {
      return farmerEmptyState(
        Icons.person_add_alt_outlined,
        trLang(widget.lang, 'No leads yet', 'अभी कोई लीड नहीं', 'अजून कोणतीही लीड नाही'),
        trLang(
          widget.lang,
          'Add farmers and buyers you deal with — then convert them to deals.',
          'अपने किसान व खरीदार जोड़ें — फिर उन्हें सौदों में बदलें।',
          'तुमचे शेतकरी व खरेदीदार जोडा — नंतर त्यांना सौद्यांमध्ये बदला.',
        ),
        _accent,
      );
    }
    return Column(
      children: [
        for (final lead in _leads) _buildLeadCard(lead),
      ],
    );
  }

  Widget _buildLeadCard(Map<String, dynamic> lead) {
    final id = strOf(lead, ['id', 'leadId']);
    final name = strOf(lead, ['name', 'contactName'], '—');
    final phone = strOf(lead, ['phone']);
    final role = strOf(lead, ['role', 'type'], 'farmer');
    final status = strOf(lead, ['status'], 'new').toLowerCase();

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFFFF3E0),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(
                  [
                    if (phone.isNotEmpty) phone,
                    role,
                  ].join(' · '),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          farmerStatusChip(status, const Color(0xFFB45309)),
          IconButton(
            onPressed: _busyId == id ? null : () => _showLeadForm(existing: lead),
            icon: const Icon(Icons.edit_outlined, size: 17, color: Color(0xFF64748B)),
          ),
          IconButton(
            onPressed: _busyId == id ? null : () => _confirmDeleteLead(id, name),
            icon: Icon(Icons.delete_outline_rounded, size: 17, color: Colors.red.shade400),
          ),
        ],
      ),
    );
  }

  void _showLeadForm({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: strOf(existing ?? {}, ['name', 'contactName']));
    final phoneCtrl = TextEditingController(text: strOf(existing ?? {}, ['phone']));
    final roleCtrl = TextEditingController(text: strOf(existing ?? {}, ['role', 'type'], 'farmer'));
    final notesCtrl = TextEditingController(text: strOf(existing ?? {}, ['notes']));
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEdit ? trLang(widget.lang, 'Edit lead', 'लीड संपादित करें', 'लीड सुधारा')
                   : trLang(widget.lang, 'Add lead', 'लीड जोड़ें', 'लीड जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Name *', 'नाम *', 'नाव *'),
                    icon: Icons.person_outline_rounded),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: farmerInputDeco(trLang(widget.lang, 'Phone', 'फ़ोन', 'फोन'),
                    icon: Icons.phone_outlined),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: roleCtrl,
                decoration: farmerInputDeco(
                    trLang(widget.lang, 'Role (farmer/buyer)', 'भूमिका (किसान/खरीदार)', 'भूमिका (शेतकरी/खरेदीदार)'),
                    icon: Icons.badge_outlined),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Notes (optional)', 'टिप्पणी (वैकल्पिक)', 'टीप (ऐच्छिक)')),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the name.', 'नाम दर्ज करें।', 'नाव टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'name': nameCtrl.text.trim(),
                          if (phoneCtrl.text.trim().isNotEmpty) 'phone': phoneCtrl.text.trim(),
                          if (roleCtrl.text.trim().isNotEmpty) 'role': roleCtrl.text.trim(),
                          if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                        };
                        await ApiService.saveVyapariLead(
                          payload,
                          leadId: isEdit ? strOf(existing, ['id', 'leadId']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            isEdit
                                ? trLang(widget.lang, 'Lead updated.', 'लीड अपडेट हुई।', 'लीड अपडेट झाली.')
                                : trLang(widget.lang, 'Lead added.', 'लीड जोड़ी गई।', 'लीड जोडली.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, isEdit ? 'Save' : 'Add', isEdit ? 'सहेजें' : 'जोड़ें', isEdit ? 'जतन करा' : 'जोडा')),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteLead(String leadId, String name) {
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Remove lead?', 'लीड हटाएं?', 'लीड काढायची?'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Text(
            trLang(widget.lang, '$name will be removed from your leads.', '$name आपकी लीड्स से हटाया जाएगा।',
                '$name तुमच्या लीड्समधून काढला जाईल.'),
            style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF475569)),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.deleteVyapariLead(leadId);
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (mounted) {
                          farmerToast(context, e.message, Colors.red.shade700);
                        }
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                      }
                    },
              child: Text(trLang(widget.lang, 'Remove', 'हटाएं', 'काढा')),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // DEALS
  // ==========================================
  Widget _buildDeals() {
    if (_deals.isEmpty) {
      return farmerEmptyState(
        Icons.handshake_outlined,
        trLang(widget.lang, 'No deals yet', 'अभी कोई सौदा नहीं', 'अजून कोणता सौदा नाही'),
        trLang(
          widget.lang,
          'Confirmed offers become deals — track milestones and payouts here.',
          'पक्के ऑफर सौदे बनते हैं — यहाँ मील के पत्थर व भुगतान देखें।',
          'निश्चित ऑफर सौदे बनतात — येथे टप्पे व देयके पहा.',
        ),
        _accent,
      );
    }
    return Column(
      children: [
        for (final deal in _deals) _buildDealCard(deal),
      ],
    );
  }

  Widget _buildDealCard(Map<String, dynamic> deal) {
    final id = strOf(deal, ['id', 'dealId']);
    final buyer = strOf(deal, ['buyerName'], '—');
    final commodity = strOf(deal, ['commodity'], '—');
    final qty = numOf(deal, ['quantityQuintals']);
    final rate = numOf(deal, ['agreedRate', 'rate']);
    final status = strOf(deal, ['status'], 'open').toLowerCase();

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$commodity · $buyer',
                  style: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              farmerStatusChip(status, _statusColor(status)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (qty != null)
                _chip(Icons.scale_rounded, '${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)} q'),
              if (rate != null)
                _chip(Icons.currency_rupee_rounded, '₹${rate.round()}/q'),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => DealDetailPage(dealId: id, lang: widget.lang)),
                  ).then((_) => _load()),
                  icon: const Icon(Icons.fact_check_outlined, size: 15),
                  label: Text(trLang(widget.lang, 'Deal detail', 'सौदा विवरण', 'सौदा तपशील'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              if (status == 'completed' || status == 'delivered') ...[
                const SizedBox(width: 8),
                Expanded(
                  // 2026-12-25: two-way reputation — the vyapari rates the
                  // farmer after the deal completes (lot_purchase); the
                  // farmer rates the buyer from My Produce buyer leads.
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB45309),
                      side: const BorderSide(color: Color(0xFFFCD34D)),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                    onPressed: _busyId == id ? null : () => _rateFarmer(deal),
                    icon: const Icon(Icons.star_rounded, size: 15),
                    label: Text(trLang(widget.lang, 'Rate farmer', 'किसान को रेट करें', 'शेतकऱ्याला रेट द्या'),
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              IconButton(
                tooltip: trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
                onPressed: _busyId == id ? null : () => _openDealChat(id, buyer),
                icon: Icon(Icons.chat_bubble_outline_rounded, size: 18, color: _accent),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
      case 'delivered':
        return const Color(0xFF047857);
      case 'cancelled':
      case 'disputed':
        return const Color(0xFFB91C1C);
      default:
        return const Color(0xFFB45309);
    }
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _accent),
          const SizedBox(width: 4),
          Text(text,
              style: GoogleFonts.inter(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF7C4A03))),
        ],
      ),
    );
  }

  Future<void> _rateFarmer(Map<String, dynamic> deal) async {
    final id = strOf(deal, ['id', 'dealId']);
    setState(() => _busyId = id);
    try {
      final done = await showRatingDialog(
        context,
        lang: widget.lang,
        title: trLang(widget.lang, 'Rate the farmer', 'किसान को रेट करें', 'शेतकऱ्याला रेट द्या'),
        subtitle: trLang(widget.lang, 'How was this produce deal? One rating per deal.',
            'यह उत्पाद सौदा कैसा रहा? प्रति सौदा एक रेटिंग।', 'हा उत्पादन करार कसा होता? प्रति करार एक रेटिंग.'),
        onSubmit: (stars, comment) => ApiService.submitRating(
          bookingKind: 'lot_purchase',
          bookingId: id,
          stars: stars,
          comment: comment,
          targetRole: null,
        ),
      );
      if (done && mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Thanks! Your rating was recorded.', 'धन्यवाद! आपकी रेटिंग दर्ज हो गई।',
              'धन्यवाद! तुमची रेटिंग नोंदवली गेली.'),
          _accent,
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _openDealChat(String dealId, String title) async {
    setState(() => _busyId = dealId);
    try {
      final room = await ApiService.openDealChatRoom(dealId);
      if (!mounted) return;
      final roomId = strOf(room, ['chatRoomId', 'roomId', 'id']);
      if (roomId.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat is unavailable for this deal yet.', 'इस सौदे के लिए चैट अभी उपलब्ध नहीं।',
              'या सौद्यासाठी चॅट अजून उपलब्ध नाही.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatThreadPage(roomId: roomId, title: title, accent: _accent)),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }
}
