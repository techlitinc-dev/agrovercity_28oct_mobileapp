// ==========================================================================
// LANDLORD PAGE (docs/05) — Requirement Requests
// Web parity: /landlord/requests — incoming lease requests (GET
// /v1/land/lease-requests) with Accept / Reject (reason) / Counter
// ({counterRentRupees, note?, durationMonths?}), and the farmer
// requirements board (GET /v1/land/requirements/browse) with Respond
// ({message, termsAccepted}).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../utils/land_decisions.dart';
import '../farmer/farmer_page_common.dart';
import '../chat/chat_thread_page.dart';

class RequirementRequestsPage extends StatefulWidget {
  final String lang;
  const RequirementRequestsPage({super.key, this.lang = 'en'});

  @override
  State<RequirementRequestsPage> createState() => _RequirementRequestsPageState();
}

class _RequirementRequestsPageState extends State<RequirementRequestsPage> {
  static const Color _accent = Color(0xFF00897B);

  Map<String, String> _decisions = {};
  bool _loading = true;
  List<Map<String, dynamic>> _requirements = [];
  String? _busyId;
  final Set<String> _respondedIds = {};
  // requirementId → the landlord's own response record (carries chatRoomId),
  // loaded from GET /v1/land/requirements/responded so the responded state
  // and the pre-lease chat survive reloads.
  final Map<String, Map<String, dynamic>> _respondedByReq = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getLandRequirementsBoard(),
      ApiService.getMyRequirementResponses(),
      LandDecisions.load(),
    ]);
    if (!mounted) return;
    final responded = <String, Map<String, dynamic>>{};
    for (final r in results[1] as List) {
      final rid = strOf(r, ['requirementId', 'requirement_id']);
      if (rid.isNotEmpty) responded[rid] = r;
    }
    // 2026-12-25: the browse board embeds each requirement's responses
    // (live-verified) — merge OUR OWN responses in as a fallback room
    // source. When GET …/responded lags or comes back empty, the cards still
    // know their chatRoomId, so the Responded state + Chat button survive
    // and Accept & Connect posts the decision token into the EXISTING room
    // instead of re-responding (the server refuses a second respond) — the
    // "buttons not working / farmer never sees accepted / no chat window"
    // cascade all traced to this lost room id.
    final me = (await StorageService.getUser())?.id ?? '';
    if (me.isNotEmpty) {
      for (final q in results[0] as List<Map<String, dynamic>>) {
        final reqId = strOf(q, ['id', 'requirementId', '_id']);
        if (reqId.isEmpty || responded.containsKey(reqId)) continue;
        for (final r in (q['responses'] as List?) ?? const []) {
          if (r is Map &&
              strOf(Map<String, dynamic>.from(r), ['landlordId']) == me) {
            responded[reqId] = Map<String, dynamic>.from(r);
            break;
          }
        }
      }
    }
    setState(() {
      _requirements = results[0] as List<Map<String, dynamic>>;
      _decisions = results[2] as Map<String, String>;
      _respondedByReq
        ..clear()
        ..addAll(responded);
      _loading = false;
    });
    await _syncRemoteDecisions();
  }

  /// Room id of a requirement we responded to — read from both the flat
  /// `chatRoomId` and a nested `{response: {chatRoomId}}` body, since the
  /// two server endpoints (respond POST vs responded GET) shape it
  /// differently (2026-12-25).
  String _roomIdFor(String reqId) {
    final raw = _respondedByReq[reqId] ?? const <String, dynamic>{};
    final flat = strOf(raw, ['chatRoomId']);
    if (flat.isNotEmpty) return flat;
    final inner = raw['response'];
    return inner is Map ? strOf(Map<String, dynamic>.from(inner), ['chatRoomId']) : '';
  }

  /// Accept/Decline has no server endpoint (gapmodule0), so the decision
  /// travels through the requirement's 1:1 chat room as a hidden
  /// `agro:decision|…` token message. Scan every responded requirement's
  /// room and merge the latest token into the local cache so the farmer's
  /// choice also shows here.
  Future<void> _syncRemoteDecisions() async {
    for (final r in List<Map<String, dynamic>>.from(_requirements)) {
      final reqId = strOf(r, ['id', 'requirementId', '_id']);
      final roomId = _roomIdFor(reqId);
      if (roomId.isEmpty) continue;
      try {
        final msgs = await ApiService.getChatRoomMessages(roomId);
        final d = LandDecisions.latestDecisionFromMessages(msgs);
        if (d != null) {
          final key = LandDecisions.requirementKey(r);
          await LandDecisions.decide(key, d);
          if (!mounted) return;
          setState(() => _decisions[key] = d);
        }
      } catch (_) {}
    }
  }

  void _openChat(String roomId, String title) {
    if (roomId.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChatThreadPage(roomId: roomId, title: title, lang: widget.lang, accent: _accent),
    ));
  }

  void _showRespondDialog(Map<String, dynamic> req) {
    final id = strOf(req, ['id', 'requirementId', '_id']);
    final msgCtrl = TextEditingController();
    bool busy = false;
    bool terms = false;
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'Respond to Requirement', 'आवश्यकता का उत्तर दें', 'मागणीस उत्तर द्या'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: msgCtrl,
                  minLines: 3,
                  maxLines: 4,
                  // 2026-12-24: live re-validation — the Send button enables
                  // the moment both gates pass, so it can never silently
                  // no-op ("button not working" report).
                  onChanged: (_) => setDlg(() {}),
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Your response to the farmer…', 'किसान को आपका जवाब…', 'शेतकऱ्याला तुमचे उत्तर…'),
                    hint: trLang(widget.lang, 'I have 3 acres near Dindori available from January…', 'मेरे पास दिंडोरी के पास 3 एकड़ जनवरी से उपलब्ध है…', 'माझ्याकडे दिंडोरीजवळ जानेवारीपासून ३ एकर उपलब्ध आहे…'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    msgCtrl.text.trim().length >= 4
                        ? trLang(widget.lang, 'Message ready', 'संदेश तैयार', 'संदेश तयार')
                        : trLang(
                            widget.lang,
                            'At least 4 characters — ${4 - msgCtrl.text.trim().length} more to go',
                            'कम से कम 4 अक्षर — और ${4 - msgCtrl.text.trim().length} चाहिए',
                            'किमान ४ अक्षरे — आणखी ${4 - msgCtrl.text.trim().length} हवे'),
                    style: GoogleFonts.inter(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: msgCtrl.text.trim().length >= 4
                          ? const Color(0xFF059669)
                          : const Color(0xFFB45309),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  trLang(
                    widget.lang,
                    'Agrovercity only connects farmers and landlords. Land inspection, final rent, duration, possession, payment and any agreement happen directly between the parties. Agrovercity does not hold payments and does not guarantee the lease, land condition, payment or performance.',
                    'Agrovercity केवल किसानों और मालिकों को जोड़ता है। ज़मीन जाँच, अंतिम किराया, अवधि, कब्ज़ा, भुगतान और कोई भी समझौता सीधे पार्टियों के बीच होता है। Agrovercity भुगतान नहीं रोकता और न ही लीज़, ज़मीन की स्थिति, भुगतान या प्रदर्शन की गारंटी देता है।',
                    'Agrovercity फक्त शेतकऱ्यांना व मालकांना जोडतो. जमीन तपासणी, अंतिम भाडे, कालावधी, ताबा, पेमेंट व कोणतेही करार थेट पक्षांमध्ये होतात. Agrovercity पेमेंट ठेवत नाही व लीज, जमिनीची स्थिती, पेमेंट किंवा कार्यक्षमतेची हमी देत नाही.',
                  ),
                  style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B), height: 1.35),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: terms,
                  onChanged: (v) => setDlg(() => terms = v ?? false),
                  title: RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '* ',
                          style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.red.shade600),
                        ),
                        TextSpan(
                          text: trLang(widget.lang, 'I accept the direct-connect terms', 'मैं डायरेक्ट-कनेक्ट शर्तें स्वीकारता/स्वीकारती हूं', 'मी डायरेक्ट-कनेक्ट अटी मान्य करतो/करते'),
                          style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF334155)),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!terms && msgCtrl.text.trim().length >= 4)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      trLang(widget.lang, 'Required — tick the box above to send.', 'आवश्यक — भेजने के लिए ऊपर का बॉक्स चुनें।', 'आवश्यक — पाठविण्यासाठी वरील बॉक्स चिन्हांकित करा.'),
                      style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.w600, color: Colors.red.shade600),
                    ),
                  ),
                if (error != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F2),
                      border: Border.all(color: const Color(0xFFFDA4AF)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline_rounded, size: 14, color: Colors.red.shade700),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            error!,
                            style: GoogleFonts.inter(
                                fontSize: 10.5,
                                color: const Color(0xFFBE123C),
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
            ),
            ElevatedButton(
              // Disabled until both gates pass — a tap can never no-op.
              onPressed: (busy || msgCtrl.text.trim().length < 4 || !terms)
                  ? null
                  : () async {
                      final msg = msgCtrl.text.trim();
                      setDlg(() => busy = true);
                      try {
                        final body = await ApiService.respondLandRequirement(id, message: msg, termsAccepted: true);
                        if (!ctx.mounted || !mounted) return;
                        Navigator.pop(ctx);
                        setState(() => _respondedIds.add(id));
                        // Keep the created room so the card's Chat button works
                        // even before the responded-list reload lands.
                        _respondedByReq[id] = body;
                        farmerToast(
                          context,
                          trLang(widget.lang, 'Response sent.', 'उत्तर भेजा गया।', 'उत्तर पाठवले.'),
                          const Color(0xFF059669),
                        );
                        final respMap = body['response'] is Map
                            ? Map<String, dynamic>.from(body['response'] as Map)
                            : const <String, dynamic>{};
                        _openChat(
                          strOf(body, ['chatRoomId']).isNotEmpty
                              ? strOf(body, ['chatRoomId'])
                              : strOf(respMap, ['chatRoomId']),
                          strOf(req, ['farmerName'], trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी')),
                        );
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(trLang(widget.lang, 'Send Response', 'उत्तर भेजें', 'उत्तर पाठवा')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Requirement Requests', 'आवश्यकता अनुरोध', 'मागणी विनंत्या'),
      subtitle: trLang(
        widget.lang,
        'Farmer land requirements — respond, chat, accept or decline',
        'किसानों की भूमि आवश्यकताएं — उत्तर दें, चैट करें, स्वीकारें या अस्वीकारें',
        'शेतकऱ्यांच्या जमीन मागण्या — उत्तर द्या, चॅट करा, मान्य करा किंवा नाकारा',
      ),
      icon: Icons.inbox_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          if (_loading) ...[
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            ),
          ] else if (_requirements.isEmpty) ...[
            farmerEmptyState(
              Icons.search_off_rounded,
              trLang(widget.lang, 'No farmer requirements right now', 'अभी कोई किसान आवश्यकता नहीं', 'सध्या शेतकरी मागण्या नाहीत'),
              trLang(
                widget.lang,
                'Farmers looking for land post requirements here — respond to lease your plot.',
                'ज़मीन ढूंढ रहे किसान यहां आवश्यकता पोस्ट करते हैं — अपनी ज़मीन लीज़ पर देने हेतु उत्तर दें।',
                'जमीन शोधणारे शेतकरी येथे मागण्या पोस्ट करतात — तुमची जमीन लीजवर देण्यासाठी उत्तर द्या.',
              ),
              _accent,
            ),
          ] else ...[
            ..._requirements.map(_requirementCard),
          ],
        ],
      ),
    );
  }

  /// Accept & Connect / Decline for this requirement — the landlord's side
  /// of the connection decision after chatting. No accept/decline endpoint
  /// exists (gapmodule0), so the decision reaches the farmer through the
  /// requirement's 1:1 chat room: if no room exists yet it is created via
  /// Respond (terms accepted), then a hidden `agro:decision|…` token message
  /// is posted. The farmer's app parses the token into an ACCEPTED /
  /// DECLINED chip; the local cache keeps the choice for offline display.
  Widget _decisionBlock(Map<String, dynamic> r) {
    final key = LandDecisions.requirementKey(r);
    final decision = _decisions[key];
    final farmer = strOf(r, ['farmerName', 'name'],
        trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी'));
    final roomId = _roomIdFor(strOf(r, ['id', 'requirementId', '_id']));
    Future<void> decide(String v) async {
      final accepted = v == 'accepted';
      final reqId = strOf(r, ['id', 'requirementId', '_id']);
      var effectiveRoom = roomId;
      String? serverError;
      try {
        if (effectiveRoom.isEmpty) {
          final body = await ApiService.respondLandRequirement(
            reqId,
            message: accepted
                ? 'Accepted — let us connect.'
                : 'Declined — not a fit right now.',
            termsAccepted: true,
          );
          if (!mounted) return;
          _respondedByReq[reqId] = body;
          // The server answers {response, chatRoomId} — the room id sits at
          // the top level on current backends, but older/deployed variants
          // nest it under `response` (the Respond dialog handles both); the
          // same fallback is required here, or the decision token is never
          // posted and the farmer never sees the outcome (2026-12-25 fix).
          final respMap = body['response'] is Map
              ? Map<String, dynamic>.from(body['response'] as Map)
              : const <String, dynamic>{};
          effectiveRoom = strOf(body, ['chatRoomId']).isNotEmpty
              ? strOf(body, ['chatRoomId'])
              : strOf(respMap, ['chatRoomId']);
          setState(() => _respondedIds.add(reqId));
        }
        if (effectiveRoom.isNotEmpty) {
          await ApiService.sendChatRoomMessage(
              effectiveRoom, LandDecisions.token(v));
        }
      } on ApiException catch (e) {
        serverError = e.message; // surface the verbatim server error
      }
      await LandDecisions.decide(key, v);
      if (!mounted) return;
      setState(() => _decisions[key] = v);
      farmerToast(
        context,
        serverError ??
            (accepted
                ? trLang(
                    widget.lang,
                    'Accepted — the farmer can now chat with you.',
                    'स्वीकारा गया — किसान अब आपसे चैट कर सकता है।',
                    'मान्य केले — शेतकरी आता तुमच्याशी चॅट करू शकतो.')
                : trLang(
                    widget.lang,
                    'Declined — the farmer was notified.',
                    'अस्वीकार कर दिया गया — किसान को सूचित कर दिया।',
                    'नाकारले — शेतकऱ्यास कळवले.')),
        serverError != null
            ? Colors.red.shade600
            : accepted
                ? const Color(0xFF059669)
                : Colors.red.shade600,
      );
      // Accepting opens the negotiation chat straight away.
      if (accepted && effectiveRoom.isNotEmpty && serverError == null) {
        _openChat(effectiveRoom, farmer);
      }
      await _load();
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (decision == null) ...[
          ElevatedButton.icon(
            onPressed: () => decide('accepted'),
            icon: const Icon(Icons.handshake_rounded, size: 14),
            label: Text(trLang(widget.lang, 'Accept & Connect', 'स्वीकारें और जुड़ें', 'मान्य करा व जुळा')),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => decide('declined'),
            icon: const Icon(Icons.close_rounded, size: 14),
            label: Text(trLang(widget.lang, 'Decline', 'अस्वीकार', 'नाकारा')),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade600,
              side: BorderSide(color: Colors.red.withValues(alpha: 0.4)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ] else ...[
          farmerStatusChip(
            decision == 'accepted'
                ? trLang(widget.lang, 'ACCEPTED', 'स्वीकृत', 'मान्य')
                : trLang(widget.lang, 'DECLINED', 'अस्वीकृत', 'नाकारले'),
            decision == 'accepted' ? const Color(0xFF059669) : Colors.red.shade600,
          ),
          if (roomId.isNotEmpty)
            OutlinedButton.icon(
              onPressed: () => _openChat(roomId, farmer),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 13),
              label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट')),
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent,
                side: BorderSide(color: _accent.withValues(alpha: 0.45)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              ),
            ),
        ],
      ],
    );
  }

  Widget _requirementCard(Map<String, dynamic> r) {
    final acres = r['areaAcres'] ?? r['acres'];
    return farmerCard(
      borderColor: const Color(0xFFB2DFDB),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              farmerStatusChip(
                trLang(widget.lang, 'REQUIREMENT', 'आवश्यकता', 'मागणी'),
                const Color(0xFF64748B),
              ),
              const Spacer(),
              Text(
                '#${strOf(r, ['id', 'requirementId', '_id'])}',
                style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (acres is num) '$acres ${trLang(widget.lang, 'acres wanted', 'एकड़ चाहिए', 'एकर हवे')}',
              strOf(r, ['village', 'district']),
              if (r['budgetRupees'] is num) '₹${(r['budgetRupees'] as num).round()} ${trLang(widget.lang, 'budget', 'बजट', 'बजेट')}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
          if (strOf(r, ['notes', 'message', 'description']).isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              '“${strOf(r, ['notes', 'message', 'description'])}”',
              style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF475569), height: 1.35),
            ),
          ],
          const SizedBox(height: 8),
          if (_respondedIds.contains(strOf(r, ['id', 'requirementId', '_id'])) ||
                  _respondedByReq.containsKey(strOf(r, ['id', 'requirementId', '_id']))
              )
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
                      const SizedBox(width: 6),
                      Text(
                        trLang(widget.lang, 'Responded — the farmer can chat with you.', 'उत्तर दिया गया — किसान आपसे चैट कर सकता है।', 'उत्तर दिले — शेतकरी तुमच्याशी चॅट करू शकतो.'),
                        style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                      ),
                    ],
                  ),
                ),
                // The respond call created the 1:1 room server-side — reopen
                // it any time, no lease needed (pre-lease negotiation).
                if (_roomIdFor(strOf(r, ['id', 'requirementId', '_id'])).isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _openChat(
                        _roomIdFor(strOf(r, ['id', 'requirementId', '_id'])),
                        strOf(r, ['farmerName', 'name'], trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी')),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                      label: Text(trLang(widget.lang, 'Chat with Farmer', 'किसान से चैट', 'शेतकऱ्याशी चॅट')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _accent,
                        side: BorderSide(color: _accent.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ],
            )
          else
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _busyId == strOf(r, ['id', 'requirementId', '_id'])
                  ? null
                  : () => _showRespondDialog(r),
              icon: const Icon(Icons.reply_rounded, size: 14),
              label: Text(trLang(widget.lang, 'Respond', 'उत्तर दें', 'उत्तर द्या')),
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 9),
                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _decisionBlock(r),
        ],
      ),
    );
  }
}
