// ==========================================================================
// TRANSPORTER PAGE (docs/06, phase 2) — My Connections
// Web parity: /transporter/connections — the people a transporter works
// with: counterparties from bookings (farmers/shippers) with one-tap chat
// (POST /v1/chat/direct {bookingId} → generic ChatThreadPage) plus the
// account's existing chat rooms (GET /v1/chat/rooms).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';

class TransporterConnectionsPage extends StatefulWidget {
  final String lang;
  const TransporterConnectionsPage({super.key, this.lang = 'en'});

  @override
  State<TransporterConnectionsPage> createState() => _TransporterConnectionsPageState();
}

class _TransporterConnectionsPageState extends State<TransporterConnectionsPage> {
  static const Color _accent = Color(0xFF0288D1);

  bool _loading = true;
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _rooms = [];
  String? _busyKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTransportBookings(),
      // 2026-12-24: persona-scoped — only the transporter's own windows.
      ApiService.getChatRooms(persona: 'transporter'),
    ]);
    if (!mounted) return;
    setState(() {
      _bookings = results[0];
      _rooms = results[1];
      _loading = false;
    });
  }

  /// One row per booking counterparty (deduped by name+phone), newest first.
  List<Map<String, dynamic>> get _counterparties {
    final seen = <String>{};
    final rows = <Map<String, dynamic>>[];
    final sorted = [..._bookings]..sort((a, b) =>
        strOf(b, ['createdAt', 'date', 'pickupDate']).compareTo(strOf(a, ['createdAt', 'date', 'pickupDate'])));
    for (final b in sorted) {
      final name = strOf(b, ['farmerName', 'farmer', 'customerName', 'bookedBy']);
      if (name.isEmpty) continue;
      final phone = strOf(b, ['farmerPhone', 'customerPhone', 'contactPhone']);
      final key = '$name|$phone';
      if (seen.add(key)) {
        rows.add({
          'name': name,
          'phone': phone,
          'bookingId': strOf(b, ['id', 'bookingId']),
          'route': '${strOf(b, ['pickup', 'pickupLocation', 'from'])} ➔ ${strOf(b, ['drop', 'dropLocation', 'to'])}',
          'status': strOf(b, ['status']),
        });
      }
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final counterparties = _counterparties;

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
                          _sectionTitle(
                            trLang(widget.lang, 'From my bookings', 'मेरी बुकिंग से', 'माझ्या बुकिंगमधून'),
                            Icons.handshake_outlined,
                          ),
                          const SizedBox(height: 8),
                          if (counterparties.isEmpty)
                            farmerEmptyState(
                              Icons.people_alt_outlined,
                              trLang(widget.lang, 'No connections yet', 'अभी कोई कनेक्शन नहीं',
                                  'अजून कोणतेही कनेक्शन नाही'),
                              trLang(
                                widget.lang,
                                'Farmers you move loads for appear here once bookings arrive.',
                                'जिन किसानों के लिए आप लोड ढोते हैं, बुकिंग आते ही वे यहाँ दिखेंगे।',
                                'ज्या शेतकऱ्यांसाठी तुम्ही लोड वाहता, बुकिंग आल्यावर ते येथे दिसतील.',
                              ),
                              _accent,
                            )
                          else
                            for (final c in counterparties) _buildCounterpartyCard(c),
                          const SizedBox(height: 18),
                          _sectionTitle(
                            trLang(widget.lang, 'Chat rooms', 'चैट रूम', 'चॅट रूम'),
                            Icons.forum_outlined,
                          ),
                          const SizedBox(height: 8),
                          if (_rooms.isEmpty)
                            farmerEmptyState(
                              Icons.forum_outlined,
                              trLang(widget.lang, 'No chat rooms yet', 'अभी कोई चैट रूम नहीं',
                                  'अजून कोणतेही चॅट रूम नाही'),
                              trLang(
                                widget.lang,
                                'Open a chat from a booking above — the room stays here for later.',
                                'ऊपर किसी बुकिंग से चैट खोलें — रूम बाद के लिए यहाँ रहेगा।',
                                'वरील कोणत्याही बुकिंगमधून चॅट उघडा — रूम नंतरसाठी येथे राहील.',
                              ),
                              _accent,
                            )
                          else
                            for (final r in _rooms) _buildRoomCard(r),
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
          colors: [Color(0xFF0277BD), Color(0xFF0288D1), Color(0xFF039BE5)],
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
                      trLang(widget.lang, 'Farmers & shippers you work with',
                          'आपके किसान व शिपर', 'तुमचे शेतकरी व शिपर'),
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

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: _accent),
        const SizedBox(width: 6),
        Text(
          title,
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
        ),
      ],
    );
  }

  Widget _buildCounterpartyCard(Map<String, dynamic> c) {
    final name = strOf(c, ['name']);
    final phone = strOf(c, ['phone']);
    final route = strOf(c, ['route']);
    final status = strOf(c, ['status']);
    final bookingId = strOf(c, ['bookingId']);
    final key = 'cp-$bookingId';

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFE1F5FE),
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
                    if (route.isNotEmpty && route != ' ➔ ') route,
                    if (status.isNotEmpty) status,
                  ].join(' · '),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
            onPressed: _busyKey == key ? null : () => _openBookingChat(key, bookingId, name),
            icon: Icon(Icons.chat_bubble_outline_rounded, size: 18, color: _accent),
          ),
        ],
      ),
    );
  }

  Widget _buildRoomCard(Map<String, dynamic> r) {
    final roomId = strOf(r, ['id', 'roomId', 'chatRoomId']);
    final title = strOf(r, ['title', 'name', 'counterpartyName', 'label']);
    final last = strOf(r, ['lastMessage', 'lastMessageText', 'preview']);
    final unread = numOf(r, ['unreadCount', 'unread']) ?? 0;
    final key = 'room-$roomId';

    return farmerCard(
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFE1F5FE),
            child: Icon(Icons.forum_outlined, size: 18, color: _accent),
          ),
          title: Text(
            title.isEmpty ? trLang(widget.lang, 'Chat', 'चैट', 'चॅट') : title,
            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: last.isNotEmpty
              ? Text(last,
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis)
              : null,
          trailing: unread > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(10)),
                  child: Text('$unread',
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                )
              : const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          onTap: _busyKey == key
              ? null
              : () async {
                  if (roomId.isEmpty) return;
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatThreadPage(
                        roomId: roomId,
                        title: title.isEmpty
                            ? trLang(widget.lang, 'Chat', 'चैट', 'चॅट')
                            : title,
                        accent: _accent,
                      ),
                    ),
                  );
                },
        ),
      ),
    );
  }

  Future<void> _openBookingChat(String key, String bookingId, String name) async {
    setState(() => _busyKey = key);
    try {
      final room = await ApiService.openBookingChatRoom(bookingId, persona: 'transporter');
      if (!mounted) return;
      final roomId = strOf(room, ['chatRoomId', 'roomId', 'id']);
      if (roomId.isEmpty) {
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
          builder: (_) => ChatThreadPage(roomId: roomId, title: name, accent: _accent),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }
}
