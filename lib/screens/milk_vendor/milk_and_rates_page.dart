// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Milk and Rates
// Web parity: /milkSeller/vendor/rates — products (Cow/Buffalo milk) with
// deactivate/reactivate, and append-only rate rules with effective-from
// chips. API: MV14-MV15.
// 2026-12-19: the Add-rate form was rebuilt to the website's full shape
// (Product* / Client "— Vendor default —" / Rate ₹/L* / Effective from*)
// and posts the live-verified contract — the old {productName,
// ratePerLiterRupees} payload crashed the server with a 500 (gapmodule0
// #43); the server requires {productId, ratePaisaPerUnit, effectiveFrom,
// clientId?}.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MilkAndRatesPage extends StatefulWidget {
  final String lang;

  /// When true, renders only the tab pills + list body + action button (no
  /// Scaffold/header/FAB) so the page can live as a tab inside the Vendor Desk.
  final bool embedded;
  const MilkAndRatesPage({super.key, this.lang = 'en', this.embedded = false});

  @override
  State<MilkAndRatesPage> createState() => _MilkAndRatesPageState();
}

class _MilkAndRatesPageState extends State<MilkAndRatesPage> {
  static const Color _accent = Color(0xFFC68A00);

  int _tab = 0;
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
      ApiService.getMilkClients(),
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
    final tabPills = farmerTabPills(
      tabs: [
        trLang(widget.lang, 'Products (${_products.length})', 'उत्पाद (${_products.length})', 'उत्पाद (${_products.length})'),
        trLang(widget.lang, 'Rates (${_rates.length})', 'भाव (${_rates.length})', 'भाव (${_rates.length})'),
      ],
      selected: _tab,
      color: _accent,
      onTap: (i) => setState(() => _tab = i),
    );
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
            : _tab == 0 ? _buildProducts() : _buildRates(),
      ),
    );
    if (widget.embedded) {
      return Column(
        children: [
          tabPills,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                onPressed: _tab == 0 ? _showProductForm : _showRateForm,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(
                  _tab == 0
                      ? trLang(widget.lang, 'Add product', 'उत्पाद जोड़ें', 'उत्पाद जोडा')
                      : trLang(widget.lang, 'Add Rate', 'भाव जोड़ें', 'भाव जोडा'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          tabPills,
          Expanded(child: body),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _accent,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(
          _tab == 0
              ? trLang(widget.lang, 'Add Milk', 'दूध जोड़ें', 'दूध जोडा')
              : trLang(widget.lang, 'Add Rate', 'भाव जोड़ें', 'भाव जोडा'),
          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        onPressed: _tab == 0 ? _showProductForm : _showRateForm,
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
                      trLang(widget.lang, 'Products & append-only rate rules', 'उत्पाद व भाव नियम', 'उत्पाद व भाव नियम'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProducts() {
    if (_products.isEmpty) {
      return farmerEmptyState(
        Icons.water_drop_outlined,
        trLang(widget.lang, 'No milk products yet', 'अभी कोई दूध उत्पाद नहीं', 'अजून कोणतेही दूध उत्पाद नाही'),
        trLang(widget.lang, 'Add Cow / Buffalo milk with its default rate.',
            'गाय / भैंस का दूध जोड़ें।', 'गाय / म्हैस दूध जोडा.'),
        _accent,
      );
    }
    return Column(
      children: [
        for (final p in _products) _buildProductCard(p),
      ],
    );
  }

  Widget _buildProductCard(Map<String, dynamic> p) {
    final id = strOf(p, ['id', 'productId']);
    final name = strOf(p, ['name', 'milkType'], '—');
    final rate = numOf(p, ['ratePerLiterRupees', 'rate', 'defaultRate']);
    final active = p['active'] != false;
    return farmerCard(
      borderColor: active ? _accent.withValues(alpha: 0.25) : const Color(0xFFE2E8F0),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: active ? const Color(0xFFFFF8E1) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.water_drop_rounded,
                color: active ? _accent : const Color(0xFF94A3B8), size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: active ? const Color(0xFF1E293B) : const Color(0xFF94A3B8))),
                if (!active)
                  farmerStatusChip(
                      trLang(widget.lang, 'Deactivated', 'निष्क्रिय', 'निष्क्रिय'), Colors.red.shade600),
              ],
            ),
          ),
          if (rate != null && active)
            Text('₹${rate.round()}/${trLang(widget.lang, 'L', 'ली', 'लि')}',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF047857))),
          IconButton(
            onPressed: _busyId == id ? null : () => _showProductForm(existing: p),
            icon: const Icon(Icons.edit_outlined, size: 17, color: Color(0xFF64748B)),
          ),
          // 2026-12-19: product deactivate/reactivate (website parity) —
          // PATCH /products/{id} {active} (live-verified).
          IconButton(
            tooltip: active
                ? trLang(widget.lang, 'Deactivate', 'निष्क्रिय', 'निष्क्रिय')
                : trLang(widget.lang, 'Reactivate', 'फिर सक्रिय', 'पुन्हा सक्रिय'),
            onPressed: _busyId == id ? null : () => _toggleProductActive(p, active),
            icon: Icon(
              active ? Icons.block_rounded : Icons.play_circle_outline_rounded,
              size: 17,
              color: active ? Colors.red.shade400 : const Color(0xFF047857),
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
            trLang(widget.lang, '"$name" stops appearing for new deliveries and rate rules.',
                '"$name" नई डिलीवरी व भाव नियमों में नहीं दिखेगा।', '"$name" नव्या डिलिव्हरी व भाव नियमांत दिसणार नाही.'),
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
              ? trLang(widget.lang, 'Product reactivated.', 'उत्पाद फिर सक्रिय।', 'उत्पाद पुन्हा सक्रिय.')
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

  Widget _buildRates() {
    if (_rates.isEmpty) {
      return farmerEmptyState(
        Icons.price_change_outlined,
        trLang(widget.lang, 'No rate rules yet', 'अभी कोई भाव नियम नहीं', 'अजून कोणतेही भाव नियम नाही'),
        trLang(widget.lang, 'Rate rules are append-only — add a new rule to change prices.',
            'भाव नियम केवल जोड़े जाते हैं — नया नियम जोड़ें।', 'भाव नियम फक्त जोडले जातात — नवा नियम जोडा.'),
        _accent,
      );
    }
    return Column(
      children: [
        for (final r in _rates) _buildRateCard(r),
      ],
    );
  }

  Widget _buildRateCard(Map<String, dynamic> r) {
    final product = strOf(r, ['productName', 'milkType'], '—');
    final rate = numOf(r, ['ratePerLiterRupees', 'rate']);
    final effective = strOf(r, ['effectiveFrom', 'effectiveDate', 'fromDate'], '');
    return farmerCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product,
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
                if (effective.isNotEmpty)
                  Text('${trLang(widget.lang, 'Effective', 'लागू', 'लागू')} $effective',
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
              ],
            ),
          ),
          if (rate != null)
            Text('₹${rate.round()}/${trLang(widget.lang, 'L', 'ली', 'लि')}',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF047857))),
        ],
      ),
    );
  }

  void _showProductForm({Map<String, dynamic>? existing}) {
    final nameCtrl = TextEditingController(text: strOf(existing ?? {}, ['name', 'milkType']));
    final rateCtrl = TextEditingController(
        text: numOf(existing ?? {}, ['ratePerLiterRupees', 'rate', 'defaultRate'])?.toString() ?? '');
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            existing != null
                ? trLang(widget.lang, 'Edit milk', 'दूध संपादित', 'दूध सुधारा')
                : trLang(widget.lang, 'Add milk', 'दूध जोड़ें', 'दूध जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Name *', 'नाम *', 'नाव *'),
                    hint: 'Cow Milk / Buffalo Milk'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Rate (₹/litre)', 'भाव (₹/लीटर)', 'भाव (₹/लिटर)'),
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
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
                      final rate = num.tryParse(rateCtrl.text.trim());
                      if (nameCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the name.', 'नाम दर्ज करें।', 'नाव टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{'name': nameCtrl.text.trim()};
                        if (rate != null) payload['ratePerLiterRupees'] = rate;
                        await ApiService.saveMilkProduct(
                          payload,
                          productId: existing != null ? strOf(existing, ['id', 'productId']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  /// Website-parity Add rate rule form (2026-12-19 rebuild): Product*
  /// (the vendor's own products), Client ("— Vendor default —" = omit
  /// clientId), Rate (₹/L)*, Effective from* (date picker). Posts the
  /// live-verified contract {productId, ratePaisaPerUnit, effectiveFrom,
  /// clientId?} — the old {productName, ratePerLiterRupees} payload 500'd
  /// the server (gapmodule0 #43).
  void _showRateForm() {
    String? productId;
    String? clientId;
    final rateCtrl = TextEditingController();
    var effectiveFrom = DateTime.now().toIso8601String().substring(0, 10);
    var busy = false;
    String? error;

    final activeProducts = _products.where((p) => p['active'] != false).toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Add rate rule', 'भाव नियम जोड़ें', 'भाव नियम जोडा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (activeProducts.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: productId,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Product *', 'उत्पाद *', 'उत्पाद *')),
                  items: [
                    for (final p in activeProducts)
                      DropdownMenuItem(
                        value: strOf(p, ['id', 'productId']),
                        child: Text(strOf(p, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                      ),
                  ],
                  onChanged: (v) => setDlg(() => productId = v),
                )
              else
                TextField(
                  onChanged: (v) => setDlg(() {}),
                  decoration: farmerInputDeco(trLang(widget.lang, 'Product *', 'उत्पाद *', 'उत्पाद *')),
                ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: clientId,
                isExpanded: true,
                decoration: farmerInputDeco(
                    trLang(widget.lang, 'Client (leave empty for vendor default)', 'ग्राहक (खाली छोड़ें = विक्रेता डिफ़ॉल्ट)', 'ग्राहक (रिकामे = विक्रेता डिफॉल्ट)')),
                items: [
                  DropdownMenuItem(
                      value: null,
                      child: Text(trLang(widget.lang, '— Vendor default —', '— विक्रेता डिफ़ॉल्ट —', '— विक्रेता डिफॉल्ट —'),
                          style: GoogleFonts.inter(fontSize: 12))),
                  for (final c in _clients)
                    DropdownMenuItem(
                      value: strOf(c, ['id', 'clientId']),
                      child: Text(strOf(c, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                    ),
                ],
                onChanged: (v) => setDlg(() => clientId = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: rateCtrl,
                onChanged: (_) => setDlg(() {}),
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Rate (₹/L) *', 'भाव (₹/ली) *', 'भाव (₹/लि) *'),
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              const SizedBox(height: 10),
              Builder(
                builder: (inner) => InkWell(
                  onTap: () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(
                        context: inner, initialDate: now, firstDate: DateTime(2024), lastDate: DateTime(now.year + 2));
                    if (d != null) {
                      setDlg(() => effectiveFrom =
                          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                    }
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: farmerInputDeco(
                        trLang(widget.lang, 'Effective from *', 'लागू तिथि *', 'लागू तारीख *'),
                        icon: Icons.calendar_month_rounded),
                    child: Text(effectiveFrom, style: GoogleFonts.inter(fontSize: 12.5)),
                  ),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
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
                      final rate = num.tryParse(rateCtrl.text.trim());
                      if ((productId == null || productId!.isEmpty) || rate == null || rate <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Pick a product and a valid rate.', 'उत्पाद व मान्य भाव चुनें।', 'उत्पाद व वैध भाव निवडा.'));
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
                        if (clientId != null && clientId!.isNotEmpty) payload['clientId'] = clientId;
                        await ApiService.addMilkRate(payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Save rate', 'भाव सहेजें', 'भाव जतन करा')),
            ),
          ],
        ),
      ),
    );
  }
}
