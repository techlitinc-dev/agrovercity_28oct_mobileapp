// ==========================================================================
// LANDLORD PAGE (docs/05) — Post Land Request (land listings management)
// Web parity: /landlord/listings — my listings cards (acres · village ·
// ₹/acre/year · availability · Verified badge), create/edit form
// (village*, district*, areaAcres*, expectedRentRupees* + soil / water /
// irrigation / survey / tenure / notes), live rent price-suggestion helper
// (GET /v1/land/price-suggestion — village required), delete with confirm.
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class PostLandRequestPage extends StatefulWidget {
  final String lang;
  const PostLandRequestPage({super.key, this.lang = 'en'});

  @override
  State<PostLandRequestPage> createState() => _PostLandRequestPageState();
}

class _PostLandRequestPageState extends State<PostLandRequestPage> {
  static const Color _accent = Color(0xFF00897B);

  bool _loading = true;
  List<Map<String, dynamic>> _listings = [];
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ApiService.getMyLandListings();
    if (!mounted) return;
    setState(() {
      _listings = rows;
      _loading = false;
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  bool _matches(Map<String, dynamic> l) {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [
      strOf(l, ['village']),
      strOf(l, ['district']),
      strOf(l, ['surveyNumber', 'gatNumber']),
    ].join(' ').toLowerCase().contains(q);
  }

  Future<void> _deleteListing(Map<String, dynamic> l) async {
    final id = strOf(l, ['id', 'listingId', '_id']);
    final name = strOf(l, ['village'], trLang(widget.lang, 'listing', 'लिस्टिंग', 'लिस्टिंग'));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          trLang(widget.lang, 'Delete listing?', 'लिस्टिंग हटाएं?', 'लिस्टिंग हटवायची?'),
          style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        content: Text(
          trLang(
            widget.lang,
            'Delete the "$name" listing? Lease requests on it will stop.',
            '"$name" लिस्टिंग हटाएं? इस पर आने वाले लीज़ अनुरोध बंद हो जाएंगे।',
            '"$name" लिस्टिंग हटवायची? त्यावरील लीज विनंत्या बंद होतील.',
          ),
          style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              foregroundColor: Colors.white,
              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busyId = id);
    try {
      await ApiService.deleteLandListing(id);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Listing deleted.', 'लिस्टिंग हटाई गई।', 'लिस्टिंग हटवली.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _openForm([Map<String, dynamic>? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ListingFormDialog(lang: widget.lang, existing: existing),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _listings.where(_matches).toList();
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Post Land Request', 'भूमि अनुरोध पोस्ट करें', 'जमीन विनंती पोस्ट करा'),
      subtitle: trLang(
        widget.lang,
        'List your farmland for lease & manage listings',
        'लीज़ हेतु अपनी ज़मीन सूचीबद्ध करें और प्रबंधित करें',
        'लीजसाठी तुमची जमीन नोंदवा व व्यवस्थापित करा',
      ),
      icon: Icons.post_add_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text(trLang(widget.lang, 'New Listing', 'नई लिस्टिंग', 'नवीन लिस्टिंग')),
            style: OutlinedButton.styleFrom(
              foregroundColor: _accent,
              side: const BorderSide(color: Color(0xFFB2DFDB)),
              padding: const EdgeInsets.symmetric(vertical: 10),
              textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 10),
          if (_listings.isNotEmpty)
            TextField(
              controller: _searchCtrl,
              onChanged: _onSearch,
              decoration: farmerInputDeco(
                trLang(widget.lang, 'Search village, district or survey no…', 'गांव, ज़िला या सर्वे नं खोजें…', 'गाव, जिल्हा वा सर्वे क्र. शोधा…'),
                icon: Icons.search_rounded,
              ),
            ),
          if (_listings.isNotEmpty) const SizedBox(height: 10),
          if (_loading)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(
                child: Text(
                  trLang(widget.lang, 'Loading listings…', 'लिस्टिंग लोड हो रही हैं…', 'लिस्टिंग लोड होत आहेत…'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                ),
              ),
            )
          else if (visible.isEmpty)
            farmerEmptyState(
              Icons.landscape_outlined,
              trLang(widget.lang, 'No listings yet', 'अभी कोई लिस्टिंग नहीं', 'अजून लिस्टिंग नाहीत'),
              trLang(
                widget.lang,
                _listings.isEmpty
                    ? 'Post your first land listing and farmers looking for land will find it.'
                    : 'No listings match your search.',
                _listings.isEmpty
                    ? 'अपनी पहली भूमि लिस्टिंग पोस्ट करें, ज़मीन ढूंढ रहे किसान इसे देखेंगे।'
                    : 'आपकी खोज से कोई लिस्टिंग नहीं मिली।',
                _listings.isEmpty
                    ? 'तुमची पहिली जमीन लिस्टिंग पोस्ट करा, जमीन शोधणारे शेतकरी ती पाहतील.'
                    : 'तुमच्या शोधाशी कोणतीही लिस्टिंग जुळत नाही.',
              ),
              _accent,
            )
          else
            ...visible.map(_listingCard),
        ],
      ),
    );
  }

  Widget _listingCard(Map<String, dynamic> l) {
    final id = strOf(l, ['id', 'listingId', '_id']);
    final acres = l['areaAcres'] ?? l['acres'];
    final rent = l['expectedRentRupees'] ?? l['rentRupees'];
    final status = strOf(l, ['status'], 'available');
    final verified = l['verified'] == true ||
        strOf(l, ['landDocumentsStatus']).toLowerCase() == 'verified' ||
        strOf(l, ['verificationStatus']).toLowerCase() == 'verified';
    final busy = _busyId == id;

    return farmerCard(
      borderColor: const Color(0xFFB2DFDB),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              farmerStatusChip(
                status == 'available'
                    ? trLang(widget.lang, 'Available', 'उपलब्ध', 'उपलब्ध')
                    : status.toUpperCase(),
                status == 'available' ? const Color(0xFF059669) : const Color(0xFFB45309),
              ),
              const SizedBox(width: 6),
              if (verified)
                farmerStatusChip(
                  trLang(widget.lang, 'VERIFIED', 'सत्यापित', 'पडताळलेले'),
                  _accent,
                ),
              const Spacer(),
              if (strOf(l, ['surveyNumber', 'gatNumber']).isNotEmpty)
                Text(
                  '${trLang(widget.lang, 'Survey', 'सर्वे', 'सर्वे')} ${strOf(l, ['surveyNumber', 'gatNumber'])}',
                  style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              '${acres is num ? acres : '—'} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')}',
              strOf(l, ['village']),
              strOf(l, ['district']),
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
          const SizedBox(height: 3),
          Text(
            [
              if (rent is num) '₹${rent.round()} ${trLang(widget.lang, 'per acre/year', 'प्रति एकड़/वर्ष', 'प्रति एकर/वर्ष')}',
              if (strOf(l, ['waterSource']).isNotEmpty) strOf(l, ['waterSource']),
              if (l['irrigated'] == true) trLang(widget.lang, 'Irrigated', 'सिंचित', 'सिंचित'),
              if (strOf(l, ['availableFrom']).isNotEmpty)
                '${trLang(widget.lang, 'from', 'से', 'पासून')} ${strOf(l, ['availableFrom']).split('T').first}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _openForm(l),
                  icon: const Icon(Icons.edit_outlined, size: 13),
                  label: Text(trLang(widget.lang, 'Edit', 'संपादित करें', 'संपादित करा')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: const BorderSide(color: Color(0xFFB2DFDB)),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _deleteListing(l),
                  icon: busy
                      ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE11D48)))
                      : const Icon(Icons.delete_outline_rounded, size: 13),
                  label: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFE11D48),
                    side: const BorderSide(color: Color(0xFFFECACA)),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ListingFormDialog extends StatefulWidget {
  final String lang;
  final Map<String, dynamic>? existing;
  const _ListingFormDialog({required this.lang, this.existing});

  @override
  State<_ListingFormDialog> createState() => _ListingFormDialogState();
}

class _ListingFormDialogState extends State<_ListingFormDialog> {
  static const Color _accent = Color(0xFF00897B);
  final _villageCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _acresCtrl = TextEditingController();
  final _rentCtrl = TextEditingController();
  final _surveyCtrl = TextEditingController();
  final _soilCtrl = TextEditingController();
  final _waterCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _irrigated = true;
  bool _saving = false;
  String? _error;
  Map<String, dynamic>? _suggestion;
  bool _suggesting = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _villageCtrl.text = strOf(e, ['village']);
      _districtCtrl.text = strOf(e, ['district']);
      _acresCtrl.text = '${e['areaAcres'] ?? e['acres'] ?? ''}';
      _rentCtrl.text = '${e['expectedRentRupees'] ?? e['rentRupees'] ?? ''}';
      _surveyCtrl.text = strOf(e, ['surveyNumber', 'gatNumber']);
      _soilCtrl.text = strOf(e, ['soilType']);
      _waterCtrl.text = strOf(e, ['waterSource']);
      _notesCtrl.text = strOf(e, ['notes']);
      _irrigated = e['irrigated'] != false;
    } else {
      _districtCtrl.text = 'Nashik';
      _waterCtrl.text = 'Borewell';
    }
  }

  @override
  void dispose() {
    for (final c in [
      _villageCtrl,
      _districtCtrl,
      _acresCtrl,
      _rentCtrl,
      _surveyCtrl,
      _soilCtrl,
      _waterCtrl,
      _notesCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchSuggestion() async {
    final village = _villageCtrl.text.trim();
    final district = _districtCtrl.text.trim();
    final acres = double.tryParse(_acresCtrl.text.trim());
    if (village.isEmpty || district.isEmpty || acres == null || acres <= 0) {
      farmerToast(
        context,
        trLang(widget.lang, 'Enter village, district and acres first.',
            'पहले गांव, ज़िला और एकड़ दर्ज करें।', 'आधी गाव, जिल्हा व एकर टाका.'),
        const Color(0xFF0369A1),
      );
      return;
    }
    setState(() => _suggesting = true);
    final s = await ApiService.getLandPriceSuggestion(
        district: district, village: village, acres: acres);
    if (!mounted) return;
    setState(() {
      _suggestion = s;
      _suggesting = false;
    });
    final suggested = s['suggestedRentRupees'];
    if (suggested is num && suggested > 0) {
      _rentCtrl.text = '${suggested.round()}';
    }
  }

  Future<void> _save() async {
    final village = _villageCtrl.text.trim();
    final district = _districtCtrl.text.trim();
    final acres = double.tryParse(_acresCtrl.text.trim());
    final rent = double.tryParse(_rentCtrl.text.trim());
    if (village.isEmpty) {
      farmerToast(context, trLang(widget.lang, 'Village is required.', 'गांव आवश्यक है।', 'गाव आवश्यक आहे.'), Colors.red.shade700);
      return;
    }
    if (district.isEmpty) {
      farmerToast(context, trLang(widget.lang, 'District is required.', 'ज़िला आवश्यक है।', 'जिल्हा आवश्यक आहे.'), Colors.red.shade700);
      return;
    }
    if (acres == null || acres <= 0) {
      farmerToast(context, trLang(widget.lang, 'Enter a valid area in acres.', 'एकड़ में सही क्षेत्र दर्ज करें।', 'एकरमध्ये योग्य क्षेत्र टाका.'), Colors.red.shade700);
      return;
    }
    if (rent == null || rent <= 0) {
      farmerToast(context, trLang(widget.lang, 'Enter a valid expected rent.', 'सही अपेक्षित किराया दर्ज करें।', 'योग्य अपेक्षित भाडे टाका.'), Colors.red.shade700);
      return;
    }
    setState(() => _saving = true);
    try {
      await ApiService.saveLandListing({
        'village': village,
        'district': district,
        'areaAcres': acres,
        'expectedRentRupees': rent,
        if (_surveyCtrl.text.trim().isNotEmpty) 'surveyNumber': _surveyCtrl.text.trim(),
        if (_soilCtrl.text.trim().isNotEmpty) 'soilType': _soilCtrl.text.trim(),
        if (_waterCtrl.text.trim().isNotEmpty) 'waterSource': _waterCtrl.text.trim(),
        'irrigated': _irrigated,
        if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
      }, listingId: _isEdit ? strOf(widget.existing!, ['id', 'listingId', '_id']) : null);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final suggested = _suggestion?['suggestedRentRupees'];
    final bandMin = _suggestion?['bandMinRupeesPerAcre'];
    final bandMax = _suggestion?['bandMaxRupeesPerAcre'];
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        _isEdit
            ? trLang(widget.lang, 'Edit Listing', 'लिस्टिंग संपादित करें', 'लिस्टिंग संपादित करा')
            : trLang(widget.lang, 'New Land Listing', 'नई भूमि लिस्टिंग', 'नवीन जमीन लिस्टिंग'),
        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _villageCtrl,
              decoration: farmerInputDeco(trLang(widget.lang, 'Village *', 'गांव *', 'गाव *'),
                  hint: trLang(widget.lang, 'e.g. Dindori', 'जैसे दिंडोरी', 'उदा. दिंडोरी')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _districtCtrl,
              decoration: farmerInputDeco(trLang(widget.lang, 'District *', 'ज़िला *', 'जिल्हा *')),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _acresCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Area (acres) *', 'क्षेत्र (एकड़) *', 'क्षेत्र (एकर) *')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _rentCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Expected rent (₹/acre/yr) *', 'अपेक्षित किराया (₹/एकड़/वर्ष) *', 'अपेक्षित भाडे (₹/एकर/वर्ष) *')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _suggesting ? null : _fetchSuggestion,
              icon: _suggesting
                  ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: _accent))
                  : const Icon(Icons.auto_awesome_rounded, size: 14),
              label: Text(trLang(widget.lang, 'Suggest rent from market data', 'बाज़ार डेटा से किराया सुझाएं', 'बाजार डेटामधून भाडे सुचवा')),
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent,
                side: const BorderSide(color: Color(0xFFB2DFDB)),
                textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              ),
            ),
            if (_suggestion != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  suggested is num && suggested > 0
                      ? '${trLang(widget.lang, 'Suggested rent', 'सुझाया गया किराया', 'सुचवलेले भाडे')}: ₹${suggested.round()}/acre ${bandMin is num && bandMax is num ? '(${trLang(widget.lang, 'band', 'सीमा', 'पट्टा')} ₹${bandMin.round()}–₹${bandMax.round()})' : ''}'
                      : trLang(
                          widget.lang,
                          'Not enough leased-listing data for this village yet.',
                          'इस गांव के लिए अभी पर्याप्त लीज़ डेटा नहीं है।',
                          'या गावासाठी अजून पुरेसा लीज डेटा नाही.',
                        ),
                  style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _surveyCtrl,
              decoration: farmerInputDeco(trLang(widget.lang, 'Survey / Gat number', 'सर्वे / गाट नंबर', 'सर्वे / गाट क्रमांक')),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _soilCtrl,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Soil type', 'मिट्टी का प्रकार', 'मातीचा प्रकार')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _waterCtrl,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Water source', 'पानी का स्रोत', 'पाण्याचा स्त्रोत')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _irrigated,
              activeThumbColor: _accent,
              title: Text(
                trLang(widget.lang, 'Irrigated land', 'सिंचित भूमि', 'सिंचित जमीन'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              onChanged: (v) => setState(() => _irrigated = v),
            ),
            TextField(
              controller: _notesCtrl,
              minLines: 2,
              maxLines: 3,
              decoration: farmerInputDeco(trLang(widget.lang, 'Notes', 'टिप्पणियां', 'टीपा'),
                  hint: trLang(widget.lang, 'road access, electricity, crops allowed…', 'सड़क पहुंच, बिजली, अनुमत फसलें…', 'रस्ता प्रवेश, वीज, अनुमत पिके…')),
            ),
          ],
        ),
      ),
      actions: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 6),
            child: Text(
              _error!,
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFE11D48), fontWeight: FontWeight.w600),
            ),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: Colors.white,
            textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: Text(_saving
              ? trLang(widget.lang, 'Saving…', 'सहेजा जा रहा है…', 'जतन होत आहे…')
              : _isEdit
                  ? trLang(widget.lang, 'Save Changes', 'परिवर्तन सहेजें', 'बदल जतन करा')
                  : trLang(widget.lang, 'Post Listing', 'लिस्टिंग पोस्ट करें', 'लिस्टिंग पोस्ट करा')),
        ),
      ],
    );
  }
}
