// ==========================================================================
// FARMER PAGE (docs/02) — My Connections
// Web parity: /farmer/connections (trade/MyConnectionsView.tsx) — a
// connection IS a lead (received + sent, merged); plus the farmer-only
// Farm Land / जमीन भाडे section (FarmerLandConnectionsSection).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/api_service.dart';
import '../../utils/land_decisions.dart';
import '../../widgets/all_connections_list.dart';
import '../chat/chat_thread_page.dart';
import 'farmer_page_common.dart';

class MyConnectionsPage extends StatefulWidget {
  final String lang;
  const MyConnectionsPage({super.key, this.lang = 'en'});

  @override
  State<MyConnectionsPage> createState() => _MyConnectionsPageState();
}

class _MyConnectionsPageState extends State<MyConnectionsPage> {
  static const Color _accent = Color(0xFF1D4ED8);

  bool _loading = true;
  bool _landLoading = true;
  bool _kycVerified = true;
  String _myUid = '';
  String _landError = '';
  List<Map<String, dynamic>> _leads = [];
  List<Map<String, dynamic>> _landRequirements = [];
  // 2026-12-24: every chat room the farmer is part of — the cross-persona
  // "who am I connected with" list (All Connections tab).
  List<Map<String, dynamic>> _rooms = [];
  // 2026-12-25: merged accept/decline decisions on landlord responses
  // (local cache + `agro:decision|…` tokens scanned from the chat rooms —
  // same mechanism as Rent Land, so an ACCEPTED request is visibly
  // "Accepted" here, not just "Responded").
  Map<String, String> _decisions = {};
  int _tab = 0; // 0 All connections · 1 Trade leads · 2 Farm land

  // Web LEAD_STATUS_LABEL (directConnect.ts).
  String _statusLabel(String s) => switch (s) {
        'submitted' || 'new' => trLang(widget.lang, 'Submitted', 'सबमिट किया', 'सबमिट केले'),
        'contacted' => trLang(widget.lang, 'In contact', 'संपर्क में', 'संपर्कात'),
        'dealDone' || 'sold' => trLang(widget.lang, 'Deal completed', 'सौदा पूरा', 'करार पूर्ण'),
        'dismissed' => trLang(widget.lang, 'Did not happen', 'हुआ नहीं', 'झाले नाही'),
        'withdrawn' => trLang(widget.lang, 'Withdrawn', 'वापस लिया', 'मागे घेतले'),
        'rejected' => trLang(widget.lang, 'Rejected', 'अस्वीकृत', 'नाकारलेले'),
        _ => s,
      };

