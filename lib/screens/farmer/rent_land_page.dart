// ==========================================================================
// FARMER PAGE (docs/02) — Rent Land
// Web parity: /farmer/land (FarmlandView.tsx) — Find Farm Land /
// My Land Requests with interest, requirement, outcome, rate & report flows.
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';
import 'land_connection_dialogs.dart';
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

// Web STATUS_GROUP / STATUS_LABEL (FarmlandView.tsx).
const Map<String, List<String>> _kStatusGroup = {
  'pending': ['pending'],
  'contacted': ['contacted'],
  'dealDone': ['dealDone'],
  'closed': ['rejected', 'dismissed', 'withdrawn', 'cancelled'],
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
  List<Map<String, dynamic>> _myRequests = [];
  List<Map<String, dynamic>> _requirements = [];
  String _reqTab = 'all';
  String? _busyId;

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
    final results = await Future.wait([
      ApiService.getMyLeaseRequests(),
      ApiService.getMyLandRequirements(),
    ]);
    if (!mounted) return;
    setState(() {
      _myRequests = results[0];
      _requirements = results[1];
    });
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

  String _statusLabel(String s) => switch (s) {
        'pending' => trLang(widget.lang, 'Requested', 'अनुरोधित', 'विनंत केलेले'),
        'contacted' => trLang(widget.lang, 'In contact', 'संपर्क में', 'संपर्कात'),
        'dealDone' => trLang(widget.lang, 'Lease completed', 'लीज़ पूरी हुई', 'लीज पूर्ण झाली'),
        'dismissed' => trLang(widget.lang, 'Did not happen', 'हुआ नहीं', 'झाले नाही'),
        'withdrawn' => trLang(widget.lang, 'Withdrawn', 'वापस लिया', 'मागे घेतले'),
        'rejected' => trLang(widget.lang, 'Declined', 'अस्वीकृत', 'नाकारलेले'),
        _ => s,
      };

  Color _statusColor(String s) => switch (s) {
        'pending' => const Color(0xFFB45309),
        'contacted' => const Color(0xFF0369A1),
        'dealDone' => const Color(0xFF15803D),
        _ => const Color(0xFF64748B),
      };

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
        'Find farm land on lease & send interest',
        'किराए पर खेती ज़मीन खोजें और रुचि भेजें',
        'भाड्याने शेतजमीन शोधा व रुची पाठवा',
      ),
      icon: Icons.terrain_rounded,
      iconColor: _accent,
      scrollable: false,
      child: Column(
        children: [
          if (!_kycVerified) _kycBanner(),
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Find Farm Land', 'खेत खोजें', 'शेत जमीन शोधा'),
              '${trLang(widget.lang, 'My Land Requests', 'मेरे ज़मीन अनुरोध', 'माझ्या जमीन विनंत्या')} (${_myRequests.length})',
              '${trLang(widget.lang, 'From Landlords', 'मालिकों से', 'मालकांकडून')} (${_landlordResponses.length})',
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _tab == 0
                ? _buildFind()
                : _tab == 1
                    ? _buildRequests()
                    : _buildFromLandlords(),
          ),
        ],
      ),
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
    final myStatus = strOf(l, ['myRequestStatus']);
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
              if (myStatus.isNotEmpty)
                _tinyBadge(
                  myStatus == 'contacted'
                      ? trLang(widget.lang, 'In contact — see My Land Requests',
                          'संपर्क में — मेरे ज़मीन अनुरोध देखें', 'संपर्कात — माझ्या जमीन विनंत्या पहा')
                      : trLang(widget.lang, 'Interest sent', 'रुचि भेजी गई', 'रुची पाठवली'),
                  const Color(0xFF15803D),
                  icon: Icons.check_circle_rounded,
                )
              else
                ElevatedButton(
                  onPressed: () => _showInterestDialog(l),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(trLang(widget.lang, 'Send Interest', 'रुचि भेजें', 'रुची पाठवा')),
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
    final myStatus = strOf(l, ['myRequestStatus']);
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
              if (myStatus.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF15803D)),
                      const SizedBox(width: 6),
                      Text(
                        myStatus == 'contacted'
                            ? trLang(widget.lang, 'In contact — see My Land Requests',
                                'संपर्क में — मेरे ज़मीन अनुरोध देखें', 'संपर्कात — माझ्या जमीन विनंत्या पहा')
                            : trLang(widget.lang, 'Interest already sent', 'रुचि पहले से भेजी गई',
                                'रुची आधीच पाठवली'),
                        style: GoogleFonts.inter(
                            fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF15803D)),
                      ),
                    ],
                  ),
                )
              else
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showInterestDialog(l);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(trLang(widget.lang, 'Send Interest', 'रुचि भेजें', 'रुची पाठवा')),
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

  void _showInterestDialog(Map<String, dynamic> l) {
    final id = strOf(l, ['id', '_id']);
    final village = strOf(l, ['village'], '—');
    final minD = l['minDurationMonths'];
    // Prefill from the listing's own min duration; empty when unknown
    // (2026-12-17) — no hardcoded 12-month fallback.
    final monthsCtrl =
        TextEditingController(text: minD is num ? '${minD.toInt()}' : '');
    final availableFrom = strOf(l, ['availableFrom']);
    final todayIso = DateTime.now().toIso8601String().substring(0, 10);
    String startDate = availableFrom.compareTo(todayIso) > 0 ? availableFrom : '';
    final cropCtrl = TextEditingController();
    final rent = l['expectedRentRupees'];
    final rentCtrl =
        TextEditingController(text: rent is num && rent > 0 ? '${rent.round()}' : '');
    String rentUnit = strOf(l, ['rentUnit'], 'perAcrePerYear');
    final msgCtrl = TextEditingController();
    var terms = false;
    var sending = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final valid = (int.tryParse(monthsCtrl.text) ?? 0) > 0 &&
              startDate.isNotEmpty &&
              cropCtrl.text.trim().isNotEmpty &&
              terms;
          return AlertDialog(
            title: Text(
              '${trLang(widget.lang, 'Send Interest', 'रुचि भेजें', 'रुची पाठवा')} · $village',
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    trLang(
                      widget.lang,
                      'Sending interest does not reserve the land or create a lease — it shares your interest with the landlord.',
                      'रुचि भेजने से ज़मीन आरक्षित नहीं होती और लीज़ नहीं बनती — यह केवल मालिक के साथ आपकी रुचि साझा करता है।',
                      'रुची पाठवल्याने जमीन राखीव होत नाही व लीज होत नाही — ती फक्त मालकांसोबत तुमची रुची शेअर करते.',
                    ),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: monthsCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(
                        trLang(widget.lang, 'Lease Duration (months) *', 'लीज़ अवधि (माह) *',
                            'लीज कालावधी (महिने) *'),
                        hint: trLang(widget.lang, 'e.g. 12', 'जैसे 12', 'उदा. 12')),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => _pickDate((iso) => setDlg(() => startDate = iso),
                        initial: startDate.isEmpty ? null : startDate),
                    child: InputDecorator(
                      decoration: farmerInputDeco(
                          trLang(widget.lang, 'Proposed Start Date *', 'प्रस्तावित शुरुआत तिथि *',
                              'प्रस्तावित सुरुवात तारीख *'),
                          icon: Icons.calendar_month_rounded),
                      child: Text(
                        startDate.isEmpty ? 'mm/dd/yyyy' : startDate,
                        style: GoogleFonts.inter(
                            fontSize: 12,
                            color: startDate.isEmpty
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF0F172A)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: cropCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Intended Crop / Use *', 'उगाने की फसल / उपयोग *',
                          'लागवडीचे पीक / वापर *'),
                      hint: trLang(widget.lang, 'e.g. Onion, soybean, dairy fodder',
                          'जैसे प्याज़, सोयाबीन, दुग्ध चारा', 'उदा. कांदा, सोयाबीन, दुग्ध चारा'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: rentCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(
                        trLang(widget.lang, 'Offered Rent (₹, optional)', 'प्रस्तावित किराया (₹, वैकल्पिक)',
                            'प्रस्तावित भाडे (₹, ऐच्छिक)')),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: rentUnit,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Rent Unit', 'किराया इकाई', 'भाडे एकक')),
                    items: [
                      DropdownMenuItem(
                          value: 'perAcrePerYear',
                          child: Text(trLang(widget.lang, 'Per acre / year', 'प्रति एकड़ / वर्ष', 'प्रति एकर / वर्ष'),
                              style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(
                          value: 'totalPerYear',
                          child: Text(trLang(widget.lang, 'Total / year', 'कुल / वर्ष', 'एकूण / वर्ष'),
                              style: const TextStyle(fontSize: 12))),
                    ],
                    onChanged: (v) => setDlg(() => rentUnit = v ?? 'perAcrePerYear'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: msgCtrl,
                    maxLines: 2,
                    decoration: farmerInputDeco(
                        trLang(widget.lang, 'Message (optional)', 'संदेश (वैकल्पिक)', 'संदेश (ऐच्छिक)')),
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
                    onPressed: (!valid || sending)
                        ? null
                        : () async {
                            setDlg(() => sending = true);
                            final months = int.tryParse(monthsCtrl.text) ?? 12;
                            final offered = double.tryParse(rentCtrl.text);
                            try {
                              await ApiService.createLeaseRequest(
                                listingId: id,
                                durationMonths: months,
                                message: msgCtrl.text.trim(),
                                intendedCrop: cropCtrl.text.trim(),
                                offeredRentRupees:
                                    (offered != null && offered > 0) ? offered : null,
                                offeredRentUnit:
                                    (offered != null && offered > 0) ? rentUnit : null,
                                proposedStartDate: startDate,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                farmerToast(
                                  context,
                                  trLang(
                                    widget.lang,
                                    'Interest sent — the landlord reviews it and can accept your contact request.',
                                    'रुचि भेजी गई — मालिक इसे देखकर संपर्क अनुरोध स्वीकार कर सकते हैं।',
                                    'रुची पाठवली — मालक ती पाहून संपर्क विनंती स्वीकारू शकतात.',
                                  ),
                                  _accent,
                                );
                                setState(() {
                                  _tab = 1;
                                  _reqTab = 'all';
                                });
                                _load();
                              }
                            } on ApiException catch (e) {
                              final isKyc = e.message.toUpperCase().contains('KYC');
                              if (isKyc && ctx.mounted) Navigator.pop(ctx);
                              if (!isKyc) setDlg(() => sending = false);
                              if (!mounted) return;
                              farmerToast(
                                context,
                                isKyc
                                    ? trLang(
                                        widget.lang,
                                        'Complete your identity verification (KYC) to send interest — see Profile.',
                                        'रुचि भेजने के लिए पहचान सत्यापन (KYC) पूरा करें — प्रोफ़ाइल देखें।',
                                        'रुची पाठवण्यासाठी ओळख पडताळणी (KYC) पूर्ण करा — प्रोफाइल पहा.',
                                      )
                                    : e.message,
                                Colors.red.shade700,
                              );
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(sending
                        ? trLang(widget.lang, 'Sending…', 'भेजा जा रहा है…', 'पाठवत आहे…')
                        : trLang(widget.lang, 'Send Interest', 'रुचि भेजें', 'रुची पाठवा')),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    trLang(
                      widget.lang,
                      'No deposit, no advance, no platform payment — everything is settled directly with the landlord.',
                      'कोई डिपॉज़िट, कोई एडवांस, कोई प्लेटफ़ॉर्म भुगतान नहीं — सब कुछ सीधे मालिक के साथ तय होता है।',
                      'कोणतेही डिपॉझिट, आगाऊ किंवा प्लॅटफॉर्म पेमेंट नाही — सर्व काही थेट मालकांसोबत होते.',
                    ),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Aligned 3+2 status filter grid + Create Request — every cell the same
  /// 36 px height, 10 radius and font, so the bar reads as one shape.
  Widget _filterGrid() {
    Widget pill(String key, String label) {
      final selected = _reqTab == key;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _reqTab = key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? _accent : Colors.white,
              border: Border.all(color: selected ? _accent : const Color(0xFFE2E8F0)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: selected ? Colors.white : const Color(0xFF64748B),
              ),
            ),
          ),
        ),
      );
    }

    const gap = SizedBox(width: 8);
    return Column(
      children: [
        Row(children: [
          pill('all', trLang(widget.lang, 'All', 'सभी', 'सर्व')),
          gap,
          pill('pending', trLang(widget.lang, 'Pending', 'लंबित', 'प्रलंबित')),
          gap,
          pill('contacted', trLang(widget.lang, 'Contacted', 'संपर्क हुआ', 'संपर्क झाला')),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          pill('dealDone', trLang(widget.lang, 'Deal Completed', 'सौदा पूरा', 'करार पूर्ण')),
          gap,
          pill('closed', trLang(widget.lang, 'Declined / Withdrawn', 'अस्वीकृत / वापस', 'नाकारलेले / मागे घेतले')),
          gap,
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _showCreateRequestDialog,
              icon: const Icon(Icons.campaign_rounded, size: 14),
              label: Text(trLang(widget.lang, 'Create Request', 'अनुरोध बनाएं', 'विनंती तयार करा')),
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                elevation: 0,
                fixedSize: const Size.fromHeight(36),
                padding: EdgeInsets.zero,
                textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ]),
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
        ],
      ),
    );
  }

  // -------------------------- My Land Requests -----------------------------

  Widget _buildRequests() {
    final grouped = _reqTab == 'all'
        ? _myRequests
        : _myRequests
            .where((r) => (_kStatusGroup[_reqTab] ?? const []).contains(strOf(r, ['status'])))
            .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _filterGrid(),
        const SizedBox(height: 12),
        ..._requirements.map(_requirementCard),
        if (grouped.isEmpty)
          farmerEmptyState(
            Icons.handshake_outlined,
            _reqTab == 'all'
                ? trLang(widget.lang, 'No requests yet — find land and send interest.',
                    'अभी कोई अनुरोध नहीं — ज़मीन खोजें और रुचि भेजें।',
                    'अजून विनंत्या नाहीत — जमीन शोधा व रुची पाठवा.')
                : trLang(widget.lang, 'No $_reqTab requests right now.',
                    'अभी कोई $_reqTab अनुरोध नहीं।', 'सध्या $_reqTab विनंत्या नाहीत.'),
            '',
            _accent,
          )
        else
          ...grouped.map(_requestCard),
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
                child: Row(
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
                    ElevatedButton.icon(
                      onPressed: roomId.isEmpty
                          ? null
                          : () => _openChat(
                                roomId,
                                strOf(Map<String, dynamic>.from(resp), ['landlordName'],
                                    trLang(widget.lang, 'Landlord', 'मालिक', 'मालक')),
                              ),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 12),
                      label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFE2E8F0),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                      ),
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

  Widget _requestCard(Map<String, dynamic> r) {
    final id = strOf(r, ['id', '_id']);
    final status = strOf(r, ['status'], 'pending');
    final title =
        '${r['listingAreaAcres'] != null ? '${_numOrDash(r['listingAreaAcres'])} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')} · ' : ''}${strOf(r, ['listingVillage'], trLang(widget.lang, 'Farmland', 'खेत', 'शेत'))}';
    final meta = <String>[
      if (r['durationMonths'] != null)
        '${r['durationMonths']} ${trLang(widget.lang, 'months', 'माह', 'महिने')}',
      if (strOf(r, ['proposedStartDate']).isNotEmpty)
        '${trLang(widget.lang, 'from', 'से', 'पासून')} ${strOf(r, ['proposedStartDate'])}',
      if (strOf(r, ['intendedCrop']).isNotEmpty) strOf(r, ['intendedCrop']),
      if (r['offeredRentRupees'] is num)
        '${trLang(widget.lang, 'offered', 'प्रस्तावित', 'प्रस्तावित')} ${_inr(r['offeredRentRupees'] as num)}',
    ].join(' · ');
    final outcome = r['outcome'] is Map ? Map<String, dynamic>.from(r['outcome'] as Map) : null;
    final contact =
        r['landlordContact'] is Map ? Map<String, dynamic>.from(r['landlordContact'] as Map) : null;
    final chatRoomId = strOf(r, ['chatRoomId']);

    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title,
                  style: GoogleFonts.inter(
                      fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              if (r['landlordVerified'] == true) _verifiedLandlordChip(),
              if (r['landVerified'] == true) _landDocsChip(),
              farmerStatusChip(_statusLabel(status), _statusColor(status)),
            ],
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 5),
            Row(
              children: [
                const Icon(Icons.schedule_rounded, size: 12, color: Color(0xFF94A3B8)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(meta,
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569))),
                ),
              ],
            ),
          ],
          if (strOf(r, ['message']).isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('“${strOf(r, ['message'])}”',
                style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontStyle: FontStyle.italic,
                    color: const Color(0xFF64748B))),
          ],
          if (outcome != null && outcome['finalRentRupees'] is num) ...[
            const SizedBox(height: 4),
            Text(
              '${trLang(widget.lang, 'Reported closed at', 'रिपोर्ट अनुसार बंद', 'अहवालानुसार बंद')} ${_inr(outcome['finalRentRupees'] as num)}${strOf(r, ['offeredRentUnit']) == 'totalPerYear' ? '/year total' : '/acre/year'} (${trLang(widget.lang, 'user-reported', 'उपयोगकर्ता-रिपोर्ट', 'वापरकर्ता-अहवाल')})',
              style: GoogleFonts.inter(
                  fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF15803D)),
            ),
          ],
          if (strOf(r, ['reason']).isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${trLang(widget.lang, 'Declined', 'अस्वीकृत', 'नाकारलेले')}: ${strOf(r, ['reason'])}',
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFE11D48)),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (contact != null)
                ..._contactActions(
                  contact,
                  chatRoomId,
                  strOf(r, ['landlordName'], trLang(widget.lang, 'Landlord', 'मालिक', 'मालक')),
                ),
              if (status == 'pending')
                OutlinedButton.icon(
                  onPressed: _busyId == id ? null : () => _withdraw(r),
                  icon: const Icon(Icons.cancel_outlined, size: 12),
                  label: Text(trLang(widget.lang, 'Withdraw', 'वापस लें', 'मागे घ्या')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFE11D48),
                    side: const BorderSide(color: Color(0xFFFECDD3)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                ),
              if (status == 'contacted' || status == 'dealDone' || status == 'dismissed')
                OutlinedButton(
                  onPressed: () => _showOutcomeDialog(r),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF334155),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                  child: Text(trLang(widget.lang, 'Update Outcome', 'परिणाम अपडेट करें', 'निकाल अपडेट करा')),
                ),
              if (status == 'dealDone') ...[
                ElevatedButton.icon(
                  onPressed: () => _showRateDialog(r),
                  icon: const Icon(Icons.star_rounded, size: 12),
                  label: Text(trLang(widget.lang, 'Rate landlord', 'मालिक को रेट करें', 'मालकांना रेट द्या')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showReportDialog(r),
                  icon: const Icon(Icons.flag_outlined, size: 12),
                  label: Text(trLang(widget.lang, 'Report', 'रिपोर्ट', 'तक्रार')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF94A3B8),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _contactActions(Map<String, dynamic> contact, String chatRoomId, String title) {
    final phone = strOf(contact, ['phone', 'mobile', 'tel']);
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    return [
      if (digits.isNotEmpty)
        _contactBtn(Icons.call_rounded, trLang(widget.lang, 'Call', 'कॉल', 'कॉल'),
            () => _launch('tel:$digits')),
      if (digits.isNotEmpty)
        _contactBtn(Icons.chat_rounded, 'WhatsApp',
            () => _launch('https://wa.me/${digits.replaceAll('+', '')}')),
      _contactBtn(
        Icons.forum_outlined,
        trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
        chatRoomId.isEmpty ? null : () => _openChat(chatRoomId, title),
      ),
    ];
  }

  Widget _contactBtn(IconData icon, String tooltip, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 14, color: onTap == null ? const Color(0xFFCBD5E1) : _accent),
      ),
    );
  }

  Future<void> _launch(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  void _openChat(String roomId, String title) {
    if (roomId.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChatThreadPage(
        roomId: roomId,
        title: title,
        lang: widget.lang,
        accent: _accent,
      ),
    ));
  }

  Future<void> _withdraw(Map<String, dynamic> r) async {
    final id = strOf(r, ['id', '_id']);
    setState(() => _busyId = id);
    try {
      await ApiService.recordLeaseOutcome(id, outcome: 'withdrawn');
      if (mounted) {
        farmerToast(
            context,
            trLang(widget.lang, 'Request withdrawn.', 'अनुरोध वापस लिया गया।', 'विनंती मागे घेतली.'),
            _accent);
      }
      await _loadRequests();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  // -------- Shared land dialogs (land_connection_dialogs.dart) -------------

  void _showOutcomeDialog(Map<String, dynamic> r) =>
      showLandOutcomeDialog(context, widget.lang, r, onSaved: _loadRequests);

  void _showRateDialog(Map<String, dynamic> r) =>
      showLandRateDialog(context, widget.lang, r);

  void _showReportDialog(Map<String, dynamic> r) =>
      showLandReportDialog(context, widget.lang, r);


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
