// ==========================================================================
// FARMER PAGE (docs/02) — dedicated page (converted from modal sheet)
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

final List<Map<String, dynamic>> _localLeaseRequests = [];
final List<Map<String, dynamic>> _localLandRequirements = [];

class RentLandPage extends StatefulWidget {
  final String lang;
  const RentLandPage({super.key, this.lang = 'en'});

  @override
  State<RentLandPage> createState() => _RentLandPageState();
}

class _RentLandPageState extends State<RentLandPage> {
  static const Color _accent = Color(0xFF92400E);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _listings = [];
  List<Map<String, dynamic>> _myRequirements = [];
  List<Map<String, dynamic>> _leaseRequests = [];
  List<Map<String, dynamic>> _leases = [];
  bool _usingSample = false;

  static final List<Map<String, dynamic>> _sampleListings = [
    {
      'id': 'demo_l1',
      'acres': 3.5,
      'district': 'Nashik',
      'taluka': 'Dindori',
      'rentPerAcrePerYear': 28000,
      'irrigated': true,
      'soilType': 'Black Cotton Soil',
      'owner': {'name': 'Suresh Patil', 'verified': true},
      'availableFrom': 'Immediate',
    },
    {
      'id': 'demo_l2',
      'acres': 5.0,
      'district': 'Nashik',
      'taluka': 'Kalwan',
      'rentPerAcrePerYear': 22000,
      'irrigated': true,
      'soilType': 'Red Soil',
      'owner': {'name': 'Dattu Bhosale', 'verified': true},
      'availableFrom': 'Next season',
    },
    {
      'id': 'demo_l3',
      'acres': 2.0,
      'district': 'Pune',
      'taluka': 'Junnar',
      'rentPerAcrePerYear': 35000,
      'irrigated': false,
      'soilType': 'Laterite',
      'owner': {'name': 'Vanita Jagtap', 'verified': false},
      'availableFrom': 'Immediate',
    },
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getLandListings(),
      ApiService.getMyLandRequirements(),
      ApiService.getMyLeaseRequests(),
      ApiService.getMyLeases(),
    ]);
    if (!mounted) return;
    setState(() {
      _usingSample = results[0].isEmpty;
      _listings = results[0].isEmpty ? _sampleListings : results[0];
      _myRequirements = [..._localLandRequirements, ...results[1]];
      _leaseRequests = [..._localLeaseRequests, ...results[2]];
      _leases = results[3];
      _loading = false;
    });
  }

  void _showPostRequirementDialog() {
    final areaCtrl = TextEditingController(text: '3');
    final districtCtrl = TextEditingController(text: 'Nashik');
    final talukaCtrl = TextEditingController();
    final rentCtrl = TextEditingController();
    final cropCtrl = TextEditingController();
    var months = 12;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            trLang(widget.lang, 'Post Land Requirement', 'ज़मीन की ज़रूरत पोस्ट करें', 'जमिनीची गरज पोस्ट करा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: areaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Area Needed (Acres)', 'क्षेत्र (एकड़)', 'क्षेत्र (एकर)')),
                ),
                const SizedBox(height: 10),
                TextField(controller: districtCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'District', 'ज़िला', 'जिल्हा'))),
                const SizedBox(height: 10),
                TextField(controller: talukaCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Taluka (optional)', 'तालुका (वैकल्पिक)', 'तालुका (ऐच्छिक)'))),
                const SizedBox(height: 10),
                TextField(
                  controller: rentCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Max Rent ₹/Acre/Year', 'अधिकतम किराया ₹/एकड़/वर्ष', 'कमाल भाडे ₹/एकर/वर्ष')),
                ),
                const SizedBox(height: 10),
                TextField(controller: cropCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Intended Crop', 'उगाने की फसल', 'लागवडीचे पीक'))),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: months,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Duration', 'अवधि', 'कालावधी')),
                  items: const [6, 12, 24, 36, 60]
                      .map((m) => DropdownMenuItem(value: m, child: Text('$m months')))
                      .toList(),
                  onChanged: (v) => setDlg(() => months = v ?? 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: () async {
                final area = double.tryParse(areaCtrl.text) ?? 0;
                final district = districtCtrl.text.trim();
                if (area <= 0 || district.isEmpty) return;
                Navigator.pop(ctx);
                final maxRent = double.tryParse(rentCtrl.text);
                try {
                  await ApiService.createLandRequirement(
                    areaAcres: area,
                    district: district,
                    taluka: talukaCtrl.text.trim(),
                    maxRentPerAcrePerYear: maxRent,
                    durationMonths: months,
                    intendedCrop: cropCtrl.text.trim(),
                  );
                } on ApiException catch (e) {
                  if (e.message.toLowerCase().contains('kyc')) {
                    // Server gates land requests behind identity verification —
                    // surface it instead of storing a phantom local copy.
                    if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                    return;
                  }
                  _localLandRequirements.insert(0, {
                    'id': 'req_${DateTime.now().millisecondsSinceEpoch}',
                    'areaAcres': area,
                    'district': district,
                    'taluka': talukaCtrl.text.trim(),
                    'maxRentPerAcrePerYear': maxRent,
                    'durationMonths': months,
                    'intendedCrop': cropCtrl.text.trim(),
                    'status': 'open',
                  });
                }
                await _load();
                if (mounted) {
                  farmerToast(
                    context,
                    trLang(widget.lang, 'Requirement posted! Landlords will respond.', 'ज़रूरत पोस्ट हुई! मालिक जवाब देंगे।', 'गरज पोस्ट झाली! मालक उत्तर देतील.'),
                    _accent,
                  );
                }
              },
              child: Text(trLang(widget.lang, 'Post', 'पोस्ट करें', 'पोस्ट करा')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showLeaseRequestSheet(Map<String, dynamic> listing) async {
    final id = strOf(listing, ['id', '_id']);
    final isDemo = id.startsWith('demo_');
    final msgCtrl = TextEditingController();
    final cropCtrl = TextEditingController();
    final rentCtrl = TextEditingController();
    var months = 12;
    var sending = false;

    await showModalBottomSheet(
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
                  '${trLang(widget.lang, 'Request Lease', 'लीज़ अनुरोध', 'लीज विनंती')} — ${strOf(listing, ['acres', 'areaAcres'], '?')} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')}, ${strOf(listing, ['taluka', 'district'], '')}',
                  style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: months,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Lease Duration', 'लीज़ अवधि', 'लीज कालावधी')),
                  items: const [6, 12, 24, 36, 60]
                      .map((m) => DropdownMenuItem(value: m, child: Text('$m months')))
                      .toList(),
                  onChanged: (v) => setSheet(() => months = v ?? 12),
                ),
                const SizedBox(height: 10),
                TextField(controller: cropCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Intended Crop', 'उगाने की फसल', 'लागवडीचे पीक'))),
                const SizedBox(height: 10),
                TextField(
                  controller: rentCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Offered Rent ₹/Acre/Year', 'प्रस्तावित किराया ₹/एकड़/वर्ष', 'प्रस्तावित भाडे ₹/एकर/वर्ष')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: msgCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Message to Landlord', 'मालिक को संदेश', 'मालकाला संदेश')),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: sending
                      ? null
                      : () async {
                          setSheet(() => sending = true);
                          final offered = double.tryParse(rentCtrl.text);
                          final req = <String, dynamic>{
                            'id': 'lr_${DateTime.now().millisecondsSinceEpoch}',
                            'listingId': id,
                            'plot': '${strOf(listing, ['acres', 'areaAcres'], '?')} acres • ${strOf(listing, ['taluka', 'district'], '')}',
                            'durationMonths': months,
                            'intendedCrop': cropCtrl.text.trim(),
                            'status': 'pending',
                          };
                          if (!isDemo) {
                            try {
                              await ApiService.createLeaseRequest(
                                listingId: id,
                                durationMonths: months,
                                message: msgCtrl.text.trim(),
                                intendedCrop: cropCtrl.text.trim(),
                                offeredRentRupees: offered,
                              );
                            } on ApiException catch (e) {
                              setSheet(() => sending = false);
                              if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                              return;
                            }
                          }
                          _localLeaseRequests.insert(0, req);
                          await _load();
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Lease request sent to landlord!', 'लीज़ अनुरोध मालिक को भेजा गया!', 'लीज विनंती मालकाकडे पाठवली!'),
                              _accent,
                            );
                          }
                        },
                  icon: sending
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Send Lease Request', 'लीज़ अनुरोध भेजें', 'लीज विनंती पाठवा')),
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
      title: trLang(widget.lang, 'Rent Land (ज़मीन किराए)', 'खेत किराए पर लें', 'शेत जमीन भाड्याने'),
      subtitle: trLang(
        widget.lang,
        'Browse farmland near you, post needs & manage leases',
        'पास की खेती ज़मीन देखें, ज़रूरत पोस्ट करें और लीज़ संभालें',
        'जवळची शेतजमीन पहा, गरज पोस्ट करा व लीज व्यवस्थापित करा',
      ),
      icon: Icons.map_rounded,
      iconColor: _accent,
      scrollable: false,
      child: Column(
        children: [
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Browse Land', 'ज़मीन देखें', 'जमीन पहा'),
              trLang(widget.lang, 'My Needs', 'मेरी ज़रूरतें', 'माझ्या गरजा'),
              trLang(widget.lang, 'My Leases', 'मेरी लीज़', 'माझ्या लीज'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : _tab == 0
                    ? _buildBrowse()
                    : _tab == 1
                        ? _buildRequirements()
                        : _buildLeases(),
          ),
        ],
      ),
    );
  }

  Widget _buildBrowse() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_usingSample) farmerSampleBanner(widget.lang),
        if (_listings.isEmpty)
          farmerEmptyState(
            Icons.map_rounded,
            trLang(widget.lang, 'No land listings', 'कोई ज़मीन नहीं मिली', 'जमीन सापडली नाही'),
            trLang(widget.lang, 'Post your requirement so landlords can find you.', 'अपनी ज़रूरत पोस्ट करें ताकि मालिक आपको ढूंढ सकें।', 'तुमची गरज पोस्ट करा म्हणजे मालक तुम्हाला शोधू शकतील.'),
            _accent,
          )
        else
          ..._listings.map((l) {
            final owner = l['owner'] is Map ? Map<String, dynamic>.from(l['owner'] as Map) : <String, dynamic>{};
            final verified = owner['verified'] == true || l['verified'] == true;
            final irrigated = l['irrigated'] == true || strOf(l, ['irrigation']).toLowerCase().contains('irrig');
            final rent = l['rentPerAcrePerYear'] ?? l['rentPerAcre'] ?? l['rent'];
            return farmerCard(
              borderColor: const Color(0xFFFDE68A),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(Icons.landscape_rounded, color: _accent, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${strOf(l, ['acres', 'areaAcres'], '?')} ${trLang(widget.lang, 'Acres', 'एकड़', 'एकर')} • ${strOf(l, ['taluka', 'district'], '')}',
                              style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                            ),
                            Text(
                              strOf(owner, ['name'], strOf(l, ['ownerName'], trLang(widget.lang, 'Landlord', 'मालिक', 'मालक'))),
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      if (verified) farmerStatusChip(trLang(widget.lang, 'Verified', 'सत्यापित', 'सत्यापित'), const Color(0xFF15803D)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      farmerStatusChip(
                        irrigated
                            ? trLang(widget.lang, 'Irrigated', 'सिंचाई', 'सिंचन')
                            : trLang(widget.lang, 'Rainfed', 'वर्षा आधारित', 'पावसावर अवलंबून'),
                        irrigated ? const Color(0xFF0369A1) : const Color(0xFFB45309),
                      ),
                      if (strOf(l, ['soilType']).isNotEmpty) farmerStatusChip(strOf(l, ['soilType']), const Color(0xFF6D28D9)),
                      farmerStatusChip(
                        '${trLang(widget.lang, 'From', 'से', 'पासून')}: ${strOf(l, ['availableFrom'], trLang(widget.lang, 'Immediate', 'तुरंत', 'लगेच'))}',
                        const Color(0xFF64748B),
                      ),
                    ],
                  ),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        rent != null ? '₹$rent /${trLang(widget.lang, 'acre/yr', 'एकड़/वर्ष', 'एकर/वर्ष')}' : '₹—',
                        style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _showLeaseRequestSheet(l),
                        icon: const Icon(Icons.handshake_rounded, size: 15),
                        label: Text(trLang(widget.lang, 'Request Lease', 'लीज़ अनुरोध', 'लीज विनंती')),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildRequirements() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _showPostRequirementDialog,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text(trLang(widget.lang, 'Post New Land Requirement', 'नई ज़मीन ज़रूरत पोस्ट करें', 'नवीन जमीन गरज पोस्ट करा')),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_myRequirements.isEmpty)
          farmerEmptyState(
            Icons.post_add_rounded,
            trLang(widget.lang, 'No requirements posted', 'कोई ज़रूरत पोस्ट नहीं', 'गरज पोस्ट केलेली नाही'),
            trLang(
              widget.lang,
              'Tell landlords what land you need — they respond directly.',
              'मालिकों को बताएं आपको कैसी ज़मीन चाहिए — वे सीधे जवाब देंगे।',
              'मालकांना सांगा तुम्हाला कोणती जमीन हवी — ते थेट उत्तर देतील.',
            ),
            _accent,
          )
        else
          ..._myRequirements.map((r) {
            return farmerCard(
              borderColor: const Color(0xFFFDE68A),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${strOf(r, ['areaAcres'], '?')} ${trLang(widget.lang, 'Acres', 'एकड़', 'एकर')} — ${strOf(r, ['district'], '')}${strOf(r, ['taluka']).isNotEmpty ? ', ${strOf(r, ['taluka'])}' : ''}',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                        ),
                      ),
                      farmerStatusChip(
                        strOf(r, ['status'], 'open').toUpperCase(),
                        const Color(0xFF15803D),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${trLang(widget.lang, 'Duration', 'अवधि', 'कालावधी')}: ${r['durationMonths'] ?? 12} ${trLang(widget.lang, 'months', 'माह', 'महिने')}'
                    '${r['maxRentPerAcrePerYear'] != null ? ' • ${trLang(widget.lang, 'Max', 'अधिकतम', 'कमाल')} ₹${r['maxRentPerAcrePerYear']}/acre/yr' : ''}'
                    '${strOf(r, ['intendedCrop']).isNotEmpty ? ' • ${strOf(r, ['intendedCrop'])}' : ''}',
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildLeases() {
    final hasAny = _leaseRequests.isNotEmpty || _leases.isNotEmpty;
    if (!hasAny) {
      return farmerEmptyState(
        Icons.description_rounded,
        trLang(widget.lang, 'No leases yet', 'अभी कोई लीज़ नहीं', 'अजून लीज नाही'),
        trLang(
          widget.lang,
          'Request a lease from Browse Land — signed leases appear here.',
          'ब्राउज़ लैंड से लीज़ अनुरोध करें — हस्ताक्षरित लीज़ यहां दिखेंगी।',
          'ब्राउझ लँडमधून लीज विनंती करा — स्वाक्षरीनंतरच्या लीज येथे दिसतील.',
        ),
        _accent,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_leaseRequests.isNotEmpty) ...[
          Text(
            trLang(widget.lang, 'Lease Requests', 'लीज़ अनुरोध', 'लीज विनंत्या'),
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
          ),
          const SizedBox(height: 8),
          ..._leaseRequests.map((r) => farmerCard(
                borderColor: const Color(0xFFFDE68A),
                child: Row(
                  children: [
                    const Icon(Icons.schedule_rounded, color: Color(0xFFB45309), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strOf(r, ['plot', 'listingTitle'], strOf(r, ['listingId'], trLang(widget.lang, 'Land Plot', 'ज़मीन', 'जमीन'))),
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                          ),
                          Text(
                            '${r['durationMonths'] ?? '—'} ${trLang(widget.lang, 'months', 'माह', 'महिने')}${strOf(r, ['intendedCrop']).isNotEmpty ? ' • ${strOf(r, ['intendedCrop'])}' : ''}',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    farmerStatusChip(strOf(r, ['status'], 'pending').toUpperCase(), const Color(0xFFB45309)),
                  ],
                ),
              )),
        ],
        if (_leases.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            trLang(widget.lang, 'Active Leases', 'सक्रिय लीज़', 'सक्रिय लीज'),
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
          ),
          const SizedBox(height: 8),
          ..._leases.map((lease) {
            final id = strOf(lease, ['id', '_id']);
            final rent = lease['rentRupees'] ?? lease['rentAmount'] ?? lease['rent'];
            return farmerCard(
              borderColor: const Color(0xFFA7F3D0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.verified_rounded, color: Color(0xFF15803D), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          strOf(lease, ['plot', 'listingTitle'], trLang(widget.lang, 'Leased Plot', 'लीज़ की गई ज़मीन', 'लीजवरील जमीन')),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                        ),
                      ),
                      farmerStatusChip(strOf(lease, ['status'], 'ACTIVE').toUpperCase(), const Color(0xFF15803D)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${trLang(widget.lang, 'Rent', 'किराया', 'भाडे')}: ${rent != null ? '₹$rent' : '—'} • ${trLang(widget.lang, 'Ends', 'समाप्ति', 'समाप्ती')}: ${strOf(lease, ['endDate'], '—')}',
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final amtCtrl = TextEditingController(text: rent?.toString() ?? '');
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(
                              trLang(widget.lang, 'Pay Rent', 'किराया भरें', 'भाडे भरा'),
                              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            content: TextField(
                              controller: amtCtrl,
                              keyboardType: TextInputType.number,
                              decoration: farmerInputDeco(trLang(widget.lang, 'Amount (₹)', 'राशि (₹)', 'रक्कम (₹)')),
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF15803D), foregroundColor: Colors.white),
                                onPressed: () async {
                                  final amt = double.tryParse(amtCtrl.text) ?? 0;
                                  if (amt <= 0) return;
                                  Navigator.pop(ctx);
                                  final ok = await ApiService.payLeaseRent(id, amountRupees: amt);
                                  if (mounted) {
                                    farmerToast(
                                      context,
                                      ok
                                          ? trLang(widget.lang, 'Rent payment recorded!', 'किराया भुगतान दर्ज हुआ!', 'भाडे पेमेंट नोंदवले!')
                                          : trLang(widget.lang, 'Payment failed — try again', 'भुगतान विफल — फिर कोशिश करें', 'पेमेंट अयशस्वी — पुन्हा प्रयत्न करा'),
                                      ok ? const Color(0xFF15803D) : Colors.red.shade700,
                                    );
                                  }
                                },
                                child: Text(trLang(widget.lang, 'Pay', 'भरें', 'भरा')),
                              ),
                            ],
                          ),
                        );
                      },
                      icon: const Icon(Icons.payments_rounded, size: 15),
                      label: Text(trLang(widget.lang, 'Pay Rent', 'किराया भरें', 'भाडे भरा')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF15803D),
                        foregroundColor: Colors.white,
                        textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}
