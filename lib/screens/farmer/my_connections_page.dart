// ==========================================================================
// FARMER PAGE (docs/02) — dedicated page (converted from modal sheet)
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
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
  List<Map<String, dynamic>> _deals = [];
  List<Map<String, dynamic>> _follows = [];
  List<Map<String, dynamic>> _sent = [];
  List<Map<String, dynamic>> _received = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final deals = ApiService.getFarmerDeals();
    final follows = ApiService.getMyFollows();
    final leads = ApiService.getMyLeads();
    final results = await Future.wait([deals, follows]);
    final leadsResult = await leads;
    if (!mounted) return;
    setState(() {
      _deals = results[0];
      _follows = results[1];
      _sent = leadsResult['sent'] ?? [];
      _received = leadsResult['received'] ?? [];
      _loading = false;
    });
  }

  Widget _leadCard(Map<String, dynamic> lead, {required bool sent}) {
    final name = strOf(
      lead,
      sent ? ['buyerName', 'counterpartyName', 'toName'] : ['farmerName', 'fromName', 'counterpartyName'],
      trLang(widget.lang, 'Connection', 'संपर्क', 'संपर्क'),
    );
    final status = strOf(lead, ['status'], 'sent');
    return farmerCard(
      borderColor: const Color(0xFFBFDBFE),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFDBEAFE),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : 'C',
              style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: _accent),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
                Text(
                  [
                    strOf(lead, ['commodity', 'crop', 'demandTitle', 'lotTitle']),
                    if (lead['quantity'] != null) '${lead['quantity']} Qtl',
                    if (lead['pricePerUnit'] != null) '₹${lead['pricePerUnit']}/Qtl',
                  ].where((e) => e.isNotEmpty).join(' • '),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          farmerStatusChip(
            status.toUpperCase(),
            status.toLowerCase().contains('accept') || status.toLowerCase().contains('unlock')
                ? const Color(0xFF15803D)
                : const Color(0xFFB45309),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'My Connections (मेरे संपर्क)', 'मेरे व्यापारिक संपर्क', 'माझे व्यावसायिक संपर्क'),
      subtitle: trLang(
        widget.lang,
        'Vyaparis, landlords & transporters you trade with',
        'व्यापारी, मालिक और ट्रांसपोर्टर जिनसे आप जुड़े हैं',
        'व्यापारी, मालक व ट्रान्सपोर्टर ज्यांच्याशी तुम्ही जोडलेला आहात',
      ),
      icon: Icons.people_alt_rounded,
      iconColor: _accent,
      child: _loading
          ? const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator(color: _accent)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Deal partners section
                Row(
                  children: [
                    const Icon(Icons.handshake_rounded, size: 16, color: _accent),
                    const SizedBox(width: 6),
                    Text(
                      trLang(widget.lang, 'Trade Partners (from deals)', 'व्यापार भागीदार (सौदों से)', 'व्यापार भागीदार (दिलांमधून)'),
                      style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_deals.isEmpty)
                  farmerCard(
                    child: Text(
                      trLang(
                        widget.lang,
                        'Deal partners appear here once you trade with a vyapari.',
                        'व्यापारी के साथ सौदा करने पर भागीदार यहां दिखेंगे।',
                        'व्यापारीसोबत दिल झाल्यावर भागीदार येथे दिसतील.',
                      ),
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                    ),
                  )
                else
                  ..._deals.map((deal) {
                    final name = strOf(deal, ['counterpartyName', 'vyapariName', 'buyerName'], trLang(widget.lang, 'Vyapari', 'व्यापारी', 'व्यापारी'));
                    final dealId = strOf(deal, ['id', '_id']);
                    return farmerCard(
                      borderColor: const Color(0xFFBFDBFE),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: const Color(0xFFDBEAFE),
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : 'V',
                              style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: _accent),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                                ),
                                Text(
                                  '${strOf(deal, ['commodity', 'crop'], trLang(widget.lang, 'Trade', 'व्यापार', 'व्यापार'))} • ${strOf(deal, ['status'], 'open')}',
                                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await ApiService.openDealChatRoom(dealId);
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(trLang(widget.lang, 'Chat room opened', 'चैट रूम खुल गया', 'चॅट रूम उघडला')),
                                  backgroundColor: _accent,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                            icon: const Icon(Icons.chat_bubble_rounded, color: _accent, size: 20),
                          ),
                        ],
                      ),
                    );
                  }),

                const SizedBox(height: 16),

                // Leads — web parity (MyConnectionsView sent/received, GET /v1/leads/mine)
                Row(
                  children: [
                    const Icon(Icons.swap_vert_rounded, size: 16, color: Color(0xFF0F766E)),
                    const SizedBox(width: 6),
                    Text(
                      trLang(widget.lang, 'Sent Applications', 'भेजे गए आवेदन', 'पाठवलेले अर्ज'),
                      style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_sent.isEmpty)
                  farmerCard(
                    child: Text(
                      trLang(
                        widget.lang,
                        'Demands you apply to appear here as sent connections.',
                        'जिन मांगों पर आवेदन किया वे यहां दिखेंगी।',
                        'तुम्ही अर्ज केलेल्या गरजा येथे दिसतील.',
                      ),
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                    ),
                  )
                else
                  ..._sent.map((lead) => _leadCard(lead, sent: true)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.inbox_rounded, size: 16, color: Color(0xFFB45309)),
                    const SizedBox(width: 6),
                    Text(
                      trLang(widget.lang, 'Received Enquiries', 'प्राप्त पूछताछ', 'आलेल्या चौकशा'),
                      style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_received.isEmpty)
                  farmerCard(
                    child: Text(
                      trLang(
                        widget.lang,
                        'Buyers who enquire about your lots appear here.',
                        'आपके लॉट पर पूछताछ करने वाले खरीदार यहां दिखेंगे।',
                        'तुमच्या लॉटबद्दल चौकशी करणारे खरेदीदार येथे दिसतील.',
                      ),
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                    ),
                  )
                else
                  ..._received.map((lead) => _leadCard(lead, sent: false)),

                const SizedBox(height: 16),

                // Following section
                Row(
                  children: [
                    const Icon(Icons.favorite_rounded, size: 16, color: Color(0xFFBE123C)),
                    const SizedBox(width: 6),
                    Text(
                      trLang(widget.lang, 'Following', 'फॉलो किए हुए', 'फॉलो केलेले'),
                      style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_follows.isEmpty)
                  farmerCard(
                    child: Text(
                      trLang(
                        widget.lang,
                        'Profiles you follow — mandis, FPOs, equipment owners — appear here.',
                        'आपके फॉलो किए प्रोफाइल — मंडी, एफपीओ, यंत्र मालिक — यहां दिखेंगे।',
                        'तुम्ही फॉलो केलेली प्रोफाइल — मंडी, एफपीओ, यंत्र मालक — येथे दिसतील.',
                      ),
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                    ),
                  )
                else
                  ..._follows.map((f) {
                    final user = f['user'] is Map ? Map<String, dynamic>.from(f['user'] as Map) : f;
                    final name = strOf(user, ['name', 'fullName'], strOf(f, ['name'], trLang(widget.lang, 'Profile', 'प्रोफाइल', 'प्रोफाइल')));
                    final role = strOf(user, ['persona', 'profileType', 'role'], strOf(f, ['persona'], ''));
                    return farmerCard(
                      borderColor: const Color(0xFFBFDBFE),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: const Color(0xFFDBEAFE),
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : 'P',
                              style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: _accent),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                                ),
                                if (role.isNotEmpty)
                                  Text(
                                    role,
                                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                                  ),
                              ],
                            ),
                          ),
                          farmerStatusChip(trLang(widget.lang, 'Following', 'फॉलो', 'फॉलो'), _accent),
                        ],
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
