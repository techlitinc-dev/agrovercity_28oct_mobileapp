// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Quotation Management
// Web parity: /agriMarketSeller/quotations (QuotationsView.tsx) — New
// quotation form (Item, unit price, qty, discount, taxes, valid until,
// buyer uid optional) + search + from/to filters + list.
// 2026-12-23 (user reports):
//  • Two-tab view — **New quotation** / **Saved Quotations (N)** — created
//    quotations were invisible because the server's LIST endpoint
//    (`GET /quotations`) 500s on every call while `GET /quotations/{id}`
//    works. Saved quotations are therefore merged from the server list
//    (when it recovers) + per-id fetches + a device-local copy of everything
//    created in this app — the seller ALWAYS sees what they saved, with an
//    honest error banner + Retry when the server list is down.
//  • **Send via WhatsApp** per saved quotation (wa.me prefilled message with
//    number, items, totals, validity; Copy details fallback).
// ==========================================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsQuotationsPage extends StatefulWidget {
  final String lang;
  const AmsQuotationsPage({super.key, this.lang = 'en'});

  @override
  State<AmsQuotationsPage> createState() => _AmsQuotationsPageState();
}

class _AmsQuotationsPageState extends State<AmsQuotationsPage> {
  static const Color _accent = Color(0xFFF57C00);
  static const _kSavedKey = 'ams_saved_quotations';

