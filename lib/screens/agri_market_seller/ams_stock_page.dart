// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Stock Management
// Web parity: /agriMarketSeller/stock (StockView.tsx) — Stock in / out /
// Adjust-to-count entries with reason, low-stock alerts, movements list.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsStockPage extends StatefulWidget {
  final String lang;
  const AmsStockPage({super.key, this.lang = 'en'});

  @override
  State<AmsStockPage> createState() => _AmsStockPageState();
}

class _AmsStockPageState extends State<AmsStockPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  List<Map<String, dynamic>> _stock = [];
  List<Map<String, dynamic>> _alerts = [];
  List<Map<String, dynamic>> _movements = [];
  List<Map<String, dynamic>> _products = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getAmsStock(),
      ApiService.getAmsStockMovements(),
      ApiService.getAmsProducts(),
    ]);
    if (!mounted) return;
    final stock = results[0] as Map<String, dynamic>;
    setState(() {
      _stock = stock['items'] is List
          ? List<Map<String, dynamic>>.from((stock['items'] as List).whereType<Map>())
          : [];
      _alerts = stock['lowStockAlerts'] is List
          ? List<Map<String, dynamic>>.from((stock['lowStockAlerts'] as List).whereType<Map>())
          : [];
      _movements = results[1] as List<Map<String, dynamic>>;
      _products = results[2] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Stock Management', 'स्टॉक प्रबंधन', 'स्टॉक व्यवस्थापन'),
      subtitle: trLang(
        widget.lang,
        'Stock in / out entries, low-stock alerts & movements',
        'स्टॉक इन / आउट एंट्री, कम-स्टॉक अलर्ट और मूवमेंट',
        'स्टॉक इन / आउट नोंदी, कमी-स्टॉक अलर्ट व मूव्हमेंट',
      ),
      icon: Icons.warehouse_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading stock…', 'स्टॉक लोड हो रहा है…', 'स्टॉक लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _products.isEmpty ? null : _openEntryForm,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(trLang(widget.lang, 'Stock in / out entry', 'स्टॉक इन / आउट एंट्री', 'स्टॉक इन / आउट नोंद')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                    ),
                  ),
                ),
                if (_products.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      trLang(widget.lang, 'No products yet — add a product first.', 'अभी कोई प्रोडक्ट नहीं — पहले प्रोडक्ट जोड़ें।', 'अजून प्रोडक्ट नाहीत — आधी प्रोडक्ट जोडा.'),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                    ),
                  ),
                const SizedBox(height: 10),
                if (_alerts.isNotEmpty)
                  farmerCard(
                    borderColor: const Color(0xFFFDE68A),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(trLang(widget.lang, 'Low-stock alerts', 'कम-स्टॉक अलर्ट', 'कमी-स्टॉक अलर्ट'),
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFFB45309))),
                        const SizedBox(height: 6),
                        ..._alerts.map((a) => Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                '• ${strOf(a, ['title', 'name', 'productId'])} — ${trLang(widget.lang, 'stock', 'स्टॉक', 'स्टॉक')} ${a['stock'] ?? 0}',
                                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF92400E)),
                              ),
                            )),
                      ],
                    ),
                  ),
                if (_alerts.isNotEmpty) const SizedBox(height: 10),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('${trLang(widget.lang, 'Current stock', 'वर्तमान स्टॉक', 'सध्याचा स्टॉक')} (${_stock.length})',
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      if (_stock.isEmpty)
                        Text(trLang(widget.lang, 'No stock rows yet.', 'अभी कोई स्टॉक नहीं।', 'अजून स्टॉक नाही.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        ..._stock.map((s) => Container(
                              margin: const EdgeInsets.only(bottom: 5),
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(strOf(s, ['title', 'name', 'productId'], trLang(widget.lang, 'Product', 'प्रोडक्ट', 'प्रोडक्ट')),
                                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                  ),
                                  Text('${s['stock'] ?? s['quantity'] ?? 0} ${strOf(s, ['unit'])}',
                                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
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
                      Text('${trLang(widget.lang, 'Stock movements', 'स्टॉक मूवमेंट', 'स्टॉक मूव्हमेंट')} (${_movements.length})',
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      if (_movements.isEmpty)
                        Text(trLang(widget.lang, 'No stock movements yet.', 'अभी कोई स्टॉक मूवमेंट नहीं।', 'अजून स्टॉक मूव्हमेंट नाही.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        ..._movements.take(15).map((m) {
                          final kind = strOf(m, ['kind'], 'in');
                          final qty = m['quantity'] ?? m['qty'] ?? 0;
                          final positive = kind != 'out';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 5),
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)),
                            child: Row(
                              children: [
                                Icon(
                                  positive ? Icons.south_west_rounded : Icons.north_east_rounded,
                                  size: 14,
                                  color: positive ? const Color(0xFF059669) : const Color(0xFFE11D48),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(strOf(m, ['title', 'productTitle', 'productId'], trLang(widget.lang, 'Product', 'प्रोडक्ट', 'प्रोडक्ट')),
                                          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                      Text(
                                        [
                                          kind,
                                          if (strOf(m, ['reason']).isNotEmpty) strOf(m, ['reason']),
                                          strOf(m, ['createdAt']).split('T').first,
                                        ].where((e) => e.isNotEmpty).join(' · '),
                                        style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                                      ),
                                    ],
                                  ),
                                ),
                                Text('${positive ? '+' : '−'}$qty',
                                    style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        color: positive ? const Color(0xFF059669) : const Color(0xFFE11D48))),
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

  void _openEntryForm() {
    String productId = strOf(_products.first, ['id', 'productId', '_id']);
    String kind = 'in';
    final qtyCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Stock in / out entry', 'स्टॉक इन / आउट एंट्री', 'स्टॉक इन / आउट नोंद'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: productId,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Product', 'प्रोडक्ट', 'प्रोडक्ट')),
                  items: _products
                      .map((p) => DropdownMenuItem(
                            value: strOf(p, ['id', 'productId', '_id']),
                            child: Text(strOf(p, ['title', 'name'], 'Product'),
                                overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                          ))
                      .toList(),
                  onChanged: (v) => setDlg(() => productId = v ?? productId),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: kind,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Kind', 'प्रकार', 'प्रकार')),
                  items: [
                    DropdownMenuItem(value: 'in', child: Text(trLang(widget.lang, 'Stock in', 'स्टॉक इन', 'स्टॉक इन'), style: const TextStyle(fontSize: 12))),
                    DropdownMenuItem(value: 'out', child: Text(trLang(widget.lang, 'Stock out', 'स्टॉक आउट', 'स्टॉक आउट'), style: const TextStyle(fontSize: 12))),
                    DropdownMenuItem(value: 'adjust', child: Text(trLang(widget.lang, 'Adjust to count', 'गिनती से समायोजित', 'गणनेनुसार समायोजित'), style: const TextStyle(fontSize: 12))),
                  ],
                  onChanged: (v) => setDlg(() => kind = v ?? kind),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setDlg(() {}),
                  decoration: farmerInputDeco(trLang(widget.lang, 'Quantity *', 'मात्रा *', 'प्रमाण *')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Reason', 'कारण', 'कारण'),
                    hint: trLang(widget.lang, 'fresh batch / damaged / physical count', 'नई बैच / खराब / भौतिक गिनती', 'नवीन बॅच / खराब / प्रत्यक्ष गणना'),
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
              onPressed: (busy || (int.tryParse(qtyCtrl.text) ?? 0) <= 0)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.addAmsStockEntry({
                          'productId': productId,
                          'kind': kind,
                          'quantity': int.parse(qtyCtrl.text),
                          if (reasonCtrl.text.trim().isNotEmpty) 'reason': reasonCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Stock entry recorded.', 'स्टॉक एंट्री दर्ज हुई।', 'स्टॉक नोंद दर्ज झाली.'),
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
                  : trLang(widget.lang, 'Save Entry', 'एंट्री सहेजें', 'नोंद जतन करा')),
            ),
          ],
        ),
      ),
    );
  }
}