  Color _statusColor(String s) => switch (s) {
        'submitted' || 'new' => const Color(0xFF15803D),
        'contacted' => const Color(0xFFB45309),
        'dealDone' || 'sold' => const Color(0xFF0369A1),
        _ => const Color(0xFF64748B),
      };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await Future.wait([_loadLeads(), _loadLand(), _loadProfile(), _loadRooms(), _loadDecisions()]);
    if (mounted) setState(() => _loading = false);
  }

  /// Offline cache of accept/decline choices made on this device.
  Future<void> _loadDecisions() async {
    final d = await LandDecisions.load();
    if (!mounted) return;
    setState(() => _decisions = d);
  }

  /// Every 1:1 chat room — the cross-persona connections feed for the
  /// All Connections tab (name + persona badge + last message per row).
  Future<void> _loadRooms() async {
    // 2026-12-25: scoped to the farmer persona's windows (backend
    // c0fce6d persona-scoping; pre-deploy servers ignore the filter).
    final rooms = await ApiService.getChatRooms(persona: 'farmer');
    if (!mounted) return;
    setState(() => _rooms = rooms);
  }

  Future<void> _loadProfile() async {
    final u = await ApiService.getUserProfile();
    if (!mounted) return;
    setState(() {
      _myUid = u.id;
      _kycVerified = (u.kycStatus ?? '') == 'verified';
    });
  }

  /// Web logic: connections = received + sent leads, deduped by id,
  /// newest first.
  Future<void> _loadLeads() async {
    final results = await Future.wait([
      ApiService.getLeadsMine(filter: 'received'),
      ApiService.getLeadsMine(filter: 'sent'),
    ]);
    if (!mounted) return;
    final merged = <String, Map<String, dynamic>>{};
    for (final l in [...results[0], ...results[1]]) {
      merged[strOf(l, ['id', '_id'], l.hashCode.toString())] = l;
    }
    final list = merged.values.toList()
      ..sort((a, b) => strOf(b, ['createdAt']).compareTo(strOf(a, ['createdAt'])));
    setState(() => _leads = list);
  }

  Future<void> _loadLand() async {
    // 2026-12-23: lease-request feature removed from the app — only
    // requirements that received landlord responses remain here.
    // 2026-12-25: strict load — a failure now shows error + Retry instead
    // of silently rendering an empty tab (the "accepted request not listed"
    // blind spot when the fetch failed or the network was slow).
    setState(() {
      _landLoading = true;
      _landError = '';
    });
    try {
      final rows = await ApiService.getMyLandRequirements(strict: true);
      if (!mounted) return;
      setState(() {
        _landRequirements = rows;
        _landLoading = false;
      });
      await _syncResponseDecisions();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _landLoading = false;
        _landError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _landLoading = false;
        _landError = trLang(widget.lang, 'Could not load your land connections — please try again.',
            'आपके ज़मीन संपर्क लोड नहीं हो सके — कृपया फिर प्रयास करें।', 'तुमचे जमीन संपर्क लोड झाले नाहीत — कृपया पुन्हा प्रयत्न करा.');
      });
    }
  }

  /// Accept/Decline has no server endpoint (gapmodule0 #59) — both parties
  /// sync through the chat room as a hidden `agro:decision|…` token. Scan
  /// every landlord response's room and merge the latest token into the
  /// cache so the landlord's Accept & Connect shows here as an
  /// Accepted / Declined chip.
  Future<void> _syncResponseDecisions() async {
    for (final q in _landRequirements) {
      for (final resp in (q['responses'] as List?) ?? const []) {
        if (resp is! Map) continue;
        final r = Map<String, dynamic>.from(resp);
        final roomId = strOf(r, ['chatRoomId']);
        if (roomId.isEmpty) continue;
        try {
          final msgs = await ApiService.getChatRoomMessages(roomId);
          final d = LandDecisions.latestDecisionFromMessages(msgs);
          if (d != null) {
            final key = LandDecisions.responseKey(r);
            await LandDecisions.decide(key, d);
            if (!mounted) return;
            setState(() => _decisions[key] = d);
          }
        } catch (_) {}
      }
    }
  }

  String _inr(num v) {
    final s = v.round().abs().toString();
    if (s.length <= 3) return '₹$s';
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final buf = StringBuffer();
    while (rest.length > 2) {
      buf.write('${rest.substring(0, rest.length - 2)},');
      rest = rest.substring(rest.length - 2);
    }
    return '₹$buf$rest,$last3';
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      scrollable: false, // tabbed body manages its own scrolling (2026-12-24)
      title: trLang(widget.lang, 'My Connections / माझे संपर्क', 'मेरे संपर्क', 'माझे संपर्क'),
      subtitle: trLang(
        widget.lang,
        'Vyaparis who contacted you about your lots, the requirements you applied to, and the farm-land landlords you connected with. Call, WhatsApp or chat — deals close directly between you two.',
        'आपकी लॉट पर संपर्क करने वाले व्यापारी, जिन मांगों पर आपने आवेदन किया, और जिन ज़मीन मालिकों से आप जुड़े — सीधे कॉल, WhatsApp या चैट करें।',
        'तुमच्या लॉटसाठी संपर्क केलेले व्यापारी, तुम्ही अर्ज केलेल्या मागण्या आणि जमीन मालक — थेट कॉल, WhatsApp किंवा चॅट करा.',
      ),
      icon: Icons.handshake_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(
                  trLang(widget.lang, 'Loading your connections…', 'आपके संपर्क लोड हो रहे हैं…', 'तुमचे संपर्क लोड होत आहेत…'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                ),
              ),
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 2026-12-24 (user requirement): the FIRST tab is the
                // cross-persona All Connections view — everyone the farmer
                // has ever connected with (any persona), then the domain
                // silos. Three LARGE equal blocks, full labels.
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            key: ValueKey('farmerConnTab_$i'),
                            onTap: () => setState(() => _tab = i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              height: 56,
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: _tab == i ? _accent : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: _tab == i ? _accent : const Color(0xFFE2E8F0)),
                                boxShadow: _tab == i
                                    ? [
                                        BoxShadow(
                                          color: _accent.withValues(alpha: 0.35),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Text(
                                switch (i) {
                                  0 => '${trLang(widget.lang, 'All connections', 'सभी संपर्क', 'सर्व संपर्क')} (${_rooms.length})',
                                  1 => '${trLang(widget.lang, 'Trade leads', 'व्यापार लीड्स', 'व्यापार लीड्स')} (${_leads.length})',
                                  _ => trLang(widget.lang, 'Farm land', 'ज़मीन भाड़ा', 'जमीन भाडे'),
                                },
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  height: 1.15,
                                  fontWeight: FontWeight.bold,
                                  color: _tab == i ? Colors.white : const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!_kycVerified) _kycBanner(),
                Expanded(
                  child: _tab == 0
                      ? AllConnectionsList(
                          lang: widget.lang,
                          accent: _accent,
                          // Farmer's windows only (backend c0fce6d
                          // persona-scoping) — a multi-persona account's
                          // other-persona chats must not leak in here.
                          persona: 'farmer',
                          // 2026-12-25: merge land-response rooms the
                          // /v1/chat/rooms feed didn't return yet (same
                          // merge-pattern as the landlord side) — an
                          // accepted land request always surfaces a
                          // connection with a working Chat button.
                          extraConnections: _landExtraConnections(),
                        )
                      : _tab == 1
                          ? (_leads.isEmpty
                              ? farmerEmptyState(
                                  Icons.handshake_outlined,
                                  trLang(widget.lang, 'No trade connections yet.', 'अभी कोई व्यापार संपर्क नहीं।', 'अजून व्यापार संपर्क नाहीत.'),
                                  trLang(
                                    widget.lang,
                                    'Post a produce lot or apply to a buyer requirement to start connecting.',
                                    'संपर्क शुरू करने के लिए उत्पाद लॉट पोस्ट करें या खरीदार की मांग पर आवेदन करें।',
                                    'संपर्क सुरू करण्यासाठी उत्पादन लॉट पोस्ट करा किंवा खरेदीदाराच्या मागणीवर अर्ज करा.',
                                  ),
                                  _accent,
                                )
                              : ListView(
                                  padding: EdgeInsets.zero,
                                  children: [..._leads.map(_leadCard)],
                                ))
                          : ListView(
                              padding: EdgeInsets.zero,
                              children: [_landSection()],
                            ),
                ),
              ],
              ),
            ),
    );
  }

  Widget _kycBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        border: Border.all(color: const Color(0xFFFDE68A)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.gpp_maybe_rounded, size: 16, color: Color(0xFFB45309)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              trLang(
                widget.lang,
                'Complete your identity verification (KYC) to contact the other party or post new listings.',
                'दूसरे पक्ष से संपर्क करने या नई लिस्टिंग पोस्ट करने के लिए पहचान सत्यापन (KYC) पूरा करें।',
                'दुसऱ्या पक्षाशी संपर्क करण्यासाठी किंवा नवीन लिस्टिंग पोस्ट करण्यासाठी ओळख पडताळणी (KYC) पूर्ण करा.',
              ),
              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF92400E)),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------- connection (lead) cards -----------------------

  Widget _leadCard(Map<String, dynamic> lead) {
    // Web `otherParty`: if I am the farmer on the lead → buyerContact, else farmerContact.
    final iAmFarmer = _myUid.isNotEmpty && strOf(lead, ['farmerId']) == _myUid;
    final other = (iAmFarmer ? lead['buyerContact'] : lead['farmerContact']) is Map
        ? Map<String, dynamic>.from((iAmFarmer ? lead['buyerContact'] : lead['farmerContact']) as Map)
        : <String, dynamic>{};
    final name = strOf(other, ['fullName', 'name'],
        trLang(widget.lang, 'Vyapari', 'व्यापारी', 'व्यापारी'));
    final verified = other['verified'] == true;
    final status = strOf(lead, ['status'], 'submitted');
    final crop = strOf(lead, ['lotCrop', 'demandCrop'],
        trLang(widget.lang, 'Produce', 'उत्पाद', 'उत्पादन'));
    final ref = strOf(lead, ['lotId']).isNotEmpty
        ? '${trLang(widget.lang, 'Lot', 'लॉट', 'लॉट')} · ${strOf(lead, ['lotVariety'], trLang(widget.lang, 'standard', 'स्टैंडर्ड', 'स्टँडर्ड'))}'
        : '${trLang(widget.lang, 'Requirement', 'मांग', 'मागणी')} · ${strOf(lead, ['demandVariety'], trLang(widget.lang, 'any variety', 'कोई भी किस्म', 'कोणतीही जात'))}';
    final qty = lead['quantityQuintals'] ?? lead['quantity'];
    final price = lead['expectedRate'] ?? lead['pricePerUnit'];
    final phoneDigits = strOf(other, ['phoneDigits']);
    final waDigits = strOf(other, ['whatsappDigits']);
    final chatRoomId = strOf(lead, ['chatRoomId']);

    return farmerCard(
      borderColor: const Color(0xFFBFDBFE),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(name,
                  style: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              if (verified)
                _miniBadge(trLang(widget.lang, 'Verified', 'सत्यापित', 'सत्यापित'),
                    const Color(0xFF0369A1), icon: Icons.verified_rounded),
              farmerStatusChip(_statusLabel(status), _statusColor(status)),
            ],
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: crop,
                  style: GoogleFonts.inter(
                      fontSize: 11, fontWeight: FontWeight.w800, color: const Color(0xFF334155))),
              TextSpan(
                text: ' — $ref'
                    '${qty is num ? ' · ${qty % 1 == 0 ? qty.toInt() : qty} q' : ''}'
                    '${price is num ? ' · ${_inr(price)}/q' : ''}',
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569)),
              ),
            ]),
          ),
          if (lead['finalRate'] is num) ...[
            const SizedBox(height: 3),
            Text(
              '${trLang(widget.lang, 'Final rate reported', 'अंतिम दर रिपोर्ट', 'अंतिम दर अहवाल')}: ${_inr(lead['finalRate'] as num)}/q',
              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF15803D)),
            ),
          ],
          if (strOf(lead, ['createdAt']).isNotEmpty) ...[
            const SizedBox(height: 3),
            Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 10, color: Color(0xFF94A3B8)),
                const SizedBox(width: 4),
                Text(
                  strOf(lead, ['createdAt']).replaceAll('T', ' ').split('.').first,
                  style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (phoneDigits.isNotEmpty)
                _actionBtn(Icons.call_rounded, trLang(widget.lang, 'Call', 'कॉल', 'कॉल'), _accent,
                    () => _launch('tel:+$phoneDigits')),
              if (waDigits.isNotEmpty)
                _actionBtn(Icons.chat_rounded, 'WhatsApp', const Color(0xFF15803D),
                    () => _launch('https://wa.me/$waDigits')),
              if (chatRoomId.isNotEmpty)
                _actionBtn(Icons.forum_outlined, trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
                    const Color(0xFF475569), () => _openChat(chatRoomId, name)),
              OutlinedButton.icon(
                onPressed: () => _showOutcomeDialog(lead),
                icon: const Icon(Icons.trending_up_rounded, size: 13),
                label: Text(trLang(widget.lang, 'Update Outcome', 'परिणाम अपडेट करें', 'निकाल अपडेट करा')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF334155),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniBadge(String label, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 3),
          ],
          Text(label, style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _actionBtn(IconData icon, String label, Color color, VoidCallback onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 13),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    );
  }

  Future<void> _launch(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  /// Opens the 1:1 chat thread directly (2026-12-25 — replaced the old
  /// "in-app chat is coming soon" stub toast; the shared ChatThreadPage is
  /// the same surface the All Connections tab opens).
  void _openChat(String roomId, [String title = '']) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChatThreadPage(
        roomId: roomId,
        title: title.isEmpty
            ? trLang(widget.lang, 'Chat', 'चैट', 'चॅट')
            : title,
        lang: widget.lang,
        accent: _accent,
      ),
    ));
  }

  // ----------------------------- outcome modal ------------------------------

  /// Web OUTCOME_TO_STATUS: stillInContact→contacted, dealDone→dealDone,
  /// didNotHappen→dismissed (PATCH /v1/leads/{id} {status, finalRate?}).
  void _showOutcomeDialog(Map<String, dynamic> lead) {
    final id = strOf(lead, ['id', '_id']);
    final current = strOf(lead, ['status']);
    String choice = current == 'dealDone'
        ? 'dealDone'
        : current == 'dismissed'
            ? 'didNotHappen'
            : 'stillInContact';
    final prefill = lead['finalRate'] ?? lead['expectedRate'] ?? lead['pricePerUnit'];
    final rateCtrl = TextEditingController(text: prefill is num && prefill > 0 ? '${prefill.round()}' : '');
    var saving = false;

    final choices = <(String, String)>[
      ('stillInContact', trLang(widget.lang, 'In contact', 'संपर्क में', 'संपर्कात')),
      ('dealDone', trLang(widget.lang, 'Deal completed', 'सौदा पूरा', 'करार पूर्ण')),
      ('didNotHappen', trLang(widget.lang, 'Did not happen', 'हुआ नहीं', 'झाले नाही')),
    ];
    const statusOf = {'stillInContact': 'contacted', 'dealDone': 'dealDone', 'didNotHappen': 'dismissed'};

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Update Outcome', 'परिणाम अपडेट करें', 'निकाल अपडेट करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  trLang(
                    widget.lang,
                    'This is your own report of what happened — Agrovercity does not verify or process any payment for it.',
                    'यह घटित घटना की आपकी अपनी रिपोर्ट है — Agrovercity इसके लिए कोई भुगतान सत्यापित या संसाधित नहीं करता।',
                    'ही घडलेल्या गोष्टीची तुमची स्वतःची नोंद आहे — Agrovercity यासाठी कोणतेही पेमेंट पडताळत किंवा प्रक्रिया करत नाही.',
                  ),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 10),
                RadioGroup<String>(
                  groupValue: choice,
                  onChanged: (v) => setDlg(() => choice = v ?? choice),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: choices
                        .map((c) => RadioListTile<String>(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(c.$2, style: GoogleFonts.inter(fontSize: 12)),
                              value: c.$1,
                            ))
                        .toList(),
                  ),
                ),
                if (choice == 'dealDone') ...[
                  const SizedBox(height: 6),
                  TextField(
                    controller: rateCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Final rate (₹/q, optional)', 'अंतिम दर (₹/q, वैकल्पिक)', 'अंतिम दर (₹/q, ऐच्छिक)'),
                      hint: trLang(widget.lang, 'Optional — only if you want it on record',
                          'वैकल्पिक — केवल रिकॉर्ड के लिए', 'ऐच्छिक — फक्त नोंदीसाठी'),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    trLang(
                      widget.lang,
                      'Your own note for record keeping. It is never a payment verification, invoice, or receipt.',
                      'रिकॉर्ड के लिए आपकी अपनी नोट। यह कभी भुगतान सत्यापन, चालान या रसीद नहीं है।',
                      'नोंदीसाठी तुमची स्वतःची टीप. ही कधीही पेमेंट पडताळणी, बीजक किंवा पावती नाही.',
                    ),
                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      final rate = int.tryParse(rateCtrl.text);
                      final ok = await ApiService.updateLeadStatus(
                        id,
                        statusOf[choice] ?? 'contacted',
                        finalRate: choice == 'dealDone' && rate != null && rate > 0 ? rate : null,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        farmerToast(
                          context,
                          ok
                              ? trLang(widget.lang, 'Outcome updated.', 'परिणाम अपडेट हुआ।', 'निकाल अपडेट झाला.')
                              : trLang(widget.lang, 'Could not update the outcome — please try again.',
                                  'परिणाम अपडेट नहीं हुआ — कृपया फिर प्रयास करें।', 'निकाल अपडेट झाला नाही — कृपया पुन्हा प्रयत्न करा.'),
                          ok ? _accent : Colors.red.shade700,
                        );
                      }
                      await _loadLeads();
                    },
              child: Text(saving
                  ? trLang(widget.lang, 'Saving…', 'सहेजा जा रहा है…', 'जतन होत आहे…')
                  : trLang(widget.lang, 'Save Outcome', 'परिणाम सहेजें', 'निकाल जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------- Farm Land / जमीन भाडे section ----------------------
  // Web FarmerLandConnectionsSection: my lease requests + requirements that
  // received landlord responses. Hidden entirely when both are empty.

  Widget _landSection() {
    final responded = _landRequirements
        .where((q) => q['responses'] is List && (q['responses'] as List).isNotEmpty)
        .toList();
    final children = <Widget>[_landHeader()];
    if (_landLoading) {
      children.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text(
            trLang(widget.lang, 'Loading land connections…', 'ज़मीन संपर्क लोड हो रहे हैं…', 'जमीन संपर्क लोड होत आहेत…'),
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
          ),
        ),
      ));
    } else if (_landError.isNotEmpty) {
      // 2026-12-25: the fetch used to fail silently into an empty tab.
      children.add(Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          border: Border.all(color: const Color(0xFFFECACA)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_landError,
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF991B1B))),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: _loadLand,
              icon: const Icon(Icons.refresh_rounded, size: 13),
              label: Text(trLang(widget.lang, 'Retry', 'फिर कोशिश करें', 'पुन्हा प्रयत्न करा')),
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent,
                side: const BorderSide(color: Color(0xFFBFDBFE)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ));
    } else if (responded.isEmpty) {
      // 2026-12-25: was SizedBox.shrink() — the tab looked blank/broken.
      children.add(farmerEmptyState(
        Icons.terrain_outlined,
        trLang(widget.lang, 'No farm-land connections yet.', 'अभी कोई ज़मीन संपर्क नहीं।', 'अजून जमीन संपर्क नाहीत.'),
        trLang(
          widget.lang,
          'Post a land requirement from Rent Land — landlords who respond, and any you accept, appear here.',
          'Rent Land से ज़मीन की ज़रूरत पोस्ट करें — जवाब देने वाले मालिक यहाँ दिखेंगे।',
          'Rent Land मधून जमीन गरज पोस्ट करा — उत्तर देणारे मालक येथे दिसतील.',
        ),
        const Color(0xFF059669),
      ));
    } else {
      children.addAll(responded.expand((q) => (q['responses'] as List)
          .whereType<Map>()
          .map((resp) => _landResponseCard(q, Map<String, dynamic>.from(resp)))));
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _landHeader() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(Icons.terrain_rounded, size: 16, color: Color(0xFF059669)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              trLang(widget.lang, 'Farm Land / जमीन भाडे', 'खेत ज़मीन / जमीन भाडे', 'शेतजमीन / जमीन भाडे'),
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
            ),
          ),
          IconButton(
            tooltip: trLang(widget.lang, 'Refresh land connections', 'ज़मीन संपर्क रीफ्रेश करें', 'जमीन संपर्क रीफ्रेश करा'),
            onPressed: _loadLand,
            icon: const Icon(Icons.refresh_rounded, size: 16, color: Color(0xFF64748B)),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _landResponseCard(Map<String, dynamic> q, Map<String, dynamic> resp) {
    final roomId = strOf(resp, ['chatRoomId']);
    // 2026-12-25: surface the synced accept/decline decision (chat-room
    // token + local cache) so an accepted request reads "Accepted", not
    // just "Responded to your request".
    final decision = _decisions[LandDecisions.responseKey(resp)];
    return farmerCard(
      borderColor: const Color(0xFFA7F3D0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                strOf(resp, ['landlordName'], trLang(widget.lang, 'Landlord', 'मालिक', 'मालक')),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
              ),
              if (resp['landlordVerified'] == true)
                _miniBadge(trLang(widget.lang, 'Verified', 'सत्यापित', 'सत्यापित'), const Color(0xFF0369A1),
                    icon: Icons.verified_rounded),
              if (decision == 'accepted')
                _miniBadge(trLang(widget.lang, 'Accepted', 'स्वीकृत', 'स्वीकारलेले'), const Color(0xFF15803D),
                    icon: Icons.check_circle_rounded)
              else if (decision == 'declined')
                _miniBadge(trLang(widget.lang, 'Declined', 'अस्वीकृत', 'नाकारलेले'), const Color(0xFF991B1B),
                    icon: Icons.cancel_rounded)
              else
                _miniBadge(
                    trLang(widget.lang, 'Responded to your request', 'आपके अनुरोध पर जवाब', 'तुमच्या विनंतीला उत्तर'),
                    const Color(0xFFB45309)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${trLang(widget.lang, 'You need', 'आपको चाहिए', 'तुम्हाला हवे')} ${q['areaAcres'] ?? '—'} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')} · ${strOf(q, ['district'], '—')}'
            '${q['durationMonths'] != null ? ' · ${q['durationMonths']} ${trLang(widget.lang, 'months', 'माह', 'महिने')}' : ''}'
            '${strOf(q, ['intendedCrop']).isNotEmpty ? ' · ${strOf(q, ['intendedCrop'])}' : ''}',
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
          ),
          const SizedBox(height: 3),
          Text('“${strOf(resp, ['message'])}”',
              style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF64748B))),
          if (roomId.isNotEmpty) ...[
            const SizedBox(height: 6),
            _actionBtn(Icons.forum_outlined, trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
                const Color(0xFF475569),
                () => _openChat(roomId, strOf(resp, ['landlordName'],
                    trLang(widget.lang, 'Landlord', 'मालिक', 'मालक')))),
          ],
        ],
      ),
    );
  }

  // ----------------- All Connections merge (land response rooms) -----------

  /// Landlord-response rooms not yet present in the `/v1/chat/rooms` feed,
  /// as extra All-Connections rows. Deduped against the page's own room
  /// list by room id so a room that IS in the feed isn't shown twice.
  List<Widget> _landExtraConnections() {
    final known = _rooms.map((r) => strOf(r, ['id', 'roomId'])).toSet();
    final extras = <Widget>[];
    for (final q in _landRequirements) {
      for (final resp in (q['responses'] as List?) ?? const []) {
        if (resp is! Map) continue;
        final r = Map<String, dynamic>.from(resp);
        final roomId = strOf(r, ['chatRoomId']);
        if (roomId.isEmpty || known.contains(roomId)) continue;
        extras.add(_landConnectionRow(q, r, roomId));
      }
    }
    return extras;
  }

  Widget _landConnectionRow(Map<String, dynamic> q, Map<String, dynamic> resp, String roomId) {
    final name = strOf(resp, ['landlordName'], trLang(widget.lang, 'Landlord', 'मालिक', 'मालक'));
    final decision = _decisions[LandDecisions.responseKey(resp)];
    return farmerCard(
      borderColor: const Color(0xFFA7F3D0),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openChat(roomId, name),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: const Color(0xFF0F766E).withValues(alpha: 0.12),
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF0F766E)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: GoogleFonts.inter(
                              fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (decision == 'accepted') ...[
                        const SizedBox(width: 6),
                        _miniBadge(trLang(widget.lang, 'Accepted', 'स्वीकृत', 'स्वीकारलेले'),
                            const Color(0xFF15803D),
                            icon: Icons.check_circle_rounded),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${trLang(widget.lang, 'Farm land', 'खेत ज़मीन', 'शेतजमीन')} · ${strOf(q, ['district'], '—')}'
                    '${q['areaAcres'] != null ? ' · ${q['areaAcres']} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')}' : ''}',
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            farmerStatusChip(
                trLang(widget.lang, 'Landlord', 'मालिक', 'मालक'), const Color(0xFF0F766E)),
          ],
        ),
      ),
    );
  }
}
