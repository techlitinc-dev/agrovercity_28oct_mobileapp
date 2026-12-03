// ==========================================================================
// FARMER PAGE (docs/02) — dedicated page (converted from modal sheet)
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import 'farmer_page_common.dart';
import 'my_produce_page.dart';


class VyapariRequirementsPage extends StatefulWidget {
  final String lang;
  const VyapariRequirementsPage({super.key, this.lang = 'en'});

  @override
  State<VyapariRequirementsPage> createState() => _VyapariRequirementsPageState();
}

class _VyapariRequirementsPageState extends State<VyapariRequirementsPage> {
  static const Color _accent = Color(0xFF0F766E);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _demands = [];
  List<Map<String, dynamic>> _matches = [];
  List<Map<String, dynamic>> _deals = [];
  List<Map<String, dynamic>> _applications = [];
  bool _usingSample = false;
  bool _industrialOnly = false;

  static final List<Map<String, dynamic>> _sampleDemands = [
    {
      'id': 'demo_d1',
      'commodity': 'Nashik Red Onion',
      'quantityQuintals': 120,
      'targetRate': 2650,
      'location': 'Nashik APMC, Maharashtra',
      'supplyType': 'Farm Gate Pickup',
      'buyer': {'name': 'Shree Ganesh Trading Co.', 'verified': true},
      'neededBy': 'Within 5 days',
    },
    {
      'id': 'demo_d2',
      'commodity': 'Kharif Paddy (Basmati)',
      'quantityQuintals': 200,
      'targetRate': 3100,
      'location': 'Malegaon, Nashik',
      'supplyType': 'Mandi Delivery',
      'buyer': {'name': 'Agro Foods FPO', 'verified': true},
      'neededBy': 'This week',
    },
    {
      'id': 'demo_d3',
      'commodity': 'Tomato (Desi)',
      'quantityQuintals': 60,
      'targetRate': 1800,
      'location': 'Pune Market Yard',
      'supplyType': 'Cold Chain Preferred',
      'buyer': {'name': 'FreshBasket Retail', 'verified': false},
      'neededBy': '2 days',
    },
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final demands = ApiService.getBuyerDemands();
    final matches = ApiService.getMatchedDemands();
    final deals = ApiService.getFarmerDeals();
    final leads = ApiService.getMyLeads();
    final results = await Future.wait([demands, matches, deals]);
    final leadsResult = await leads;
    if (!mounted) return;
    final demandList = results[0];
    setState(() {
      _usingSample = demandList.isEmpty;
      _demands = demandList.isEmpty ? _sampleDemands : demandList;
      _matches = results[1];
      _deals = results[2];
      _applications = leadsResult['sent'] ?? [];
      _loading = false;
    });
  }

