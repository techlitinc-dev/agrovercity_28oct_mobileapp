// ==========================================================================
// FARMER PAGE (docs/02) — dedicated page (converted from modal sheet)
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';
// (MyProducePage import removed 2026-12-25 with the "List Lot" cross-link —
// lot creation lives in My Produce only.)


class VyapariRequirementsPage extends StatefulWidget {
  final String lang;
  const VyapariRequirementsPage({super.key, this.lang = 'en'});

  @override
  State<VyapariRequirementsPage> createState() => _VyapariRequirementsPageState();
}

class _VyapariRequirementsPageState extends State<VyapariRequirementsPage> {
  static const Color _accent = Color(0xFF0F766E);

  int _tab = 0; // web order: 0 Matches your crops · 1 All requirements · 2 My Applications
  bool _loading = true;
  List<Map<String, dynamic>> _demands = [];
  List<Map<String, dynamic>> _matches = [];
  List<Map<String, dynamic>> _applications = [];
  // 2026-12-25: applications load independently with their own error state —
  // a failed read used to vanish into "No applications here yet", exactly
  // like the offers dead end.
  bool _applicationsLoading = true;
  String _applicationsError = '';

  // Filter toolbar (web BuyerDemandsView parity -> /v1/demands/browse params)
  final TextEditingController _cropCtrl = TextEditingController();
  final TextEditingController _districtCtrl = TextEditingController();
  String _supplyType = 'all'; // all | oneTime | recurring
  final TextEditingController _minQtyCtrl = TextEditingController();
  final TextEditingController _maxQtyCtrl = TextEditingController();
  DateTime? _supplyDate;

  // My Applications status filter (web MyIndustrialApplicationsView parity)
  String _appFilter = 'all';

  /// Demands the farmer dismissed from the board this session ("remove from
  /// list") — client-side hide only; the demand itself stays open server-side.
  final Set<String> _hiddenDemandIds = <String>{};

