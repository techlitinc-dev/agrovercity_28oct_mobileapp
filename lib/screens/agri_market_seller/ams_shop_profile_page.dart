// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Shop Profile
// Web parity: /agriMarketSeller/shop (ShopProfileView.tsx) — Seller Profile
// & Shop form (name, bank, IFSC, account, delivery area, pickup, documents)
// + "Added seller profiles (N)" directory with "Your shop" badge.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsShopProfilePage extends StatefulWidget {
  final String lang;
  const AmsShopProfilePage({super.key, this.lang = 'en'});

  @override
  State<AmsShopProfilePage> createState() => _AmsShopProfilePageState();
}

class _AmsShopProfilePageState extends State<AmsShopProfilePage> {
  static const Color _accent = Color(0xFFF57C00);

  final _shopNameCtrl = TextEditingController();
  final _bankNameCtrl = TextEditingController();
  final _accountCtrl = TextEditingController();
  final _ifscCtrl = TextEditingController();
  final _deliveryCtrl = TextEditingController();
  final _pickupCtrl = TextEditingController();
  final _docsCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  List<Map<String, dynamic>> _shops = [];
  String _myUid = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_shopNameCtrl, _bankNameCtrl, _accountCtrl, _ifscCtrl, _deliveryCtrl, _pickupCtrl, _docsCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getAmsShop(),
      ApiService.getAmsShops(),
    ]);
    if (!mounted) return;
    final d = results[0] as Map<String, dynamic>;
    setState(() {
      _shopNameCtrl.text = strOf(d, ['shopName']);
      _bankNameCtrl.text = strOf(d, ['bankName']);
      _accountCtrl.text = strOf(d, ['bankAccountNumber']);
      _ifscCtrl.text = strOf(d, ['bankIfsc']);
      _deliveryCtrl.text = strOf(d, ['deliveryArea']);
      _pickupCtrl.text = strOf(d, ['pickupAddress']);
      _docsCtrl.text = d['documentIds'] is List ? (d['documentIds'] as List).join(', ') : '';
      _shops = results[1] as List<Map<String, dynamic>>;
      // "Your shop" = the directory row matching MY shop doc's ownerUid
      // (the AMS console runs under the agriMarketSeller session).
      _myUid = strOf(d, ['ownerUid']);
      _loading = false;
    });
  }

  String? _ifscError(String v) {
    if (v.trim().isEmpty) return null;
    return RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(v.trim().toUpperCase())
        ? null
        : trLang(widget.lang, 'Enter a valid IFSC (e.g. SBIN0001234).',
            'सही IFSC डालें (जैसे SBIN0001234)।', 'योग्य IFSC टाका (उदा. SBIN0001234).');
  }

  Future<void> _save() async {
    if (_shopNameCtrl.text.trim().isEmpty) {
      farmerToast(context, trLang(widget.lang, 'Shop name is required.', 'दुकान का नाम आवश्यक है।', 'दुकानाचे नाव आवश्यक आहे.'),
          Colors.red.shade700);
      return;
    }
    final ifscErr = _ifscError(_ifscCtrl.text);
    if (ifscErr != null) {
      farmerToast(context, ifscErr, Colors.red.shade700);
      return;
    }
    setState(() => _saving = true);
    try {
      await ApiService.saveAmsShop({
        'shopName': _shopNameCtrl.text.trim(),
        'bankName': _bankNameCtrl.text.trim(),
        'bankAccountNumber': _accountCtrl.text.trim(),
        'bankIfsc': _ifscCtrl.text.trim().toUpperCase(),
        'deliveryArea': _deliveryCtrl.text.trim(),
        'pickupAddress': _pickupCtrl.text.trim(),
        'documentIds': _docsCtrl.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
      });
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Shop profile saved.', 'दुकान प्रोफ़ाइल सहेजी गई।', 'दुकान प्रोफाइल जतन झाली.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Shop Profile', 'दुकान प्रोफ़ाइल', 'दुकान प्रोफाइल'),
      subtitle: trLang(
        widget.lang,
        'Seller Profile & Shop — bank, delivery area & pickup details',
        'विक्रेता प्रोफ़ाइल और दुकान — बैंक, डिलीवरी क्षेत्र और पिकअप विवरण',
        'विक्रेता प्रोफाइल व दुकान — बँक, डिलिव्हरी क्षेत्र व पिकअप तपशील',
      ),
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
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        const Icon(Icons.storefront_rounded, size: 15, color: Color(0xFF059669)),
                        const SizedBox(width: 6),
                        Text(trLang(widget.lang, 'Seller Profile & Shop', 'विक्रेता प्रोफ़ाइल और दुकान', 'विक्रेता प्रोफाइल व दुकान'),
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                      ]),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _shopNameCtrl,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Shop name *', 'दुकान का नाम *', 'दुकानाचे नाव *'),
                            hint: 'Amit Agro Shop'),
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _bankNameCtrl,
                            decoration: farmerInputDeco(trLang(widget.lang, 'Bank name', 'बैंक का नाम', 'बँकेचे नाव')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _ifscCtrl,
                            decoration: farmerInputDeco('IFSC', hint: 'SBIN0001234'),
                          ),
                        ),
                      ]),
                      if (_ifscError(_ifscCtrl.text) != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(_ifscError(_ifscCtrl.text)!,
                              style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFFE11D48))),
                        ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _accountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Bank account number', 'बैंक खाता संख्या', 'बँक खाते क्रमांक')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _deliveryCtrl,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Delivery area', 'डिलीवरी क्षेत्र', 'डिलिव्हरी क्षेत्र'),
                            hint: trLang(widget.lang, 'Baramati, Pune district', 'बारामती, पुणे जिल्हा', 'बारामती, पुणे जिल्हा')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _pickupCtrl,
                        maxLines: 2,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Pickup address', 'पिकअप पता', 'पिकअप पत्ता')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _docsCtrl,
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Documents (comma-separated vault IDs)', 'दस्तावेज़ (कॉमा-अलग वॉल्ट ID)', 'कागदपत्रे (स्वल्पविराम-विभक्त व्हॉल्ट ID)'),
                          hint: 'doc_pan, doc_gst',
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _saving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                        child: Text(_saving
                            ? trLang(widget.lang, 'Saving…', 'सहेजा जा रहा है…', 'जतन होत आहे…')
                            : trLang(widget.lang, 'Save Shop Profile', 'दुकान प्रोफ़ाइल सहेजें', 'दुकान प्रोफाइल जतन करा')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${trLang(widget.lang, 'Added seller profiles', 'जोड़ी गई विक्रेता प्रोफ़ाइल', 'जोडलेली विक्रेता प्रोफाइल')} (${_shops.length})',
                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 8),
                      if (_shops.isEmpty)
                        Text(trLang(widget.lang, 'No seller profiles added yet.', 'अभी कोई विक्रेता प्रोफ़ाइल नहीं जोड़ी गई।', 'अजून विक्रेता प्रोफाइल जोडलेली नाही.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        ..._shops.map((s) {
                          final mine = _myUid.isNotEmpty && strOf(s, ['ownerUid']) == _myUid;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: mine ? const Color(0xFFECFDF5).withValues(alpha: 0.5) : const Color(0xFFF8FAFC),
                              border: Border.all(color: mine ? const Color(0xFF6EE7B7) : const Color(0xFFF1F5F9)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(strOf(s, ['shopName'], trLang(widget.lang, 'Shop', 'दुकान', 'दुकान')),
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                    ),
                                    if (mine) ...[
                                      const SizedBox(width: 6),
                                      farmerStatusChip(trLang(widget.lang, 'Your shop', 'आपकी दुकान', 'तुमची दुकान'), const Color(0xFF059669)),
                                    ],
                                  ],
                                ),
                                if (strOf(s, ['sellerName']).isNotEmpty)
                                  Text(strOf(s, ['sellerName']),
                                      style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
                                if (strOf(s, ['deliveryArea']).isNotEmpty)
                                  Text(
                                    '${trLang(widget.lang, 'Delivers in', 'डिलीवरी क्षेत्र', 'डिलिव्हरी क्षेत्र')}: ${strOf(s, ['deliveryArea'])}',
                                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                                  ),
                                if (strOf(s, ['pickupAddress']).isNotEmpty)
                                  Text(strOf(s, ['pickupAddress']),
                                      style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
                                if (strOf(s, ['createdAt']).isNotEmpty)
                                  Text(
                                    '${trLang(widget.lang, 'Added', 'जोड़ा गया', 'जोडले')} ${strOf(s, ['createdAt']).split('T').first}',
                                    style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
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
}