  /// Apply-to-demand sheet — web parity (`/farmer/demands` Apply → POST /v1/leads).
  void _showApplySheet(Map<String, dynamic> demand) {
    final id = strOf(demand, ['id', '_id']);
    final isDemo = id.startsWith('demo_');
    final commodity = strOf(demand, ['commodity', 'crop', 'title'], 'Produce');
    final priceCtrl = TextEditingController(text: '${demand['targetRate'] ?? ''}');
    final qtyCtrl = TextEditingController(text: '${demand['quantityQuintals'] ?? demand['quantity'] ?? ''}');
    final locationCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    final mpinCtrl = TextEditingController();
    var recurring = false;
    var sending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${trLang(widget.lang, 'Apply to Supply', 'आपूर्ति हेतु आवेदन', 'पुरवठ्यासाठी अर्ज')} — $commodity',
                  style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 4),
                Text(
                  trLang(
                    widget.lang,
                    'The buyer sees your offer and can open a direct deal.',
                    'खरीदार आपका ऑफर देखेगा और सीधा सौदा खोल सकता है।',
                    'खरेदीदार तुमची ऑफर पाहेल व थेट दिल उघडू शकतो.',
                  ),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Your Rate ₹/Qtl', 'आपका भाव ₹/क्विंटल', 'तुमचा भाव ₹/क्विंटल')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Quantity (Qtl)', 'मात्रा (क्विंटल)', 'प्रमाण (क्विंटल)')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Supply Location', 'आपूर्ति स्थान', 'पुरवठा ठिकाण')),
                ),
                const SizedBox(height: 10),
                // Supply basis toggle — web: "One-time only" / "I can supply regularly"
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setSheet(() => recurring = false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !recurring ? _accent : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: !recurring ? _accent : const Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            trLang(widget.lang, 'One-time only', 'एकमुश्त', 'एकदाच'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: !recurring ? Colors.white : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setSheet(() => recurring = true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: recurring ? _accent : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: recurring ? _accent : const Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            trLang(widget.lang, 'I can supply regularly', 'नियमित आपूर्ति', 'नियमित पुरवठा'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: recurring ? Colors.white : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: msgCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Message to Buyer (optional)', 'खरीदार को संदेश (वैकल्पिक)', 'खरेदीदाराला संदेश (ऐच्छिक)')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: mpinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 4,
                  decoration: farmerInputDeco(trLang(widget.lang, 'MPIN (deal security)', 'एमपिन (सौदा सुरक्षा)', 'एमपिन (दिल सुरक्षा)')),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: sending
                      ? null
                      : () async {
                          setSheet(() => sending = true);
                          if (isDemo) {
                            Navigator.pop(ctx);
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Application sent to buyer!', 'आवेदन खरीदार को भेजा गया!', 'अर्ज खरेदीदाराकडे पाठवला!'),
                              _accent,
                            );
                            return;
                          }
                          try {
                            await ApiService.applyToDemand(
                              demandId: id,
                              pricePerUnit: double.tryParse(priceCtrl.text),
                              quantity: double.tryParse(qtyCtrl.text),
                              message: msgCtrl.text.trim(),
                              supplyBasis: recurring ? 'recurring' : 'one_time',
                              supplyLocation: locationCtrl.text.trim(),
                              canRecur: recurring,
                              mpin: mpinCtrl.text.trim().isEmpty ? null : mpinCtrl.text.trim(),
                            );
                          } on ApiException catch (e) {
                            setSheet(() => sending = false);
                            if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                            return;
                          }
                          await _load();
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Application sent! Track it in My Applications.', 'आवेदन भेजा गया! मेरे आवेदन में देखें।', 'अर्ज पाठवला! माझे अर्ज येथे पहा.'),
                              _accent,
                            );
                          }
                        },
                  icon: sending
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Send Application', 'आवेदन भेजें', 'अर्ज पाठवा')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    textStyle: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDealChat(Map<String, dynamic> deal) {
    final dealId = strOf(deal, ['id', '_id']);
    final title = strOf(deal, ['commodity', 'crop'], trLang(widget.lang, 'Deal Chat', 'सौदा चैट', 'दिल कृषी चॅट'));
    final msgCtrl = TextEditingController();
    var messages = <Map<String, dynamic>>[];
    var sending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> refresh() async {
            final m = await ApiService.getDealMessages(dealId);
            setSheet(() => messages = m);
          }

          if (messages.isEmpty && !sending) {
            sending = true;
            refresh().then((_) => sending = false);
          }

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.75,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.chat_bubble_rounded, color: _accent, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                        ),
                      ),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, size: 20)),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: messages.isEmpty
                      ? Center(
                          child: Text(
                            trLang(widget.lang, 'No messages yet — say namaste!', 'अभी कोई संदेश नहीं — नमस्ते कहें!', 'अजून संदेश नाहीत — नमस्कार करा!'),
                            style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF94A3B8)),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: messages.length,
                          itemBuilder: (ctx, i) {
                            final msg = messages[i];
                            final mine = strOf(msg, ['senderRole'], 'farmer') == 'farmer';
                            return Align(
                              alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                constraints: BoxConstraints(maxWidth: MediaQuery.of(ctx).size.width * 0.7),
                                decoration: BoxDecoration(
                                  color: mine ? _accent : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  strOf(msg, ['text', 'message']),
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: mine ? Colors.white : const Color(0xFF1E293B),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: 12,
                      right: 12,
                      bottom: MediaQuery.of(ctx).viewInsets.bottom + 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: msgCtrl,
                            decoration: farmerInputDeco(trLang(widget.lang, 'Type a message...', 'संदेश लिखें...', 'संदेश लिहा...')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          style: IconButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                          onPressed: () async {
                            final text = msgCtrl.text.trim();
                            if (text.isEmpty) return;
                            msgCtrl.clear();
                            final user = await StorageService.getUser();
                            await ApiService.sendDealMessage(dealId, text, senderName: user?.name ?? 'Farmer');
                            await refresh();
                          },
                          icon: const Icon(Icons.send_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Vyapari Requirements (व्यापारी ज़रूरतें)', 'व्यापारी की मांगें', 'व्यापारी गरजा'),
      subtitle: trLang(
        widget.lang,
        'Live buyer demands board — respond and close deals directly',
        'खरीदारों की लाइव मांगें — सीधे जवाब दें और सौदा करें',
        'खरेदीदारांच्या लाइव गरजा — थेट उत्तर द्या व दिल करा',
      ),
      icon: Icons.request_quote_rounded,
      iconColor: _accent,
      scrollable: false,
      child: Column(
        children: [
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Demands', 'मांगें', 'गरजा'),
              trLang(widget.lang, 'Matches', 'मैच', 'जुळणी'),
              trLang(widget.lang, 'Applications', 'आवेदन', 'अर्ज'),
              trLang(widget.lang, 'My Deals', 'मेरे सौदे', 'माझे दिल'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : _tab == 0
                    ? _buildDemands(_demands, showSample: _usingSample)
                    : _tab == 1
                        ? _buildDemands(_matches, showSample: false, isMatches: true)
                        : _tab == 2
                            ? _buildApplications()
                            : _buildDeals(),
          ),
        ],
      ),
    );
  }

  Widget _buildDemands(List<Map<String, dynamic>> items, {required bool showSample, bool isMatches = false}) {
    final visible = (!_industrialOnly || isMatches)
        ? items
        : items.where((d) => (d['audience'] ?? '').toString().toLowerCase().contains('industrial')).toList();
    if (visible.isEmpty) {
      return Column(
        children: [
          if (!isMatches) _audienceFilter(),
          Expanded(
            child: farmerEmptyState(
              Icons.campaign_rounded,
              _industrialOnly
                  ? trLang(widget.lang, 'No industrial demands', 'कोई औद्योगिक मांग नहीं', 'औद्योगिक गरजा नाहीत')
                  : trLang(widget.lang, 'No open demands', 'कोई खुली मांग नहीं', 'सध्या गरजा नाहीत'),
              isMatches
                  ? trLang(
                      widget.lang,
                      'Demands matching your crops will appear here.',
                      'आपकी फसलों से मिलती मांगें यहां दिखेंगी।',
                      'तुमच्या पिकांशी जुळणाऱ्या गरजा येथे दिसतील.',
                    )
                  : trLang(widget.lang, 'New buyer posts will appear here live.', 'खरीदारों की नई मांगें यहां लाइव दिखेंगी।', 'खरेदीदारांच्या नव्या गरजा येथे लाइव्ह दिसतील.'),
              _accent,
            ),
          ),
        ],
      );
    }
    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (!isMatches) _audienceFilter(),
          if (showSample) farmerSampleBanner(widget.lang),
          ...visible.map((d) {
            final buyer = d['buyer'] is Map ? Map<String, dynamic>.from(d['buyer'] as Map) : <String, dynamic>{};
            final verified = buyer['verified'] == true || d['buyerVerified'] == true;
            final qty = d['quantityQuintals'] ?? d['quantity'];
            final rate = d['targetRate'] ?? d['rate'];
            return farmerCard(
              borderColor: const Color(0xFF99F6E4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDFA),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(Icons.shopping_basket_rounded, color: _accent, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strOf(d, ['commodity', 'crop', 'title'], 'Produce'),
                              style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                            ),
                            Text(
                              strOf(buyer, ['name'], strOf(d, ['buyerName'], trLang(widget.lang, 'Verified Buyer', 'सत्यापित खरीदार', 'सत्यापित खरेदीदार'))),
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      if (verified) farmerStatusChip(trLang(widget.lang, 'Verified', 'सत्यापित', 'सत्यापित'), const Color(0xFF15803D)),
                    ],
                  ),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              trLang(widget.lang, 'Quantity', 'मात्रा', 'प्रमाण'),
                              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                            ),
                            Text(
                              '$qty Quintals',
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              trLang(widget.lang, 'Target Rate', 'लक्ष्य भाव', 'लक्ष्य भाव'),
                              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                            ),
                            Text(
                              '₹$rate / Qtl',
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: _accent),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 13, color: Color(0xFF64748B)),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          '${strOf(d, ['location', 'district'], 'Maharashtra')} • ${strOf(d, ['neededBy', 'supplyDate'], trLang(widget.lang, 'Open', 'खुला', 'खुले'))}',
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: ElevatedButton.icon(
                          onPressed: () => _showApplySheet(d),
                          icon: const Icon(Icons.send_rounded, size: 15),
                          label: Text(trLang(widget.lang, 'Apply to Supply', 'आपूर्ति हेतु आवेदन', 'पुरवठ्यासाठी अर्ज')),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => MyProducePage(lang: widget.lang)),
                            );
                          },
                          icon: const Icon(Icons.sell_rounded, size: 14),
                          label: Text(trLang(widget.lang, 'List Lot', 'लॉट बनाएं', 'लॉट नोंदवा')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _accent,
                            side: const BorderSide(color: _accent),
                            textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  /// Audience filter — web parity (industrial applications tab on /farmer/demands)
  Widget _audienceFilter() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          _audienceChip(
            trLang(widget.lang, 'All buyers', 'सभी खरीदार', 'सर्व खरेदीदार'),
            !_industrialOnly,
            () => setState(() => _industrialOnly = false),
          ),
          const SizedBox(width: 8),
          _audienceChip(
            trLang(widget.lang, 'Industrial', 'औद्योगिक', 'औद्योगिक'),
            _industrialOnly,
            () => setState(() => _industrialOnly = true),
          ),
        ],
      ),
    );
  }

  Widget _audienceChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _accent : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: active ? _accent : const Color(0xFFCBD5E1)),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: active ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  /// My Applications — leads the farmer sent (GET /v1/leads/mine `sent`).
  Widget _buildApplications() {
    if (_applications.isEmpty) {
      return farmerEmptyState(
        Icons.assignment_turned_in_rounded,
        trLang(widget.lang, 'No applications yet', 'अभी कोई आवेदन नहीं', 'अजून अर्ज नाहीत'),
        trLang(
          widget.lang,
          'Apply to a buyer demand — your applications appear here.',
          'खरीदार की मांग पर आवेदन करें — आपके आवेदन यहां दिखेंगे।',
          'खरेदीदाराच्या गरजेवर अर्ज करा — तुमचे अर्ज येथे दिसतील.',
        ),
        _accent,
      );
    }
    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: _applications.map((a) {
          final status = strOf(a, ['status'], 'sent');
          final industrial = (a['audience'] ?? '').toString().toLowerCase().contains('industrial');
          return farmerCard(
            borderColor: const Color(0xFF99F6E4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strOf(a, ['commodity', 'crop', 'demandTitle', 'title'], trLang(widget.lang, 'Demand Application', 'मांग आवेदन', 'गरज अर्ज')),
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                      ),
                    ),
                    if (industrial) ...[
                      farmerStatusChip(trLang(widget.lang, 'Industrial', 'औद्योगिक', 'औद्योगिक'), const Color(0xFF6D28D9)),
                      const SizedBox(width: 6),
                    ],
                    farmerStatusChip(
                      status.toUpperCase(),
                      status.toLowerCase().contains('accept') || status.toLowerCase().contains('deal')
                          ? const Color(0xFF15803D)
                          : status.toLowerCase().contains('reject') || status.toLowerCase().contains('declin')
                              ? const Color(0xFFB91C1C)
                              : const Color(0xFFB45309),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    if (a['quantity'] != null) '${a['quantity']} Qtl',
                    if (a['pricePerUnit'] != null) '₹${a['pricePerUnit']}/Qtl',
                    if (strOf(a, ['supplyBasis']).isNotEmpty)
                      strOf(a, ['supplyBasis']) == 'recurring'
                          ? trLang(widget.lang, 'Recurring supply', 'नियमित आपूर्ति', 'नियमित पुरवठा')
                          : trLang(widget.lang, 'One-time', 'एकमुश्त', 'एकदाच'),
                    if (strOf(a, ['supplyLocation']).isNotEmpty) strOf(a, ['supplyLocation']),
                  ].join(' • '),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                if (strOf(a, ['message']).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      strOf(a, ['message']),
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569), fontStyle: FontStyle.italic),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDeals() {
    if (_deals.isEmpty) {
      return farmerEmptyState(
        Icons.handshake_rounded,
        trLang(widget.lang, 'No deals yet', 'अभी कोई सौदा नहीं', 'अजून दिल नाही'),
        trLang(
          widget.lang,
          'When a vyapari responds to your lot, the deal appears here.',
          'जब व्यापारी आपके लॉट पर जवाब देगा, सौदा यहां दिखेगा।',
          'व्यापारी तुमच्या लॉटवर उत्तर दिल्यावर दिल येथे दिसेल.',
        ),
        _accent,
      );
    }
    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: _deals.map((deal) {
          final id = strOf(deal, ['id', '_id']);
          final status = strOf(deal, ['status'], 'open');
          final pending = status.toLowerCase().contains('pending') || status.toLowerCase() == 'open';
          return farmerCard(
            borderColor: const Color(0xFF99F6E4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strOf(deal, ['commodity', 'crop', 'title'], trLang(widget.lang, 'Trade Deal', 'व्यापार सौदा', 'व्यापार दिल')),
                        style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                      ),
                    ),
                    farmerStatusChip(status.toUpperCase(), pending ? const Color(0xFFB45309) : const Color(0xFF15803D)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${strOf(deal, ['counterpartyName', 'vyapariName', 'buyerName'], trLang(widget.lang, 'Vyapari', 'व्यापारी', 'व्यापारी'))} • '
                  '${deal['quantityQuintals'] ?? deal['quantity'] ?? '—'} Qtl @ ₹${deal['rate'] ?? deal['price'] ?? '—'}',
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (pending) ...[
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            final ok = await ApiService.acceptFarmerDeal(id);
                            if (mounted) {
                              farmerToast(
                                context,
                                ok
                                    ? trLang(widget.lang, 'Deal accepted!', 'सौदा स्वीकार हुआ!', 'दिल स्वीकारले!')
                                    : trLang(widget.lang, 'Could not accept right now', 'अभी स्वीकार नहीं हो सका', 'आत्ता स्वीकार करू शकलो नाही'),
                                ok ? const Color(0xFF15803D) : Colors.red.shade700,
                              );
                              if (ok) _load();
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF15803D),
                            foregroundColor: Colors.white,
                            textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          ),
                          child: Text(trLang(widget.lang, 'Accept', 'स्वीकारें', 'स्वीकारा')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final ok = await ApiService.respondFarmerDeal(id, 'reject');
                            if (mounted) {
                              farmerToast(
                                context,
                                ok
                                    ? trLang(widget.lang, 'Deal declined', 'सौदा अस्वीकार हुआ', 'दिल नाकारले')
                                    : trLang(widget.lang, 'Could not respond right now', 'अभी जवाब नहीं दे सके', 'आत्ता उत्तर देऊ शकलो नाही'),
                                ok ? const Color(0xFFB91C1C) : Colors.red.shade700,
                              );
                              if (ok) _load();
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFB91C1C),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          ),
                          child: Text(trLang(widget.lang, 'Decline', 'अस्वीकार', 'नाकारा')),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showDealChat(deal),
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
                        label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _accent,
                          side: const BorderSide(color: _accent),
                          textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
