// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Post Requirement
// Web parity: /seller/demands (SellerDemandsManager) — "Post a Requirement"
// form (Crop*, Variety "Any / optional", Quantity (q)*, Max Price (₹/q),
// Grade A/B/C, Delivery / Pickup Area*, Needed By, Quality Notes / Message,
// direct-settle footer note) + my requirements list with Close. The broker
// "Market Board" tab & /v1/broker/buyer-requirements calls were removed with
// the old web /vyapari menu. API: GET /v1/demands?status=all, POST /v1/demands,
// POST /v1/demands/{id}/close (V4b-V4d). Web payload: {crop, variety,
// quantity, unit:"quintal", qualityGrade, maxPrice, deliveryLocation,
// neededBy, notes} — only crop + quantity are server-required.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';

class PostRequirementPage extends StatefulWidget {
  final String lang;
  const PostRequirementPage({super.key, this.lang = 'en'});

  @override
  State<PostRequirementPage> createState() => _PostRequirementPageState();
}

class _PostRequirementPageState extends State<PostRequirementPage> {
  static const Color _accent = Color(0xFFF57C00);

  /// Subset of the website cropVarieties.ts for the Find Produce chip crops.
  static const Map<String, List<String>> _varieties = {
    'Soybean': ['JS 335', 'JS 9560', 'JS 2034', 'JS 93-05', 'NRC 86'],
    'Onion': ['Nashik Red', 'Agrifound Dark Red', 'Phule Samarth', 'Arka Kalyan'],
    'Wheat': ['Lokwan', 'HD 2967', 'HD 3086', 'GW 322', 'DDK 1029 (Khapli)'],
    'Cotton': ['Bt Cotton BG-II (RCH 659)', 'Bunny Bt', 'NHH 44', 'PKV Hy-2'],
    'Maize': ['DHM 117', 'HQPM 1', 'Pratap QPM 1', 'NK 6240'],
    'Tomato': ['Pusa Ruby', 'Arka Vikas', 'US 440 Hybrid', 'Phule Raja'],
    'Turmeric': ['Salem', 'Rajapuri', 'Krishna', 'Phule Swarupa'],
    'Chilli': ['Byadgi', 'Guntur Sannam', 'Jwala', 'Phule Jyoti'],
  };

  bool _loading = true;
  List<Map<String, dynamic>> _mine = [];
  String? _busyId;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final mine = await ApiService.listMyDemands(status: 'all');
    if (!mounted) return;
    setState(() {
      _mine = mine;
      _loadError = ApiService.lastLoadError(ApiService.tagVyapariDemands);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final open = _mine.where((d) => strOf(d, ['status'], 'open').toLowerCase() == 'open').toList();
    final closed = _mine.where((d) => strOf(d, ['status'], 'open').toLowerCase() != 'open').toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : _loadError != null && _mine.isEmpty
                        ? LoadErrorState(
                            message: _loadError!,
                            onRetry: _load,
                            retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
                          )
                        : _mine.isEmpty
                            ? farmerEmptyState(
                                Icons.post_add_rounded,
                                trLang(widget.lang, 'No requirements posted', 'कोई मांग पोस्ट नहीं',
                                    'कोणतीही मागणी पोस्ट नाही'),
                                trLang(
                                  widget.lang,
                                  'Post what you want to buy — farmers near your delivery area apply with their quantity and price.',
                                  'अपनी खरीद मांग पोस्ट करें — आपके क्षे के किसान मात्रा और भाव के साथ आवेदन करेंगे।',
                                  'तुमची खरेदी मागणी पोस्ट करा — तुमच्या भागातील शेतकरी प्रमाण व भावासह अर्ज करतील.',
                                ),
                                _accent,
                              )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _sectionTitle(trLang(widget.lang, 'Open Requirements (${open.length})',
                                  'खुली मांगें (${open.length})', 'उघड्या मागण्या (${open.length})')),
                              for (final d in open) _reqCard(d),
                              if (closed.isNotEmpty) ...[
                                _sectionTitle(trLang(widget.lang, 'Closed (${closed.length})',
                                    'बंद (${closed.length})', 'बंद (${closed.length})')),
                                for (final d in closed) _reqCard(d),
                              ],
                            ],
                          ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _accent,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(
          trLang(widget.lang, 'Post Requirement', 'मांग पोस्ट करें', 'मागणी पोस्ट करा'),
          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        onPressed: _showPostSheet,
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
      child: Text(
        text,
        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
      ),
    );
  }

