// ==========================================================================
// WOMAN HUB PAGE (docs/03) — My Business & Management
// Web parity: /womenHub/businesses (womenhub/MyBusinessesView.tsx) —
// businesses list (search, pause/resume, edit, delete), business form,
// per-business detail: Products CRUD + Customers khata (search, CRUD) +
// per-customer sale/payment records.
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';
import '../../widgets/media_picker_sheet.dart';

class MyBusinessesPage extends StatefulWidget {
  final String lang;
  const MyBusinessesPage({super.key, this.lang = 'en'});

  @override
  State<MyBusinessesPage> createState() => _MyBusinessesPageState();
}

class _MyBusinessesPageState extends State<MyBusinessesPage> {
  static const Color _accent = Color(0xFFD81B60);

  bool _loading = true;
  List<Map<String, dynamic>> _businesses = [];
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
    final rows = await ApiService.getWomenBusinesses(q: _searchCtrl.text.trim());
    if (!mounted) return;
    setState(() {
      _businesses = rows;
      _loadError = ApiService.lastLoadError(ApiService.tagWomenBusinesses);
      _loading = false;
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'My Business & Management', 'मेरा व्यवसाय और प्रबंधन', 'माझा व्यवसाय व व्यवस्थापन'),
      subtitle: trLang(
        widget.lang,
        'Businesses, products & customer khata',
        'व्यवसाय, प्रोडक्ट और ग्राहक खाता',
        'व्यवसाय, प्रोडक्ट व ग्राहक खतावणी',
      ),
      icon: Icons.business_center_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _openBusinessForm(),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(trLang(widget.lang, 'Add Business', 'व्यवसाय जोड़ें', 'व्यवसाय जोडा')),
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: _onSearch,
            decoration: farmerInputDeco(
              trLang(widget.lang, 'Search my businesses…', 'मेरे व्यवसाय खोजें…', 'माझे व्यवसाय शोधा…'),
              icon: Icons.search_rounded,
            ),
          ),
          const SizedBox(height: 10),
          if (_loading)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading businesses…', 'व्यवसाय लोड हो रहे हैं…', 'व्यवसाय लोड होत आहेत…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          else if (_loadError != null && _businesses.isEmpty)
            LoadErrorState(
              message: _loadError!,
              onRetry: _load,
              retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
            )
          else if (_businesses.isEmpty)
            farmerEmptyState(
              Icons.storefront_outlined,
              trLang(widget.lang, 'No businesses yet', 'अभी कोई व्यवसाय नहीं', 'अजून कोणताही व्यवसाय नाही'),
              trLang(
                widget.lang,
                'Add your tiffin service, tailoring, pickle-papad or any home business to manage it here.',
                'अपनी टिफ़िन सेवा, सिलाई, अचार-पापड़ या कोई भी घरेलू व्यवसाय जोड़ें और यहां प्रबंधित करें।',
                'तुमची टिफिन सेवा, शिवणकाम, लोणचे-पापड किंवा कोणताही घरेलू व्यवसाय जोडा व येथे व्यवस्थापित करा.',
              ),
              _accent,
            )
          else
            ..._businesses.map(_businessCard),
        ],
      ),
    );
  }

  Widget _businessCard(Map<String, dynamic> b) {
    final id = strOf(b, ['id', '_id']);
    final status = strOf(b, ['status'], 'active');
    final paused = status == 'paused';
    final busy = _busyId == id;
    return farmerCard(
      borderColor: const Color(0xFFFBCFE8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strOf(b, ['name'], trLang(widget.lang, 'Business', 'व्यवसाय', 'व्यवसाय')),
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                    Text(
                      [
                        strOf(b, ['category']),
                        strOf(b, ['serviceArea', 'area']),
                      ].where((e) => e.isNotEmpty).join(' · '),
                      style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              farmerStatusChip(
                paused ? trLang(widget.lang, 'Paused', 'रुका हुआ', 'थांबवला') : trLang(widget.lang, 'Active', 'सक्रिय', 'सक्रिय'),
                paused ? const Color(0xFFB45309) : const Color(0xFF059669),
              ),
            ],
          ),
          if (strOf(b, ['description']).isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(strOf(b, ['description']),
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 10, height: 1.35, color: const Color(0xFF475569))),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => _BusinessDetailPage(lang: widget.lang, businessId: id, name: strOf(b, ['name'])),
                  ),
                ).then((_) => _load()),
                icon: const Icon(Icons.open_in_new_rounded, size: 12),
                label: Text(trLang(widget.lang, 'Manage', 'प्रबंधित करें', 'व्यवस्थापित करा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() => _busyId = id);
                        try {
                          await ApiService.setWomenBusinessPaused(id, paused: !paused);
                          if (mounted) {
                            farmerToast(
                              context,
                              paused
                                  ? trLang(widget.lang, 'Business resumed.', 'व्यवसाय फिर शुरू हुआ।', 'व्यवसाय पुन्हा सुरू झाला.')
                                  : trLang(widget.lang, 'Business paused.', 'व्यवसाय रोक दिया गया।', 'व्यवसाय थांबवला.'),
                              _accent,
                            );
                          }
                          await _load();
                        } on ApiException catch (e) {
                          if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                        } finally {
                          if (mounted) setState(() => _busyId = null);
                        }
                      },
                icon: Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 12),
                label: Text(paused
                    ? trLang(widget.lang, 'Resume', 'फिर शुरू', 'पुन्हा सुरू')
                    : trLang(widget.lang, 'Pause', 'रोकें', 'थांबवा')),
                style: _smallOutline(),
              ),
              OutlinedButton.icon(
                onPressed: () => _openBusinessForm(existing: b),
                icon: const Icon(Icons.edit_outlined, size: 12),
                label: Text(trLang(widget.lang, 'Edit', 'संपादित करें', 'संपादित करा')),
                style: _smallOutline(),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : () => _deleteBusiness(b),
                icon: const Icon(Icons.delete_outline_rounded, size: 12),
                label: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
                style: _smallOutline(color: const Color(0xFFE11D48)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  ButtonStyle _smallOutline({Color color = const Color(0xFF475569)}) {
    return OutlinedButton.styleFrom(
      foregroundColor: color,
      side: const BorderSide(color: Color(0xFFE2E8F0)),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      textStyle: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  Future<void> _deleteBusiness(Map<String, dynamic> b) async {
    final id = strOf(b, ['id', '_id']);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          trLang(widget.lang, 'Delete "${strOf(b, ['name'])}"? Its products, customers and khata will be removed.',
              '"${strOf(b, ['name'])}" हटाएं? इसके प्रोडक्ट, ग्राहक और खाता हट जाएंगे।',
              '"${strOf(b, ['name'])}" हटवायचा? त्याचे प्रोडक्ट, ग्राहक व खतावणी हटतील.'),
          style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE11D48), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = id);
    try {
      await ApiService.deleteWomenBusiness(id);
      if (mounted) {
        farmerToast(context, trLang(widget.lang, 'Business deleted.', 'व्यवसाय हटाया गया।', 'व्यवसाय हटवला.'), _accent);
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _openBusinessForm({Map<String, dynamic>? existing}) {
    final editing = existing != null;
    final nameCtrl = TextEditingController(text: strOf(existing ?? {}, ['name']));
    final categoryCtrl = TextEditingController(text: strOf(existing ?? {}, ['category']));
    final descCtrl = TextEditingController(text: strOf(existing ?? {}, ['description']));
    final areaCtrl = TextEditingController(text: strOf(existing ?? {}, ['serviceArea', 'area']));
    final daysCtrl = TextEditingController(text: strOf(existing ?? {}, ['workingDays']));
    final timeCtrl = TextEditingController(text: strOf(existing ?? {}, ['workingTime']));
    String photoUrl = strOf(existing ?? {}, ['photoUrl', 'photo']);
    var uploading = false;
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            editing
                ? trLang(widget.lang, 'Edit Business', 'व्यवसाय संपादित करें', 'व्यवसाय संपादित करा')
                : trLang(widget.lang, 'Add Business', 'व्यवसाय जोड़ें', 'व्यवसाय जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  onChanged: (_) => setDlg(() {}),
                  decoration: farmerInputDeco(trLang(widget.lang, 'Business name *', 'व्यवसाय का नाम *', 'व्यवसायाचे नाव *')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: categoryCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Category', 'श्रेणी', 'श्रेणी'),
                    hint: trLang(widget.lang, 'e.g. tiffin/dabba service, tailoring, pickle-papad',
                        'जैसे टिफ़िन/डब्बा सेवा, सिलाई, अचार-पापड़', 'उदा. टिफिन/डबा सेवा, शिवणकाम, लोणचे-पापड'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'What the business does', 'व्यवसाय क्या करता है', 'व्यवसाय काय करतो')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: areaCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Service area', 'सेवा क्षेत्र', 'सेवा क्षेत्र')),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: daysCtrl,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Working days', 'कार्य दिवस', 'कामाचे दिवस'),
                        hint: 'Mon-Sat',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: timeCtrl,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Working time', 'कार्य समय', 'कामाची वेळ'),
                        hint: '8:00-18:00',
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: uploading
                      ? null
                      : () async {
                          // 2026-12-19: both options — system camera or gallery.
                          final picked = await pickImageWithSource(ctx, maxWidth: 1400, maxHeight: 1400);
                          if (picked == null) return;
                          setDlg(() => uploading = true);
                          try {
                            final bytes = await picked.readAsBytes();
                            photoUrl = await ApiService.uploadAvatarImage(bytes: bytes, filename: picked.name);
                            setDlg(() => uploading = false);
                          } catch (e) {
                            setDlg(() => uploading = false);
                            if (ctx.mounted) {
                              farmerToast(ctx,
                                  e is ApiException ? e.message : 'Upload failed', Colors.red.shade700);
                            }
                          }
                        },
                  icon: uploading
                      ? const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.photo_outlined, size: 15),
                  label: Text(photoUrl.isNotEmpty
                      ? trLang(widget.lang, 'Change Photo', 'फोटो बदलें', 'फोटो बदला')
                      : trLang(widget.lang, 'Upload Photo', 'फोटो अपलोड करें', 'फोटो अपलोड करा')),
                  style: _smallOutline(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || nameCtrl.text.trim().isEmpty)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.saveWomenBusiness(
                          {
                            'name': nameCtrl.text.trim(),
                            if (categoryCtrl.text.trim().isNotEmpty) 'category': categoryCtrl.text.trim(),
                            if (descCtrl.text.trim().isNotEmpty) 'description': descCtrl.text.trim(),
                            if (areaCtrl.text.trim().isNotEmpty) 'serviceArea': areaCtrl.text.trim(),
                            if (daysCtrl.text.trim().isNotEmpty) 'workingDays': daysCtrl.text.trim(),
                            if (timeCtrl.text.trim().isNotEmpty) 'workingTime': timeCtrl.text.trim(),
                            if (photoUrl.isNotEmpty) 'photoUrl': photoUrl,
                          },
                          id: editing ? strOf(existing, ['id', '_id']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            editing
                                ? trLang(widget.lang, 'Business updated.', 'व्यवसाय अपडेट हुआ।', 'व्यवसाय अपडेट झाला.')
                                : trLang(widget.lang, 'Business added.', 'व्यवसाय जोड़ा गया।', 'व्यवसाय जोडला.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================================
// Business detail — products + customers khata + records
// ==========================================================================

class _BusinessDetailPage extends StatefulWidget {
  final String lang;
  final String businessId;
  final String name;
  const _BusinessDetailPage({required this.lang, required this.businessId, required this.name});

  @override
  State<_BusinessDetailPage> createState() => _BusinessDetailPageState();
}

class _BusinessDetailPageState extends State<_BusinessDetailPage> {
  static const Color _accent = Color(0xFFD81B60);

  bool _loading = true;
  Map<String, dynamic> _detail = {};
  List<Map<String, dynamic>> _customers = [];
  final _customerSearchCtrl = TextEditingController();

  List<Map<String, dynamic>> get _products => _detail['products'] is List
      ? List<Map<String, dynamic>>.from((_detail['products'] as List).whereType<Map>())
      : <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _customerSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getWomenBusinessDetail(widget.businessId),
      ApiService.getWomenCustomers(widget.businessId),
    ]);
    if (!mounted) return;
    setState(() {
      _detail = results[0] as Map<String, dynamic>;
      _customers = results[1] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  String _rupees(dynamic paisa) => '₹${((paisa is num ? paisa : 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final q = _customerSearchCtrl.text.trim().toLowerCase();
    final visibleCustomers = q.isEmpty
        ? _customers
        : _customers.where((c) {
            return strOf(c, ['name']).toLowerCase().contains(q) ||
                strOf(c, ['phone']).contains(q) ||
                strOf(c, ['area', 'village']).toLowerCase().contains(q);
          }).toList();

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: widget.name.isNotEmpty ? widget.name : trLang(widget.lang, 'Business', 'व्यवसाय', 'व्यवसाय'),
      subtitle: trLang(widget.lang, 'Products & customer khata', 'प्रोडक्ट और ग्राहक खाता', 'प्रोडक्ट व ग्राहक खतावणी'),
      icon: Icons.storefront_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Products
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('${trLang(widget.lang, 'Products', 'प्रोडक्ट', 'प्रोडक्ट')} (${_products.length})',
                                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                          ),
                          TextButton.icon(
                            onPressed: () => _openProductForm(),
                            icon: const Icon(Icons.add_rounded, size: 14),
                            label: Text(trLang(widget.lang, 'Add Product', 'प्रोडक्ट जोड़ें', 'प्रोडक्ट जोडा'),
                                style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold)),
                            style: TextButton.styleFrom(foregroundColor: _accent),
                          ),
                        ],
                      ),
                      if (_products.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            trLang(widget.lang, 'No products yet.', 'अभी कोई प्रोडक्ट नहीं।', 'अजून प्रोडक्ट नाहीत.'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ..._products.map((p) {
                          final pid = strOf(p, ['id', 'productId', '_id']);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 5),
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(strOf(p, ['name'], trLang(widget.lang, 'Product', 'प्रोडक्ट', 'प्रोडक्ट')),
                                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                      Text(
                                        [
                                          if (p['pricePaisa'] is num) _rupees(p['pricePaisa']),
                                          if (p['stock'] != null) '${trLang(widget.lang, 'stock', 'स्टॉक', 'स्टॉक')}: ${p['stock']}',
                                        ].where((e) => e.isNotEmpty).join(' · '),
                                        style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _openProductForm(existing: p),
                                  icon: const Icon(Icons.edit_outlined, size: 15, color: Color(0xFF94A3B8)),
                                  visualDensity: VisualDensity.compact,
                                ),
                                IconButton(
                                  onPressed: () async {
                                    try {
                                      await ApiService.deleteWomenProduct(widget.businessId, pid);
                                      await _load();
                                    } on ApiException catch (e) {
                                      if (!context.mounted) return;
                                      farmerToast(context, e.message, Colors.red.shade700);
                                    }
                                  },
                                  icon: const Icon(Icons.delete_outline_rounded, size: 15, color: Color(0xFFE11D48)),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Customers khata
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('${trLang(widget.lang, 'Customers', 'ग्राहक', 'ग्राहक')} (${_customers.length})',
                                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                          ),
                          TextButton.icon(
                            onPressed: () => _openCustomerForm(),
                            icon: const Icon(Icons.person_add_alt_1_rounded, size: 14),
                            label: Text(trLang(widget.lang, 'Add Customer', 'ग्राहक जोड़ें', 'ग्राहक जोडा'),
                                style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold)),
                            style: TextButton.styleFrom(foregroundColor: _accent),
                          ),
                        ],
                      ),
                      TextField(
                        controller: _customerSearchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Search customer by name, phone or area…',
                              'नाम, फोन या क्षेत्र से ग्राहक खोजें…', 'नाव, फोन किंवा क्षेत्राने ग्राहक शोधा…'),
                          icon: Icons.search_rounded,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (visibleCustomers.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            trLang(widget.lang, 'No customers yet.', 'अभी कोई ग्राहक नहीं।', 'अजून ग्राहक नाहीत.'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ...visibleCustomers.map(_customerTile),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _customerTile(Map<String, dynamic> c) {
    final cid = strOf(c, ['id', 'customerId', '_id']);
    final records = c['records'] is List
        ? List<Map<String, dynamic>>.from((c['records'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final remaining = c['remainingPaisa'] ?? c['balancePaisa'];
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border.all(color: const Color(0xFFF1F5F9)),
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
                    Text(strOf(c, ['name'], trLang(widget.lang, 'Customer', 'ग्राहक', 'ग्राहक')),
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                    Text(
                      [
                        strOf(c, ['phone']),
                        strOf(c, ['area', 'village']),
                        if (remaining is num && remaining > 0) '${trLang(widget.lang, 'due', 'बाकी', 'बाकी')} ${_rupees(remaining)}',
                      ].where((e) => e.isNotEmpty).join(' · '),
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _openCustomerForm(existing: c),
                icon: const Icon(Icons.edit_outlined, size: 15, color: Color(0xFF94A3B8)),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: () async {
                  try {
                    await ApiService.deleteWomenCustomer(widget.businessId, cid);
                    await _load();
                  } on ApiException catch (e) {
                    if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 15, color: Color(0xFFE11D48)),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (records.isNotEmpty) ...[
            const SizedBox(height: 4),
            ...records.take(4).map((r) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${strOf(r, ['date']).split('T').first} · ${strOf(r, ['type'], 'sale')} · ${_rupees(r['amountPaisa'])}${strOf(r, ['note']).isNotEmpty ? ' · ${strOf(r, ['note'])}' : ''}',
                          style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF475569)),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _openRecordForm(cid, existing: r),
                        child: const Icon(Icons.edit_outlined, size: 12, color: Color(0xFF94A3B8)),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () async {
                          try {
                            await ApiService.deleteWomenCustomerRecord(
                                widget.businessId, cid, strOf(r, ['id', 'recordId', '_id']));
                            await _load();
                          } on ApiException catch (e) {
                            if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                          }
                        },
                        child: const Icon(Icons.close_rounded, size: 12, color: Color(0xFFE11D48)),
                      ),
                    ],
                  ),
                )),
          ],
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: () => _openRecordForm(cid),
            icon: const Icon(Icons.add_rounded, size: 12),
            label: Text(trLang(widget.lang, 'Add Record', 'रिकॉर्ड जोड़ें', 'नोंद जोडा')),
            style: OutlinedButton.styleFrom(
              foregroundColor: _accent,
              side: const BorderSide(color: Color(0xFFFBCFE8)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              textStyle: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  void _openProductForm({Map<String, dynamic>? existing}) {
    final editing = existing != null;
    final nameCtrl = TextEditingController(text: strOf(existing ?? {}, ['name']));
    final priceCtrl = TextEditingController(
        text: existing != null && existing['pricePaisa'] is num
            ? '${(existing['pricePaisa'] as num) / 100}'
            : '');
    final stockCtrl = TextEditingController(text: strOf(existing ?? {}, ['stock']));
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            editing
                ? trLang(widget.lang, 'Edit Product', 'प्रोडक्ट संपादित करें', 'प्रोडक्ट संपादित करा')
                : trLang(widget.lang, 'Add Product', 'प्रोडक्ट जोड़ें', 'प्रोडक्ट जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                onChanged: (_) => setDlg(() {}),
                decoration: farmerInputDeco(trLang(widget.lang, 'Product name *', 'प्रोडक्ट का नाम *', 'प्रोडक्टचे नाव *')),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Price (₹)', 'भाव (₹)', 'भाव (₹)')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: stockCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Stock', 'स्टॉक', 'स्टॉक')),
                  ),
                ),
              ]),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || nameCtrl.text.trim().isEmpty)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.saveWomenProduct(
                          widget.businessId,
                          {
                            'name': nameCtrl.text.trim(),
                            if ((double.tryParse(priceCtrl.text) ?? 0) > 0)
                              'pricePaisa': ((double.tryParse(priceCtrl.text) ?? 0) * 100).round(),
                            if (stockCtrl.text.trim().isNotEmpty)
                              'stock': int.tryParse(stockCtrl.text.trim()) ?? stockCtrl.text.trim(),
                          },
                          productId: editing ? strOf(existing, ['id', 'productId', '_id']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  void _openCustomerForm({Map<String, dynamic>? existing}) {
    final editing = existing != null;
    final nameCtrl = TextEditingController(text: strOf(existing ?? {}, ['name']));
    final phoneCtrl = TextEditingController(text: strOf(existing ?? {}, ['phone']));
    final areaCtrl = TextEditingController(text: strOf(existing ?? {}, ['area', 'village']));
    final noteCtrl = TextEditingController(text: strOf(existing ?? {}, ['note']));
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            editing
                ? trLang(widget.lang, 'Edit Customer', 'ग्राहक संपादित करें', 'ग्राहक संपादित करा')
                : trLang(widget.lang, 'Add Customer', 'ग्राहक जोड़ें', 'ग्राहक जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  onChanged: (_) => setDlg(() {}),
                  decoration: farmerInputDeco(trLang(widget.lang, 'Customer name *', 'ग्राहक का नाम *', 'ग्राहकाचे नाव *')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Phone', 'फोन', 'फोन'),
                    hint: trLang(widget.lang, '10-digit mobile', '10 अंकों का मोबाइल', '10 अंकी मोबाइल'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: areaCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Village / area', 'गांव / क्षेत्र', 'गाव / क्षेत्र')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Note', 'नोट', 'टीप'),
                    hint: trLang(widget.lang, 'preferences, credit…', 'पसंद, उधार…', 'आवड, उधार…'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || nameCtrl.text.trim().isEmpty)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.saveWomenCustomer(
                          widget.businessId,
                          {
                            'name': nameCtrl.text.trim(),
                            if (phoneCtrl.text.trim().isNotEmpty) 'phone': phoneCtrl.text.trim(),
                            if (areaCtrl.text.trim().isNotEmpty) 'area': areaCtrl.text.trim(),
                            if (noteCtrl.text.trim().isNotEmpty) 'note': noteCtrl.text.trim(),
                          },
                          customerId: editing ? strOf(existing, ['id', 'customerId', '_id']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  void _openRecordForm(String customerId, {Map<String, dynamic>? existing}) {
    final editing = existing != null;
    String type = strOf(existing ?? {}, ['type'], 'sale');
    String date = strOf(existing ?? {}, ['date']).split('T').first;
    if (date.isEmpty) date = DateTime.now().toIso8601String().substring(0, 10);
    final amountCtrl = TextEditingController(
        text: existing != null && existing['amountPaisa'] is num
            ? '${(existing['amountPaisa'] as num) / 100}'
            : '');
    final costCtrl = TextEditingController(
        text: existing != null && existing['costPaisa'] is num && (existing['costPaisa'] as num) > 0
            ? '${(existing['costPaisa'] as num) / 100}'
            : '');
    final noteCtrl = TextEditingController(text: strOf(existing ?? {}, ['note']));
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            editing
                ? trLang(widget.lang, 'Edit Record', 'रिकॉर्ड संपादित करें', 'नोंद संपादित करा')
                : trLang(widget.lang, 'Add Record', 'रिकॉर्ड जोड़ें', 'नोंद जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Type', 'प्रकार', 'प्रकार')),
                  items: [
                    DropdownMenuItem(value: 'sale', child: Text(trLang(widget.lang, 'Sale', 'बिक्री', 'विक्री'), style: const TextStyle(fontSize: 12))),
                    DropdownMenuItem(value: 'payment', child: Text(trLang(widget.lang, 'Payment received', 'भुगतान प्राप्त', 'पेमेंट जमा'), style: const TextStyle(fontSize: 12))),
                  ],
                  onChanged: (v) => setDlg(() => type = v ?? type),
                ),
                const SizedBox(height: 10),
                Builder(
                  builder: (inner) => InkWell(
                    onTap: () async {
                      final now = DateTime.now();
                      final d = await showDatePicker(
                          context: inner,
                          initialDate: DateTime.tryParse(date) ?? now,
                          firstDate: DateTime(now.year - 2),
                          lastDate: DateTime(now.year + 1));
                      if (d != null) {
                        setDlg(() => date =
                            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                      }
                    },
                    child: InputDecorator(
                      decoration: farmerInputDeco(trLang(widget.lang, 'Date', 'तारीख', 'तारीख'),
                          icon: Icons.calendar_month_rounded),
                      child: Text(date, style: GoogleFonts.inter(fontSize: 12)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setDlg(() {}),
                  decoration: farmerInputDeco(
                      type == 'sale'
                          ? trLang(widget.lang, 'Sale amount (₹) *', 'बिक्री राशि (₹) *', 'विक्री रक्कम (₹) *')
                          : trLang(widget.lang, 'Amount received (₹) *', 'प्राप्त राशि (₹) *', 'जमा रक्कम (₹) *')),
                ),
                if (type == 'sale') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Cost (₹, for profit)', 'लागत (₹, लाभ हेतु)', 'खर्च (₹, नफ्यासाठी)')),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Note', 'नोट', 'टीप')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || (double.tryParse(amountCtrl.text) ?? 0) <= 0)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.saveWomenCustomerRecord(
                          widget.businessId,
                          customerId,
                          {
                            'type': type,
                            'date': date,
                            'amountPaisa': ((double.tryParse(amountCtrl.text) ?? 0) * 100).round(),
                            if (type == 'sale')
                              'costPaisa': ((double.tryParse(costCtrl.text) ?? 0) * 100).round(),
                            if (noteCtrl.text.trim().isNotEmpty) 'note': noteCtrl.text.trim(),
                          },
                          recordId: editing ? strOf(existing, ['id', 'recordId', '_id']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }
}
