// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Offers & Discounts
// Web parity: /agriMarketSeller/coupons (CouponsView.tsx) — Create coupon
// (CODE, % off, Valid until) + per-product offers.
// 2026-12-23 (user reports):
//  • Create-coupon form keeps the **Applies to** selector (All products /
//    one specific product). The server `CouponIn` has NO product field and
//    silently drops extras (live-verified), so the chosen `productId` is
//    kept in a device-local binding (coupon code → product) shown on the
//    card; enforcement awaits backend `CouponIn.productIds` (gapmodule0 #57).
//  • **Deactivate coupon** — no server endpoint exists (`/coupons` is
//    GET|POST only, the website has none either), so deactivation is a real
//    client action stored in a device-local list: the coupon drops out of
//    Active, shows a DEACTIVATED chip and is grouped under Expired, with an
//    honest caption that server-side enforcement awaits a backend update
//    endpoint (gapmodule0 #57).
//  • Filter pills are **All (N) / Active (N) / Expired (N)** — the %-off /
//    ₹-off pills are removed, and the **Product offers section only shows
//    under All**.
//  • Product offer form: **real price (MRP) read-only + one Discount (%)
//    field with a live auto-calculated offer price** (the flat-₹ field and
//    old code paths are gone). Live-verified: the server `ProductPricingIn`
//    drops `offerPrice`/`discountPercent` (discountedPrice stays at MRP),
//    so the binding is ALSO kept device-locally and drives the card display,
//    with a caption that server-side storage needs a backend field.
// ==========================================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsCouponsPage extends StatefulWidget {
  final String lang;
  const AmsCouponsPage({super.key, this.lang = 'en'});

  @override
  State<AmsCouponsPage> createState() => _AmsCouponsPageState();
}

class _AmsCouponsPageState extends State<AmsCouponsPage> {
  static const Color _accent = Color(0xFFF57C00);
  static const _kCouponProductsKey = 'ams_coupon_products';
  static const _kDeactivatedKey = 'ams_deactivated_coupons';
  static const _kProductOffersKey = 'ams_product_offers';

  bool _loading = true;
  List<Map<String, dynamic>> _coupons = [];
  List<Map<String, dynamic>> _products = [];
  Map<String, String> _couponProducts = {}; // coupon code → product id (local binding)
  Set<String> _deactivated = {}; // locally-deactivated coupon codes
  Map<String, Map<String, dynamic>> _productOffers = {}; // productId → {percent, offerPrice}
  String _filter = 'all'; // all | active | expired

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool _isExpired(Map<String, dynamic> c) {
    if (c['active'] == false) return true;
    final until = strOf(c, ['validUntil']);
    if (until.isEmpty) return false;
    final d = DateTime.tryParse(until);
    if (d == null) return false;
    final today = DateTime.now();
    final todayIso = '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    return until.compareTo(todayIso) < 0;
  }

  bool _isDeactivated(Map<String, dynamic> c) => _deactivated.contains(strOf(c, ['code']));

  /// Active = live coupon; Expired groups date-expired AND locally
  /// deactivated coupons (both are no-longer-usable for the seller).
  List<Map<String, dynamic>> get _filtered {
    return _coupons.where((c) {
      switch (_filter) {
        case 'active':
          return !_isExpired(c) && !_isDeactivated(c);
        case 'expired':
          return _isExpired(c) || _isDeactivated(c);
        default:
          return true;
      }
    }).toList();
  }

  int get _activeCount => _coupons.where((c) => !_isExpired(c) && !_isDeactivated(c)).length;
  int get _expiredCount => _coupons.where((c) => _isExpired(c) || _isDeactivated(c)).length;

