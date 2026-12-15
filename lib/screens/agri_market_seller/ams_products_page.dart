// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — My Products
// Web parity: /agriMarketSeller/products (ProductsView.tsx) — "New product"
// form (Title, Category, MRP ₹, Selling price ₹ ≤ MRP, Opening stock, Unit,
// min/max order qty, low-stock alert) → POST /v1/my-products; product cards
// with stock chips + delete.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';

class AmsProductsPage extends StatefulWidget {
  final String lang;
  const AmsProductsPage({super.key, this.lang = 'en'});

  @override
  State<AmsProductsPage> createState() => _AmsProductsPageState();
}

class _AmsProductsPageState extends State<AmsProductsPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  List<Map<String, dynamic>> _products = [];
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
    final rows = await ApiService.getAmsProducts();
    if (!mounted) return;
    setState(() {
      _products = rows;
      _loadError = ApiService.lastLoadError(ApiService.tagAmsProducts);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'My Products', 'मेरे प्रोडक्ट', 'माझी प्रोडक्ट'),
      subtitle: trLang(
        widget.lang,
        'Product listings for the Agri Market catalog',
        'Agri Market कैटलॉग के लिए प्रोडक्ट लिस्टिंग',
        'Agri Market कॅटलॉगसाठी प्रोडक्ट लिस्टिंग',
      ),
      icon: Icons.inventory_2_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _openAddProduct,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(trLang(widget.lang, 'New product', 'नया प्रोडक्ट', 'नवीन प्रोडक्ट')),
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
          if (_loading)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading products…', 'प्रोडक्ट लोड हो रहे हैं…', 'प्रोडक्ट लोड होत आहेत…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          else if (_loadError != null && _products.isEmpty)
            LoadErrorState(
              message: _loadError!,
              onRetry: _load,
              retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
            )
          else if (_products.isEmpty)
            farmerEmptyState(
              Icons.inventory_2_outlined,
              trLang(widget.lang, 'No products yet.', 'अभी कोई प्रोडक्ट नहीं।', 'अजून प्रोडक्ट नाहीत.'),
              trLang(
                widget.lang,
                'Add your first product to list it on the Agri Market.',
                'Agri Market पर सूचीबद्ध करने के लिए अपना पहला प्रोडक्ट जोड़ें।',
                'Agri Market वर सूचीबद्ध करण्यासाठी तुमचा पहिला प्रोडक्ट जोडा.',
              ),
              _accent,
            )
          else
            ..._products.map(_productCard),
        ],
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> p) {
    final id = strOf(p, ['id', 'productId', '_id']);
    final mrp = p['mrp'];
    final price = p['discountedPrice'] ?? p['sellingPrice'] ?? p['price'];
    final stock = p['stock'];
    final lowAt = p['lowStockThreshold'];
    final outOfStock = stock is num && stock <= 0;
    final lowStock = !outOfStock && stock is num && lowAt is num && stock <= lowAt;
    return farmerCard(
      borderColor: const Color(0xFFFED7AA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strOf(p, ['title', 'name'], trLang(widget.lang, 'Product', 'प्रोडक्ट', 'प्रोडक्ट')),
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                    Text(
                      [
                        strOf(p, ['category']),
                        strOf(p, ['unit']),
                        if (p['batchNo'] != null) '${p['batchNo']}',
                      ].where((e) => e.isNotEmpty).join(' · '),
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),
              farmerStatusChip(
                outOfStock
                    ? trLang(widget.lang, 'Out of stock', 'स्टॉक खत्म', 'स्टॉक संपला')
                    : lowStock
                        ? trLang(widget.lang, 'Low stock', 'कम स्टॉक', 'कमी स्टॉक')
                        : '${trLang(widget.lang, 'Stock', 'स्टॉक', 'स्टॉक')}: ${stock ?? 0}',
                outOfStock
                    ? const Color(0xFFE11D48)
                    : lowStock
                        ? const Color(0xFFB45309)
                        : const Color(0xFF059669),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (mrp is num) 'MRP ₹${mrp.round()}',
              if (price is num) '${trLang(widget.lang, 'Selling', 'विक्री', 'विक्री')} ₹${price.round()}',
              if (p['minOrderQty'] != null) 'Min ${p['minOrderQty']}',
              if (p['maxOrderQty'] != null) 'Max ${p['maxOrderQty']}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF475569)),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: _busyId == id ? null : () => _delete(p),
              icon: const Icon(Icons.delete_outline_rounded, size: 13),
              label: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE11D48),
                side: const BorderSide(color: Color(0xFFFECDD3)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(Map<String, dynamic> p) async {
    final id = strOf(p, ['id', 'productId', '_id']);
    final title = strOf(p, ['title', 'name']);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          trLang(widget.lang, 'Delete "$title"?', '"$title" हटाएं?', '"$title" हटवायचा?'),
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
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
      await ApiService.deleteMyProduct(id);
      if (mounted) {
        farmerToast(context, trLang(widget.lang, 'Product deleted.', 'प्रोडक्ट हटाया गया।', 'प्रोडक्ट हटवला.'), _accent);
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _openAddProduct() {
    final titleCtrl = TextEditingController();
    final categoryCtrl = TextEditingController();
    final unitCtrl = TextEditingController();
    final mrpCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final stockCtrl = TextEditingController();
    final minCtrl = TextEditingController();
    final maxCtrl = TextEditingController();
    final lowCtrl = TextEditingController();
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final mrp = double.tryParse(mrpCtrl.text);
          final price = double.tryParse(priceCtrl.text);
          final stock = int.tryParse(stockCtrl.text);
          final priceExceeds = mrp != null && price != null && price > mrp;
          final valid = titleCtrl.text.trim().isNotEmpty &&
              categoryCtrl.text.trim().isNotEmpty &&
              unitCtrl.text.trim().isNotEmpty &&
              mrp != null &&
              mrp > 0 &&
              price != null &&
              price > 0 &&
              !priceExceeds &&
              stock != null &&
              stock >= 0;
          return AlertDialog(
            title: Text(trLang(widget.lang, 'New product', 'नया प्रोडक्ट', 'नवीन प्रोडक्ट'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: titleCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Title *', 'शीर्षक *', 'शीर्षक *'),
                        hint: 'Organic Vermicompost 5kg'),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: categoryCtrl,
                        onChanged: (_) => setDlg(() {}),
                        decoration: farmerInputDeco(trLang(widget.lang, 'Category *', 'श्रेणी *', 'श्रेणी *'),
                            hint: 'Organic Inputs'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: unitCtrl,
                        onChanged: (_) => setDlg(() {}),
                        decoration: farmerInputDeco(trLang(widget.lang, 'Unit *', 'इकाई *', 'एकक *'),
                            hint: trLang(widget.lang, 'bag / kg / litre', 'बैग / किलो / लीटर', 'पोती / किलो / लिटर')),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: mrpCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDlg(() {}),
                        decoration: farmerInputDeco(trLang(widget.lang, 'MRP (₹) *', 'MRP (₹) *', 'MRP (₹) *')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDlg(() {}),
                        decoration: farmerInputDeco(trLang(widget.lang, 'Selling price (₹) *', 'विक्री मूल्य (₹) *', 'विक्री किंमत (₹) *')),
                      ),
                    ),
                  ]),
                  if (priceExceeds)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        trLang(widget.lang, 'Selling price must not exceed MRP.', 'विक्री मूल्य MRP से अधिक नहीं होना चाहिए।', 'विक्री किंमत MRP पेक्षा जास्त असू शकत नाही.'),
                        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFFE11D48)),
                      ),
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: stockCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Opening stock *', 'शुरुआती स्टॉक *', 'सुरुवातीचा स्टॉक *')),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: minCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Min order qty', 'न्यूनतम ऑर्डर', 'किमान ऑर्डर')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: maxCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Max order qty', 'अधिकतम ऑर्डर', 'कमाल ऑर्डर')),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  TextField(
                    controller: lowCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Low-stock alert at', 'कम-स्टॉक अलर्ट स्तर', 'कमी-स्टॉक अलर्ट स्तर')),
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
                          await ApiService.createMyProduct({
                            'title': titleCtrl.text.trim(),
                            'category': categoryCtrl.text.trim(),
                            'unit': unitCtrl.text.trim(),
                            'mrp': mrp.round(),
                            'discountedPrice': price.round(),
                            'stock': stock,
                            if (int.tryParse(minCtrl.text) != null) 'minOrderQty': int.parse(minCtrl.text),
                            if (int.tryParse(maxCtrl.text) != null) 'maxOrderQty': int.parse(maxCtrl.text),
                            if (int.tryParse(lowCtrl.text) != null) 'lowStockThreshold': int.parse(lowCtrl.text),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Product "${titleCtrl.text.trim()}" added.',
                                  'प्रोडक्ट "${titleCtrl.text.trim()}" जोड़ा गया।', 'प्रोडक्ट "${titleCtrl.text.trim()}" जोडला.'),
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
                    ? trLang(widget.lang, 'Adding…', 'जोड़ा जा रहा है…', 'जोडत आहे…')
                    : trLang(widget.lang, 'Add Product', 'प्रोडक्ट जोड़ें', 'प्रोडक्ट जोडा')),
              ),
            ],
          );
        },
      ),
    );
  }
}
