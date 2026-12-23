// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — My Chat
// All Services → My Chat (user request 2026-12-21): 1:1 chat between the
// equipment owner and farmers/other personas around booking requests,
// counter-offer negotiations and accepted jobs.
// APIs: GET /v1/equipment/owner/requests, GET /v1/chat/rooms,
// GET /v1/equipment/bookings/{id}/chat-room (fallback POST /v1/chat/direct
// {bookingId}) → generic ChatThreadPage.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';

class EquipmentChatPage extends StatefulWidget {
  final String lang;
  const EquipmentChatPage({super.key, this.lang = 'en'});

  @override
  State<EquipmentChatPage> createState() => _EquipmentChatPageState();
}

class _EquipmentChatPageState extends State<EquipmentChatPage> {
  static const Color _accent = Color(0xFF7B1FA2);

  bool _loading = true;
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _rooms = [];
  final TextEditingController _searchCtrl = TextEditingController();
  String? _busyKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getEquipmentOwnerRequests(),
      ApiService.getChatRooms(),
    ]);
    if (!mounted) return;
    setState(() {
      _bookings = results[0];
      _rooms = results[1];
      _loading = false;
    });
  }

  static const _chatVisibleStatuses = {
    'pending', 'requested', 'countered', 'counter_offered',
    'booked', 'accepted', 'approved', 'confirmed', 'scheduled',
    'in_progress', 'work_started', 'paused', 'completed', 'done',
  };

  String _farmerName(Map<String, dynamic> b) {
    var name = strOf(b, ['farmerName', 'customerName', 'bookedBy', 'requesterName']);
    if (name.isEmpty && b['farmerContact'] is Map) {
      name = strOf(Map<String, dynamic>.from(b['farmerContact'] as Map), ['name', 'fullName']);
    }
    return name.isEmpty ? trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी') : name;
  }

  List<Map<String, dynamic>> get _bookingThreads {
    final q = _searchCtrl.text.trim().toLowerCase();
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    final sorted = [..._bookings]..sort((a, b) =>
        strOf(b, ['createdAt', 'updatedAt', 'date']).compareTo(strOf(a, ['createdAt', 'updatedAt', 'date'])));
    for (final b in sorted) {
      final status = strOf(b, ['status'], 'pending').toLowerCase();
      final roomId = strOf(b, ['chatRoomId', 'roomId']);
      if (!_chatVisibleStatuses.contains(status) && roomId.isEmpty) continue;
      final farmer = _farmerName(b);
      final machine = strOf(b, ['equipmentName', 'machineName', 'machineType'], '—');
      final key = roomId.isNotEmpty ? 'room:$roomId' : 'farmer:$farmer';
      if (!seen.add(key)) continue;
      if (q.isNotEmpty && !'$farmer $machine'.toLowerCase().contains(q)) continue;
      out.add({
        'bookingId': strOf(b, ['id', 'bookingId']),
        'roomId': roomId,
        'farmer': farmer,
        'machine': machine,
        'status': status,
        'date': strOf(b, ['date']),
        'slotName': strOf(b, ['slotName']),
      });
    }
    return out;
  }

  String _roomTitle(Map<String, dynamic> r) {
    final direct = strOf(r, ['title', 'counterpartyName', 'otherPartyName', 'farmerName', 'studentName', 'name', 'label']);
    if (direct.isNotEmpty && direct.toLowerCase() != 'chat') return direct;
    final roomId = strOf(r, ['id', 'roomId', 'chatRoomId']);
    final bookingId = strOf(r, ['bookingId']);
    for (final b in _bookings) {
      if ((bookingId.isNotEmpty && strOf(b, ['id', 'bookingId']) == bookingId) ||
          (roomId.isNotEmpty && strOf(b, ['chatRoomId', 'roomId']) == roomId)) {
        return _farmerName(b);
      }
    }
    if (r['participants'] is List) {
      final names = (r['participants'] as List)
          .whereType<Map>()
          .map((p) => strOf(Map<String, dynamic>.from(p), ['name', 'fullName']))
          .where((n) => n.isNotEmpty)
          .toList();
      if (names.isNotEmpty) return names.join(', ');
    }
    return trLang(widget.lang, 'Chat conversation', 'चैट वार्तालाप', 'चॅट संभाषण');
  }

  List<Map<String, dynamic>> get _filteredRooms {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _rooms;
    return _rooms.where((r) {
      final last = strOf(r, ['lastMessage', 'lastMessageText', 'preview']);
      return '${_roomTitle(r)} $last'.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openThread({
    required String key,
    required String title,
    String subtitle = '',
    String roomId = '',
    String bookingId = '',
  }) async {
    if (_busyKey != null) return;
    setState(() => _busyKey = key);
    try {
      var id = roomId;
      if (id.isEmpty && bookingId.isNotEmpty) {
        id = await ApiService.openEquipmentBookingChat(bookingId);
      }
      if (!mounted) return;
      if (id.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat is unavailable for this booking yet.',
              'इस बुकिंग के लिए चैट अभी उपलब्ध नहीं है।', 'या बुकिंगसाठी चॅट अजून उपलब्ध नाही.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(
            roomId: id,
            title: title,
            subtitle: subtitle,
            lang: widget.lang,
            accent: _accent,
          ),
        ),
      );
      if (mounted) await _load();
    } on ApiException catch (e) {
      if (!mounted) rethrow;
      if (e.code == 'CHAT_LOCKED') {
        // Booking not confirmed / contract not e-signed yet — offer the
        // unlock actions right here instead of a dead end.
        await _showChatLockedSheet(key: key, title: title, subtitle: subtitle, roomId: roomId, bookingId: bookingId);
      } else {
        farmerToast(context, e.message, Colors.red.shade700);
      }
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  /// Chat is gated on booking confirmation + contract e-sign — surface the
  /// actions that get there: accept the booking (owner), generate the
  /// contract (owner), e-sign (both parties), then retry the chat.
  Future<void> _showChatLockedSheet({
    required String key,
    required String title,
    required String subtitle,
    required String roomId,
    required String bookingId,
  }) async {
    bool busy = false;
    String? error;
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                trLang(widget.lang, 'Chat unlocks after booking confirmation and contract e-sign',
                    'चैट बुकिंग पुष्टि और अनुबंध ई-साइन के बाद खुलती है', 'चॅट बुकिंग निश्चिती व करार ई-साइननंतर उघडते'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              Text(
                trLang(widget.lang, 'Complete these steps to open the chat window with the farmer.',
                    'किसान के साथ चैट विंडो खोलने के लिए ये चरण पूरे करें।', 'शेतकऱ्यासोबत चॅट विंडो उघडण्यासाठी ही पायरे पूर्ण करा.'),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            setSheet(() => busy = true);
                            try {
                              await ApiService.approveEquipmentBooking(bookingId);
                              if (!ctx.mounted) return;
                              setSheet(() {
                                busy = false;
                                error = null;
                              });
                            } on ApiException catch (e) {
                              setSheet(() {
                                busy = false;
                                error = e.message;
                              });
                            }
                          },
                    icon: const Icon(Icons.check_rounded, size: 14),
                    label: Text(trLang(widget.lang, 'Accept Booking', 'बुकिंग स्वीकारें', 'बुकिंग मान्य करा')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7B1FA2),
                      foregroundColor: Colors.white,
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            setSheet(() => busy = true);
                            try {
                              await ApiService.generateEquipmentContract(bookingId);
                              if (!ctx.mounted) return;
                              setSheet(() {
                                busy = false;
                                error = null;
                              });
                            } on ApiException catch (e) {
                              setSheet(() {
                                busy = false;
                                error = e.message;
                              });
                            }
                          },
                    icon: const Icon(Icons.description_outlined, size: 14),
                    label: Text(trLang(widget.lang, 'Generate Contract', 'अनुबंध बनाएं', 'करार तयार करा')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF7B1FA2),
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _esignFromSheet(ctx, setSheet, bookingId, () => busy, (v) => busy = v, (m) => error = m),
                    icon: const Icon(Icons.draw_outlined, size: 14),
                    label: Text(trLang(widget.lang, 'E-sign Contract', 'अनुबंध ई-साइन करें', 'करार ई-साइन करा')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF7B1FA2),
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!,
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFE11D48), fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        await _openThread(key: key, title: title, subtitle: subtitle, roomId: roomId, bookingId: bookingId);
                      },
                icon: const Icon(Icons.forum_outlined, size: 14),
                label: Text(trLang(widget.lang, 'Retry Chat', 'चैट पुनः खोलें', 'चॅट पुन्हा उघडा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _esignFromSheet(BuildContext sheetCtx, StateSetter setSheet, String bookingId,
      bool Function() getBusy, void Function(bool) setBusy, void Function(String) setError) async {
    if (getBusy()) return;
    final mpinCtrl = TextEditingController();
    String? err;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'E-sign Contract (MPIN)', 'अनुबंध ई-साइन (MPIN)', 'करार ई-साइन (MPIN)'),
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: mpinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'MPIN *', 'MPIN *', 'MPIN *'),
                  icon: Icons.pin_outlined,
                ),
              ),
              if (err != null)
                Text(err!,
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFE11D48), fontWeight: FontWeight.w600)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              onPressed: () async {
                final mpin = mpinCtrl.text.trim();
                if (mpin.length != 4) {
                  setDlg(() => err = trLang(widget.lang, 'Enter your 4-digit MPIN.', 'अपना 4-अंकों का MPIN दर्ज करें।', 'तुमचा 4-अंकी MPIN टाका.'));
                  return;
                }
                try {
                  await ApiService.esignEquipmentContract(bookingId, mpin: mpin);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                } on ApiException catch (e) {
                  setDlg(() => err = e.message);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7B1FA2),
                foregroundColor: Colors.white,
                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
              ),
              child: Text(trLang(widget.lang, 'Sign', 'हस्ताक्षर', 'सही')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final threads = _bookingThreads;
    final rooms = _filteredRooms;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                children: [
                  TextField(
                    key: const ValueKey('equipmentChatSearch'),
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Search farmer or machine', 'किसान या मशीन खोजें', 'शेतकरी किंवा यंत्र शोधा'),
                      icon: Icons.search_rounded,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.only(top: 60),
                      child: Center(child: CircularProgressIndicator(color: _accent)),
                    )
                  else ...[
                    _sectionTitle(
                      Icons.handshake_outlined,
                      trLang(widget.lang, 'Booking chats', 'बुकिंग चैट', 'बुकिंग चॅट'),
                      threads.length,
                    ),
                    const SizedBox(height: 8),
                    if (threads.isEmpty)
                      farmerEmptyState(
                        Icons.chat_bubble_outline_rounded,
                        trLang(widget.lang, 'No booking chats yet', 'अभी कोई बुकिंग चैट नहीं', 'अजून बुकिंग चॅट नाही'),
                        trLang(
                          widget.lang,
                          'When a farmer sends a booking request or accepts your counter, open Chat to agree the final rate and schedule.',
                          'जब किसान बुकिंग अनुरोध भेजे या आपका काउंटर स्वीकारे, तो अंतिम भाव और समय तय करने के लिए चैट खोलें।',
                          'शेतकरी बुकिंग विनंती पाठवल्यावर किंवा तुमचा काउंटर स्वीकारल्यावर, अंतिम दर व वेळ ठरवण्यासाठी चॅट उघडा.',
                        ),
                        _accent,
                      )
                    else
                      for (final t in threads) _buildBookingTile(t),
                    const SizedBox(height: 20),
                    _sectionTitle(
                      Icons.forum_outlined,
                      trLang(widget.lang, 'All conversations', 'सभी वार्तालाप', 'सर्व संभाषण'),
                      rooms.length,
                    ),
                    const SizedBox(height: 8),
                    if (rooms.isEmpty)
                      farmerCard(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Center(
                            child: Text(
                              trLang(widget.lang, 'No other chat rooms yet.', 'अभी कोई अन्य चैट रूम नहीं।', 'अजून इतर चॅट रूम नाहीत.'),
                              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
                            ),
                          ),
                        ),
                      )
                    else
                      for (final r in rooms) _buildRoomTile(r),
                  ],
                ],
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
                child: const Icon(Icons.forum_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'My Chat', 'मेरी चैट', 'माझी चॅट'),
                      style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Chat with farmers & renters', 'किसानों और किरायेदारों से चैट', 'शेतकरी व भाडेकरूंशी चॅट'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Refresh', 'रीफ्रेश', 'रिफ्रेश'),
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title, int count) {
    return Row(
      children: [
        Icon(icon, size: 16, color: _accent),
        const SizedBox(width: 6),
        Expanded(
          child: Text(title,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155))),
        ),
        Text('$count', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF94A3B8))),
      ],
    );
  }

  Widget _buildBookingTile(Map<String, dynamic> t) {
    final key = 'b-${t['bookingId']}-${t['roomId']}';
    final farmer = t['farmer'] as String;
    final machine = t['machine'] as String;
    final meta = [
      if ((t['date'] as String).isNotEmpty) t['date'],
      if ((t['slotName'] as String).isNotEmpty) t['slotName'],
      t['status'],
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: farmerCard(
        borderColor: _accent.withValues(alpha: 0.22),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: const Color(0xFFF3E5F5),
              child: Text(
                farmer.isNotEmpty ? farmer[0].toUpperCase() : '?',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(farmer,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                  Text('$machine · $meta',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 36,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: BorderSide(color: _accent.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: _busyKey == key
                    ? null
                    : () => _openThread(
                          key: key,
                          title: farmer,
                          subtitle: machine,
                          roomId: t['roomId'] as String,
                          bookingId: t['bookingId'] as String,
                        ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomTile(Map<String, dynamic> r) {
    final roomId = strOf(r, ['id', 'roomId', 'chatRoomId']);
    final title = _roomTitle(r);
    final last = strOf(r, ['lastMessage', 'lastMessageText', 'preview']);
    final unread = numOf(r, ['unreadCount', 'unread']) ?? 0;
    final key = 'r-$roomId';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: farmerCard(
        padding: const EdgeInsets.all(12),
        child: InkWell(
          onTap: roomId.isEmpty || _busyKey == key
              ? null
              : () => _openThread(key: key, title: title, roomId: roomId),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFF3E5F5),
                child: Icon(Icons.forum_outlined, size: 18, color: _accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
                    if (last.isNotEmpty)
                      Text(last,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
                  ],
                ),
              ),
              if (unread > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(10)),
                  child: Text('$unread',
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                )
              else
                const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ),
    );
  }
}