  Widget _reqCard(Map<String, dynamic> r) {
    final id = strOf(r, ['id', 'demandId']);
    final crop = strOf(r, ['crop', 'commodity'], '—');
    final variety = strOf(r, ['variety']);
    final qty = numOf(r, ['quantity', 'quantityQuintals']);
    final maxPrice = numOf(r, ['maxPrice', 'targetRate']);
    final grade = strOf(r, ['qualityGrade', 'grade']);
    final location = strOf(r, ['deliveryLocation', 'location']);
    final neededBy = strOf(r, ['neededBy']);
    final notes = strOf(r, ['notes']);
    final status = strOf(r, ['status'], 'open').toLowerCase();
    final isOpen = status == 'open';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: farmerCard(
        borderColor: _accent.withValues(alpha: 0.25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$crop${qty != null ? ' · ${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)} q' : ''}',
                    style: GoogleFonts.inter(
                        fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                farmerStatusChip(status, isOpen ? const Color(0xFF047857) : const Color(0xFF64748B)),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (variety.isNotEmpty) _chip(Icons.spa_outlined, variety),
                if (grade.isNotEmpty)
                  _chip(Icons.grade_rounded,
                      '${trLang(widget.lang, 'Grade', 'ग्रेड', 'ग्रेड')} $grade'),
                if (maxPrice != null && maxPrice > 0)
                  _chip(Icons.currency_rupee_rounded, '${trLang(widget.lang, 'Max', 'अधिकतम', 'कमाल')} ₹${maxPrice.round()}/q'),
                if (location.isNotEmpty) _chip(Icons.place_outlined, location),
                if (neededBy.isNotEmpty) _chip(Icons.event_outlined, neededBy),
              ],
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(notes,
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
            if (isOpen) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF64748B),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  ),
                  onPressed: _busyId == id ? null : () => _close(id),
                  child: Text(
                    trLang(widget.lang, 'Close Requirement', 'मांग बंद करें', 'मागणी बंद करा'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
            // 2026-12-26 (user request): remove/delete a listed requirement —
            // DELETE /v1/demands/{id} (own demands only server-side).
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _busyId == id ? null : () => _deleteRequirement(r),
                icon: Icon(Icons.delete_outline_rounded, size: 14, color: Colors.red.shade600),
                label: Text(
                  trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.red.shade600),
                ),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteRequirement(Map<String, dynamic> d) async {
    final id = strOf(d, ['id', '_id']);
    if (id.isEmpty) return;
    final crop = strOf(d, ['crop'], trLang(widget.lang, 'this requirement', 'यह मांग', 'ही मागणी'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trLang(widget.lang, 'Delete requirement?', 'मांग हटाएं?', 'मागणी हटवायची?'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text(
          trLang(
            widget.lang,
            '"$crop" will be permanently deleted. Applicants will no longer see it.',
            '"$crop" हमेशा के लिए हटा दी जाएगी। आवेदक अब इसे नहीं देख सकेंगे।',
            '"$crop" कायमची हटवली जाईल. अर्जदार आता हे पाहू शकणार नाहीत.',
          ),
          style: GoogleFonts.inter(fontSize: 12),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Back', 'वापस', 'मागे'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = id);
    try {
      await ApiService.deleteDemand(id);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Requirement deleted.', 'मांग हटा दी गई।', 'मागणी हटवली.'),
          const Color(0xFF15803D),
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _close(String id) async {
    setState(() => _busyId = id);
    try {
      await ApiService.closeDemand(id);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Requirement closed — applicants are notified.',
              'मांग बंद हुई — आवेदकों को सूचित किया गया।', 'मागणी बंद झाली — अर्जदारांना कळवले.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, _accent);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _accent),
          const SizedBox(width: 4),
          Text(text,
              style: GoogleFonts.inter(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF7C4A03))),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // "Post a Requirement" — full web-parity form (SellerDemandsManager).
  // ------------------------------------------------------------------
  void _showPostSheet() {
    final cropCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final maxPriceCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final varietyOtherCtrl = TextEditingController();
    String varietyChoice = '';
    String grade = 'A';
    DateTime? neededBy;
    bool busy = false;
    String? error;

    String varietyValue() => varietyChoice == '__other'
        ? varietyOtherCtrl.text.trim()
        : varietyChoice == '__any'
            ? ''
            : varietyChoice;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                  trLang(widget.lang, 'Post a Requirement', 'मांग पोस्ट करें', 'मागणी पोस्ट करा'),
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                ),
                const SizedBox(height: 6),
                Text(
                  trLang(
                    widget.lang,
                    'Farmers near your delivery area see it and apply with their quantity and price.',
                    'आपके डिलीवरी क्षेत्र के पास के किसान इसे देखते हैं और अपनी मात्रा व भाव के साथ आवेदन करते हैं।',
                    'तुमच्या डिलिव्हरी भागातील शेतकरी हे पाहतात आणि त्यांच्या प्रमाण व भावासह अर्ज करतात.',
                  ),
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: cropCtrl,
                  onChanged: (_) {
                    // Crop change invalidates the variety dropdown options.
                    if (varietyChoice != '__other' && varietyChoice.isNotEmpty) {
                      setSheet(() => varietyChoice = '');
                    }
                  },
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Crop *', 'फसल *', 'पीक *'),
                    hint: trLang(widget.lang, 'e.g. Soybean, Onion', 'जैसे सोयाबीन, प्याज़',
                        'उदा. सोयाबीन, कांदा'),
                    icon: Icons.spa_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                Builder(
                  builder: (_) {
                    final cropKey = cropCtrl.text.trim();
                    final known = _varieties.entries
                        .where((e) => e.key.toLowerCase() == cropKey.toLowerCase())
                        .map((e) => e.value)
                        .expand((v) => v)
                        .toList();
                    final options = <String>[
                      trLang(widget.lang, 'Any / optional', 'कोई भी / वैकल्पिक', 'कोणतेही / ऐच्छिक'),
                      ...known,
                      trLang(widget.lang, 'Other (type your own)', 'अन्य (खुद लिखें)', 'इतर (स्वतः लिहा)'),
                    ];
                    final valid = varietyChoice.isEmpty ||
                        varietyChoice == '__any' ||
                        varietyChoice == '__other' ||
                        known.contains(varietyChoice);
                    final selected = valid
                        ? (varietyChoice.isEmpty || varietyChoice == '__any' ? options.first : varietyChoice)
                        : options.first;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: selected,
                          decoration: farmerInputDeco(
                            trLang(widget.lang, 'Variety', 'विविधता', 'वाण'),
                            icon: Icons.category_outlined,
                          ),
                          items: [
                            for (final o in options)
                              DropdownMenuItem(
                                value: o == options.first ? options.first : o,
                                child: Text(o, overflow: TextOverflow.ellipsis),
                              ),
                          ],
                          onChanged: (v) => setSheet(() {
                            if (v == options.first) {
                              varietyChoice = '__any';
                            } else if (v == options.last) {
                              varietyChoice = '__other';
                            } else {
                              varietyChoice = v ?? '';
                            }
                          }),
                        ),
                        if (varietyChoice == '__other') ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: varietyOtherCtrl,
                            decoration: farmerInputDeco(
                              trLang(widget.lang, 'Variety (type your own)', 'विविधता (खुद लिखें)',
                                  'वाण (स्वतः लिहा)'),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Quantity (q) *', 'मात्रा (क्विं.) *', 'प्रमाण (क्विं.) *'),
                    hint: '20',
                    icon: Icons.scale_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: maxPriceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Max Price (₹/q)', 'अधिकतम भाव (₹/क्विं.)', 'कमाल भाव (₹/क्विं.)'),
                    icon: Icons.currency_rupee_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: grade,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Grade', 'ग्रेड', 'ग्रेड'),
                    icon: Icons.grade_rounded,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'A', child: Text('A')),
                    DropdownMenuItem(value: 'B', child: Text('B')),
                    DropdownMenuItem(value: 'C', child: Text('C')),
                  ],
                  onChanged: (v) => setSheet(() => grade = v ?? 'A'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Delivery / Pickup Area *', 'डिलीवरी / पिकअप क्षेत्र *',
                        'डिलिव्हरी / पिकअप भाग *'),
                    hint: trLang(
                        widget.lang, 'e.g. Nashik APMC', 'जैसे नाशिक APMC', 'उदा. नाशिक APMC'),
                    icon: Icons.place_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: neededBy ?? DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setSheet(() => neededBy = picked);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Needed By', 'आवश्यक तिथि', 'आवश्यक तारीख'),
                      icon: Icons.event_outlined,
                    ),
                    child: Text(
                      neededBy == null
                          ? trLang(widget.lang, 'mm/dd/yyyy', 'dd/mm/yyyy', 'dd/mm/yyyy')
                          : '${neededBy!.month.toString().padLeft(2, '0')}/${neededBy!.day.toString().padLeft(2, '0')}/${neededBy!.year}',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: neededBy == null ? const Color(0xFF94A3B8) : const Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Quality Notes / Message', 'गुणवत्ता टिप्पणी / संदेश',
                        'गुणवत्ता टीप / संदेश'),
                    hint: trLang(widget.lang, 'Optional — moisture, packaging, cleaning…',
                        'वैकल्पिक — नमी, पैकिंग, सफाई…', 'ऐच्छिक — ओलावा, पॅकिंग, सफाई…'),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  trLang(
                    widget.lang,
                    'No advance, no escrow, no platform payment — you and the farmer settle everything directly.',
                    'कोई एडवांस, एस्क्रो या प्लेटफॉर्म भुगतान नहीं — आप किसान से सीधे तय करें।',
                    'कोणतेही अ‍ॅडव्हान्स, एस्क्रो किंवा प्लॅटफॉर्म पेमेंट नाही — तुम्ही शेतकऱ्याशी थेट सेटल करा.',
                  ),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: busy
                        ? null
                        : () async {
                            final qty = num.tryParse(qtyCtrl.text.trim());
                            if (cropCtrl.text.trim().isEmpty || qty == null || qty <= 0) {
                              setSheet(() => error = trLang(
                                  widget.lang,
                                  'Crop and quantity are required.',
                                  'फसल और मात्रा आवश्यक हैं।',
                                  'पीक व प्रमाण आवश्यक आहे.'));
                              return;
                            }
                            setSheet(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              final payload = <String, dynamic>{
                                'crop': cropCtrl.text.trim(),
                                'variety': varietyValue(),
                                'quantity': qty,
                                'unit': 'quintal',
                                'qualityGrade': grade,
                                'maxPrice': num.tryParse(maxPriceCtrl.text.trim()) ?? 0,
                                'deliveryLocation': locationCtrl.text.trim(),
                                'neededBy': neededBy == null
                                    ? ''
                                    : '${neededBy!.year}-${neededBy!.month.toString().padLeft(2, '0')}-${neededBy!.day.toString().padLeft(2, '0')}',
                                'notes': notesCtrl.text.trim(),
                              };
                              await ApiService.createDemand(payload);
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                farmerToast(
                                  context,
                                  trLang(
                                    widget.lang,
                                    'Requirement posted — farmers can now apply.',
                                    'मांग पोस्ट हुई — किसान अब आवेदन कर सकते हैं।',
                                    'मागणी पोस्ट झाली — शेतकरी आता अर्ज करू शकतात.',
                                  ),
                                  _accent,
                                );
                              }
                              await _load();
                            } on ApiException catch (e) {
                              setSheet(() {
                                busy = false;
                                error = e.message;
                              });
                            }
                          },
                    child: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            trLang(widget.lang, 'Post Requirement', 'मांग पोस्ट करें', 'मागणी पोस्ट करा'),
                            style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEF6C00), Color(0xFFF57C00), Color(0xFFFB8C00)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 14, 16),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.post_add_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Post Requirement', 'मांग पोस्ट करें', 'मागणी पोस्ट करा'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'My buying requirements', 'मेरी खरीद मांगें',
                          'माझ्या खरेदी मागण्या'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
                    const SizedBox(width: 8),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: Color(0xFF00E676), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text('Live',
                        style: GoogleFonts.inter(
                            fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
