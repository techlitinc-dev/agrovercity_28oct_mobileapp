// ==========================================================================
// SHARED — All Connections view (2026-12-24 user requirement, all personas)
// The single universal record of "who am I connected with" is the server
// chat-room list: GET /v1/chat/rooms returns every 1:1 conversation with the
// counterparty's name, persona, last message and unread count. This widget
// renders that list — cross-persona — so any persona's My Connections can
// answer "with whom am I connected?" at a glance. Rows open ChatThreadPage.
// Domain connections that never produced a chat (e.g. WhatsApp-only milk
// clients) live outside the server and are not part of this list.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../screens/chat/chat_thread_page.dart';
import '../screens/farmer/farmer_page_common.dart';
import '../services/api_service.dart';

/// Server persona string → display label (trilingual).
String connectionPersonaLabel(String lang, String persona) {
  final p = persona.toLowerCase();
  return switch (p) {
    'farmer' => trLang(lang, 'Farmer', 'किसान', 'शेतकरी'),
    'farmlandlord' || 'landlord' => trLang(lang, 'Landlord', 'मालिक', 'मालक'),
    'transporter' || 'transport' => trLang(lang, 'Transporter', 'ट्रांसपोर्टर', 'ट्रान्सपोर्टर'),
    'equipmentowner' || 'equipmentrental' =>
      trLang(lang, 'Equipment Owner', 'उपकरण मालिक', 'उपकरण मालक'),
    'milkseller' || 'dairymanager' || 'milkvendor' =>
      trLang(lang, 'Milk Vendor', 'दूध विक्रेता', 'दूध विक्रेता'),
    'agrmarketseller' => trLang(lang, 'Agri-Market Seller', 'कृषि बाजार विक्रेता', 'कृषी बाजार विक्रेता'),
    'broker' || 'seller' || 'vyapari' || 'agrivyapari' =>
      trLang(lang, 'Vyapari', 'व्यापारी', 'व्यापारी'),
    'womenhub' || 'womenshg' => trLang(lang, 'Women SHG', 'महिला SHG', 'महिला बचत गट'),
    'teacher' || 'instructor' || 'academy' =>
      trLang(lang, 'Instructor', 'प्रशिक्षक', 'प्रशिक्षक'),
    'driver' => trLang(lang, 'Driver', 'ड्राइवर', 'चालक'),
    _ => persona.isEmpty ? trLang(lang, 'Member', 'सदस्य', 'सदस्य') : persona,
  };
}

Color connectionPersonaColor(String persona) {
  final p = persona.toLowerCase();
  return switch (p) {
    'farmer' => const Color(0xFF15803D),
    'farmlandlord' || 'landlord' => const Color(0xFF0F766E),
    'transporter' || 'transport' => const Color(0xFF0284C7),
    'equipmentowner' || 'equipmentrental' => const Color(0xFF7C3AED),
    'milkseller' || 'dairymanager' || 'milkvendor' => const Color(0xFF0369A1),
    'agrmarketseller' => const Color(0xFFC2410C),
    'broker' || 'seller' || 'vyapari' || 'agrivyapari' => const Color(0xFFB45309),
    'womenhub' || 'womenshg' => const Color(0xFFBE185D),
    'teacher' || 'instructor' || 'academy' => const Color(0xFF4F46E5),
    _ => const Color(0xFF64748B),
  };
}

class AllConnectionsList extends StatefulWidget {
  final String lang;
  final Color accent;

  /// Server profile type this surface is acting as ('farmer', 'seller', …) —
  /// scopes `GET /v1/chat/rooms` to this persona's windows (backend
  /// c0fce6d persona-scoping). Empty = unfiltered (pre-deploy servers
  /// ignore the param anyway; legacy mixed rooms stay listed).
  final String persona;

  /// Optional extra domain rows merged under the chat rooms (e.g. leads
  /// that never produced a chat). Pass already-built widgets.
  final List<Widget> extraConnections;

  const AllConnectionsList({
    super.key,
    required this.lang,
    required this.accent,
    this.persona = '',
    this.extraConnections = const [],
  });

  @override
  State<AllConnectionsList> createState() => _AllConnectionsListState();
}

class _AllConnectionsListState extends State<AllConnectionsList> {
  bool _loading = true;
  List<Map<String, dynamic>> _rooms = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rooms = await ApiService.getChatRooms(persona: widget.persona);
    if (!mounted) return;
    rooms.sort((a, b) =>
        strOf(b, ['lastMessageAt']).compareTo(strOf(a, ['lastMessageAt'])));
    setState(() {
      _rooms = rooms;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator(color: widget.accent)),
      );
    }
    final total = _rooms.length + widget.extraConnections.length;
    if (total == 0) {
      return farmerEmptyState(
        Icons.hub_outlined,
        trLang(widget.lang, 'No connections yet.', 'अभी कोई संपर्क नहीं।', 'अजून संपर्क नाहीत.'),
        trLang(
          widget.lang,
          'Chat with a buyer, seller, transporter, landlord or instructor — everyone you connect with appears here.',
          'खरीदार, विक्रेता, ट्रांसपोर्टर, मालिक या प्रशिक्षक से चैट करें — जिनसे भी संपर्क होगा वे यहाँ दिखेंगे।',
          'खरेदीदार, विक्रेता, ट्रान्सपोर्टर, मालक किंवा प्रशिक्षकाशी चॅट करा — ज्यांच्याशी संपर्क होईल ते येथे दिसतील.',
        ),
        widget.accent,
      );
    }
    return Column(
      children: [
        for (final room in _rooms) _roomCard(room),
        ...widget.extraConnections,
      ],
    );
  }

  Widget _roomCard(Map<String, dynamic> room) {
    final roomId = strOf(room, ['id', 'roomId']);
    final name = strOf(room, ['counterpartyName'], '—');
    final persona = strOf(room, ['counterpartyPersona'], '');
    final lastText = strOf(room, ['lastMessageText']);
    final contextLine = lastText.isNotEmpty
        ? lastText
        : strOf(room, ['crop'], trLang(widget.lang, 'Chat', 'चैट', 'चॅट'));
    final unread = (room['unreadCount'] as num?)?.toInt() ?? 0;
    final kind = strOf(room, ['kind'], 'direct');
    final kindLabel = switch (kind) {
      'transport' => trLang(widget.lang, 'Transport', 'ट्रांसपोर्ट', 'ट्रान्सपोर्ट'),
      'offer' => trLang(widget.lang, 'Trade', 'व्यापार', 'व्यापार'),
      'purchase' => trLang(widget.lang, 'Deal', 'सौदा', 'करार'),
      'batch' => trLang(widget.lang, 'Course', 'पाठ्यक्रम', 'अभ्यासक्रम'),
      _ => trLang(widget.lang, 'Direct', 'सीधा', 'थेट'),
    };

    return farmerCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: roomId.isEmpty
            ? null
            : () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ChatThreadPage(
                      roomId: roomId, title: name, lang: widget.lang, accent: widget.accent),
                )),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: connectionPersonaColor(persona).withValues(alpha: 0.12),
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: connectionPersonaColor(persona)),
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
                      if (unread > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: widget.accent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('$unread',
                              style: GoogleFonts.inter(
                                  fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    contextLine,
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                farmerStatusChip(connectionPersonaLabel(widget.lang, persona),
                    connectionPersonaColor(persona)),
                const SizedBox(height: 3),
                Text(
                  kindLabel,
                  style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
