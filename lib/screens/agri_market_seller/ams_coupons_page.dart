// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Offers & Discounts
// Web parity: /agriMarketSeller/coupons (CouponsView.tsx) — Create coupon
// (CODE, % off, Valid until) + per-product offers (No offer / Offer price ₹ /
// Discount % → PUT /products/{id}/pricing).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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

  bool _loading = true;
  List<Map<String, dynamic>> _coupons = [];
  List<Map<String, dynamic>> _products = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getAmsCoupons(),
      ApiService.getAmsProducts(),
    ]);
    if (!mounted) return;
    setState(() {
      _coupons = results[0];
      _products = results[1];
      _loading = false;
    });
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
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('${trLang(widget.lang, 'Coupons', 'कूपन', 'कूपन')} (${_coupons.length})',
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      if (_coupons.isEmpty)
                        Text(trLang(widget.lang, 'No coupons yet.', 'अभी कोई कूपन नहीं।', 'अजून कूपन नाहीत.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        ..._coupons.map((c) => Container(
                              margin: const EdgeInsets.only(bottom: 5),
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(strOf(c, ['code'], 'CODE'),
                                            style: GoogleFonts.robotoMono(
                                                fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                                        Text(
                                          [
                                            if (c['percentOff'] is num) '${c['percentOff']}% ${trLang(widget.lang, 'off', 'छूट', 'सूट')}',
                                            if (strOf(c, ['validUntil']).isNotEmpty)
                                              '${trLang(widget.lang, 'valid until', 'वैध तक', 'वैधता')} ${strOf(c, ['validUntil'])}',
                                          ].where((e) => e.isNotEmpty).join(' · '),
                                          style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  farmerStatusChip(strOf(c, ['status'], 'active'), const Color(0xFF059669)),
                                ],
                              ),
                            )),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Product offers', 'प्रोडक्ट ऑफ़र', 'प्रोडक्ट ऑफर'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      if (_products.isEmpty)
                        Text(trLang(widget.lang, 'No products yet.', 'अभी कोई प्रोडक्ट नहीं।', 'अजून प्रोडक्ट नाहीत.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        ..._products.map((p) {
                          final id = strOf(p, ['id', 'productId', '_id']);
                          final offer = p['offerPrice'] ?? p['discountedPrice'];
                          final mrp = p['mrp'];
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
                                        [
                                          if (mrp is num) 'MRP ₹${mrp.round()}',
                                          offer is num && mrp is num && offer < mrp
                                              ? '${trLang(widget.lang, 'offer', 'ऑफ़र', 'ऑफर')} ₹${offer.round()}'
                                              : trLang(widget.lang, 'No offer', 'कोई ऑफ़र नहीं', 'ऑफर नाही'),
                                        ].join(' · '),
                                        style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: _busyId == id ? null : () => _openOfferForm(p),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _accent,
                                    side: const BorderSide(color: Color(0xFFFED7AA)),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                                  ),
                                  child: Text(trLang(widget.lang, 'Set offer', 'ऑफ़र सेट करें', 'ऑफर सेट करा')),
                                ),
                              ],
                            ),
                          );
                        }),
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
            content: Column(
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
                        try {
                          // Server requires validUntil — default +30 days.
                          await ApiService.createAmsCoupon({
                            'code': codeCtrl.text.trim().toUpperCase(),
                            'percentOff': double.parse(percentCtrl.text),
                            'validUntil': validUntil.isNotEmpty
                                ? validUntil
                                : DateTime.now().add(const Duration(days: 30)).toIso8601String().substring(0, 10),
                          });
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

  void _openOfferForm(Map<String, dynamic> p) {
    final id = strOf(p, ['id', 'productId', '_id']);
    final mrp = p['mrp'] is num ? p['mrp'] as num : 0;
    final offerCtrl = TextEditingController();
    final percentCtrl = TextEditingController();
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            '${trLang(widget.lang, 'Offer', 'ऑफ़र', 'ऑफर')} — ${strOf(p, ['title', 'name'])}',
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: offerCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setDlg(() {}),
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Offer price (₹)', 'ऑफ़र मूल्य (₹)', 'ऑफर किंमत (₹)'),
                  hint: trLang(widget.lang, 'below ₹$mrp', '₹$mrp से कम', '₹$mrp पेक्षा कमी'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: percentCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Discount (%)', 'छूट (%)', 'सूट (%)'), hint: 'e.g. 10'),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  trLang(
                    widget.lang,
                    'Leave both empty and save to clear the offer.',
                    'ऑफ़र हटाने के लिए दोनों खाली छोड़कर सहेजें।',
                    'ऑफर काढण्यासाठी दोन्ही रिकामे ठेवून जतन करा.',
                  ),
                  style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      final offer = double.tryParse(offerCtrl.text);
                      final pct = double.tryParse(percentCtrl.text);
                      try {
                        await ApiService.saveAmsPricing(id, {
                          if (offer != null && offer > 0) 'offerPrice': offer.round(),
                          if (pct != null && pct > 0) 'discountPercent': pct,
                          if ((offer == null || offer <= 0) && (pct == null || pct <= 0)) 'clearOffer': true,
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Offer pricing saved.', 'ऑफ़र प्राइसिंग सहेजी गई।', 'ऑफर प्राइसिंग जतन झाली.'),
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
        ),
      ),
    );
  }
}
