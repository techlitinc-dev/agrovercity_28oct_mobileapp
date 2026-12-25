// Web parity: /farmer/land (FarmlandView.tsx) — Find Farm Land /
// My Land Requests with interest, requirement, outcome, rate & report flows.
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../utils/land_decisions.dart';
import 'farmer_page_common.dart';
import '../chat/chat_thread_page.dart';

// Verbatim from website src/views/land/shared.tsx (LAND_DIRECT_CONNECT_TERMS).
const String kLandDirectConnectTerms =
    'Agrovercity only connects farmers and farm landlords. Land ownership and '
    'document checks, physical inspection, final rent, deposits, payment, lease '
    'terms, possession, land condition, legal documentation, and disputes are '
    'handled directly between the parties. Agrovercity does not hold payments '
    'and does not guarantee ownership, title, land quality, lease validity, '
    'payment, or possession. After confirmation, my contact details will be '
    'shared with the other party and their contact details will be shared with me.';

// Verbatim INSPECTION_CHECKLIST from website src/views/land/shared.tsx.
const List<String> kLandInspectionChecklist = [
  'Visit and inspect the land',
  'Verify ownership and land records independently',
  'Confirm actual boundaries and area',
  'Check soil, water, and existing third-party rights',
  'Agree on rent, deposit, duration, and payment schedule',
  'Document permitted crops and responsibilities',
  'Complete legal/stamp/registration steps where applicable',
];

// 2026-12-23: the lease-request status groups retired with the feature —
// My Land Requests now filters the farmer's REQUIREMENTS by their local
// accept/decline decisions on the landlord responses.
const Map<String, List<String>> _kDecisionGroup = {
  'pending': ['pending'],
  'accepted': ['accepted'],
  'declined': ['declined'],
};

class RentLandPage extends StatefulWidget {
  final String lang;
  const RentLandPage({super.key, this.lang = 'en'});

  @override
  State<RentLandPage> createState() => _RentLandPageState();
}

class _RentLandPageState extends State<RentLandPage> {
  static const Color _accent = Color(0xFF059669); // web emerald-600

  int _tab = 0; // 0 = Find Farm Land, 1 = My Land Requests
  bool _loading = true;
  bool _kycVerified = true;
  List<Map<String, dynamic>> _listings = [];
  List<Map<String, dynamic>> _requirements = [];
  Map<String, String> _decisions = {};
  String _reqTab = 'all';

