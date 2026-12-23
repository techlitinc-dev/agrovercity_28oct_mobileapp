// ==========================================================================
// LANDLORD PAGE (docs/05) — Post Land Request (land listings management)
// Web parity: /landlord/listings (LandlordListingsView) — my listings cards
// (acres · village · ₹/acre/year · availability · Verified badge) + the
// "Add Land" sheet (Village*/District*/Taluka/State*/Area(acres)*/
// Water Type*(Irrigated|Rainfed)/Expected Rent(₹)*/Rent Unit*(Per acre|Total
// per year)/Available From*/Survey-Gat No.(private)/Water Source/Soil/
// Min-Max Duration/Permitted Crops/Farm Land Photo(optional)/Notes, submit
// "List Land") → POST /v1/land/listings (LandListingIn — village, district,
// areaAcres, expectedRentRupees required). Photo → POST /v1/uploads →
// photos:[url]. Live rent price-suggestion helper kept. KYC-gated create
// surfaces the verbatim server message (web: "Complete your identity
// verification (KYC) to list farmland.").
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';
import '../../widgets/media_picker_sheet.dart';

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
  String? _loadError;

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
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final rows = await ApiService.getMyLandListings();
    if (!mounted) return;
    setState(() {
      _listings = rows;
      _loadError = ApiService.lastLoadError(ApiService.tagLandlordListings);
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
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _AddLandSheet(lang: widget.lang, existing: existing),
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
            label: Text(trLang(widget.lang, 'Add Land', 'भूमि जोड़ें', 'जमीन जोडा')),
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
          else if (_loadError != null && _listings.isEmpty)
            LoadErrorState(
              message: _loadError!,
              onRetry: _load,
              retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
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

class _AddLandSheet extends StatefulWidget {
  final String lang;
  final Map<String, dynamic>? existing;
  const _AddLandSheet({required this.lang, this.existing});

  @override
  State<_AddLandSheet> createState() => _AddLandSheetState();
}

class _AddLandSheetState extends State<_AddLandSheet> {
  static const Color _accent = Color(0xFF00897B);

  final _villageCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _talukaCtrl = TextEditingController();
  // Empty by default (2026-12-17) — the landlord types the state; no
  // hardcoded "Maharashtra" is shown or submitted silently.
  final _stateCtrl = TextEditingController();
  final _acresCtrl = TextEditingController();
  final _rentCtrl = TextEditingController();
  final _surveyCtrl = TextEditingController();
  final _waterCtrl = TextEditingController();
  final _soilCtrl = TextEditingController();
  final _minDurCtrl = TextEditingController();
  final _maxDurCtrl = TextEditingController();
  final _cropsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _waterType = 'Irrigated'; // Irrigated | Rainfed → irrigated bool
  String _rentUnit = 'perAcrePerYear'; // perAcrePerYear | totalPerYear
  DateTime? _availableFrom;
  String _photoUrl = '';
  bool _uploading = false;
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
      _talukaCtrl.text = strOf(e, ['taluka']);
      _stateCtrl.text = strOf(e, ['state']);
      _acresCtrl.text = '${e['areaAcres'] ?? e['acres'] ?? ''}';
      _rentCtrl.text = '${e['expectedRentRupees'] ?? e['rentRupees'] ?? ''}';
      _surveyCtrl.text = strOf(e, ['surveyNumber', 'gatNumber']);
      _waterCtrl.text = strOf(e, ['waterSource']);
      _soilCtrl.text = strOf(e, ['soilType']);
      _minDurCtrl.text = '${e['minDurationMonths'] ?? ''}';
      _maxDurCtrl.text = '${e['maxDurationMonths'] ?? ''}';
      _cropsCtrl.text = strOf(e, ['permittedCrops']);
      _notesCtrl.text = strOf(e, ['notes']);
      _waterType = e['irrigated'] == false ? 'Rainfed' : 'Irrigated';
      _rentUnit = strOf(e, ['rentUnit'], 'perAcrePerYear');
      _photoUrl = (e['photos'] is List && (e['photos'] as List).isNotEmpty)
          ? (e['photos'] as List).first.toString()
          : '';
      final af = strOf(e, ['availableFrom']);
      if (af.isNotEmpty) _availableFrom = DateTime.tryParse(af);
    }
    // Create mode: every field starts empty (2026-12-17) — no hardcoded
    // district or water source is shown or submitted.
  }

  @override
  void dispose() {
    for (final c in [
      _villageCtrl, _districtCtrl, _talukaCtrl, _stateCtrl, _acresCtrl,
      _rentCtrl, _surveyCtrl, _waterCtrl, _soilCtrl, _minDurCtrl,
      _maxDurCtrl, _cropsCtrl, _notesCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchSuggestion() async {
    final village = _villageCtrl.text.trim();
    final district = _districtCtrl.text.trim();
    final acres = double.tryParse(_acresCtrl.text.trim());
    if (village.length < 2 || acres == null || acres <= 0) {
      farmerToast(
        context,
        trLang(widget.lang, 'Enter village and acres first (e.g. Dindori, 2).',
            'पहले गांव और एकड़ दर्ज करें (जैसे दिंडोरी, 2)।', 'आधी गाव व एकर टाका (उदा. दिंडोरी, 2).'),
        const Color(0xFF0369A1),
      );
      return;
    }
    setState(() => _suggesting = true);
    try {
      final s = await ApiService.getLandPriceSuggestion(district: district, village: village, acres: acres);
      if (!mounted) return;
      final suggested = s['suggestedRentRupees'];
      setState(() {
        _suggestion = s;
        _suggesting = false;
      });
      if (suggested is num && suggested > 0) {
        _rentCtrl.text = '${suggested.round()}';
      } else {
        farmerToast(
          context,
          trLang(widget.lang, 'No lease market data for this village yet — enter your expected rent.',
              'इस गांव के लिए अभी कोई लीज़ मार्केट डेटा नहीं — अपना अपेक्षित किराया दर्ज करें।',
              'या गावासाठी अजून लीज मार्केट डेटा नाही — अपेक्षित भाडे टाका.'),
          const Color(0xFF0369A1),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _suggesting = false);
      farmerToast(context, e.message, const Color(0xFFB91C1C));
    }
  }

  Future<void> _pickPhoto(StateSetter setSheet) async {
    // 2026-12-19: both options — system camera or gallery.
    final picked = await pickImageWithSource(context, maxWidth: 1400, maxHeight: 1400);
    if (picked == null) return;
    setSheet(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final url = await ApiService.uploadAvatarImage(bytes: bytes, filename: picked.name);
      setSheet(() {
        _uploading = false;
        _photoUrl = url;
      });
    } catch (e) {
      setSheet(() => _uploading = false);
      if (mounted) {
        farmerToast(context, e is ApiException ? e.message : 'Upload failed', Colors.red.shade700);
      }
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
    if (_stateCtrl.text.trim().isEmpty) {
      farmerToast(context, trLang(widget.lang, 'State is required.', 'राज्य आवश्यक है।', 'राज्य आवश्यक आहे.'), Colors.red.shade700);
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
    final minDur = int.tryParse(_minDurCtrl.text.trim());
    final maxDur = int.tryParse(_maxDurCtrl.text.trim());
    setState(() => _saving = true);
    try {
      await ApiService.saveLandListing({
        'village': village,
        'district': district,
        if (_talukaCtrl.text.trim().isNotEmpty) 'taluka': _talukaCtrl.text.trim(),
        'state': _stateCtrl.text.trim(),
        'areaAcres': acres,
        'irrigated': _waterType == 'Irrigated',
        'expectedRentRupees': rent,
        'rentUnit': _rentUnit,
        if (_availableFrom != null)
          'availableFrom':
              '${_availableFrom!.year}-${_availableFrom!.month.toString().padLeft(2, '0')}-${_availableFrom!.day.toString().padLeft(2, '0')}',
        if (_surveyCtrl.text.trim().isNotEmpty) 'surveyNumber': _surveyCtrl.text.trim(),
        if (_waterCtrl.text.trim().isNotEmpty) 'waterSource': _waterCtrl.text.trim(),
        if (_soilCtrl.text.trim().isNotEmpty) 'soilType': _soilCtrl.text.trim(),
        if (minDur != null && minDur > 0) 'minDurationMonths': minDur,
        if (maxDur != null && maxDur > 0) 'maxDurationMonths': maxDur,
        if (_cropsCtrl.text.trim().isNotEmpty) 'permittedCrops': _cropsCtrl.text.trim(),
        if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
        if (_photoUrl.isNotEmpty) 'photos': [_photoUrl],
      }, listingId: _isEdit ? strOf(widget.existing!, ['id', 'listingId', '_id']) : null);
      if (!mounted) return;
      Navigator.pop(context, true);
      farmerToast(
        context,
        trLang(
          widget.lang,
          _isEdit ? 'Listing updated.' : 'Land listed — it is live once identity KYC and moderation rules pass.',
          _isEdit ? 'लिस्टिंग अपडेट हुई।' : 'भूमि सूचीबद्ध — पहचान KYC और मॉडरेशन पूर्ण होते ही लाइव होगी।',
          _isEdit ? 'लिस्टिंग अपडेट झाली.' : 'जमीन नोंदवली — ओळख KYC व मॉडरेशन पूर्ण होताच लाइव होईल.',
        ),
        _accent,
      );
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
    return StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _isEdit
                    ? trLang(widget.lang, 'Edit Listing', 'लिस्टिंग संपादित करें', 'लिस्टिंग संपादित करा')
                    : trLang(widget.lang, 'Add Land', 'भूमि जोड़ें', 'जमीन जोडा'),
                style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _villageCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Village *', 'गांव *', 'गाव *'),
                  hint: trLang(widget.lang, 'e.g. Dindori', 'जैसे दिंडोरी', 'उदा. दिंडोरी'),
                  icon: Icons.location_on_outlined,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _districtCtrl,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'District *', 'ज़िला *', 'जिल्हा *'),
                        icon: Icons.map_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _talukaCtrl,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Taluka', 'तालुका', 'तालुका'),
                        icon: Icons.account_balance_outlined,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _stateCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'State', 'राज्य', 'राज्य'),
                  hint: trLang(widget.lang, 'e.g. Maharashtra', 'जैसे महाराष्ट्र', 'उदा. महाराष्ट्र'),
                  icon: Icons.flag_outlined,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _acresCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Area (acres) *', 'क्षेत्र (एकड़) *', 'क्षेत्र (एकर) *'),
                  hint: '2',
                  icon: Icons.crop_square_outlined,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _waterType,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Water Type *', 'पानी का प्रकार *', 'पाण्याचा प्रकार *'),
                  icon: Icons.water_drop_outlined,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'Irrigated',
                    child: Text(trLang(widget.lang, 'Irrigated', 'सिंचित', 'सिंचित'),
                        style: GoogleFonts.inter(fontSize: 12)),
                  ),
                  DropdownMenuItem(
                    value: 'Rainfed',
                    child: Text(trLang(widget.lang, 'Rainfed', 'बारी', 'पावसावलंबी'),
                        style: GoogleFonts.inter(fontSize: 12)),
                  ),
                ],
                onChanged: (v) => setSheet(() => _waterType = v ?? 'Irrigated'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _rentCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Expected Rent (₹) *', 'अपेक्षित किराया (₹) *', 'अपेक्षित भाडे (₹) *'),
                  hint: '8000',
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _rentUnit,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Rent Unit *', 'किराया इकाई *', 'भाडे एकक *'),
                  icon: Icons.calendar_month_outlined,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'perAcrePerYear',
                    child: Text(trLang(widget.lang, 'Per acre / year', 'प्रति एकड़ / वर्ष', 'प्रति एकर / वर्ष'),
                        style: GoogleFonts.inter(fontSize: 12)),
                  ),
                  DropdownMenuItem(
                    value: 'totalPerYear',
                    child: Text(trLang(widget.lang, 'Total / year', 'कुल / वर्ष', 'एकूण / वर्ष'),
                        style: GoogleFonts.inter(fontSize: 12)),
                  ),
                ],
                onChanged: (v) => setSheet(() => _rentUnit = v ?? 'perAcrePerYear'),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: _availableFrom ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (picked != null) setSheet(() => _availableFrom = picked);
                },
                borderRadius: BorderRadius.circular(10),
                child: InputDecorator(
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Available From *', 'उपलब्ध तिथि *', 'उपलब्ध तारीख *'),
                    icon: Icons.event_available_outlined,
                  ),
                  child: Text(
                    _availableFrom == null
                        ? 'mm/dd/yyyy'
                        : '${_availableFrom!.month.toString().padLeft(2, '0')}/${_availableFrom!.day.toString().padLeft(2, '0')}/${_availableFrom!.year}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: _availableFrom == null ? const Color(0xFF94A3B8) : const Color(0xFF1E293B),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _surveyCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Survey/Gat No. (private)', 'सर्वे/गाट नं. (निजी)', 'सर्वे/गाट क्र. (खासगी)'),
                  hint: trLang(widget.lang, 'Never shown publicly', 'सार्वजनिक रूप से कभी नहीं दिखाया जाता', 'सार्वजनिकपणे कधीही दाखवले जात नाही'),
                  icon: Icons.pin_outlined,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _waterCtrl,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Water Source', 'पानी का स्रोत', 'पाण्याचा स्त्रोत'),
                        icon: Icons.water_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _soilCtrl,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Soil', 'मिट्टी', 'माती'),
                        icon: Icons.grass_outlined,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _minDurCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Min Duration (months)', 'न्यूनतम अवधि (माह)', 'किमान कालावधी (महिने)'),
                        hint: '0',
                        icon: Icons.timelapse_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _maxDurCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Max Duration (months)', 'अधिकतम अवधि (माह)', 'कमाल कालावधी (महिने)'),
                        hint: '0',
                        icon: Icons.timelapse_outlined,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _cropsCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Permitted Crops / Restrictions', 'अनुमत फसलें / प्रतिबंध', 'अनुमत पिके / निर्बंध'),
                  icon: Icons.spa_outlined,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _uploading ? null : () => _pickPhoto(setSheet),
                      icon: _uploading
                          ? const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.photo_outlined, size: 15),
                      label: Text(
                        _uploading
                            ? trLang(widget.lang, 'Uploading…', 'अपलोड हो रहा…', 'अपलोड होत आहे…')
                            : _photoUrl.isNotEmpty
                                ? trLang(widget.lang, 'Change Farm Land Photo', 'फ़ार्म लैंड फोटो बदलें', 'फार्म लँड फोटो बदला')
                                : trLang(widget.lang, 'Upload Farm Land Photo', 'फ़ार्म लैंड फोटो अपलोड करें', 'फार्म लँड फोटो अपलोड करा'),
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _accent,
                        side: const BorderSide(color: Color(0xFFB2DFDB)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  if (_photoUrl.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        _photoUrl,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        errorBuilder: (ctx, err, st) => const Icon(Icons.broken_image_outlined, size: 20),
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                trLang(widget.lang, 'Farm Land Photo (optional)', 'फ़ार्म लैंड फोटो (वैकल्पिक)', 'फार्म लँड फोटो (ऐच्छिक)'),
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesCtrl,
                minLines: 2,
                maxLines: 3,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Notes', 'टिप्पणियां', 'टीपा'),
                  hint: trLang(widget.lang, 'road access, electricity, crops allowed…', 'सड़क पहुंच, बिजली, अनुमत फसलें…', 'रस्ता प्रवेश, वीज, अनुमत पिके…'),
                ),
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
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: GoogleFonts.inter(fontSize: 11, color: Colors.red.shade700)),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : () => _save(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    textStyle: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(_saving
                      ? trLang(widget.lang, 'Saving…', 'सहेजा जा रहा है…', 'जतन होत आहे…')
                      : _isEdit
                          ? trLang(widget.lang, 'Save Changes', 'परिवर्तन सहेजें', 'बदल जतन करा')
                          : trLang(widget.lang, 'List Land', 'भूमि सूचीबद्ध करें', 'जमीन नोंदवा')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
