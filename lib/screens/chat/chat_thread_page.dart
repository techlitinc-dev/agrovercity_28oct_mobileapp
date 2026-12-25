// ==========================================================================
// CHAT THREAD (generic, reusable) — the app's first in-app chat UI.
// Web parity: website deal/contact chat windows. API: GET/POST
// /v1/chat/rooms/{id}/messages + POST /v1/chat/rooms/{id}/read (swagger).
// Opened today from Courses → My Learning → "Chat with Instructor"
// (POST /v1/courses/{id}/chat); any module holding a chatRoomId (My
// Connections, Rent Land, deals) can push this page with that room.
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../utils/land_decisions.dart';
import '../farmer/farmer_page_common.dart';

class ChatThreadPage extends StatefulWidget {
  final String roomId;
  final String title;
  final String subtitle;
  final String lang;
  final Color accent;

  const ChatThreadPage({
    super.key,
    required this.roomId,
    required this.title,
    this.subtitle = '',
    this.lang = 'en',
    this.accent = const Color(0xFFF57C00),
  });

  @override
  State<ChatThreadPage> createState() => _ChatThreadPageState();
}

class _ChatThreadPageState extends State<ChatThreadPage> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String _myId = '';
  String? _closedNotice;
  // 2026-12-25: set when the room is an offer-negotiation thread whose offer
  // is already terminal (accepted/rejected/withdrawn/expired — the server
  // rejects new messages with "this thread is closed"). Detected up front
  // via GET /v1/offers/{roomId} (the room id IS the offer id); unlike a
  // send-time refusal this banner cannot be dismissed — the composer stays
  // disabled so the user can't type into a dead thread.
  bool _hardClosed = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _init();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final user = await StorageService.getUser();
    _myId = user?.id ?? '';
    await _load();
    await _probeOfferClosure();
  }

  /// Offer rooms (kind "offer") are keyed by the OFFER id. When the offer
  /// reaches a terminal status the server makes the thread read-only —
  /// including 24 h auto-expiry — so detect that before the user types.
  Future<void> _probeOfferClosure() async {
    if (widget.roomId.isEmpty) return;
    final offer = await ApiService.getOffer(widget.roomId);
    if (!mounted || offer == null) return;
    final status = strOf(offer, ['status']);
    const terminal = {'accepted', 'rejected', 'withdrawn', 'expired'};
    if (!terminal.contains(status)) return;
    final reason = switch (status) {
      'accepted' => trLang(widget.lang,
          'the offer was accepted — the deal moved to confirmation',
          'ऑफर स्वीकार हो गया — सौदा पुष्टि पर चला गया',
          'ऑफर मान्य झाला — सौदा निश्चितीकडे गेला'),
      'rejected' => trLang(widget.lang,
          'the offer was declined',
          'ऑफर अस्वीकार कर दिया गया',
          'ऑफर नाकारला गेला'),
      'withdrawn' => trLang(widget.lang,
          'the offer was withdrawn',
          'ऑफर वापस ले लिया गया',
          'ऑफर मागे घेतला गेला'),
      _ => trLang(widget.lang,
          'the offer expired (offers close 24 hours after they are placed)',
          'ऑफर समाप्त हो गया (ऑफर देने के 24 घंटे बंद हो जाते हैं)',
          'ऑफरची वेळ संपली (ऑफर दिल्यापासून 24 तासांनी बंद होतात)'),
    };
    setState(() {
      _hardClosed = true;
      _closedNotice ??= trLang(
        widget.lang,
        'This negotiation chat is closed because $reason. Chats stay private between the two parties; only the admin can monitor or export them.',
        'यह बातचीत चैट इसलिए बंद है क्योंकि $reason। चैट दोनों पक्षों के बीच निजी रहती है; केवल एडमिन ही उसे मॉनिटर या एक्सपोर्ट कर सकता है।',
        'ही चर्चा चॅट बंद आहे कारण $reason. चॅट दोन पक्षांमध्ये खाजगी राहते; फक्त ॲडमिनच ती मॉनिटर किंवा एक्सपोर्ट करू शकतो.',
      );
    });
  }

  bool _isMine(Map<String, dynamic> m) {
    if (m['isMine'] == true || m['mine'] == true) return true;
    final senderId = strOf(m, ['senderId', 'fromId', 'fromUserId', 'userId', 'from']);
    return _myId.isNotEmpty && senderId.isNotEmpty && senderId == _myId;
  }

  DateTime? _timeOf(Map<String, dynamic> m) {
    final raw = strOf(m, ['createdAt', 'timestamp', 'sentAt', 'time', 'updatedAt']);
    return DateTime.tryParse(raw);
  }

  Future<void> _load({bool silent = false}) async {
    if (widget.roomId.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _messages = [];
        });
      }
      return;
    }
    if (!silent && mounted) setState(() => _loading = true);
    final rows = await ApiService.getChatRoomMessages(widget.roomId);
    if (!mounted) return;
    rows.sort((a, b) {
      final ta = _timeOf(a);
      final tb = _timeOf(b);
      if (ta == null || tb == null) return 0;
      return ta.compareTo(tb);
    });
    setState(() {
      _messages = rows;
      _loading = false;
    });
    ApiService.markChatRoomRead(widget.roomId);
    _jumpToEnd();
  }

  void _jumpToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      }
    });
  }

  /// Server-side closed/read-only states — an admin-sealed thread, a muted
  /// user, or a room whose booking was cancelled/completed — all reject new
  /// messages with "this thread is closed chat is read only" (server text).
  static bool _isThreadClosedError(ApiException e) {
    final m = e.message.toLowerCase();
    return m.contains('read only') || m.contains('read-only') || m.contains('thread is closed');
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending || widget.roomId.isEmpty || _hardClosed) return;
    setState(() => _sending = true);
    try {
      final sent = await ApiService.sendChatRoomMessage(widget.roomId, text);
      _msgCtrl.clear();
      if (!mounted) return;
      setState(() {
        _messages = [
          ..._messages,
          if (sent.isNotEmpty)
            sent
          else
            <String, dynamic>{
              'id': 'local-${DateTime.now().millisecondsSinceEpoch}',
              'text': text,
              'senderId': _myId,
              'createdAt': DateTime.now().toIso8601String(),
            },
        ];
      });
      _jumpToEnd();
    } on ApiException catch (e) {
      if (_isThreadClosedError(e)) {
        // The thread is read-only server-side — say so plainly (and that
        // monitoring/export is admin-only) instead of the raw server string.
        if (mounted) {
          setState(() {
            _closedNotice ??= trLang(
              widget.lang,
              'This chat thread is closed — new messages cannot be sent here. Chats stay private between the two parties; only the admin can monitor or export them.',
              'यह चैट थ्रेड बंद है — यहाँ नए संदेश नहीं भेजे जा सकते। चैट दोनों पक्षों के बीच निजी रहती है; केवल एडमिन ही उसे मॉनिटर या एक्सपोर्ट कर सकता है।',
              'ही चॅट थ्रेड बंद आहे — येथे नवीन संदेश पाठवता येत नाहीत. चॅट दोन पक्षांमध्ये खाजगी राहते; फक्त ॲडमिनच ती मॉनिटर किंवा एक्सपोर्ट करू शकतो.',
            );
          });
        }
      } else if (mounted) {
        farmerToast(context, e.message, Colors.red.shade700);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _fmtTime(Map<String, dynamic> m) {
    final t = _timeOf(m);
    if (t == null) return '';
    final local = t.toLocal();
    final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final mm = local.minute.toString().padLeft(2, '0');
    return '$h:$mm ${local.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      scrollable: false,
      lang: widget.lang,
      title: widget.title,
      subtitle: widget.subtitle.isNotEmpty
          ? widget.subtitle
          : trLang(widget.lang, 'In-app chat', 'इन-ऐप चैट', 'इन-ॲप चॅट'),
      icon: Icons.chat_bubble_rounded,
      iconColor: widget.accent,
      child: Column(
        children: [
          Expanded(
            child: _loading
                ? Center(
                    child: Text(
                      trLang(widget.lang, 'Loading messages…', 'संदेश लोड हो रहे हैं…', 'संदेश लोड होत आहेत…'),
                      style: GoogleFonts.inter(
                          fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                    ),
                  )
                : _messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            trLang(
                              widget.lang,
                              'No messages yet — say hello to start the conversation.',
                              'अभी कोई संदेश नहीं — बातचीत शुरू करने के लिए नमस्ते कहें।',
                              'अजून संदेश नाहीत — संवाद सुरू करण्यासाठी नमस्कार करा.',
                            ),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                                fontSize: 11.5, color: const Color(0xFF64748B), height: 1.4),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        itemCount: _messages.length,
                        itemBuilder: (_, i) => _messageItem(_messages[i]),
                      ),
          ),
          _composer(),
        ],
      ),
    );
  }

  /// Renders a hidden land accept/decline token as a decision banner instead
  /// of a chat bubble (both personas post `agro:decision|…` into land rooms
  /// — see LandDecisions).
  Widget _messageItem(Map<String, dynamic> m) {
    final decision = LandDecisions.parseToken(strOf(m, ['text', 'message', 'body']));
    if (decision == null) return _bubble(m);
    final accepted = decision == 'accepted';
    final color = accepted ? const Color(0xFF059669) : Colors.red.shade600;
    return Center(
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(accepted ? Icons.handshake_rounded : Icons.cancel_rounded,
                size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              trLang(
                widget.lang,
                accepted ? 'Connection accepted' : 'Connection declined',
                accepted ? 'कनेक्शन स्वीकारा गया' : 'कनेक्शन अस्वीकार किया गया',
                accepted ? 'कनेक्शन मान्य केले' : 'कनेक्शन नाकारले',
              ),
              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubble(Map<String, dynamic> m) {
    final mine = _isMine(m);
    final senderName = strOf(m, ['senderName', 'fromName', 'senderNameEn']);
    final time = _fmtTime(m);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: mine ? widget.accent : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(mine ? 14 : 4),
            bottomRight: Radius.circular(mine ? 4 : 14),
          ),
          border: mine ? null : Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: const [
            BoxShadow(color: Color(0x06000000), blurRadius: 6, offset: Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!mine && senderName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  senderName,
                  style: GoogleFonts.inter(
                      fontSize: 9.5, fontWeight: FontWeight.w800, color: widget.accent),
                ),
              ),
            Text(
              strOf(m, ['text', 'message', 'body']),
              style: GoogleFonts.inter(
                fontSize: 12.5,
                height: 1.35,
                color: mine ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            if (time.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  time,
                  style: GoogleFonts.inter(
                    fontSize: 8.5,
                    color: mine ? Colors.white.withValues(alpha: 0.75) : const Color(0xFF94A3B8),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _composer() {
    final closed = _closedNotice;
    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, 10 + MediaQuery.of(context).viewInsets.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (closed != null) _closedBanner(closed),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    enabled: closed == null,
                    maxLength: 500,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: closed == null ? (_) => _send() : null,
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Type a message…', 'संदेश लिखें…', 'संदेश लिहा…'),
                    ).copyWith(counterText: ''),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: closed == null ? widget.accent : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: (closed == null && !_sending) ? _send : null,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(11),
                      child: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(
                              closed == null ? Icons.send_rounded : Icons.lock_outline_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Read-only-thread notice: shown when the server refuses new messages
  /// (sealed/muted/cancelled-booking room). Dismissing re-enables the
  /// composer; another refused send brings the notice back.
  Widget _closedBanner(String text) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDBA74)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 15, color: Color(0xFFEA580C)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(fontSize: 10.5, height: 1.35, color: const Color(0xFF9A3412)),
            ),
          ),
          InkWell(
            // A send-time refusal is dismissible (re-enables the composer);
            // a proactively detected terminal offer is not — the thread is
            // permanently read-only.
            onTap: _hardClosed ? null : () => setState(() => _closedNotice = null),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                _hardClosed ? Icons.lock_outline_rounded : Icons.close_rounded,
                size: 15,
                color: const Color(0xFFEA580C),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
