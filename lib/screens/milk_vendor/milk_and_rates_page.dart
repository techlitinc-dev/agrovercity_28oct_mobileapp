// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Milk and Rates
// Website parity: /milkSeller/vendor/rates (VendorDesk "rates" tab) — ONE
// scrolling page with three stacked cards: Products (Name + Unit edit,
// Deactivate/Activate), Default rates (per litre) with "Set default rate",
// and Client-specific overrides with "Add override" + the append-only note.
// Rate rows use the live-verified keys: productId, clientId (null = vendor
// default), ratePaisaPerUnit (paisa ÷ 100 = ₹), effectiveFrom (YYYY-MM-DD).
// Clients load with status=all so paused/inactive overrides resolve names
// ("—" only when the client is missing). API: MV14-MV15.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MilkAndRatesPage extends StatefulWidget {
  final String lang;

  /// When true, renders only the three sections (no Scaffold/header) so the
  /// page can live as a tab inside another scaffold.
  final bool embedded;
  const MilkAndRatesPage({super.key, this.lang = 'en', this.embedded = false});

  @override
  State<MilkAndRatesPage> createState() => _MilkAndRatesPageState();
}

class _MilkAndRatesPageState extends State<MilkAndRatesPage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _rates = [];
  List<Map<String, dynamic>> _clients = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getMilkProducts(),
      ApiService.getMilkRates(),
      ApiService.getMilkClients(status: 'all'),
    ]);
    if (!mounted) return;
    setState(() {
      _products = results[0];
      _rates = results[1];
      _clients = results[2];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = RefreshIndicator(
      onRefresh: _load,
      color: _accent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        child: _loading
            ? const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator(color: _accent)),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildProductsSection(),
                  _buildDefaultRatesSection(),
                  _buildOverridesSection(),
                ],
              ),
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF8D6E00), Color(0xFFC68A00), Color(0xFFDAA520)],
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
                child: const Icon(Icons.price_change_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Milk and Rates', 'दूध और भाव', 'दूध व भाव'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Products, default rates & client overrides',
                          'उत्पाद, डिफ़ॉल्ट भाव व ग्राहक भाव', 'उत्पाद, डिफॉल्ट भाव व ग्राहक भाव'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required Widget action,
    required List<Widget> children,
  }) {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                      fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                ),
              ),
              const SizedBox(width: 8),
              action,
            ],
          ),
          const Divider(height: 14, color: Color(0xFFF1F5F9)),
          ...children,
        ],
      ),
    );
  }

  Widget _mutedNote(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(text,
            style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B), height: 1.4)),
      );

  Widget _outlineAction(String label, VoidCallback? onPressed) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: _accent,
          side: BorderSide(color: onPressed == null ? const Color(0xFFE2E8F0) : _accent.withValues(alpha: 0.5)),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        onPressed: onPressed,
        icon: const Icon(Icons.add_rounded, size: 15),
        label: Text(label, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
      );

  // ---------------- Products ----------------

  Widget _buildProductsSection() {
    return _sectionCard(
      title: trLang(widget.lang, 'Products', 'उत्पाद', 'उत्पाद'),
      action: _outlineAction(
        trLang(widget.lang, 'Add product', 'उत्पाद जोड़ें', 'उत्पाद जोडा'),
        _showProductForm,
      ),
      children: [
        if (_products.isEmpty)
          _mutedNote(trLang(
            widget.lang,
            'No products yet — add Milk, Buffalo Milk, Curd, etc.',
            'अभी कोई उत्पाद नहीं — दूध, भैंस का दूध, दही आदि जोड़ें।',
            'अजून उत्पाद नाही — दूध, म्हैसीचे दूध, दही इ. जोडा.',
          ))
        else
          for (var i = 0; i < _products.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF1F5F9)),
            _buildProductRow(_products[i]),
          ],
      ],
    );
  }

  Widget _buildProductRow(Map<String, dynamic> p) {
    final id = strOf(p, ['id', 'productId']);
    final name = strOf(p, ['name'], '—');
    final unitRaw = strOf(p, ['unit'], 'litre');
    final unit = unitRaw.isEmpty ? 'litre' : unitRaw;
    final active = p['active'] != false;
    final busy = _busyId == id;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(Icons.water_drop_rounded,
              size: 20, color: active ? const Color(0xFF059669) : const Color(0xFF94A3B8)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name ($unit)',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: active ? const Color(0xFF1E293B) : const Color(0xFF94A3B8),
                    decoration: active ? TextDecoration.none : TextDecoration.lineThrough,
                  ),
                ),
                if (!active)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: farmerStatusChip(
                        trLang(widget.lang, 'Deactivated', 'निष्क्रिय', 'निष्क्रिय'),
                        Colors.red.shade600),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: trLang(widget.lang, 'Edit product', 'उत्पाद संपादित करें', 'उत्पाद संपादित करा'),
            onPressed: busy ? null : () => _showProductForm(existing: p),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF64748B)),
          ),
          TextButton(
            onPressed: busy ? null : () => _toggleProductActive(p, active),
            style: TextButton.styleFrom(
              foregroundColor: active ? Colors.red.shade600 : const Color(0xFF047857),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            child: Text(
              active
                  ? trLang(widget.lang, 'Deactivate', 'निष्क्रिय करें', 'निष्क्रिय करा')
                  : trLang(widget.lang, 'Activate', 'सक्रिय करें', 'सक्रिय करा'),
              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleProductActive(Map<String, dynamic> p, bool active) async {
    final id = strOf(p, ['id', 'productId']);
    final name = strOf(p, ['name'], '—');
    if (active) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Deactivate product?', 'उत्पाद निष्क्रिय करें?', 'उत्पाद निष्क्रिय करायचे?'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Text(
            trLang(widget.lang, '"$name" will be marked inactive. You can activate it again anytime.',
                '"$name" निष्क्रिय होगा। आप इसे कभी भी फिर सक्रिय कर सकते हैं।', '"$name" निष्क्रिय होईल. तुम्ही कधीही पुन्हा सक्रिय करू शकता.'),
            style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF475569)),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(trLang(widget.lang, 'Deactivate', 'निष्क्रिय', 'निष्क्रिय')),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _busyId = id);
    try {
      await ApiService.saveMilkProduct({'active': !active}, productId: id);
      if (mounted) {
        farmerToast(
          context,
          !active
              ? trLang(widget.lang, 'Product activated.', 'उत्पाद सक्रिय।', 'उत्पाद सक्रिय.')
              : trLang(widget.lang, 'Product deactivated.', 'उत्पाद निष्क्रिय।', 'उत्पाद निष्क्रिय.'),
          !active ? const Color(0xFF047857) : Colors.red.shade600,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showProductForm({Map<String, dynamic>? existing}) {
    final nameCtrl = TextEditingController(text: existing == null ? '' : strOf(existing, ['name']));
    final existingUnit = existing == null ? 'litre' : strOf(existing, ['unit'], 'litre');
    final unitCtrl = TextEditingController(text: existingUnit.isEmpty ? 'litre' : existingUnit);
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            existing != null
                ? trLang(widget.lang, 'Edit product', 'उत्पाद संपादित करें', 'उत्पाद संपादित करा')
                : trLang(widget.lang, 'Add product', 'उत्पाद जोड़ें', 'उत्पाद जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  onChanged: (_) => setDlg(() {}),
                  decoration: farmerInputDeco(trLang(widget.lang, 'Name *', 'नाम *', 'नाव *'),
                      hint: 'Buffalo Milk'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: unitCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Unit', 'इकाई', 'एकक'), hint: 'litre'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the product name.', 'उत्पाद का नाम दर्ज करें।', 'उत्पादाचे नाव टाका.'));
                        return;
                      }
                      final unitText = unitCtrl.text.trim();
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.saveMilkProduct(
                          {'name': name, 'unit': unitText.isEmpty ? 'litre' : unitText},
                          productId: existing != null ? strOf(existing, ['id', 'productId']) : null,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            existing != null
                                ? trLang(widget.lang, 'Product updated', 'उत्पाद अपडेट हुआ', 'उत्पाद अपडेट झाले')
                                : trLang(widget.lang, 'Product added', 'उत्पाद जोड़ा गया', 'उत्पाद जोडले'),
                            const Color(0xFF047857),
                          );
                          await _load();
                        }
                      } on ApiException catch (e) {
                        if (ctx.mounted) {
                          setDlg(() {
                            busy = false;
                            error = e.message;
                          });
                        }
                      }
                    },
              child: Text(busy
                  ? trLang(widget.lang, 'Saving…', 'सहेज रहे हैं…', 'जतवत आहोत…')
                  : trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- Rates ----------------

  List<Map<String, dynamic>> get _defaultRates =>
      _rates.where((r) => strOf(r, ['clientId']).isEmpty).toList();

  List<Map<String, dynamic>> get _overrides =>
      _rates.where((r) => strOf(r, ['clientId']).isNotEmpty).toList();

  String _productName(String productId) {
    if (productId.isEmpty) return '—';
    for (final p in _products) {
      if (strOf(p, ['id', 'productId']) == productId) {
        final n = strOf(p, ['name']);
        if (n.isNotEmpty) return n;
      }
    }
    return '—';
  }

  String _clientName(String clientId, [Map<String, dynamic>? row]) {
    if (clientId.isNotEmpty) {
      for (final c in _clients) {
        if (strOf(c, ['id', 'clientId']) == clientId) {
          final n = strOf(c, ['name']);
          if (n.isNotEmpty) return n;
        }
      }
      final onRow = row == null ? '' : strOf(row, ['clientName']);
      if (onRow.isNotEmpty) return onRow;
    }
    return '—';
  }

  String _groupIndian(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '${parts.join(',')},$last3';
  }

  /// Matches the website's Intl INR currency formatter: paisa ÷ 100, whole
  /// rupees without decimals, non-whole with two decimals (e.g. ₹50, ₹75.50).
  String _ratePerLitreText(num? ratePaisa) {
    final cents = (ratePaisa ?? 0).round();
    final abs = cents.abs();
    final whole = abs ~/ 100;
    final rem = abs % 100;
    final body =
        '${_groupIndian(whole)}${rem == 0 ? '' : '.${rem.toString().padLeft(2, '0')}'}';
    return '₹${cents < 0 ? '-' : ''}$body/L';
  }

  Widget _rateLine(String left, String right) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Text(left,
                  style: GoogleFonts.inter(
                      fontSize: 12.5, fontWeight: FontWeight.w600, color: const Color(0xFF334155))),
            ),
            const SizedBox(width: 8),
            Flexible(
              flex: 6,
              child: Text(
                right,
                textAlign: TextAlign.right,
                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF475569)),
              ),
            ),
          ],
        ),
      );

  Widget _buildDefaultRatesSection() {
    final rows = _defaultRates;
    return _sectionCard(
      title: trLang(widget.lang, 'Default rates (per litre)', 'डिफ़ॉल्ट भाव (प्रति लीटर)', 'डिफॉल्ट भाव (प्रति लिटर)'),
      action: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFE2E8F0),
          disabledForegroundColor: const Color(0xFF94A3B8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        onPressed: _products.isEmpty ? null : () => _showRateForm(initialClientId: ''),
        icon: const Icon(Icons.add_rounded, size: 15),
        label: Text(trLang(widget.lang, 'Set default rate', 'डिफ़ॉल्ट भाव सेट करें', 'डिफॉल्ट भाव सेट करा'),
            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
      ),
      children: [
        if (rows.isEmpty)
          _mutedNote(trLang(
            widget.lang,
            'No default rates yet. Rates are required before deliveries can be billed.',
            'अभी कोई डिफ़ॉल्ट भाव नहीं। डिलीवरी बिल करने से पहले भाव आवश्यक हैं।',
            'अजून डिफॉल्ट भाव नाही. डिलिव्हरीचे बिल करण्यापूर्वी भाव आवश्यक आहेत.',
          ))
        else
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF8FAFC)),
            _rateLine(
              _productName(strOf(rows[i], ['productId'])),
              '${_ratePerLitreText(numOf(rows[i], ['ratePaisaPerUnit']))} · ${trLang(widget.lang, 'from', 'से', 'पासून')} ${strOf(rows[i], ['effectiveFrom', 'effectiveDate'])}',
            ),
          ],
      ],
    );
  }

  Widget _buildOverridesSection() {
    final rows = _overrides;
    final canAdd = _products.isNotEmpty && _clients.isNotEmpty;
    return _sectionCard(
      title: trLang(widget.lang, 'Client-specific overrides', 'ग्राहक-विशिष्ट भाव', 'ग्राहक-विशिष्ट भाव'),
      action: _outlineAction(
        trLang(widget.lang, 'Add override', 'ओवरराइड जोड़ें', 'ओवरराइड जोडा'),
        canAdd
            ? () => _showRateForm(initialClientId: strOf(_clients.first, ['id', 'clientId']))
            : null,
      ),
      children: [
        if (rows.isEmpty)
          _mutedNote(trLang(
            widget.lang,
            'No overrides — every client pays the default product rate.',
            'कोई ओवरराइड नहीं — हर ग्राहक डिफ़ॉल्ट उत्पाद भाव देता है।',
            'ओवरराइड नाही — प्रत्येक ग्राहक डिफॉल्ट उत्पाद भाव देतो.',
          ))
        else
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF8FAFC)),
            _rateLine(
              '${_clientName(strOf(rows[i], ['clientId']), rows[i])} · ${_productName(strOf(rows[i], ['productId']))}',
              '${_ratePerLitreText(numOf(rows[i], ['ratePaisaPerUnit']))} · ${trLang(widget.lang, 'from', 'से', 'पासून')} ${strOf(rows[i], ['effectiveFrom', 'effectiveDate'])}',
            ),
          ],
        const SizedBox(height: 6),
        Text(
          trLang(
            widget.lang,
            'Rate changes never rewrite history — older deliveries keep the rate they were recorded with.',
            'भाव बदलने से इतिहास नहीं बदलता — पुरानी डिलीवरी उसी दर्ज भाव पर रहती हैं।',
            'भाव बदलल्याने इतिहास बदलत नाही — जुनी डिलिव्हरी त्याच दर्ज भावावर राहते.',
          ),
          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
        ),
      ],
    );
  }

  String _isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _mmddyyyy(String iso) {
    final p = iso.split('-');
    if (p.length == 3 && p[0].length == 4) {
      return '${p[1].padLeft(2, '0')}/${p[2].padLeft(2, '0')}/${p[0]}';
    }
    return iso;
  }

  /// Website "Set rate" modal — shared by "Set default rate" (clientId ''
  /// preselected → "— Vendor default —") and "Add override" (first client
  /// preselected). Both preselect the first product like the website.
  void _showRateForm({String initialClientId = ''}) {
    String? productId =
        _products.isEmpty ? null : strOf(_products.first, ['id', 'productId']);
    var clientId = initialClientId;
    final clientIds = _clients.map((c) => strOf(c, ['id', 'clientId'])).toSet();
    if (clientId.isNotEmpty && !clientIds.contains(clientId)) clientId = '';

    final rateCtrl = TextEditingController();
    var effectiveFrom = _isoDay(DateTime.now());
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Set rate', 'भाव सेट करें', 'भाव सेट करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: productId,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Product *', 'उत्पाद *', 'उत्पाद *')),
                  items: [
                    for (final p in _products)
                      if (strOf(p, ['id', 'productId']).isNotEmpty)
                        DropdownMenuItem(
                          value: strOf(p, ['id', 'productId']),
                          child: Text(strOf(p, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                        ),
                  ],
                  onChanged: busy ? null : (v) => setDlg(() => productId = v),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: clientId,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(
                      widget.lang,
                      'Client (leave empty for vendor default)',
                      'ग्राहक (खाली छोड़ें = विक्रेता डिफ़ॉल्ट)',
                      'ग्राहक (रिकामे = विक्रेता डिफॉल्ट)')),
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text(
                          trLang(widget.lang, '— Vendor default —', '— विक्रेता डिफ़ॉल्ट —', '— विक्रेता डिफॉल्ट —'),
                          style: GoogleFonts.inter(fontSize: 12)),
                    ),
                    for (final c in _clients)
                      if (strOf(c, ['id', 'clientId']).isNotEmpty)
                        DropdownMenuItem(
                          value: strOf(c, ['id', 'clientId']),
                          child: Text(strOf(c, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                        ),
                  ],
                  onChanged: busy ? null : (v) => setDlg(() => clientId = v ?? ''),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: rateCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Rate (₹/L) *', 'भाव (₹/ली) *', 'भाव (₹/लि) *'),
                    icon: Icons.currency_rupee_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                Builder(
                  builder: (inner) => InkWell(
                    onTap: busy
                        ? null
                        : () async {
                            final now = DateTime.now();
                            final d = await showDatePicker(
                              context: inner,
                              initialDate: DateTime.tryParse(effectiveFrom) ?? now,
                              firstDate: DateTime(2024),
                              lastDate: DateTime(now.year + 5),
                            );
                            if (d != null) setDlg(() => effectiveFrom = _isoDay(d));
                          },
                    borderRadius: BorderRadius.circular(10),
                    child: InputDecorator(
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Effective from *', 'लागू तिथि *', 'लागू तारीख *'),
                        icon: Icons.calendar_month_rounded,
                      ),
                      child: Text(_mmddyyyy(effectiveFrom),
                          style: GoogleFonts.inter(fontSize: 12.5)),
                    ),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      if (productId == null || productId!.isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Pick a product.', 'उत्पाद चुनें।', 'उत्पाद निवडा.'));
                        return;
                      }
                      final rate = num.tryParse(rateCtrl.text.trim());
                      if (rate == null || rate <= 0) {
                        setDlg(() => error = trLang(widget.lang,
                            'Rate must be more than zero', 'भाव शून्य से अधिक होना चाहिए', 'भाव शून्यापेक्षा जास्त असावा'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'productId': productId,
                          'ratePaisaPerUnit': (rate * 100).round(),
                          'effectiveFrom': effectiveFrom,
                        };
                        if (clientId.isNotEmpty) payload['clientId'] = clientId;
                        await ApiService.addMilkRate(payload);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(context, trLang(widget.lang, 'Rate saved', 'भाव सहेजा गया', 'भाव जतविला'),
                              const Color(0xFF047857));
                          await _load();
                        }
                      } on ApiException catch (e) {
                        if (ctx.mounted) {
                          setDlg(() {
                            busy = false;
                            error = e.message;
                          });
                        }
                      }
                    },
              child: Text(busy
                  ? trLang(widget.lang, 'Saving…', 'सहेज रहे हैं…', 'जतवत आहोत…')
                  : trLang(widget.lang, 'Save rate', 'भाव सहेजें', 'भाव जतन करा')),
            ),
          ],
        ),
      ),
    );
  }
}
