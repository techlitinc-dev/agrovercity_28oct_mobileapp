// ==========================================================================
// FARMER PAGE (docs/02) — My Produce / माझे उत्पादन, web `/farmer/lots` parity
// "Post New Produce Lot" form: crop search (crops-suggest catalog), variety,
// quantity, quality grade, expected price, village/taluka, harvest date,
// pickup gate, produce photo upload → POST /v1/market/lots (LotRequest).
// ==========================================================================

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

class MyProducePage extends StatefulWidget {
  final String lang;
  const MyProducePage({super.key, this.lang = 'en'});

  @override
  State<MyProducePage> createState() => _MyProducePageState();
}

class _MyProducePageState extends State<MyProducePage> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _lots = [];

  @override
  void initState() {
    super.initState();
    _loadLots();
  }

  Future<void> _loadLots() async {
    setState(() => _isLoading = true);
    final data = await ApiService.getSellProduceLots();
    if (mounted) {
      setState(() {
        _lots = data;
        _isLoading = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  /// Web parity: ProduceLotsView "Post New Produce Lot" sheet.
  Future<void> _showCreateLotDialog() async {
    final lot = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const PostLotDialog(),
    );
    if (lot != null && mounted) {
      setState(() => _lots.insert(0, lot));
      farmerToast(
        context,
        _t(
          en: 'Produce lot posted — buyers can contact you now.',
          hi: 'फसल लॉट पोस्ट हुआ — खरीदार अब आपसे संपर्क कर सकते हैं।',
          mr: 'शेतमाल लॉट पोस्ट झाला — खरेदीदार आता तुमच्याशी संपर्क करू शकतात.',
        ),
        const Color(0xFFC2410C),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadLots,
      lang: widget.lang,
      title: _t(
        en: 'My Produce (माझे उत्पादन)',
        hi: 'मेरी उपज (My Produce)',
        mr: 'माझे उत्पादन (My Produce)',
      ),
      subtitle: _t(
        en: 'Connect directly with certified APMC Vyaparis & FPOs',
        hi: 'प्रमाणित व्यापारियों व एफपीओ से सीधे जुड़ें',
        mr: 'प्रमाणित व्यापारी व खरेदीदारांशी थेट जोडा व लिलाव करा',
      ),
      icon: Icons.sell_rounded,
      iconColor: const Color(0xFFC2410C),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_lots.length} ${_t(en: 'Active Produce Lots', hi: 'सक्रिय लॉट', mr: 'सक्रिय विक्री लॉट')}',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF334155),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _showCreateLotDialog,
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                label: Text(_t(en: 'Sell New Lot', hi: 'नया लॉट बेचें', mr: 'नवीन लॉट नोंदवा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFC2410C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: Color(0xFFC2410C)),
              ),
            )
          else
            ..._lots.map((lot) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x06000000),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEDD5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.inventory_2_rounded, color: Color(0xFFC2410C), size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strOf(lot, ['crop', 'cropName'], '—'),
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                '${lot['grade'] ?? '—'} • ${lot['quantity'] ?? '—'}',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            strOf(lot, ['status'], 'Active'),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF15803D),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16, color: Color(0xFFF1F5F9)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t(en: 'Farmer Base Rate', hi: 'आधार मूल्य', mr: 'अपेक्षित मूळ भाव'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                              ),
                              Text(
                                strOf(lot, ['expectedRate', 'baseRate'], '—'),
                                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _t(en: 'Top Vyapari Offer', hi: 'सर्वोच्च बोली', mr: 'सर्वोच्च लिलाव बोली'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF15803D), fontWeight: FontWeight.bold),
                              ),
                              Text(
                                strOf(lot, ['highestBid', 'topBid'], 'No bids yet'),
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF15803D),
                                ),
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Text(
                          '${lot['village']} (${lot['pickupDistance'] ?? 'Direct Pickup'})',
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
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
}

// ==========================================
// POST NEW PRODUCE LOT (web ProduceLotsView parity)
// ==========================================

/// Web QUALITY GRADES verbatim.
const _kGrades = [
  ('A', 'Grade A (Export/Premium)'),
  ('B', 'Grade B (Standard)'),
  ('C', 'Grade C (Commercial)'),
  ('Ungraded', 'Ungraded (Field run)'),
];

class PostLotDialog extends StatefulWidget {
  const PostLotDialog({super.key});

  @override
  State<PostLotDialog> createState() => _PostLotDialogState();
}

class _PostLotDialogState extends State<PostLotDialog> {
  static const _accent = Color(0xFFC2410C);

  final _cropCtrl = TextEditingController();
  final _varietyCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '20');
  final _priceCtrl = TextEditingController(text: '0');
  final _villageCtrl = TextEditingController();
  final _pickupCtrl = TextEditingController();

  String _grade = 'A';
  DateTime? _harvestDate;

  List<String> _catalog = [];
  List<String> _matches = [];
  bool _showMatches = false;

  Uint8List? _photoBytes;
  String _photoUrl = '';
  bool _photoBusy = false;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Web loads the full crop catalog once and filters client-side.
    ApiService.cropSuggest('', limit: 100).then((items) {
      if (!mounted) return;
      setState(() {
        _catalog = items
            .map((e) => (e['name'] ?? '').toString())
            .where((e) => e.isNotEmpty)
            .toList();
      });
    });
  }

  @override
  void dispose() {
    _cropCtrl.dispose();
    _varietyCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _villageCtrl.dispose();
    _pickupCtrl.dispose();
    super.dispose();
  }

  void _onCropChanged(String q) {
    final needle = q.trim().toLowerCase();
    setState(() {
      _showMatches = needle.isNotEmpty;
      _matches = needle.isEmpty
          ? []
          : _catalog.where((c) => c.toLowerCase().contains(needle)).take(6).toList();
    });
  }

  Future<void> _pickHarvestDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _harvestDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null) setState(() => _harvestDate = picked);
  }

  String get _harvestIso =>
      _harvestDate == null ? '' : _harvestDate!.toIso8601String().substring(0, 10);

  String get _harvestLabel {
    if (_harvestDate == null) return 'Pick date';
    final d = _harvestDate!;
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _error = 'Photo is larger than 5 MB — please pick a smaller JPEG/PNG.');
        return;
      }
      setState(() {
        _photoBytes = bytes;
        _photoBusy = true;
        _error = null;
      });
      final url = await ApiService.uploadAvatarImage(
        bytes: bytes,
        filename: x.name.isNotEmpty ? x.name : 'lot-photo.jpg',
      );
      if (!mounted) return;
      setState(() {
        _photoUrl = url;
        _photoBusy = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _photoBusy = false;
          _error = 'Photo upload failed — you can still post without a photo.';
        });
      }
    }
  }

  Future<void> _submit() async {
    final crop = _cropCtrl.text.trim();
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
    if (crop.isEmpty) {
      setState(() => _error = 'Crop is required — type to search crops.');
      return;
    }
    if (qty <= 0) {
      setState(() => _error = 'Enter a quantity above zero (quintals).');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final lot = await ApiService.createSellProduceLot({
        'crop': crop,
        if (_varietyCtrl.text.trim().isNotEmpty) 'variety': _varietyCtrl.text.trim(),
        'quantityQuintal': qty,
        'grade': _grade,
        'expectedPricePerQuintal': price,
        if (_pickupCtrl.text.trim().isNotEmpty) 'location': _pickupCtrl.text.trim(),
        if (_villageCtrl.text.trim().isNotEmpty) 'village': _villageCtrl.text.trim(),
        if (_harvestIso.isNotEmpty) 'harvestDate': _harvestIso,
        if (_photoUrl.isNotEmpty) 'photos': [_photoUrl],
        'submitForReview': false,
      });
      if (mounted) Navigator.pop(context, lot);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message.toUpperCase().contains('KYC')
            ? 'Complete your identity verification (KYC) to post produce — your lot was not published.'
            : e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not post the produce lot — please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Post New Produce Lot',
            style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            'List your harvested crop — buyers contact you directly as soon as you post',
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_error != null) ...[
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
                        child: Text(_error!, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF991B1B))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _cropCtrl,
                onChanged: _onCropChanged,
                decoration: farmerInputDeco(
                  'Crop',
                  icon: Icons.grass_rounded,
                ).copyWith(hintText: 'Type to search crops — e.g. Onion, Soybean, कांदा'),
              ),
              if (_showMatches && _matches.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: _matches.map((c) {
                      return InkWell(
                        onTap: () => setState(() {
                          _cropCtrl.text = c;
                          _showMatches = false;
                        }),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Text(c, style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF334155))),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _varietyCtrl,
                decoration: farmerInputDeco('Variety', icon: Icons.eco_rounded)
                    .copyWith(hintText: 'e.g. JS 335, Nashik Red'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco('Quantity (q)', icon: Icons.scale_rounded),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _grade,
                      isDense: true,
                      isExpanded: true,
                      decoration: farmerInputDeco('Quality Grade'),
                      items: _kGrades
                          .map((g) => DropdownMenuItem(
                                value: g.$1,
                                child: Text(g.$2, style: GoogleFonts.inter(fontSize: 10.5), overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _grade = v ?? 'A'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco('Expected Price (₹/q)', icon: Icons.currency_rupee_rounded),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: _pickHarvestDate,
                      borderRadius: BorderRadius.circular(10),
                      child: InputDecorator(
                        decoration: farmerInputDeco('Harvest Date', icon: Icons.calendar_month_rounded),
                        child: Text(
                          _harvestLabel,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: _harvestDate == null ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _villageCtrl,
                decoration: farmerInputDeco('Village / Taluka', icon: Icons.location_on_outlined)
                    .copyWith(hintText: 'e.g. Khed, Niphad'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _pickupCtrl,
                decoration: farmerInputDeco('Pickup Location / Gate', icon: Icons.warehouse_rounded),
              ),
              const SizedBox(height: 10),
              Text('Produce Photo', style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
              const SizedBox(height: 6),
              if (_photoBytes != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(_photoBytes!, height: 110, width: double.infinity, fit: BoxFit.cover),
                ),
              if (_photoBytes != null) const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _photoBusy ? null : _pickPhoto,
                icon: _photoBusy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.upload_rounded, size: 16),
                label: Text(
                  _photoBusy ? 'Uploading…' : (_photoUrl.isNotEmpty ? 'Change Photo' : 'Upload Photo'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: const BorderSide(color: _accent),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'A real photo of your produce gets the most buyer leads.',
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _submit,
          icon: _saving
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.campaign_rounded, size: 16),
          label: Text(
            _saving ? 'Posting…' : 'Post Produce Lot',
            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );
  }
}