  /// demandIds the farmer already applied to (from My Applications) — those
  /// cards show an Applied state instead of a second Apply button.
  Set<String> get _appliedDemandIds => {
        for (final a in _applications)
          strOf(a, ['demandId', 'targetId']).trim(),
      }.where((id) => id.isNotEmpty).toSet();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cropCtrl.dispose();
    _districtCtrl.dispose();
    _minQtyCtrl.dispose();
    _maxQtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _loadApplications();
    final results = await Future.wait([
      ApiService.getBuyerDemands(
        crop: _cropCtrl.text.trim(),
        district: _districtCtrl.text.trim(),
        supplyType: _supplyType,
        quantityMin: num.tryParse(_minQtyCtrl.text.trim()),
        quantityMax: num.tryParse(_maxQtyCtrl.text.trim()),
        supplyDate: _supplyDate?.toIso8601String().substring(0, 10),
      ),
      ApiService.getMatchedDemands(),
    ]);
    if (!mounted) return;
    final demandList = results[0];
    setState(() {
      // No sample board (2026-12-17) — an empty board renders the honest
      // empty state instead of fabricated demo demands.
      _demands = demandList;
      _matches = results[1];
      _loading = false;
    });
  }

  /// Independent load so a applications-read failure never blocks the board
  /// and always renders its own inline error + Retry (getDemandApplications
  /// throws since 2026-12-25).
  Future<void> _loadApplications() async {
    setState(() {
      _applicationsLoading = true;
      _applicationsError = '';
    });
    try {
      final rows = await ApiService.getDemandApplications();
      if (!mounted) return;
      setState(() {
        _applications = rows;
        _applicationsLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _applicationsLoading = false;
        _applicationsError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _applicationsLoading = false;
        _applicationsError = trLang(widget.lang, 'Could not load your applications — please try again.',
            'आपके आवेदन लोड नहीं हो सके — कृपया फिर प्रयास करें।', 'तुमचे अर्ज लोड झाले नाहीत — कृपया पुन्हा प्रयत्न करा.');
      });
    }
  }

  /// Apply-to-demand sheet — web BuyerDemandsView parity (POST /v1/leads).
  /// Server contract (live-verified 2026-12-15): `supplyBasis` must be one of
  /// farmGate | buyerCollection | deliveryToBuyer (422 otherwise) and
  /// `availableDate` (yyyy-mm-dd) is required. The recurring toggle is sent
  /// as `canRecur`, NOT as supplyBasis.
  void _showApplySheet(Map<String, dynamic> demand) {
    final id = strOf(demand, ['id', '_id']);
    final commodity = strOf(demand, ['commodity', 'crop', 'title'], 'Produce');
    final priceCtrl = TextEditingController(
        text: '${demand['targetRate'] ?? demand['targetPrice'] ?? ''}');
    final qtyCtrl = TextEditingController(
        text: '${demand['quantityQuintals'] ?? demand['quantity'] ?? ''}');
    final locationCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    final mpinCtrl = TextEditingController();
    var supplyBasis = 'farmGate';
    // Prefill from the demand's neededBy when it is a real date; otherwise
    // the farmer must pick one (the server rejects applications without it).
    final neededBy = strOf(demand, ['neededBy', 'supplyDate']);
    DateTime? availableDate = DateTime.tryParse(neededBy);
    if (availableDate != null &&
        (availableDate.isBefore(DateTime.now().subtract(const Duration(days: 1))) ||
            availableDate.isAfter(DateTime.now().add(const Duration(days: 366))))) {
      availableDate = null;
    }
    var recurring = false;
    var sending = false;
    String? sheetError;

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
                // Supply basis — server-enum dropdown (web "Supply basis").
                DropdownButtonFormField<String>(
                  initialValue: supplyBasis,
                  isDense: true,
                  isExpanded: true,
                  decoration: farmerInputDeco(
                      trLang(widget.lang, 'Supply basis', 'आपूर्ति आधार', 'पुरवठा आधार')),
                  items: [
                    DropdownMenuItem(
                        value: 'farmGate',
                        child: Text(trLang(widget.lang, 'Farm gate (buyer picks up from farm)', 'फार्म गेट (खरीदार खेत से ले जाए)', 'फार्म गेट (खरेदीदार शेतातून घेऊन जाईल)'),
                            style: GoogleFonts.inter(fontSize: 10.5))),
                    DropdownMenuItem(
                        value: 'buyerCollection',
                        child: Text(trLang(widget.lang, 'Buyer collects from me', 'खरीदार मुझसे ले जाए', 'खरेदीदार माझ्याकडून घेऊन जाईल'),
                            style: GoogleFonts.inter(fontSize: 10.5))),
                    DropdownMenuItem(
                        value: 'deliveryToBuyer',
                        child: Text(trLang(widget.lang, 'I deliver to buyer', 'मैं खरीदार तक पहुंचाऊंगा', 'मी खरेदीदाराकडे पोहोचवेन'),
                            style: GoogleFonts.inter(fontSize: 10.5))),
                  ],
                  onChanged: (v) => setSheet(() => supplyBasis = v ?? 'farmGate'),
                ),
                const SizedBox(height: 10),
                // Available / supply date — REQUIRED by POST /v1/leads.
                InkWell(
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: availableDate ?? now,
                      firstDate: now.subtract(const Duration(days: 1)),
                      lastDate: now.add(const Duration(days: 365)),
                    );
                    if (picked != null) setSheet(() => availableDate = picked);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: farmerInputDeco(
                        trLang(widget.lang, 'Supply date *', 'आपूर्ति तिथि *', 'पुरवठा तारीख *')),
                    child: Text(
                      availableDate == null
                          ? 'mm/dd/yyyy'
                          : '${availableDate!.month.toString().padLeft(2, '0')}/${availableDate!.day.toString().padLeft(2, '0')}/${availableDate!.year}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: availableDate == null ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Supply Location', 'आपूर्ति स्थान', 'पुरवठा ठिकाण')),
                ),
                const SizedBox(height: 10),
                // Recurring capability — sent as canRecur (web parity).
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
                if (sheetError != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 14, color: Color(0xFFDC2626)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(sheetError!,
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF991B1B))),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                ElevatedButton.icon(
                  onPressed: sending
                      ? null
                      : () async {
                          final rate = double.tryParse(priceCtrl.text.trim()) ?? 0;
                          final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
                          if (rate <= 0) {
                            setSheet(() => sheetError = trLang(
                                widget.lang,
                                'Enter your rate above zero (₹/quintal).',
                                'भाव शून्य से अधिक दर्ज करें (₹/क्विंटल)।',
                                'भाव शून्याहून जास्त नोंदवा (₹/क्विंटल).'));
                            return;
                          }
                          if (qty <= 0) {
                            setSheet(() => sheetError = trLang(
                                widget.lang,
                                'Enter your supply quantity above zero (quintals).',
                                'मात्रा शून्य से अधिक दर्ज करें (क्विंटल)।',
                                'प्रमाण शून्याहून जास्त नोंदवा (क्विंटल).'));
                            return;
                          }
                          if (availableDate == null) {
                            setSheet(() => sheetError = trLang(
                                widget.lang,
                                'Pick the date you can supply from — the buyer needs it.',
                                'आपूर्ति की तिथि चुनें — खरीदार को इसकी ज़रूरत है।',
                                'पुरवठ्याची तारीख निवडा — खरेदीदाराला ती गरजेची आहे.'));
                            return;
                          }
                          setSheet(() {
                            sending = true;
                            sheetError = null;
                          });
                          try {
                            await ApiService.applyToDemand(
                              demandId: id,
                              pricePerUnit: rate,
                              quantity: qty,
                              message: msgCtrl.text.trim(),
                              supplyBasis: supplyBasis,
                              availableDate: availableDate!.toIso8601String().substring(0, 10),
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

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Vyapari Requirements (व्यापारी मागण्या)', 'व्यापारी मांगें', 'व्यापारी मागण्या'),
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
          // 2026-12-24 (user request): the three tabs are LARGE equal blocks
          // (same recipe as the rent-land tab grid) so every label shows
          // FULLY — no more truncation inside the old segmented bar.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: _buildTabBlocks(),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : _tab == 0
                    ? _buildDemands(_matches, isMatches: true)
                    : _tab == 1
                        ? _buildDemands(_demands)
                        : _buildApplications(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBlocks() {
    final tabs = <String>[
      trLang(widget.lang, 'Matches your crops', 'आपकी फसलों से मैच', 'तुमच्या पिकांशी जुळणी'),
      trLang(widget.lang, 'All requirements', 'सभी ज़रूरतें', 'सर्व गरजा'),
      '${trLang(widget.lang, 'My Applications', 'मेरे आवेदन', 'माझे अर्ज')} (${_applications.length})',
    ];
    return Row(
      children: [
        for (var i = 0; i < tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              key: ValueKey('vyapariReqTab_$i'),
              onTap: () => setState(() => _tab = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 56,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: _tab == i ? _accent : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _tab == i ? _accent : const Color(0xFFE2E8F0)),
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
                  tabs[i],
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
    );
  }

  Widget _buildDemands(List<Map<String, dynamic>> items, {bool isMatches = false}) {
    final visible = items.where((d) => !_hiddenDemandIds.contains(strOf(d, ['id', '_id']))).toList();
    if (visible.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (!isMatches) _filterToolbar(),
          farmerEmptyState(
            Icons.campaign_rounded,
            isMatches
                ? trLang(
                    widget.lang,
                    'No open requirements match your crops yet.',
                    'अभी कोई खुली ज़रूरत आपकी फसलों से मेल नहीं खाती।',
                    'अजून कोणतीही गरज तुमच्या पिकांशी जुळत नाही.',
                  )
                : trLang(
                    widget.lang,
                    'No open requirements match these filters.',
                    'कोई खुली ज़रूरत इन फ़िल्टर से मेल नहीं खाती।',
                    'या फिल्टरशी जुळणारी गरज नाही.',
                  ),
            isMatches
                ? trLang(
                    widget.lang,
                    'Try the "All requirements" tab or add crops to your profile.',
                    '"सभी ज़रूरतें" टैब देखें या प्रोफ़ाइल में फसलें जोड़ें।',
                    '"सर्व गरजा" टॅब पहा किंवा प्रोफाइलमध्ये पिके जोडा.',
                  )
                : trLang(
                    widget.lang,
                    'Try widening the crop, area or quantity.',
                    'फसल, क्षेत्र या मात्रा बढ़ाकर देखें।',
                    'पीक, क्षेत्र किंवा प्रमाण वाढवून पहा.',
                  ),
            _accent,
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
          if (!isMatches) _filterToolbar(),
          ...visible.map((d) {
            final buyer = d['buyer'] is Map ? Map<String, dynamic>.from(d['buyer'] as Map) : <String, dynamic>{};
            final verified = buyer['verified'] == true || d['buyerVerified'] == true;
            final qty = d['quantityQuintals'] ?? d['quantity'];
            final rate = d['targetRate'] ?? d['targetPrice'] ?? d['rate'];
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
                              qty == null
                                  ? '—'
                                  : '${qty is num && qty % 1 == 0 ? qty.toInt() : qty} Quintals',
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
                              rate == null ? '—' : '₹$rate / Qtl',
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
                  // 2026-12-25 (user decision): the "List Lot" cross-link is
                  // removed from requirement cards — lot creation stays in
                  // My Produce only.
                  // 2026-12-26: an already-applied demand shows its Applied
                  // state (tap → My Applications) with a remove-from-list
                  // option, instead of a second Apply button whose duplicate
                  // apply the server would reject.
                  if (_appliedDemandIds.contains(strOf(d, ['id', '_id']))) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF15803D)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              trLang(widget.lang, 'Applied — track it in My Applications.', 'आवेदन भेजा गया — मेरे आवेदन में देखें।', 'अर्ज पाठवला — माझे अर्ज येथे पहा.'),
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF15803D)),
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _tab = 2),
                            child: Text(trLang(widget.lang, 'View', 'देखें', 'पहा'),
                                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: _accent)),
                          ),
                          IconButton(
                            tooltip: trLang(widget.lang, 'Remove from list', 'सूची से हटाएं', 'सूचीतून काढा'),
                            icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF94A3B8)),
                            onPressed: () => setState(() => _hiddenDemandIds.add(strOf(d, ['id', '_id']))),
                          ),
                        ],
                      ),
                    ),
                  ] else
                    ElevatedButton.icon(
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
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  /// Filter toolbar — web BuyerDemandsView parity (Crop / District /
  /// One-time + recurring / Min q / Max q / Supply date -> browse params).
  Widget _filterToolbar() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: farmerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _cropCtrl,
                    onSubmitted: (_) => _load(),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Crop', 'फसल', 'पीक'), icon: Icons.grass_rounded),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _districtCtrl,
                    onSubmitted: (_) => _load(),
                    decoration: farmerInputDeco('District', icon: Icons.location_on_outlined),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _supplyType,
              isDense: true,
              isExpanded: true,
              decoration: farmerInputDeco(trLang(widget.lang, 'Supply basis', 'आपूर्ति आधार', 'पुरवठा आधार')),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('One-time + recurring', style: TextStyle(fontSize: 11))),
                DropdownMenuItem(value: 'oneTime', child: Text('One-time only', style: TextStyle(fontSize: 11))),
                DropdownMenuItem(value: 'recurring', child: Text('Recurring only', style: TextStyle(fontSize: 11))),
              ],
              onChanged: (v) {
                setState(() => _supplyType = v ?? 'all');
                _load();
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minQtyCtrl,
                    keyboardType: TextInputType.number,
                    onSubmitted: (_) => _load(),
                    decoration: farmerInputDeco('Min q'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _maxQtyCtrl,
                    keyboardType: TextInputType.number,
                    onSubmitted: (_) => _load(),
                    decoration: farmerInputDeco('Max q'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _supplyDate ?? now,
                        firstDate: now.subtract(const Duration(days: 1)),
                        lastDate: now.add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() => _supplyDate = picked);
                        _load();
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: InputDecorator(
                      decoration: farmerInputDeco(trLang(widget.lang, 'Supply date', 'आपूर्ति तिथि', 'पुरवठा तारीख')),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _supplyDate == null
                                  ? 'mm/dd/yyyy'
                                  : '${_supplyDate!.month.toString().padLeft(2, '0')}/${_supplyDate!.day.toString().padLeft(2, '0')}/${_supplyDate!.year}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: _supplyDate == null ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          if (_supplyDate != null)
                            GestureDetector(
                              onTap: () {
                                setState(() => _supplyDate = null);
                                _load();
                              },
                              child: const Icon(Icons.close_rounded, size: 13, color: Color(0xFF94A3B8)),
                            ),
                        ],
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

  /// My Applications — web MyIndustrialApplicationsView parity
  /// (GET /v1/leads/mine?filter=received&source=demand).
  static const _appFilters = [
    ('all', 'All'),
    ('submitted', 'Submitted'),
    ('contacted', 'Contacted'),
    ('dealDone', 'Deal completed'),
    ('closed', 'Closed'),
  ];

  int _appCount(String key) {
    if (key == 'all') return _applications.length;
    if (key == 'closed') {
      return _applications
          .where((a) => ['dismissed', 'withdrawn', 'rejected'].contains(strOf(a, ['status']).toLowerCase()))
          .length;
    }
    return _applications.where((a) => strOf(a, ['status']).toLowerCase() == key.toLowerCase()).length;
  }

  List<Map<String, dynamic>> get _visibleApplications {
    if (_appFilter == 'all') return _applications;
    if (_appFilter == 'closed') {
      return _applications
          .where((a) => ['dismissed', 'withdrawn', 'rejected'].contains(strOf(a, ['status']).toLowerCase()))
          .toList();
    }
    return _applications
        .where((a) => strOf(a, ['status']).toLowerCase() == _appFilter.toLowerCase())
        .toList();
  }

  Widget _buildApplications() {
    final visible = _visibleApplications;
    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${trLang(widget.lang, 'My Applications', 'मेरे आवेदन', 'माझे अर्ज')} (${_applications.length})',
                  style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _tab = 1),
                icon: const Icon(Icons.search_rounded, size: 15),
                label: Text(
                  trLang(widget.lang, 'Browse requirements', 'ज़रूरतें देखें', 'गरजा पहा'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: const BorderSide(color: _accent),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_applicationsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator(color: _accent)),
            )
          else if (_applicationsError.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                border: Border.all(color: const Color(0xFFFECACA)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_applicationsError,
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF991B1B))),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _loadApplications,
                    icon: const Icon(Icons.refresh_rounded, size: 13),
                    label: Text(trLang(widget.lang, 'Retry', 'फिर कोशिश करें', 'पुन्हा प्रयत्न करा')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: const BorderSide(color: Color(0xFF99F6E4)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            )
          else ...[
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _appFilters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final f = _appFilters[i];
                final active = _appFilter == f.$1;
                return GestureDetector(
                  onTap: () => setState(() => _appFilter = f.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: active ? _accent : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: active ? _accent : const Color(0xFFCBD5E1)),
                    ),
                    child: Text(
                      '${f.$2} (${_appCount(f.$1)})',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: active ? Colors.white : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            farmerEmptyState(
              Icons.assignment_turned_in_rounded,
              trLang(
                widget.lang,
                'No applications here yet.',
                'अभी यहां कोई आवेदन नहीं।',
                'इथे अजून अर्ज नाहीत.',
              ),
              trLang(
                widget.lang,
                'Browse requirements and apply with your quote.',
                'ज़रूरतें देखें और अपनी कोटेशन के साथ आवेदन करें।',
                'गरजा पहा आणि तुमच्या कोटेशनसह अर्ज करा.',
              ),
              _accent,
            )
          else
            ...visible.map((a) {
              final status = strOf(a, ['status'], 'submitted');
              final id = strOf(a, ['id', '_id', 'leadId']);
              final withdrawable = ['submitted', 'contacted', 'new'].contains(status.toLowerCase());
              return farmerCard(
                borderColor: const Color(0xFF99F6E4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            strOf(a, ['commodity', 'crop', 'demandTitle', 'title'],
                                trLang(widget.lang, 'Demand Application', 'मांग आवेदन', 'गरज अर्ज')),
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                          ),
                        ),
                        farmerStatusChip(
                          status.toUpperCase(),
                          status.toLowerCase() == 'dealdone'
                              ? const Color(0xFF15803D)
                              : ['rejected', 'dismissed', 'withdrawn'].contains(status.toLowerCase())
                                  ? const Color(0xFFB91C1C)
                                  : const Color(0xFFB45309),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (strOf(a, ['buyerCompany', 'buyerName']).isNotEmpty)
                          strOf(a, ['buyerCompany', 'buyerName']),
                        if (a['pricePerUnit'] != null) '₹${a['pricePerUnit']}/q ${trLang(widget.lang, 'offered', 'ऑफर', 'ऑफर')}',
                        if (a['quantity'] != null) '${a['quantity']} q',
                        if (strOf(a, ['supplyBasis']).isNotEmpty)
                          strOf(a, ['supplyBasis']) == 'recurring'
                              ? trLang(widget.lang, 'Recurring supply', 'नियमित आपूर्ति', 'नियमित पुरवठा')
                              : trLang(widget.lang, 'One-time', 'एकमुश्त', 'एकदाच'),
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
                    if (withdrawable && id.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final ok = await ApiService.updateLeadStatus(id, 'withdrawn');
                            if (mounted) {
                              farmerToast(
                                context,
                                ok
                                    ? trLang(widget.lang, 'Application withdrawn', 'आवेदन वापस लिया गया', 'अर्ज मागे घेतला')
                                    : trLang(widget.lang, 'Could not withdraw', 'वापस नहीं ले सके', 'मागे घेऊ शकलो नाही'),
                                ok ? const Color(0xFFB91C1C) : Colors.red.shade700,
                              );
                              if (ok) _load();
                            }
                          },
                          icon: const Icon(Icons.undo_rounded, size: 14),
                          label: Text(trLang(widget.lang, 'Withdraw', 'वापस लें', 'मागे घ्या')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFB91C1C),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
