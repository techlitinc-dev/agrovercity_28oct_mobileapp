// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Quotation Management
// Web parity: /agriMarketSeller/quotations (QuotationsView.tsx) — New
// quotation form (Item, unit price, qty, discount, taxes, valid until,
// buyer uid optional) + search + from/to filters + list.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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

  bool _loading = true;
  List<Map<String, dynamic>> _quotations = [];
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

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ApiService.getAmsQuotations();
    if (!mounted) return;
    setState(() {
      _quotations = rows;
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

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
          const SizedBox(height: 10),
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
              trLang(widget.lang, 'No quotations yet.', 'अभी कोई कोटेशन नहीं।', 'अजून कोटेशन नाहीत.'),
              trLang(
                widget.lang,
                'Create a quotation for a buyer and it will appear here.',
                'खरीदार के लिए कोटेशन बनाएं, वह यहां दिखेगा।',
                'खरेदीदारासाठी कोटेशन तयार करा, ते येथे दिसेल.',
              ),
              _accent,
            )
          else
            ...visible.map((e) {
              final status = strOf(e, ['status'], 'draft');
              final items = e['items'] is List
                  ? List<Map<String, dynamic>>.from((e['items'] as List).whereType<Map>())
                  : <Map<String, dynamic>>[];
              final firstItem = items.isNotEmpty ? items.first : <String, dynamic>{};
              final unitPricePaisa = firstItem['unitPricePaisa'];
              final qty = firstItem['quantity'];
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
                        if (unitPricePaisa is num) '₹${(unitPricePaisa / 100).round()} × ${qty ?? 1}',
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
                  ],
                ),
              );
            }),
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
                          await ApiService.createAmsQuotation({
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
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Quotation created.', 'कोटेशन बनाया गया।', 'कोटेशन तयार झाले.'),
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
                    : trLang(widget.lang, 'Create Quotation', 'कोटेशन बनाएं', 'कोटेशन तयार करा')),
              ),
            ],
          );
        },
      ),
    );
  }
}