  int _tab = 0;
  bool _loading = true;
  String? _listError;
  List<Map<String, dynamic>> _quotations = [];
  List<Map<String, dynamic>> _localSaved = [];
  final _searchCtrl = TextEditingController();
  String fromDate = '';
  String toDate = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLocalSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kSavedKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _localSaved = decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
  }

  Future<void> _persistLocalSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSavedKey, jsonEncode(_localSaved.take(50).toList()));
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _listError = null;
    });
    await _loadLocalSaved();
    List<Map<String, dynamic>> serverRows = [];
    String? listErr;
    try {
      serverRows = await ApiService.fetchAmsQuotations();
    } on ApiException catch (e) {
      listErr = e.message;
    }
    final byId = <String, Map<String, dynamic>>{};
    for (final q in serverRows) {
      final id = strOf(q, ['id']);
      if (id.isNotEmpty) byId[id] = q;
    }
    // Local saved ids missing from the server list: fetch each by id (works
    // even while the list endpoint 500s). Failures keep the device copy.
    for (final local in _localSaved) {
      final id = strOf(local, ['id']);
      if (id.isEmpty || byId.containsKey(id)) continue;
      try {
        final fresh = await ApiService.getAmsQuotation(id);
        // Only accept a real quotation payload — a wrong-shape response
        // keeps the device copy instead of overwriting it.
        byId[id] = strOf(fresh, ['id']).isNotEmpty ? fresh : local;
      } catch (_) {
        byId[id] = local;
      }
    }
    final merged = byId.values.toList()
      ..sort((a, b) => strOf(b, ['createdAt']).compareTo(strOf(a, ['createdAt'])));
    if (!mounted) return;
    setState(() {
      _quotations = merged;
      _listError = listErr;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _visible {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _quotations.where((e) {
      if (q.isNotEmpty) {
        final hay =
            '${strOf(e, ['quotationNumber', 'number'])} ${strOf(e, ['id', 'quotationId'])} ${strOf(e, ['buyerName', 'buyerUid'])} ${strOf(e, ['title', 'item'])}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      final created = strOf(e, ['createdAt']).split('T').first;
      if (fromDate.isNotEmpty && created.compareTo(fromDate) < 0) return false;
      if (toDate.isNotEmpty && created.compareTo(toDate) > 0) return false;
      return true;
    }).toList();
  }

  String _shareText(Map<String, dynamic> q) {
    final items = q['items'] is List
        ? List<Map<String, dynamic>>.from((q['items'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final lines = <String>[
      'Quotation ${strOf(q, ['quotationNumber', 'number'], strOf(q, ['id']))}',
      '',
      for (final it in items)
        '• ${strOf(it, ['title'], 'Item')} — ₹${((numOf(it, ['unitPricePaisa']) ?? 0) / 100).round()} × ${numOf(it, ['quantity']) ?? 1} = ₹${(((numOf(it, ['unitPricePaisa']) ?? 0) * (numOf(it, ['quantity']) ?? 1)) / 100).round()}',
      '',
      'Subtotal: ₹${((numOf(q, ['subtotalPaisa']) ?? 0) / 100).round()}',
      if ((numOf(q, ['discountPaisa']) ?? 0) > 0) 'Discount: −₹${((numOf(q, ['discountPaisa']) ?? 0) / 100).round()}',
      if ((numOf(q, ['taxesPaisa']) ?? 0) > 0) 'Taxes: +₹${((numOf(q, ['taxesPaisa']) ?? 0) / 100).round()}',
      'Total: ₹${((numOf(q, ['totalPaisa']) ?? 0) / 100).round()}',
      if (strOf(q, ['validUntil']).isNotEmpty) 'Valid until: ${strOf(q, ['validUntil'])}',
      '',
      '— via Agrovercity',
    ];
    return lines.join('\n');
  }

  Future<void> _shareQuotation(Map<String, dynamic> q) async {
    final phoneCtrl = TextEditingController(text: strOf(q, ['buyerPhone', 'buyerPhoneNumber']));
    final text = _shareText(q);
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final digits = phoneCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
          final waNumber = digits.length == 10 ? '91$digits' : digits;
          final waUrl = 'https://wa.me/$waNumber?text=${Uri.encodeComponent(text)}';
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              '${trLang(widget.lang, 'Send quotation', 'कोटेशन भेजें', 'कोटेशन पाठवा')} — ${strOf(q, ['quotationNumber', 'number'], strOf(q, ['id']))}',
              maxLines: 2,
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(
                        trLang(widget.lang, 'Buyer WhatsApp number', 'खरीदार का WhatsApp नंबर', 'खरेदीदाराचा WhatsApp नंबर')),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(text, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF475569))),
                  ),
                ],
              ),
            ),
            actionsAlignment: MainAxisAlignment.start,
            actionsOverflowAlignment: OverflowBarAlignment.start,
            actions: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                    onPressed: waNumber.length < 10
                        ? null
                        : () async {
                            try {
                              final ok = await launchUrl(Uri.parse(waUrl), mode: LaunchMode.externalApplication);
                              if (ctx.mounted) {
                                farmerToast(ctx,
                                    ok ? 'Opening WhatsApp…' : 'Could not open WhatsApp on this device.',
                                    ok ? const Color(0xFF059669) : Colors.red.shade700);
                              }
                            } catch (_) {
                              if (ctx.mounted) {
                                farmerToast(ctx, 'Could not open WhatsApp on this device.', Colors.red.shade700);
                              }
                            }
                          },
                    icon: const Icon(Icons.chat_rounded, size: 15),
                    label: const Text('WhatsApp', style: TextStyle(fontSize: 11.5)),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: text));
                      if (ctx.mounted) farmerToast(ctx, 'Quotation details copied.', const Color(0xFF047857));
                    },
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('Copy details', style: TextStyle(fontSize: 11.5)),
                  ),
                  TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Quotation Management', 'कोटेशन प्रबंधन', 'कोटेशन व्यवस्थापन'),
      subtitle: trLang(
        widget.lang,
        'Create & track price quotations for buyers',
        'खरीदारों के लिए मूल्य कोटेशन बनाएं और ट्रैक करें',
        'खरेदीदारांसाठी किंमत कोटेशन तयार करा व ट्रॅक करा',
      ),
      icon: Icons.request_quote_rounded,
      iconColor: _accent,
      scrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'New quotation', 'नया कोटेशन', 'नवीन कोटेशन'),
              '${trLang(widget.lang, 'Saved Quotations', 'सहेजे कोटेशन', 'जतन केलेली कोटेशन')} (${_quotations.length})',
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _tab == 0 ? _buildNewTab() : _buildSavedTab(),
          ),
        ],
      ),
    );
  }

  Widget _buildNewTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trLang(widget.lang, 'Create a price quotation', 'मूल्य कोटेशन बनाएं', 'किंमत कोटेशन तयार करा'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              Text(
                trLang(
                  widget.lang,
                  'Item, unit price, quantity, discount & taxes — saved quotations appear under the Saved Quotations tab and can be sent to the buyer on WhatsApp.',
                  'आइटम, इकाई मूल्य, मात्रा, छूट और कर — सहेजे गए कोटेशन Saved Quotations टैब में दिखते हैं और WhatsApp पर भेजे जा सकते हैं।',
                  'आयटम, एकक किंमत, प्रमाण, सूट व कर — जतन केलेली कोटेशन Saved Quotations टॅबमध्ये दिसतात व WhatsApp वर पाठवता येतात.',
                ),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openCreate,
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'New quotation', 'नया कोटेशन', 'नवीन कोटेशन')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSavedTab() {
    final visible = _visible;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        if (_listError != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFCD34D)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trLang(
                    widget.lang,
                    'The quotations list is unavailable on the server ($_listError) — showing quotations fetched individually and saved on this device.',
                    'सर्वर पर कोटेशन सूची उपलब्ध नहीं है ($_listError) — व्यक्तिगत रूप से लाए गए और इस डिवाइस पर सहेजे कोटेशन दिखा रहे हैं।',
                    'सर्वरवर कोटेशन यादी उपलब्ध नाही ($_listError) — वैयक्तिक आणलेली व या डिवाइसवर जतन केलेली कोटेशन दाखवत आहोत.',
                  ),
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF92400E)),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _loading ? null : _load,
                    child: Text(trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न')),
                  ),
                ),
              ],
            ),
          ),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: farmerInputDeco(
            trLang(widget.lang, 'Search (number / ID / buyer / item)', 'खोजें (नंबर / ID / खरीदार / आइटम)', 'शोधा (क्रमांक / ID / खरेदीदार / आयटम)'),
            icon: Icons.search_rounded,
            hint: 'QS-202611-0001, Ramesh, Vermicompost',
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _dateField(trLang(widget.lang, 'From date', 'तारीख से', 'तारीखेपासून'), fromDate, (v) => fromDate = v)),
            const SizedBox(width: 8),
            Expanded(child: _dateField(trLang(widget.lang, 'To date', 'तारीख तक', 'तारीखपर्यंत'), toDate, (v) => toDate = v)),
          ],
        ),
        const SizedBox(height: 10),
        if (_loading)
          Padding(
            padding: const EdgeInsets.all(30),
            child: Center(
              child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
            ),
          )
        else if (visible.isEmpty)
          farmerEmptyState(
            Icons.request_quote_outlined,
            trLang(widget.lang, 'No saved quotations yet.', 'अभी कोई सहेजा कोटेशन नहीं।', 'अजून जतन केलेली कोटेशन नाहीत.'),
            trLang(
              widget.lang,
              'Create a quotation and it is saved here automatically — even if the server list is down.',
              'कोटेशन बनाते ही वह अपने आप यहां सहेजा जाता है — भले ही सर्वर सूची काम न करे।',
              'कोटेशन तयार करताच ते आपोआप येथे जतन होते — सर्वर यादी बंद असली तरी.',
            ),
            _accent,
          )
        else
          ...visible.map((e) => _buildQuotationCard(e)),
      ],
    );
  }

  Widget _buildQuotationCard(Map<String, dynamic> e) {
    final status = strOf(e, ['status'], 'draft');
    final items = e['items'] is List
        ? List<Map<String, dynamic>>.from((e['items'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final firstItem = items.isNotEmpty ? items.first : <String, dynamic>{};
    final totalPaisa = e['totalPaisa'] ?? e['subtotalPaisa'];
    return farmerCard(
      borderColor: const Color(0xFFFED7AA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                    strOf(firstItem, ['title'],
                        strOf(e, ['title', 'item'], trLang(widget.lang, 'Quotation', 'कोटेशन', 'कोटेशन'))),
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              ),
              farmerStatusChip(status, status == 'accepted' ? const Color(0xFF059669) : _accent),
            ],
          ),
          Text(
            [
              strOf(e, ['quotationNumber', 'number']),
              strOf(e, ['createdAt']).split('T').first,
              if (strOf(e, ['validUntil']).isNotEmpty)
                '${trLang(widget.lang, 'valid until', 'वैध तक', 'वैधता')} ${strOf(e, ['validUntil'])}',
            ].where((x) => x.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (firstItem['unitPricePaisa'] is num)
                '₹${((firstItem['unitPricePaisa'] as num) / 100).round()} × ${firstItem['quantity'] ?? 1}',
              if (items.length > 1) '+${items.length - 1} ${trLang(widget.lang, 'more items', 'और आइटम', 'आणखी आयटम')}',
              if (e['discountPaisa'] is num && (e['discountPaisa'] as num) > 0)
                '− ₹${((e['discountPaisa'] as num) / 100).round()}',
              if (e['taxesPaisa'] is num && (e['taxesPaisa'] as num) > 0)
                '+ ₹${((e['taxesPaisa'] as num) / 100).round()} ${trLang(widget.lang, 'taxes', 'कर', 'कर')}',
              if (totalPaisa is num) '= ₹${(totalPaisa / 100).round()}',
            ].where((x) => x.isNotEmpty).join(' '),
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
          ),
          if (strOf(e, ['buyerUid', 'buyerName']).isNotEmpty)
            Text(
              '${trLang(widget.lang, 'Buyer', 'खरीदार', 'खरेदीदार')}: ${strOf(e, ['buyerName', 'buyerUid'])}',
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => _shareQuotation(e),
                icon: const Icon(Icons.chat_rounded, size: 13),
                label: Text(trLang(widget.lang, 'Send via WhatsApp', 'WhatsApp पर भेजें', 'WhatsApp वर पाठवा')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF16A34A),
                  side: const BorderSide(color: Color(0xFF86EFAC)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dateField(String label, String value, void Function(String) onPicked) {
    return Builder(
      builder: (ctx) => InkWell(
        onTap: () async {
          final now = DateTime.now();
          final d = await showDatePicker(
              context: ctx, initialDate: now, firstDate: DateTime(now.year - 2), lastDate: DateTime(now.year + 1));
          if (d != null) {
            onPicked(
                '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
            setState(() {});
          }
        },
        child: InputDecorator(
          decoration: farmerInputDeco(label),
          child: Text(value.isEmpty ? 'mm/dd/yyyy' : value,
              style: GoogleFonts.inter(
                  fontSize: 11, color: value.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF0F172A))),
        ),
      ),
    );
  }

  void _openCreate() {
    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    // Empty by default (2026-12-15) — the seller types the line values;
    // validation below requires quantity > 0 (discount/tax default to 0
    // server-side when left blank).
    final qtyCtrl = TextEditingController();
    final discountCtrl = TextEditingController();
    final taxesCtrl = TextEditingController();
    String validUntil = '';
    final buyerCtrl = TextEditingController();
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final valid = titleCtrl.text.trim().isNotEmpty &&
              (double.tryParse(priceCtrl.text) ?? 0) > 0 &&
              (double.tryParse(qtyCtrl.text) ?? 0) > 0;
          return AlertDialog(
            title: Text(trLang(widget.lang, 'New quotation', 'नया कोटेशन', 'नवीन कोटेशन'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: titleCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Item *', 'आइटम *', 'आयटम *'),
                        hint: trLang(widget.lang, 'e.g. Vermicompost 5kg', 'जैसे वर्मीकंपोस्ट 5kg', 'उदा. वर्मीकंपोस्ट 5kg')),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDlg(() {}),
                        decoration: farmerInputDeco(trLang(widget.lang, 'Unit price (₹) *', 'इकाई मूल्य (₹) *', 'एकक किंमत (₹) *'),
                            hint: trLang(widget.lang, 'e.g. 450', 'जैसे 450', 'उदा. 450')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDlg(() {}),
                        decoration: farmerInputDeco(trLang(widget.lang, 'Quantity *', 'मात्रा *', 'प्रमाण *'),
                            hint: trLang(widget.lang, 'e.g. 1', 'जैसे 1', 'उदा. 1')),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: discountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Discount (₹)', 'छूट (₹)', 'सूट (₹)')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: taxesCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Taxes (₹)', 'कर (₹)', 'कर (₹)')),
                      ),
                    ),
                  ]),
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
                  const SizedBox(height: 10),
                  TextField(
                    controller: buyerCtrl,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Buyer user ID (optional)', 'खरीदार यूज़र ID (वैकल्पिक)', 'खरेदीदार यूझर ID (ऐच्छिक)')),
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
                        try {
                          // Server schema (QuotationIn): items[] with
                          // unitPricePaisa + required validUntil; discount/
                          // taxes in paise — differs from the web form fields.
                          final until = validUntil.isNotEmpty
                              ? validUntil
                              : DateTime.now().add(const Duration(days: 30)).toIso8601String().substring(0, 10);
                          final created = await ApiService.createAmsQuotation({
                            'items': [
                              {
                                'title': titleCtrl.text.trim(),
                                'unitPricePaisa':
                                    ((double.tryParse(priceCtrl.text) ?? 0) * 100).round(),
                                'quantity': double.tryParse(qtyCtrl.text) ?? 1,
                              }
                            ],
                            'validUntil': until,
                            if ((double.tryParse(discountCtrl.text) ?? 0) > 0)
                              'discountPaisa': ((double.tryParse(discountCtrl.text) ?? 0) * 100).round(),
                            if ((double.tryParse(taxesCtrl.text) ?? 0) > 0)
                              'taxesPaisa': ((double.tryParse(taxesCtrl.text) ?? 0) * 100).round(),
                            if (buyerCtrl.text.trim().isNotEmpty) 'buyerUid': buyerCtrl.text.trim(),
                          });
                          // Save locally so the quotation stays visible even
                          // while the server list endpoint 500s (gap #57).
                          if (created.isNotEmpty) {
                            _localSaved.removeWhere((q) => strOf(q, ['id']) == strOf(created, ['id']));
                            _localSaved.insert(0, created);
                            await _persistLocalSaved();
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Quotation created — saved under Saved Quotations.',
                                  'कोटेशन बनाया गया — Saved Quotations में सहेजा गया।', 'कोटेशन तयार — Saved Quotations मध्ये जतन.'),
                              _accent,
                            );
                          }
                          await _load();
                          // Show the user exactly where their quotation lives.
                          if (mounted) setState(() => _tab = 1);
                        } on ApiException catch (e) {
                          setDlg(() => busy = false);
                          if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                        }
                      },
                child: Text(busy
                    ? trLang(widget.lang, 'Creating…', 'बनाया जा रहा है…', 'तयार होत आहे…')
                    : trLang(widget.lang, 'Create Quotation', 'कोटेशन बनाएं', 'कोटेशन तयार करा')),
              ),
            ],
          );
        },
      ),
    );
  }
}