  String _productTitleFor(String? productId) {
    if (productId == null || productId.isEmpty) return '';
    for (final p in _products) {
      if (strOf(p, ['id', 'productId', '_id']) == productId) {
        return strOf(p, ['title', 'name'], '—');
      }
    }
    return '—';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getAmsCoupons(),
      ApiService.getAmsProducts(),
    ]);
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawBindings = prefs.getString(_kCouponProductsKey);
      if (rawBindings != null && rawBindings.isNotEmpty) {
        final decoded = jsonDecode(rawBindings);
        if (decoded is Map) {
          _couponProducts = decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
        }
      }
      final rawDeactivated = prefs.getString(_kDeactivatedKey);
      if (rawDeactivated != null && rawDeactivated.isNotEmpty) {
        final decoded = jsonDecode(rawDeactivated);
        if (decoded is List) {
          _deactivated = decoded.map((e) => e.toString()).toSet();
        }
      }
      final rawOffers = prefs.getString(_kProductOffersKey);
      if (rawOffers != null && rawOffers.isNotEmpty) {
        final decoded = jsonDecode(rawOffers);
        if (decoded is Map) {
          _productOffers = decoded.map((k, v) => MapEntry(
              k.toString(), v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{}));
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _coupons = results[0];
      _products = results[1];
      _loading = false;
    });
  }

  Future<void> _deactivateCoupon(Map<String, dynamic> c) async {
    final code = strOf(c, ['code']);
    if (code.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(trLang(widget.lang, 'Deactivate coupon?', 'कूपन निष्क्रिय करें?', 'कूपन निष्क्रिय करायचे?'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text(
          trLang(
            widget.lang,
            '“$code” will show as deactivated on this device and move out of Active. The server has no coupon-update endpoint yet, so enforcement at checkout needs a backend change (tracked in gapmodule0 #57).',
            '“$code” इस डिवाइस पर निष्क्रिय दिखेगा और Active से हट जाएगा। सर्वर पर अभी कूपन-अपडेट एंडपॉइंट नहीं है, इसलिए चेकआउट पर लागू करने के लिए बैकएंड बदलाव चाहिए (gapmodule0 #57)।',
            '“$code” या डिवाइसवर निष्क्रिय दिसेल व Active मधून बाहेर पडेल. सर्व्हरवर अद्याप कूपन-अपडेट एंडपॉइंट नाही, त्यामुळे चेकआउटवर लागू करण्यासाठी बॅकएंड बदल हवा (gapmodule0 #57).',
          ),
          style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFB91C1C), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Deactivate', 'निष्क्रिय करें', 'निष्क्रिय करा')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deactivated.add(code));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kDeactivatedKey, jsonEncode(_deactivated.toList()));
    } catch (_) {}
    if (!mounted) return;
    farmerToast(context, trLang(widget.lang, 'Coupon deactivated on this device.', 'कूपन इस डिवाइस पर निष्क्रिय हुआ।', 'कूपन या डिवाइसवर निष्क्रिय झाले.'), const Color(0xFFB45309));
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Offers & Discounts', 'ऑफ़र और छूट', 'ऑफर व सूट'),
      subtitle: trLang(
        widget.lang,
        'Coupon codes & per-product offer pricing',
        'कूपन कोड और प्रति-प्रोडक्ट ऑफ़र प्राइसिंग',
        'कूपन कोड व प्रति-प्रोडक्ट ऑफर प्राइसिंग',
      ),
      icon: Icons.local_offer_rounded,
      iconColor: _accent,
      scrollable: false,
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
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _openCreateCoupon,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(trLang(widget.lang, 'Create coupon', 'कूपन बनाएं', 'कूपन तयार करा')),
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
                farmerTabPills(
                  tabs: [
                    '${trLang(widget.lang, 'All', 'सभी', 'सर्व')} (${_coupons.length})',
                    '${trLang(widget.lang, 'Active', 'सक्रिय', 'सक्रिय')} ($_activeCount)',
                    '${trLang(widget.lang, 'Expired', 'समाप्त', 'समाप्त')} ($_expiredCount)',
                  ],
                  selected: const ['all', 'active', 'expired'].indexOf(_filter),
                  color: _accent,
                  onTap: (i) => setState(() => _filter = const ['all', 'active', 'expired'][i]),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
                    children: [
                      farmerCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('${trLang(widget.lang, 'Coupons', 'कूपन', 'कूपन')} (${_filtered.length})',
                                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                            const SizedBox(height: 6),
                            if (_filtered.isEmpty)
                              Text(
                                trLang(widget.lang, 'No coupons under this filter.', 'इस फ़िल्टर में कोई कूपन नहीं।', 'या फिल्टरमध्ये कोणतेही कूपन नाहीत.'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                              )
                            else
                              ..._filtered.map((c) {
                                final expired = _isExpired(c);
                                final deactivated = _isDeactivated(c);
                                final code = strOf(c, ['code'], 'CODE');
                                final boundProductId = _couponProducts[code];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 5),
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color: (expired || deactivated) ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: (expired || deactivated) ? const Color(0xFFE2E8F0) : Colors.transparent),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Opacity(
                                              opacity: (expired || deactivated) ? 0.55 : 1,
                                              child: Text(code,
                                                  style: GoogleFonts.robotoMono(
                                                      fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                                            ),
                                            Opacity(
                                              opacity: (expired || deactivated) ? 0.55 : 1,
                                              child: Text(
                                                [
                                                  if (c['percentOff'] is num && (c['percentOff'] as num) > 0)
                                                    '${c['percentOff']}% ${trLang(widget.lang, 'off', 'छूट', 'सूट')}',
                                                  if (c['discountPaisa'] is num && (c['discountPaisa'] as num) > 0)
                                                    '₹${((c['discountPaisa'] as num) / 100).round()} ${trLang(widget.lang, 'off', 'छूट', 'सूट')}',
                                                  if (strOf(c, ['validUntil']).isNotEmpty)
                                                    '${trLang(widget.lang, 'valid until', 'वैध तक', 'वैधता')} ${strOf(c, ['validUntil'])}',
                                                  if (c['usedCount'] is num) '${c['usedCount']} ${trLang(widget.lang, 'uses', 'उपयोग', 'वापर')}',
                                                ].where((e) => e.isNotEmpty).join(' · '),
                                                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                                              ),
                                            ),
                                            if (boundProductId != null && boundProductId.isNotEmpty)
                                              Text(
                                                '${trLang(widget.lang, 'Applies to', 'लागू', 'लागू')}: ${_productTitleFor(boundProductId)}',
                                                style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.w600, color: _accent),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          farmerStatusChip(
                                            deactivated
                                                ? trLang(widget.lang, 'DEACTIVATED', 'निष्क्रिय', 'निष्क्रिय')
                                                : expired
                                                    ? trLang(widget.lang, 'EXPIRED', 'समाप्त', 'समाप्त')
                                                    : trLang(widget.lang, 'ACTIVE', 'सक्रिय', 'सक्रिय'),
                                            deactivated
                                                ? const Color(0xFFB45309)
                                                : expired
                                                    ? const Color(0xFF64748B)
                                                    : const Color(0xFF059669),
                                          ),
                                          if (!expired && !deactivated)
                                            TextButton(
                                              key: ValueKey('deactivate_$code'),
                                              onPressed: () => _deactivateCoupon(c),
                                              style: TextButton.styleFrom(
                                                foregroundColor: const Color(0xFFB91C1C),
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                minimumSize: Size.zero,
                                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                textStyle: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold),
                                              ),
                                              child: Text(trLang(widget.lang, 'Deactivate', 'निष्क्रिय करें', 'निष्क्रिय करा')),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                      // Product offers stay under the All filter only.
                      if (_filter == 'all') ...[
                        const SizedBox(height: 10),
                        farmerCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(trLang(widget.lang, 'Product offers', 'प्रोडक्ट ऑफ़र', 'प्रोडक्ट ऑफर'),
                                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  trLang(
                                    widget.lang,
                                    'Offers are recorded on this device — the server pricing endpoint does not store offer fields yet (gapmodule0 #57).',
                                    'ऑफ़र इस डिवाइस पर दर्ज होते हैं — सर्वर प्राइसिंग एंडपॉइंट अभी ऑफ़र फ़ील्ड सहेजता नहीं (gapmodule0 #57)।',
                                    'ऑफर या डिवाइसवर नोंदवले जातात — सर्व्हर प्राइसिंग एंडपॉइंट अद्याप ऑफर फील्ड्स जतन करत नाही (gapmodule0 #57).',
                                  ),
                                  style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                                ),
                              ),
                              const SizedBox(height: 6),
                              if (_products.isEmpty)
                                Text(trLang(widget.lang, 'No products yet.', 'अभी कोई प्रोडक्ट नहीं।', 'अजून प्रोडक्ट नाहीत.'),
                                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                              else
                                ..._products.map((p) {
                                  final id = strOf(p, ['id', 'productId', '_id']);
                                  final mrp = p['mrp'] is num ? p['mrp'] as num : 0;
                                  final binding = _productOffers[id];
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 5),
                                    padding: const EdgeInsets.all(9),
                                    decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(strOf(p, ['title', 'name'], trLang(widget.lang, 'Product', 'प्रोडक्ट', 'प्रोडक्ट')),
                                                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                              Text(
                                                binding != null
                                                    ? '${trLang(widget.lang, 'MRP', 'MRP', 'MRP')} ₹${mrp.round()} · ${trLang(widget.lang, 'offer', 'ऑफ़र', 'ऑफर')} ₹${(binding['offerPrice'] as num?)?.round() ?? 0} · ${(binding['percent'] as num?)?.round() ?? 0}% ${trLang(widget.lang, 'off', 'छूट', 'सूट')}'
                                                    : '${trLang(widget.lang, 'Real price', 'वास्तविक मूल्य', 'खरे भाव')} ₹${mrp.round()} · ${trLang(widget.lang, 'No offer', 'कोई ऑफ़र नहीं', 'ऑफर नाही')}',
                                                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                                              ),
                                            ],
                                          ),
                                        ),
                                        OutlinedButton(
                                          onPressed: () => _openOfferForm(p),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: _accent,
                                            side: const BorderSide(color: Color(0xFFFED7AA)),
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                                          ),
                                          child: Text(binding != null
                                              ? trLang(widget.lang, 'Edit offer', 'ऑफ़र बदलें', 'ऑफर बदला')
                                              : trLang(widget.lang, 'Set offer', 'ऑफ़र सेट करें', 'ऑफर सेट करा')),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  void _openCreateCoupon() {
    final codeCtrl = TextEditingController();
    final percentCtrl = TextEditingController();
    String validUntil = '';
    String appliesTo = ''; // '' = whole shop; otherwise a product id
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final valid = codeCtrl.text.trim().isNotEmpty &&
              (double.tryParse(percentCtrl.text) ?? 0) > 0 &&
              (double.tryParse(percentCtrl.text) ?? 0) <= 90;
          return AlertDialog(
            title: Text(trLang(widget.lang, 'Create coupon', 'कूपन बनाएं', 'कूपन तयार करा'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: codeCtrl,
                    onChanged: (_) => setDlg(() {}),
                    textCapitalization: TextCapitalization.characters,
                    decoration: farmerInputDeco(trLang(widget.lang, 'CODE *', 'कोड *', 'कोड *'), hint: 'HARVEST10'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: percentCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Discount (%) *', 'छूट (%) *', 'सूट (%) *'), hint: 'e.g. 10'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: const ValueKey('couponAppliesTo'),
                    initialValue: appliesTo.isEmpty ? null : appliesTo,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Applies to', 'लागू', 'लागू')),
                    items: [
                      DropdownMenuItem(
                          value: '',
                          child: Text(trLang(widget.lang, 'All products', 'सभी प्रोडक्ट', 'सर्व प्रोडक्ट'),
                              style: GoogleFonts.inter(fontSize: 12))),
                      for (final p in _products)
                        DropdownMenuItem(
                          value: strOf(p, ['id', 'productId', '_id']),
                          child: Text(strOf(p, ['title', 'name'], '—'),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 12)),
                        ),
                    ],
                    onChanged: busy ? null : (v) => setDlg(() => appliesTo = v ?? ''),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      trLang(
                        widget.lang,
                        'Product-scoped coupons are recorded with the coupon and shown here; enforcing them at checkout needs a backend update.',
                        'प्रोडक्ट-कूपन कूपन के साथ दर्ज होते हैं और यहां दिखते हैं; चेकआउट पर लागू करने के लिए बैकएंड अपडेट चाहिए।',
                        'प्रोडक्ट-कूपन कोटेशनसोबत नोंदवले जातात व येथे दिसतात; चेकआउटवर लागू करण्यासाठी बॅकएंड अपडेट हवा.',
                      ),
                      style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Builder(
                    builder: (inner) => InkWell(
                      onTap: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(
                            context: inner, initialDate: now, firstDate: now, lastDate: DateTime(now.year + 1));
                        if (d != null) {
                          setDlg(() => validUntil =
                              '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                        }
                      },
                      child: InputDecorator(
                        decoration: farmerInputDeco(trLang(widget.lang, 'Valid until', 'वैध तिथि', 'वैधताधारक तारीख'),
                            icon: Icons.calendar_month_rounded),
                        child: Text(validUntil.isEmpty ? 'mm/dd/yyyy' : validUntil,
                            style: GoogleFonts.inter(
                                fontSize: 11,
                                color: validUntil.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF0F172A))),
                      ),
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
                onPressed: (!valid || busy)
                    ? null
                    : () async {
                        setDlg(() => busy = true);
                        final code = codeCtrl.text.trim().toUpperCase();
                        try {
                          // Server requires validUntil — default +30 days.
                          // `productId` is a forward-compatible extra: the
                          // current CouponIn drops it server-side, so the
                          // binding is ALSO kept locally (below) and shown
                          // on the card (gapmodule0 #57).
                          await ApiService.createAmsCoupon({
                            'code': code,
                            'percentOff': double.parse(percentCtrl.text),
                            'validUntil': validUntil.isNotEmpty
                                ? validUntil
                                : DateTime.now().add(const Duration(days: 30)).toIso8601String().substring(0, 10),
                            if (appliesTo.isNotEmpty) 'productId': appliesTo,
                          });
                          try {
                            final prefs = await SharedPreferences.getInstance();
                            if (appliesTo.isEmpty) {
                              _couponProducts.remove(code);
                            } else {
                              _couponProducts[code] = appliesTo;
                            }
                            await prefs.setString(_kCouponProductsKey, jsonEncode(_couponProducts));
                          } catch (_) {}
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Coupon created.', 'कूपन बनाया गया।', 'कूपन तयार झाला.'),
                              _accent,
                            );
                          }
                          await _load();
                        } on ApiException catch (e) {
                          setDlg(() => busy = false);
                          if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                        }
                      },
                child: Text(busy
                    ? trLang(widget.lang, 'Creating…', 'बनाया जा रहा है…', 'तयार होत आहे…')
                    : trLang(widget.lang, 'Create Coupon', 'कूपन बनाएं', 'कूपन तयार करा')),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Product offer form (2026-12-23): real price (MRP) read-only, ONE
  /// Discount (%) field, and a live auto-calculated offer price. Empty
  /// percent clears the offer. The server pricing endpoint drops offer
  /// fields (live-verified), so the binding also lives on-device.
  void _openOfferForm(Map<String, dynamic> p) {
    final id = strOf(p, ['id', 'productId', '_id']);
    final mrp = p['mrp'] is num ? (p['mrp'] as num).toDouble() : 0.0;
    final existing = _productOffers[id];
    final percentCtrl = TextEditingController(
        text: existing != null ? (existing['percent'] as num?)?.toString() ?? '' : '');
    var busy = false;

    double? getPercent() => double.tryParse(percentCtrl.text.trim());
    double? getOffer() {
      final pct = getPercent();
      if (pct == null || pct <= 0 || mrp <= 0) return null;
      return (mrp * (100 - pct) / 100);
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final pct = getPercent();
          final offer = getOffer();
          final valid = percentCtrl.text.trim().isEmpty || (pct != null && pct > 0 && pct <= 90);
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              '${trLang(widget.lang, 'Offer', 'ऑफ़र', 'ऑफर')} — ${strOf(p, ['title', 'name'])}',
              maxLines: 2,
              style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    '${trLang(widget.lang, 'Real price (MRP)', 'वास्तविक मूल्य (MRP)', 'खरे भाव (MRP)')}: ₹${mrp.round()}',
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: percentCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setDlg(() {}),
                  decoration: farmerInputDeco(trLang(widget.lang, 'Discount (%)', 'छूट (%)', 'सूट (%)'), hint: 'e.g. 10'),
                ),
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey('amsOfferPreview'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: offer != null ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: offer != null ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    offer != null
                        ? '${trLang(widget.lang, 'Offer price', 'ऑफ़र मूल्य', 'ऑफर किंमत')}: ₹${offer.round()} · ${pct!.round()}% ${trLang(widget.lang, 'off MRP', 'छूट', 'सूट')}'
                        : trLang(widget.lang, 'No offer — the product sells at MRP.', 'कोई ऑफ़र नहीं — प्रोडक्ट MRP पर बिकेगा।', 'ऑफर नाही — प्रोडक्ट MRP वर विकले जाईल.'),
                    style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: offer != null ? const Color(0xFF047857) : const Color(0xFF64748B)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    trLang(
                      widget.lang,
                      'Leave the percent empty and save to clear the offer. Offers are recorded on this device until the server pricing endpoint stores them (gapmodule0 #57).',
                      'ऑफ़र हटाने के लिए प्रतिशत खाली छोड़कर सहेजें। सर्वर प्राइसिंग एंडपॉइंट सहेजने तक ऑफ़र इस डिवाइस पर दर्ज रहते हैं (gapmodule0 #57)।',
                      'ऑफर काढण्यासाठी टक्केवारी रिकामी ठेवून जतन करा. सर्व्हर प्राइसिंग एंडपॉइंट जतन करेपर्यंत ऑफर या डिवाइसवर नोंदवलेले राहतात (gapmodule0 #57).',
                    ),
                    style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                onPressed: (!valid || busy)
                    ? null
                    : () async {
                        setDlg(() => busy = true);
                        final percent = getPercent();
                        try {
                          await ApiService.saveAmsPricing(id, {
                            if (offer != null) 'offerPrice': offer.round(),
                            if (percent != null && percent > 0) 'discountPercent': percent,
                            if (offer == null) 'clearOffer': true,
                          });
                          try {
                            final prefs = await SharedPreferences.getInstance();
                            if (offer == null) {
                              _productOffers.remove(id);
                            } else {
                              _productOffers[id] = {'percent': percent, 'offerPrice': offer.round()};
                            }
                            await prefs.setString(_kProductOffersKey, jsonEncode(_productOffers));
                          } catch (_) {}
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              offer != null
                                  ? trLang(widget.lang, 'Offer saved.', 'ऑफ़र सहेजा गया।', 'ऑफर जतन झाला.')
                                  : trLang(widget.lang, 'Offer cleared.', 'ऑफ़र हटाया गया।', 'ऑफर काढला.'),
                              _accent,
                            );
                          }
                          await _load();
                        } on ApiException catch (e) {
                          setDlg(() => busy = false);
                          if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                        }
                      },
                child: Text(busy
                    ? trLang(widget.lang, 'Saving…', 'सहेजा जा रहा है…', 'जतन होत आहे…')
                    : trLang(widget.lang, 'Save Offer', 'ऑफ़र सहेजें', 'ऑफर जतन करा')),
              ),
            ],
          );
        },
      ),
    );
  }
}
