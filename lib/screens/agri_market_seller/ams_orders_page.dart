// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Orders Received
// Web parity: /agriMarketSeller/orders (OrdersView.tsx) — status bucket
// chips, order cards (items, total, buyer, delivery, payment, dispatch,
// status history), actions (Accept / Reject / Mark packed / Mark shipped)
// + dispatch form (Delivery partner, Tracking reference).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsOrdersPage extends StatefulWidget {
  final String lang;
  const AmsOrdersPage({super.key, this.lang = 'en'});

  @override
  State<AmsOrdersPage> createState() => _AmsOrdersPageState();
}

class _AmsOrdersPageState extends State<AmsOrdersPage> {
  static const Color _accent = Color(0xFFF57C00);
  static const _buckets = ['', 'placed', 'confirmed', 'shipped', 'out_for_delivery', 'delivered', 'cancelled'];
  static const _actionLabels = {
    'accept': 'Accept order',
    'reject': 'Reject',
    'pack': 'Mark packed',
    'ship': 'Mark shipped',
  };

  bool _loading = true;
  List<Map<String, dynamic>> _orders = [];
  String _bucket = '';
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ApiService.getAmsOrders();
    if (!mounted) return;
    setState(() {
      _orders = rows;
      _loading = false;
    });
  }

  Future<void> _act(Map<String, dynamic> order, String action) async {
    final id = strOf(order, ['id', 'orderId']);
    setState(() => _busyId = id);
    try {
      await ApiService.amsOrderAction(id, action);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Order $id — $action done.', 'ऑर्डर $id — $action हुआ।', 'ऑर्डर $id — $action झाले.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _openDispatch(Map<String, dynamic> order) {
    final id = strOf(order, ['id', 'orderId']);
    final partnerCtrl = TextEditingController();
    final trackingCtrl = TextEditingController();
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Dispatch order', 'ऑर्डर डिस्पैच करें', 'ऑर्डर डिस्पॅच करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: partnerCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Delivery partner', 'डिलीवरी पार्टनर', 'डिलिव्हरी पार्टनर')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: trackingCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Tracking reference', 'ट्रैकिंग संदर्भ', 'ट्रॅकिंग संदर्भ')),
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
                      try {
                        await ApiService.saveAmsDispatch(id, {
                          if (partnerCtrl.text.trim().isNotEmpty) 'deliveryPartner': partnerCtrl.text.trim(),
                          if (trackingCtrl.text.trim().isNotEmpty) 'trackingReference': trackingCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Dispatch details saved.', 'डिस्पैच विवरण सहेजा गया।', 'डिस्पॅच तपशील जतन झाला.'),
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

  @override
  Widget build(BuildContext context) {
    final visible = _bucket.isEmpty
        ? _orders
        : _orders.where((o) => strOf(o, ['status']) == _bucket).toList();
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Orders Received', 'प्राप्त ऑर्डर', 'प्राप्त ऑर्डर'),
      subtitle: trLang(
        widget.lang,
        'Accept, pack, ship & dispatch buyer orders',
        'खरीदार ऑर्डर स्वीकारें, पैक करें, भेजें और डिस्पैच करें',
        'खरेदीदार ऑर्डर स्वीकारा, पॅक करा, पाठवा व डिस्पॅच करा',
      ),
      icon: Icons.receipt_long_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading orders…', 'ऑर्डर लोड हो रहे हैं…', 'ऑर्डर लोड होत आहेत…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _buckets.map((b) {
                      final label = b.isEmpty ? trLang(widget.lang, 'All', 'सभी', 'सर्व') : b.replaceAll('_', ' ');
                      final selected = _bucket == b;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: GestureDetector(
                          onTap: () => setState(() => _bucket = b),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: selected ? _accent : Colors.white,
                              border: Border.all(color: selected ? _accent : const Color(0xFFE2E8F0)),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(label,
                                style: GoogleFonts.inter(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: selected ? Colors.white : const Color(0xFF64748B))),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
                if (visible.isEmpty)
                  farmerEmptyState(
                    Icons.receipt_long_outlined,
                    trLang(widget.lang, 'No orders in this bucket.', 'इस बकेट में कोई ऑर्डर नहीं।', 'या बकेटमध्ये ऑर्डर नाहीत.'),
                    '',
                    _accent,
                  )
                else
                  ...visible.map(_orderCard),
              ],
            ),
    );
  }

  Widget _orderCard(Map<String, dynamic> o) {
    final id = strOf(o, ['id', 'orderId']);
    final status = strOf(o, ['status'], 'placed');
    final items = o['items'] is List ? (o['items'] as List) : const [];
    final total = o['totalRupees'] ?? o['total'] ?? o['amountRupees'];
    final busy = _busyId == id;
    final history = o['statusHistory'] is List ? (o['statusHistory'] as List) : const [];
    return farmerCard(
      borderColor: const Color(0xFFFED7AA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('#$id',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              ),
              farmerStatusChip(status.replaceAll('_', ' '), status == 'cancelled' ? const Color(0xFF64748B) : _accent),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${trLang(widget.lang, 'Ordered', 'ऑर्डर किया', 'ऑर्डर केले')}: ${items.isNotEmpty ? items.map((i) => i is Map ? strOf(Map<String, dynamic>.from(i), ['title', 'name', 'productId']) : '$i').join(', ') : '—'}',
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
          ),
          Text(
            [
              if (total is num) '${trLang(widget.lang, 'Total', 'कुल', 'एकूण')}: ₹${(total > 10000 ? total / 100 : total).round()}',
              if (strOf(o, ['buyerName', 'buyer']).isNotEmpty)
                '${trLang(widget.lang, 'Buyer', 'खरीदार', 'खरेदीदार')}: ${strOf(o, ['buyerName', 'buyer'])}',
              if (strOf(o, ['paymentStatus', 'payment']).isNotEmpty)
                '${trLang(widget.lang, 'Payment', 'भुगतान', 'पेमेंट')}: ${strOf(o, ['paymentStatus', 'payment'])}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
          ),
          if (strOf(o, ['deliveryAddress', 'address']).isNotEmpty)
            Text(
              '${trLang(widget.lang, 'Delivery address', 'डिलीवरी पता', 'डिलिव्हरी पत्ता')}: ${strOf(o, ['deliveryAddress', 'address'])}',
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
            ),
          if (o['dispatch'] is Map) ...[
            const SizedBox(height: 3),
            Text(
              '${trLang(widget.lang, 'Dispatch', 'डिस्पैच', 'डिस्पॅच')}: ${strOf(Map<String, dynamic>.from(o['dispatch'] as Map), ['deliveryPartner'], '—')}'
              '${strOf(Map<String, dynamic>.from(o['dispatch'] as Map), ['trackingReference']).isNotEmpty ? ' · ${strOf(Map<String, dynamic>.from(o['dispatch'] as Map), ['trackingReference'])}' : ''}',
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF0369A1)),
            ),
          ],
          if (history.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '${trLang(widget.lang, 'Status history', 'स्थिति इतिहास', 'स्थिती इतिहास')}: ${history.map((h) => h is Map ? strOf(Map<String, dynamic>.from(h), ['status']) : '$h').join(' → ')}',
                style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (['placed', 'paid', 'confirmed'].contains(status)) ...[
                _actionBtn(o, 'accept', busy),
                _actionBtn(o, 'reject', busy),
              ],
              if (status == 'confirmed') _actionBtn(o, 'pack', busy),
              if (status == 'packed') _actionBtn(o, 'ship', busy),
              if (['confirmed', 'packed', 'shipped'].contains(status))
                OutlinedButton.icon(
                  onPressed: () => _openDispatch(o),
                  icon: const Icon(Icons.local_shipping_outlined, size: 12),
                  label: Text(trLang(widget.lang, 'Dispatch', 'डिस्पैच', 'डिस्पॅच')),
                  style: _smallOutline(),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(Map<String, dynamic> order, String action, bool busy) {
    return ElevatedButton(
      onPressed: busy ? null : () => _act(order, action),
      style: ElevatedButton.styleFrom(
        backgroundColor: action == 'reject' ? const Color(0xFFE11D48) : _accent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
      child: Text(trLang(widget.lang, _actionLabels[action]!, _actionLabels[action]!, _actionLabels[action]!)),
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
}