  // Find Farm Land filters — all map to GET /v1/land/listings query params.
  final _districtCtrl = TextEditingController();
  final _minAcresCtrl = TextEditingController();
  final _maxRentCtrl = TextEditingController();
  String _availableFrom = '';
  String _irrigated = ''; // '', 'true', 'false'
  String _sort = 'latest';
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _districtCtrl.dispose();
    _minAcresCtrl.dispose();
    _maxRentCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await Future.wait([_loadListings(), _loadRequests(), _loadProfile()]);
  }

  Future<void> _loadProfile() async {
    final u = await ApiService.getUserProfile();
    if (!mounted) return;
    setState(() => _kycVerified = (u.kycStatus ?? '') == 'verified');
  }

  Future<void> _loadListings() async {
    setState(() => _loading = true);
    final acres = double.tryParse(_minAcresCtrl.text);
    final maxRent = double.tryParse(_maxRentCtrl.text);
    final res = await ApiService.getLandListings(
      district: _districtCtrl.text.trim(),
      minAcres: (acres != null && acres > 0) ? acres : null,
      maxRent: (maxRent != null && maxRent > 0) ? maxRent : null,
      irrigated: _irrigated.isEmpty ? null : _irrigated == 'true',
      availableFrom: _availableFrom,
      sort: _sort,
    );
    if (!mounted) return;
    setState(() {
      _listings = res;
      _loading = false;
    });
  }

  Future<void> _loadRequests() async {
    // 2026-12-23 (user decision): the backend lease-request feature is
    // removed from the app — only the farmer's posted REQUIREMENTS remain
    // (requirements → landlord respond → chat → accept/decline).
    final results = await Future.wait([
      ApiService.getMyLandRequirements(),
      LandDecisions.load(),
    ]);
    if (!mounted) return;
    setState(() {
      _requirements = results[0] as List<Map<String, dynamic>>;
      _decisions = results[1] as Map<String, String>;
    });
    await _syncResponseDecisions();
  }

  /// Accept/Decline has no server endpoint (gapmodule0), so both parties
  /// sync the decision through the chat room as a hidden `agro:decision|…`
  /// token message. Scan every landlord response's room and merge the latest
  /// token into the local cache — this is what makes the landlord's choice
  /// appear here as an ACCEPTED / DECLINED chip.
  Future<void> _syncResponseDecisions() async {
    for (final resp in _landlordResponses) {
      final roomId = strOf(resp, ['chatRoomId']);
      if (roomId.isEmpty) continue;
      try {
        final msgs = await ApiService.getChatRoomMessages(roomId);
        final d = LandDecisions.latestDecisionFromMessages(msgs);
        if (d != null) {
          final key = LandDecisions.responseKey(resp);
          await LandDecisions.decide(key, d);
          if (!mounted) return;
          setState(() => _decisions[key] = d);
        }
      } catch (_) {}
    }
  }

  void _debounceListings() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _loadListings);
  }

  // ---------------- formatting helpers (web formatCurrency parity) ---------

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

  String _numOrDash(dynamic v) {
    if (v is num) return v % 1 == 0 ? v.toInt().toString() : '$v';
    return '—';
  }

  Future<void> _pickDate(void Function(String iso) onPicked, {String? initial}) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: (initial != null ? DateTime.tryParse(initial) : null) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (d != null) {
      onPicked('${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}');
    }
  }

  // ------------------------------ build ------------------------------------

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Rent Land', 'खेत किराए पर लें', 'शेतजमीन भाड्याने घ्या'),
      subtitle: trLang(
        widget.lang,
        'Find farm land, post a requirement & chat with landlords',
        'खेती ज़मीन खोजें, ज़रूरत पोस्ट करें और मालिकों से चैट करें',
        'शेती जमीन शोधा, गरज पोस्ट करा आणि मालकांशी चॅट करा',
      ),
      icon: Icons.terrain_rounded,
      iconColor: _accent,
      scrollable: false,
      child: Column(
        children: [
          if (!_kycVerified) _kycBanner(),
          // 2026-12-23: the four tabs are LARGE 2×2 blocks (like the milk
          // passbook grid) so every label shows fully — equal shapes,
          // 8 px spacing, radius 12, solid teal fill on the selected block.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: _buildTabGrid(),
          ),
          Expanded(
            child: _tab == 0
                ? _buildFind()
                : _tab == 1
                    ? _buildRequests()
                    : _tab == 2
                        ? _buildFromLandlords()
                        : _buildChatTab(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabGrid() {
    final tabs = <String>[
      trLang(widget.lang, 'Find Farm Land', 'खेत खोजें', 'शेत जमीन शोधा'),
      '${trLang(widget.lang, 'My Land Requests', 'मेरे ज़मीन अनुरोध', 'माझ्या जमीन विनंत्या')} (${_requirements.length})',
      '${trLang(widget.lang, 'From Landlords', 'मालिकों से', 'मालकांकडून')} (${_landlordResponses.length})',
      '${trLang(widget.lang, 'Chat', 'चैट', 'चॅट')} (${_landConversations.length})',
    ];
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
      childAspectRatio: 3.6,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 0; i < tabs.length; i++)
          GestureDetector(
            key: ValueKey('rentLandTab_$i'),
            onTap: () => setState(() => _tab = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: _tab == i ? _accent : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _tab == i ? _accent : const Color(0xFFE2E8F0)),
              ),
              child: Text(
                tabs[i],
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  height: 1.15,
                  fontWeight: FontWeight.bold,
                  color: _tab == i ? Colors.white : const Color(0xFF475569),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _kycBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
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
                'Complete identity verification (KYC) to send interest requests.',
                'रुचि अनुरोध भेजने के लिए पहचान सत्यापन (KYC) पूरा करें।',
                'रुची विनंत्या पाठवण्यासाठी ओळख पडताळणी (KYC) पूर्ण करा.',
              ),
              style: GoogleFonts.inter(
                  fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF92400E)),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------- Find Farm Land ------------------------------

  Widget _buildFind() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _filterToolbar(),
        const SizedBox(height: 12),
        if (_loading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                trLang(widget.lang, 'Loading farmland…', 'खेत लोड हो रहे हैं…', 'शेतजमीन लोड होत आहे…'),
                style: GoogleFonts.inter(
                    fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
              ),
            ),
          )
        else if (_listings.isEmpty)
          farmerEmptyState(
            Icons.terrain_rounded,
            trLang(widget.lang, 'No farmland matches these filters.',
                'इन फ़िल्टर से कोई खेत नहीं मिला।', 'या फिल्टरशी जुळणारी शेतजमीन नाही.'),
            trLang(widget.lang, 'Try widening the district or budget.',
                'ज़िला या बजट दायरा बढ़ाकर देखें।', 'जिल्हा किंवा बजेट व्यापक करून पहा.'),
            _accent,
          )
        else
          ..._listings.map(_listingCard),
      ],
    );
  }

  Widget _filterToolbar() {
    return farmerCard(
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 170,
            child: TextField(
              controller: _districtCtrl,
              onChanged: (_) => _debounceListings(),
              decoration: farmerInputDeco(
                  trLang(widget.lang, 'District / taluka', 'ज़िला / तालुका', 'जिल्हा / तालुका'),
                  icon: Icons.place_outlined),
            ),
          ),
          SizedBox(
            width: 110,
            child: TextField(
              controller: _minAcresCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => _debounceListings(),
              decoration: farmerInputDeco(
                  trLang(widget.lang, 'Min acres', 'न्यूनतम एकड़', 'किमान एकर')),
            ),
          ),
          SizedBox(
            width: 120,
            child: TextField(
              controller: _maxRentCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => _debounceListings(),
              decoration: farmerInputDeco(
                  trLang(widget.lang, 'Max rent ₹', 'अधिकतम किराया ₹', 'कमाल भाडे ₹')),
            ),
          ),
          _dateChip(
            value: _availableFrom,
            label: trLang(widget.lang, 'Available from', 'उपलब्धता तिथि', 'उपलब्ध तारीख'),
            onTap: () => _pickDate((iso) {
              setState(() => _availableFrom = iso);
              _loadListings();
            }, initial: _availableFrom.isEmpty ? null : _availableFrom),
            onClear: _availableFrom.isEmpty
                ? null
                : () {
                    setState(() => _availableFrom = '');
                    _loadListings();
                  },
          ),
          SizedBox(
            width: 180,
            child: DropdownButtonFormField<String>(
              initialValue: _irrigated,
              isExpanded: true,
              decoration: farmerInputDeco(
                  trLang(widget.lang, 'Water', 'पानी', 'पाणी')),
              items: [
                DropdownMenuItem(
                    value: '',
                    child: Text(
                        trLang(widget.lang, 'Irrigated or rainfed', 'सिंचाई या वर्षा', 'सिंचन किंवा पाऊस'),
                        style: const TextStyle(fontSize: 12))),
                DropdownMenuItem(
                    value: 'true',
                    child: Text(trLang(widget.lang, 'Irrigated', 'सिंचाई', 'सिंचन'),
                        style: const TextStyle(fontSize: 12))),
                DropdownMenuItem(
                    value: 'false',
                    child: Text(trLang(widget.lang, 'Rainfed', 'वर्षा आधारित', 'पावसावर'),
                        style: const TextStyle(fontSize: 12))),
              ],
              onChanged: (v) {
                setState(() => _irrigated = v ?? '');
                _loadListings();
              },
            ),
          ),
          SizedBox(
            width: 180,
            child: DropdownButtonFormField<String>(
              initialValue: _sort,
              isExpanded: true,
              decoration: farmerInputDeco(trLang(widget.lang, 'Sort', 'क्रम', 'क्रम')),
              items: [
                DropdownMenuItem(
                    value: 'latest',
                    child: Text(trLang(widget.lang, 'Latest', 'नवीनतम', 'नवीनतम'),
                        style: const TextStyle(fontSize: 12))),
                DropdownMenuItem(
                    value: 'rentAsc',
                    child: Text(
                        trLang(widget.lang, 'Rent: low → high', 'किराया: कम → अधिक', 'भाडे: कमी → जास्त'),
                        style: const TextStyle(fontSize: 12))),
                DropdownMenuItem(
                    value: 'rentDesc',
                    child: Text(
                        trLang(widget.lang, 'Rent: high → low', 'किराया: अधिक → कम', 'भाडे: जास्त → कमी'),
                        style: const TextStyle(fontSize: 12))),
                DropdownMenuItem(
                    value: 'area',
                    child: Text(trLang(widget.lang, 'Area', 'क्षेत्रफल', 'क्षेत्रफळ'),
                        style: const TextStyle(fontSize: 12))),
                DropdownMenuItem(
                    value: 'available',
                    child: Text(
                        trLang(widget.lang, 'Availability date', 'उपलब्धता तिथि', 'उपलब्धता तारीख'),
                        style: const TextStyle(fontSize: 12))),
              ],
              onChanged: (v) {
                setState(() => _sort = v ?? 'latest');
                _loadListings();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateChip({
    required String value,
    required String label,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: farmerInputDeco(label, icon: Icons.calendar_month_rounded),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value.isEmpty ? 'mm/dd/yyyy' : value,
              style: GoogleFonts.inter(
                  fontSize: 12,
                  color: value.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF0F172A)),
            ),
            if (onClear != null) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onClear,
                child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFF94A3B8)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _verifiedLandlordChip() {
    return _tinyBadge(
      trLang(widget.lang, 'Verified Landlord', 'सत्यापित मालिक', 'सत्यापित मालक'),
      const Color(0xFF0369A1),
      icon: Icons.verified_rounded,
    );
  }

  Widget _landDocsChip() {
    return _tinyBadge(
      trLang(widget.lang, 'Land Docs Verified', 'ज़मीन दस्तावेज़ सत्यापित', 'जमीन कागदपत्रे सत्यापित'),
      const Color(0xFF15803D),
      icon: Icons.fact_check_rounded,
    );
  }

  Widget _tinyBadge(String label, Color color, {IconData? icon}) {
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
          Text(label,
              style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _miniTile(String label, String value, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: GoogleFonts.inter(
                fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
        const SizedBox(height: 2),
        Row(
          children: [
            Icon(icon, size: 12, color: _accent),
            const SizedBox(width: 4),
            Flexible(
              child: Text(value,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                      fontSize: 11.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
            ),
          ],
        ),
      ],
    );
  }

  Widget _listingCard(Map<String, dynamic> l) {
    final acres = _numOrDash(l['areaAcres'] ?? l['acres']);
    final village = strOf(l, ['village'], '—');
    final loc = [strOf(l, ['taluka']), strOf(l, ['district']), strOf(l, ['state'])]
        .where((s) => s.isNotEmpty)
        .join(', ');
    final landlord = strOf(l, ['landlordName'], trLang(widget.lang, 'Landlord', 'मालिक', 'मालक'));
    final rent = l['expectedRentRupees'];
    final unitLabel =
        strOf(l, ['rentUnit']) == 'totalPerYear' ? '/year total' : '/acre/year';
    final irrigated = l['irrigated'];
    final water = irrigated == true
        ? trLang(widget.lang, 'Irrigated', 'सिंचाई', 'सिंचन')
        : irrigated == false
            ? trLang(widget.lang, 'Rainfed', 'वर्षा आधारित', 'पावसावर')
            : '—';
    final photos = (l['photos'] as List?) ?? const [];
    final minD = l['minDurationMonths'];
    final maxD = l['maxDurationMonths'];
    final leaseLine = (minD != null || maxD != null)
        ? trLang(widget.lang, 'Lease $minD–$maxD months', 'लीज़ $minD–$maxD माह', 'लीज $minD–$maxD महिने')
        : trLang(widget.lang, 'Lease duration flexible', 'लीज़ अवधि लचीली', 'लीज कालावधी लवचिक');
    final waterSource = strOf(l, ['waterSource']);

    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        if (l['landlordVerified'] == true) _verifiedLandlordChip(),
                        if (l['landVerified'] == true) _landDocsChip(),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '$acres ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')} · $village',
                      style: GoogleFonts.inter(
                          fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.place_rounded, size: 12, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            '${loc.isEmpty ? '—' : loc} · ${trLang(widget.lang, 'by', 'द्वारा', 'द्वारे')} $landlord',
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ),
                    // 2026-12-25: public landlord reputation when the feed
                    // carries rating keys (defensive — older rows have none).
                    if (numOf(l, ['ratingAvg', 'averageRating']) != null &&
                        (numOf(l, ['ratingCount', 'reviewsCount']) ?? 0) > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            const Icon(Icons.star_rounded, size: 12, color: Color(0xFFF59E0B)),
                            const SizedBox(width: 3),
                            Text(
                              '${numOf(l, ['ratingAvg', 'averageRating'])!.toStringAsFixed(1)} (${numOf(l, ['ratingCount', 'reviewsCount'])})',
                              style: GoogleFonts.inter(
                                  fontSize: 10, fontWeight: FontWeight.w700, color: const Color(0xFFB45309)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    rent is num ? _inr(rent) : '₹—',
                    style: GoogleFonts.inter(
                        fontSize: 16, fontWeight: FontWeight.w900, color: const Color(0xFF047857)),
                  ),
                  Text(unitLabel,
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8))),
                ],
              ),
            ],
          ),
          if (photos.isNotEmpty && photos.first is String && (photos.first as String).isNotEmpty) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                photos.first as String,
                height: 112,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              border: Border.all(color: const Color(0xFFF1F5F9)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                        child: _miniTile(trLang(widget.lang, 'Water', 'पानी', 'पाणी'), water,
                            Icons.water_drop_rounded)),
                    Expanded(
                        child: _miniTile(
                            trLang(widget.lang, 'Available From', 'उपलब्धता', 'उपलब्धता'),
                            strOf(l, ['availableFrom'],
                                trLang(widget.lang, 'Ask landlord', 'मालिक से पूछें', 'मालकांना विचारा')),
                            Icons.calendar_today_rounded)),
                  ],
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    waterSource.isEmpty ? leaseLine : '$waterSource · $leaseLine',
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton(
                onPressed: () => _showDetail(l),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF475569),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(trLang(widget.lang, 'View Details', 'विवरण देखें', 'तपशील पहा')),
              ),
              const Spacer(),
              // 2026-12-23: lease-request feature removed — the CTA posts a
              // REQUIREMENT instead (requirements → respond → chat → accept).
              ElevatedButton(
                onPressed: _showCreateRequestDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(trLang(widget.lang, 'Post Requirement', 'ज़रूरत पोस्ट करें', 'गरज पोस्ट करा')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------- View Details sheet ----------------------------

  void _showDetail(Map<String, dynamic> l) {
    final acres = _numOrDash(l['areaAcres'] ?? l['acres']);
    final village = strOf(l, ['village'], '—');
    final loc = [strOf(l, ['taluka']), strOf(l, ['district']), strOf(l, ['state'])]
        .where((s) => s.isNotEmpty)
        .join(', ');
    final rent = l['expectedRentRupees'];
    final unitLabel =
        strOf(l, ['rentUnit']) == 'totalPerYear' ? '/year total' : '/acre/year';
    final irrigated = l['irrigated'];
    final photos = (l['photos'] as List?) ?? const [];
    final minD = l['minDurationMonths'];
    final maxD = l['maxDurationMonths'];

    final rows = <Widget>[
      _detailRow(trLang(widget.lang, 'Area', 'क्षेत्रफल', 'क्षेत्रफळ'),
          '$acres ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')}'),
      _detailRow(
          trLang(widget.lang, 'Water', 'पानी', 'पाणी'),
          irrigated == true
              ? trLang(widget.lang, 'Irrigated', 'सिंचाई', 'सिंचन')
              : irrigated == false
                  ? trLang(widget.lang, 'Rainfed', 'वर्षा आधारित', 'पावसावर')
                  : '—'),
      _detailRow(
          trLang(widget.lang, 'Expected Rent', 'अपेक्षित किराया', 'अपेक्षित भाडे'),
          '${rent is num ? _inr(rent) : '₹—'} $unitLabel'),
      _detailRow(
          trLang(widget.lang, 'Available From', 'उपलब्धता', 'उपलब्धता'),
          strOf(l, ['availableFrom'],
              trLang(widget.lang, 'Ask landlord', 'मालिक से पूछें', 'मालकांना विचारा'))),
      if (strOf(l, ['waterSource']).isNotEmpty)
        _detailRow(trLang(widget.lang, 'Water Source', 'पानी का स्रोत', 'पाण्याचा स्रोत'),
            strOf(l, ['waterSource']), full: true),
      if (strOf(l, ['soilType']).isNotEmpty)
        _detailRow(trLang(widget.lang, 'Soil', 'मिट्टी', 'माती'), strOf(l, ['soilType']), full: true),
      if (l['electricityAvailable'] != null)
        _detailRow(
            trLang(widget.lang, 'Electricity', 'बिजली', 'विज'),
            l['electricityAvailable'] == true
                ? trLang(widget.lang, 'Available', 'उपलब्ध', 'उपलब्ध')
                : trLang(widget.lang, 'Not available', 'उपलब्ध नहीं', 'उपलब्ध नाही')),
      if (strOf(l, ['roadAccess']).isNotEmpty)
        _detailRow(trLang(widget.lang, 'Road Access', 'सड़क पहुंच', 'रस्त्याची उपलब्धता'),
            strOf(l, ['roadAccess'])),
      if (strOf(l, ['currentCropStatus']).isNotEmpty)
        _detailRow(trLang(widget.lang, 'Current Condition', 'वर्तमान स्थिति', 'सद्यस्थिती'),
            strOf(l, ['currentCropStatus']), full: true),
      if (strOf(l, ['permittedCrops']).isNotEmpty)
        _detailRow(
            trLang(widget.lang, 'Permitted Crops / Restrictions', 'अनुमत फसलें / प्रतिबंध',
                'परवानगीची पिके / निर्बंध'),
            strOf(l, ['permittedCrops']),
            full: true),
      if (minD != null || maxD != null)
        _detailRow(trLang(widget.lang, 'Lease Duration', 'लीज़ अवधि', 'लीज कालावधी'),
            '${minD ?? '…'}–${maxD ?? '…'} ${trLang(widget.lang, 'months', 'माह', 'महिने')}',
            full: true),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$acres ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')} · $village',
                  style: GoogleFonts.inter(
                      fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              Text(loc,
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (l['landlordVerified'] == true) _verifiedLandlordChip(),
                  if (l['landVerified'] == true) _landDocsChip(),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                trLang(
                  widget.lang,
                  'Verification means identity/document review only — never guaranteed ownership, title, boundaries, or land quality.',
                  'सत्यापन का अर्थ केवल पहचान/दस्तावेज़ जांच है — स्वामित्व, टाइटल, सीमाएं या ज़मीन की गुणवत्ता की गारंटी नहीं।',
                  'पडताळणी म्हणजे फक्त ओळख/कागदपत्रे तपासणी — मालकी, टायटल, सीमा किंवा जमिनीच्या गुणवत्तेची हमी नाही.',
                ),
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
              ),
              if (photos.isNotEmpty && photos.first is String && (photos.first as String).isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    photos.first as String,
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Wrap(spacing: 12, runSpacing: 10, children: rows),
              ),
              if (strOf(l, ['notes']).isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    border: Border.all(color: const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(strOf(l, ['notes']),
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569))),
                ),
              ],
              const SizedBox(height: 10),
              _checklistBox(),
              const SizedBox(height: 10),
              Text(kLandDirectConnectTerms,
                  style: GoogleFonts.inter(
                      fontSize: 9.5, height: 1.4, color: const Color(0xFF94A3B8))),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _showCreateRequestDialog();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(trLang(widget.lang, 'Post Requirement', 'ज़रूरत पोस्ट करें', 'गरज पोस्ट करा')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool full = false}) {
    final w = SizedBox(
      width: full ? double.infinity : 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: GoogleFonts.inter(
                  fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
          const SizedBox(height: 2),
          Text(value,
              style: GoogleFonts.inter(
                  fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        ],
      ),
    );
    return w;
  }

  Widget _checklistBox() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        border: Border.all(color: const Color(0xFFBAE6FD)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.shield_outlined, size: 13, color: Color(0xFF0369A1)),
              const SizedBox(width: 5),
              Text(
                trLang(widget.lang, 'BEFORE YOU AGREE — DO THESE YOURSELVES',
                    'सहमत होने से पहले — ये स्वयं करें', 'सहमत होण्यापूर्वी — हे स्वतः करा'),
                style: GoogleFonts.inter(
                    fontSize: 9.5, fontWeight: FontWeight.w900, color: const Color(0xFF0369A1)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...kLandInspectionChecklist.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  ', style: TextStyle(fontSize: 11, color: Color(0xFF0C4A6E))),
                  Expanded(
                    child: Text(item,
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF0C4A6E))),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------- Send Interest -------------------------------

  /// Perfectly aligned 3×2 status filter grid — every block the same 46 px
  /// height, radius 12, font 11.5 with two-line room, so even
  /// 'Declined / Withdrawn' shows fully. Create Request lives at the bottom
  /// of the page (see _buildRequests), not inside this grid.
  Widget _filterGrid() {
    Widget pill(String key, String label) {
      final selected = _reqTab == key;
      return Expanded(
        child: GestureDetector(
          key: ValueKey('landReqFilter_$key'),
          onTap: () => setState(() => _reqTab = key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 46,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: selected ? _accent : Colors.white,
              border: Border.all(color: selected ? _accent : const Color(0xFFE2E8F0)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                height: 1.15,
                fontWeight: FontWeight.bold,
                color: selected ? Colors.white : const Color(0xFF64748B),
              ),
            ),
          ),
        ),
      );
    }

    const gapH = SizedBox(width: 8);
    const gapV = SizedBox(height: 8);
    return Column(
      children: [
        Row(children: [
          pill('all', trLang(widget.lang, 'All', 'सभी', 'सर्व')),
          gapH,
          pill('pending', trLang(widget.lang, 'Pending', 'लंबित', 'प्रलंबित')),
          gapH,
          pill('accepted', trLang(widget.lang, 'Accepted', 'स्वीकृत', 'मान्य')),
        ]),
        gapV,
        Row(children: [
          pill('declined', trLang(widget.lang, 'Declined', 'अस्वीकृत', 'नाकारले')),
          gapH,
          // Empty cells keep the grid perfectly aligned (4 pills in a 3-col row).
          const Expanded(child: SizedBox.shrink()),
          gapH,
          const Expanded(child: SizedBox.shrink()),
        ]),
      ],
    );
  }

  /// Full-width Create Request CTA fixed at the bottom of My Land Requests.
  Widget _createRequestBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: const Color(0xFFE2E8F0))),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, -3))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            key: const ValueKey('landCreateRequestCta'),
            onPressed: _showCreateRequestDialog,
            icon: const Icon(Icons.campaign_rounded, size: 16),
            label: Text(trLang(widget.lang, 'Create Request', 'अनुरोध बनाएं', 'विनंती तयार करा'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800)),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ),
    );
  }

  void _openChat(String roomId, String title) {
    if (roomId.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatThreadPage(roomId: roomId, title: title, lang: widget.lang, accent: _accent),
      ),
    );
  }

  /// Every farmer↔landlord conversation this page knows about, merged from
  /// the landlord responses to my requirements (each respond creates the
  /// room server-side) and deduped by chat room. First row for a room wins.
  List<Map<String, dynamic>> get _landConversations {
    final byRoom = <String, Map<String, dynamic>>{};
    void add(String roomId, String name, String context, String status) {
      if (roomId.isEmpty) return;
      byRoom.putIfAbsent(roomId, () => {
        'roomId': roomId,
        'name': name,
        'context': context,
        'status': status,
      });
    }
    for (final q in _requirements) {
      for (final resp in (q['responses'] as List?) ?? const []) {
        if (resp is Map) {
          final m = Map<String, dynamic>.from(resp);
          add(
            strOf(m, ['chatRoomId']),
            strOf(m, ['landlordName'], trLang(widget.lang, 'Landlord', 'मालिक', 'मालक')),
            trLang(widget.lang, 'My land requirement', 'मेरी ज़मीन ज़रूरत', 'माझी जमीन गरज'),
            strOf(q, ['status'], 'open'),
          );
        }
      }
    }
    return byRoom.values.toList();
  }

  /// Chat window tab — the farmer's land conversations, so both parties can
  /// talk before accepting / rejecting the request from their own side.
  Widget _buildChatTab() {
    final items = _landConversations;
    if (items.isEmpty) {
      return farmerEmptyState(
        Icons.forum_outlined,
        trLang(widget.lang, 'No land chats yet.', 'अभी कोई ज़मीन चैट नहीं।', 'अजून जमीन चॅट नाही.'),
        trLang(
          widget.lang,
          'When a landlord responds to your requirement or accepts your interest, the chat window opens here.',
          'जब मालक आपकी ज़रूरत का उत्तर दे या आपकी रुचि स्वीकारे, चैट विंडो यहां खुलती है।',
          'मालक तुमच्या गरजीला उत्तर देतो किंवा तुमची रुची मान्य करतो तेव्हा चॅट विंडो येथे उघडते.',
        ),
        _accent,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        for (final c in items)
          farmerCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFFD1FAE5),
                  child: Text(
                    strOf(c, ['name'], 'L')[0].toUpperCase(),
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strOf(c, ['name'], '—'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                      Text(strOf(c, ['context'], ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
                    ],
                  ),
                ),
                farmerStatusChip(strOf(c, ['status'], ''), _accent),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _openChat(strOf(c, ['roomId']), strOf(c, ['name'], '—')),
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
            ),
          ),
      ],
    );
  }

  /// Every landlord response across the farmer's posted requirements —
  /// the "requests from landlords" feed (newest first).
  List<Map<String, dynamic>> get _landlordResponses {
    final out = <Map<String, dynamic>>[];
    for (final q in _requirements) {
      for (final r in (q['responses'] as List?) ?? const []) {
        if (r is Map) {
          out.add({
            ...Map<String, dynamic>.from(r),
            '_acres': strOf(q, ['areaAcres'], ''),
            '_district': strOf(q, ['district'], ''),
          });
        }
      }
    }
    out.sort((a, b) => strOf(b, ['createdAt']).compareTo(strOf(a, ['createdAt'])));
    return out;
  }

  Widget _buildFromLandlords() {
    final items = _landlordResponses;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (items.isEmpty)
          farmerEmptyState(
            Icons.mark_email_unread_outlined,
            trLang(widget.lang, 'Nothing from landlords yet.',
                'मालिकों से अभी कुछ नहीं।', 'मालकांकडून अजून काही नाही.'),
            trLang(
              widget.lang,
              'Post a land request (Create Request) so landlords in your area can respond — their replies land here.',
              'अपने क्षेत्र के मालिक प्रतिक्रिया दे सकें इसके लिए ज़मीन अनुरोध पोस्ट करें (Create Request) — उनके जवाब यहां आएंगे।',
              'तुमच्या परिसरातील मालक उत्तर देतील यासाठी जमीन विनंती पोस्ट करा (Create Request) — त्यांची उत्तरे येथे येतील.',
            ),
            _accent,
          )
        else
          ...items.map(_landlordResponseCard),
      ],
    );
  }

  Future<void> _decide(String key, String value, String roomId) async {
    // The decision reaches the landlord's device through the chat room as a
    // hidden token message (no accept/decline endpoint — gapmodule0).
    if (roomId.isNotEmpty) {
      try {
        await ApiService.sendChatRoomMessage(roomId, LandDecisions.token(value));
      } on ApiException catch (e) {
        if (!mounted) return;
        farmerToast(context, e.message, Colors.red.shade700);
      }
    }
    await LandDecisions.decide(key, value);
    if (!mounted) return;
    setState(() => _decisions[key] = value);
    farmerToast(
      context,
      value == 'accepted'
          ? trLang(widget.lang, 'Accepted — shared with the landlord.',
              'स्वीकारा — मालिक के साथ साझा किया।', 'मान्य — मालकासोबत शेअर केले.')
          : trLang(widget.lang, 'Declined — shared with the landlord.',
              'अस्वीकार — मालिक के साथ साझा किया।', 'नाकारले — मालकासोबत शेअर केले.'),
      value == 'accepted' ? const Color(0xFF059669) : Colors.red.shade600,
    );
  }

  /// Chat + Accept / Decline for one landlord response — the connection
  /// step after chatting. The decision is posted into the response's chat
  /// room as a hidden token message (no accept/decline endpoint —
  /// gapmodule0) so it shows on the landlord's device too; a local cache
  /// copy keeps it visible offline. ACCEPTED / DECLINED chips once decided.
  Widget _responseDecisionRow(Map<String, dynamic> resp, String name, String roomId) {
    final key = LandDecisions.responseKey(resp);
    final decision = _decisions[key];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        ElevatedButton.icon(
          onPressed: roomId.isEmpty ? null : () => _openChat(roomId, name),
          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 12),
          label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट')),
          style: ElevatedButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          ),
        ),
        if (decision == null) ...[
          ElevatedButton.icon(
            onPressed: () => _decide(key, 'accepted', roomId),
            icon: const Icon(Icons.check_rounded, size: 12),
            label: Text(trLang(widget.lang, 'Accept', 'स्वीकारें', 'मान्य करा')),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => _decide(key, 'declined', roomId),
            icon: const Icon(Icons.close_rounded, size: 12),
            label: Text(trLang(widget.lang, 'Decline', 'अस्वीकार', 'नाकारा')),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade600,
              side: BorderSide(color: Colors.red.withValues(alpha: 0.4)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
            ),
          ),
        ] else
          farmerStatusChip(
            decision == 'accepted'
                ? trLang(widget.lang, 'ACCEPTED', 'स्वीकृत', 'मान्य')
                : trLang(widget.lang, 'DECLINED', 'अस्वीकृत', 'नाकारले'),
            decision == 'accepted' ? const Color(0xFF059669) : Colors.red.shade600,
          ),
      ],
    );
  }

  Widget _landlordResponseCard(Map<String, dynamic> resp) {
    final roomId = strOf(resp, ['chatRoomId']);
    final name = strOf(resp, ['landlordName'],
        trLang(widget.lang, 'Landlord', 'मालिक', 'मालक'));
    final acres = strOf(resp, ['_acres']);
    final district = strOf(resp, ['_district']);
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.person_rounded, size: 16, color: _accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                  fontSize: 12, fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A))),
                        ),
                        if (resp['landlordVerified'] == true) ...[
                          const SizedBox(width: 5),
                          _tinyBadge(trLang(widget.lang, 'Verified', 'सत्यापित', 'सत्यापित'),
                              const Color(0xFF0369A1),
                              icon: Icons.verified_rounded),
                        ],
                      ],
                    ),
                    if (acres.isNotEmpty || district.isNotEmpty)
                      Text(
                        '${acres.isNotEmpty ? '$acres ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')}' : ''}${acres.isNotEmpty && district.isNotEmpty ? ' · ' : ''}$district',
                        style: GoogleFonts.inter(
                            fontSize: 10, color: const Color(0xFF64748B)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (strOf(resp, ['message']).isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('“${strOf(resp, ['message'])}”',
                style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontStyle: FontStyle.italic,
                    color: const Color(0xFF475569))),
          ],
          const SizedBox(height: 8),
          _responseDecisionRow(resp, name, roomId),
        ],
      ),
    );
  }

  // -------------------------- My Land Requests -----------------------------

  /// Derived decision state of a requirement from the farmer's local
  /// accept/decline choices on its responses (no server endpoint exists —
  /// gapmodule0): any accepted → 'accepted'; else any undecided response →
  /// 'pending'; else has responses → 'declined'; none → 'pending'.
  String _requirementState(Map<String, dynamic> q) {
    final responses = (q['responses'] as List?) ?? const [];
    var hasPending = false;
    var hasResponse = false;
    for (final resp in responses) {
      if (resp is! Map) continue;
      hasResponse = true;
      final d = _decisions[LandDecisions.responseKey(Map<String, dynamic>.from(resp))];
      if (d == 'accepted') return 'accepted';
      if (d == null) hasPending = true;
    }
    if (!hasResponse) return 'pending';
    return hasPending ? 'pending' : 'declined';
  }

  Widget _buildRequests() {
    final visible = _reqTab == 'all'
        ? _requirements
        : _requirements
            .where((q) => (_kDecisionGroup[_reqTab] ?? const []).contains(_requirementState(q)))
            .toList();

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _filterGrid(),
              const SizedBox(height: 12),
              if (_requirements.isEmpty)
                farmerEmptyState(
                  Icons.handshake_outlined,
                  trLang(widget.lang, 'No requirements yet — post what land you need.',
                      'अभी कोई ज़रूरत नहीं — आपको कौन सी ज़मीन चाहिए पोस्ट करें।',
                      'अजून गरज नाही — तुम्हाला कोणती जमीन हवी ती पोस्ट करा.'),
                  '',
                  _accent,
                )
              else if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      trLang(widget.lang, 'No $_reqTab requirements right now.',
                          'अभी कोई $_reqTab ज़रूरत नहीं।', 'सध्या $_reqTab गरज नाहीत.'),
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                    ),
                  ),
                )
              else
                ...visible.map(_requirementCard),
            ],
          ),
        ),
        _createRequestBar(),
      ],
    );
  }


  Widget _requirementCard(Map<String, dynamic> q) {
    final id = strOf(q, ['id', '_id']);
    final open = strOf(q, ['status'], 'open') == 'open';
    final responses = (q['responses'] as List?) ?? const [];
    final meta = <String>[
      if (q['durationMonths'] != null)
        '${q['durationMonths']} ${trLang(widget.lang, 'months', 'माह', 'महिने')}',
      if (strOf(q, ['intendedCrop']).isNotEmpty) strOf(q, ['intendedCrop']),
      if (q['maxRentPerAcrePerYear'] is num)
        '${trLang(widget.lang, 'up to', 'अधिकतम', 'कमाल')} ${_inr(q['maxRentPerAcrePerYear'] as num)}/acre/yr',
      if (strOf(q, ['neededFrom']).isNotEmpty)
        '${trLang(widget.lang, 'from', 'से', 'पासून')} ${strOf(q, ['neededFrom'])}',
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4).withValues(alpha: 0.6),
        border: Border.all(color: const Color(0xFFBBF7D0)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${_numOrDash(q['areaAcres'])} ${trLang(widget.lang, 'acres needed', 'एकड़ चाहिए', 'एकर हवे')} · ${strOf(q, ['district'])}',
                          style: GoogleFonts.inter(
                              fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                        ),
                        _tinyBadge(
                          open
                              ? trLang(widget.lang, 'Open — visible to landlords',
                                  'खुली — मालिकों को दिखती है', 'उघडी — मालकांना दिसते')
                              : trLang(widget.lang, 'Closed', 'बंद', 'बंद'),
                          open ? const Color(0xFF15803D) : const Color(0xFF64748B),
                        ),
                      ],
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(meta,
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569))),
                    ],
                    if (strOf(q, ['notes']).isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text('“${strOf(q, ['notes'])}”',
                          style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontStyle: FontStyle.italic,
                              color: const Color(0xFF64748B))),
                    ],
                  ],
                ),
              ),
              if (open)
                OutlinedButton.icon(
                  onPressed: () => _confirmCloseRequirement(id),
                  icon: const Icon(Icons.delete_outline_rounded, size: 12),
                  label: Text(trLang(widget.lang, 'Close', 'बंद करें', 'बंद करा')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF64748B),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                ),
            ],
          ),
          if (responses.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${trLang(widget.lang, 'Landlord Responses', 'मालिकों के जवाब', 'मालकांची उत्तरे')} (${responses.length})',
              style: GoogleFonts.inter(
                  fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 5),
            ...responses.whereType<Map>().map((resp) {
              final roomId = strOf(Map<String, dynamic>.from(resp), ['chatRoomId']);
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      strOf(Map<String, dynamic>.from(resp), ['landlordName'],
                                          trLang(widget.lang, 'Landlord', 'मालिक', 'मालक')),
                                      style: GoogleFonts.inter(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF1E293B)),
                                    ),
                                  ),
                                  if (resp['landlordVerified'] == true) ...[
                                    const SizedBox(width: 5),
                                    _tinyBadge(trLang(widget.lang, 'Verified', 'सत्यापित', 'सत्यापित'),
                                        const Color(0xFF0369A1),
                                        icon: Icons.verified_rounded),
                                  ],
                                ],
                              ),
                              Text('“${strOf(Map<String, dynamic>.from(resp), ['message'])}”',
                                  style: GoogleFonts.inter(
                                      fontSize: 10.5, color: const Color(0xFF475569))),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _responseDecisionRow(
                      Map<String, dynamic>.from(resp),
                      strOf(Map<String, dynamic>.from(resp), ['landlordName'],
                          trLang(widget.lang, 'Landlord', 'मालिक', 'मालक')),
                      roomId,
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmCloseRequirement(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          trLang(widget.lang, 'Close this land request?', 'यह ज़मीन अनुरोध बंद करें?', 'ही जमीन विनंती बंद करायची?'),
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        content: Text(
          trLang(widget.lang, 'Landlords will no longer see it.',
              'मालिकों को यह अब नहीं दिखेगी।', 'मालकांना ती आता दिसणार नाही.'),
          style: GoogleFonts.inter(fontSize: 12),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Close', 'बंद करें', 'बंद करा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiService.closeLandRequirement(id);
      if (mounted) {
        farmerToast(
            context,
            trLang(widget.lang, 'Land request closed.', 'ज़मीन अनुरोध बंद हुआ।', 'जमीन विनंती बंद झाली.'),
            _accent);
      }
      await _loadRequests();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    }
  }

  // ------------------------- Create Request dialog -------------------------

  void _showCreateRequestDialog() {
    // Empty fields by default (2026-12-17) — the farmer types what he needs;
    // the Send button stays disabled until area, months, district and terms
    // are set.
    final areaCtrl = TextEditingController();
    final monthsCtrl = TextEditingController();
    final districtCtrl = TextEditingController();
    final stateCtrl = TextEditingController();
    final cropCtrl = TextEditingController();
    final maxRentCtrl = TextEditingController();
    String neededFrom = '';
    String water = ''; // '', 'true', 'false'
    final notesCtrl = TextEditingController();
    var terms = false;
    var posting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final valid = (double.tryParse(areaCtrl.text) ?? 0) > 0 &&
              districtCtrl.text.trim().isNotEmpty &&
              (int.tryParse(monthsCtrl.text) ?? 0) > 0 &&
              terms;
          return AlertDialog(
            title: Text(trLang(widget.lang, 'Create Land Request', 'ज़मीन अनुरोध बनाएं', 'जमीन विनंती तयार करा'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    trLang(
                      widget.lang,
                      'Describe the land you need — landlords with matching plots will see it and can respond. No deposit, no advance.',
                      'अपनी ज़रूरत की ज़मीन बताएं — मेल खाने वाले प्लॉट वाले मालिक देखकर जवाब दे सकते हैं। कोई डिपॉज़िट, कोई एडवांस नहीं।',
                      'तुम्हाला हवी असलेली जमीन सांगा — जुळणारे प्लॉट असलेले मालक ती पाहून उत्तर देऊ शकतात. डिपॉझिट नाही, आगाऊ नाही.',
                    ),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: areaCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Area Needed (acres) *',
                        'आवश्यक क्षेत्रफल (एकड़) *', 'आवश्यक क्षेत्रफळ (एकर) *')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: monthsCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Lease Duration (months)', 'लीज़ अवधि (माह)', 'लीज कालावधी (महिने)'),
                      hint: trLang(widget.lang, 'e.g. 12', 'जैसे 12', 'उदा. 12'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: districtCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'District *', 'ज़िला *', 'जिल्हा *'),
                      hint: trLang(widget.lang, 'e.g. Nashik', 'जैसे नाशिक', 'उदा. नाशिक'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: stateCtrl,
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'State', 'राज्य', 'राज्य'),
                      hint: trLang(widget.lang, 'e.g. Maharashtra', 'जैसे महाराष्ट्र', 'उदा. महाराष्ट्र'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: cropCtrl,
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Intended Crop', 'उगाने की फसल', 'लागवडीचे पीक'),
                      hint: trLang(widget.lang, 'e.g. Onion, soybean', 'जैसे प्याज़, सोयाबीन', 'उदा. कांदा, सोयाबीन'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: maxRentCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Max Rent (₹/acre/year)',
                        'अधिकतम किराया (₹/एकड़/वर्ष)', 'कमाल भाडे (₹/एकर/वर्ष)')),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => _pickDate((iso) => setDlg(() => neededFrom = iso),
                        initial: neededFrom.isEmpty ? null : neededFrom),
                    child: InputDecorator(
                      decoration: farmerInputDeco(
                          trLang(widget.lang, 'Needed From', 'कब से चाहिए', 'कधीपासून हवे'),
                          icon: Icons.calendar_month_rounded),
                      child: Text(neededFrom.isEmpty ? 'mm/dd/yyyy' : neededFrom,
                          style: GoogleFonts.inter(
                              fontSize: 12,
                              color: neededFrom.isEmpty
                                  ? const Color(0xFF94A3B8)
                                  : const Color(0xFF0F172A))),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: water,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Water', 'पानी', 'पाणी')),
                    items: [
                      DropdownMenuItem(
                          value: '',
                          child: Text(trLang(widget.lang, 'No preference', 'कोई प्राथमिकता नहीं', 'पसंत नाही'),
                              style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(
                          value: 'true',
                          child: Text(trLang(widget.lang, 'Irrigated', 'सिंचाई', 'सिंचन'),
                              style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(
                          value: 'false',
                          child: Text(trLang(widget.lang, 'Rainfed ok', 'वर्षा आधारित ठीक', 'पावसावर चालेल'),
                              style: const TextStyle(fontSize: 12))),
                    ],
                    onChanged: (v) => setDlg(() => water = v ?? ''),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Notes (optional)', 'नोट्स (वैकल्पिक)', 'टिपा (ऐच्छिक)'),
                      hint: trLang(widget.lang, 'Soil preference, road access, borewell…',
                          'मिट्टी, सड़क पहुंच, बोरवेल…', 'माती, रस्ता, बोअरवेल…'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => setDlg(() => terms = !terms),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: Checkbox(
                              value: terms,
                              onChanged: (v) => setDlg(() => terms = v ?? false),
                              activeColor: _accent,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(kLandDirectConnectTerms,
                                style: GoogleFonts.inter(
                                    fontSize: 9.5, height: 1.35, color: const Color(0xFF475569))),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: (!valid || posting)
                        ? null
                        : () async {
                            setDlg(() => posting = true);
                            final area = double.tryParse(areaCtrl.text) ?? 0;
                            final months = int.tryParse(monthsCtrl.text) ?? 0;
                            final maxRent = double.tryParse(maxRentCtrl.text);
                            final stateTxt = stateCtrl.text.trim();
                            try {
                              await ApiService.createLandRequirement(
                                areaAcres: area,
                                district: districtCtrl.text.trim(),
                                state: stateTxt,
                                maxRentPerAcrePerYear:
                                    (maxRent != null && maxRent > 0) ? maxRent : null,
                                durationMonths: months,
                                intendedCrop: cropCtrl.text.trim(),
                                neededFrom: neededFrom,
                                irrigated: water.isEmpty ? null : water == 'true',
                                notes: notesCtrl.text.trim(),
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                farmerToast(
                                  context,
                                  trLang(
                                    widget.lang,
                                    'Land request posted — landlords in your area can now respond.',
                                    'ज़मीन अनुरोध पोस्ट हुआ — आपके क्षेत्र के मालिक अब जवाब दे सकते हैं।',
                                    'जमीन विनंती पोस्ट झाली — तुमच्या परिसरातील मालक आता उत्तर देऊ शकतात.',
                                  ),
                                  _accent,
                                );
                              }
                              await _loadRequests();
                            } on ApiException catch (e) {
                              if (e.message.toUpperCase().contains('KYC')) {
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  farmerToast(
                                    context,
                                    trLang(
                                      widget.lang,
                                      'Complete your identity verification (KYC) to post a land request — see Profile.',
                                      'ज़मीन अनुरोध पोस्ट करने के लिए पहचान सत्यापन (KYC) पूरा करें — प्रोफ़ाइल देखें।',
                                      'जमीन विनंती पोस्ट करण्यासाठी ओळख पडताळणी (KYC) पूर्ण करा — प्रोफाइल पहा.',
                                    ),
                                    Colors.red.shade700,
                                  );
                                }
                              } else {
                                setDlg(() => posting = false);
                                if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(posting
                        ? trLang(widget.lang, 'Posting…', 'पोस्ट हो रहा है…', 'पोस्ट होत आहे…')
                        : trLang(widget.lang, 'Post Land Request', 'ज़मीन अनुरोध पोस्ट करें', 'जमीन विनंती पोस्ट करा')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
