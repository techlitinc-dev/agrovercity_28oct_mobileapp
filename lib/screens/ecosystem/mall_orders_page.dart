// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Agri Market: My Orders
// Web parity: /mall/orders (BuyerOrdersView.tsx) — order cards with status,
// cancel (with reason), invoice PDF download, reorder for delivered orders.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../utils/file_download.dart';
import '../farmer/farmer_page_common.dart';

class MallOrdersPage extends StatefulWidget {
  final String lang;
  const MallOrdersPage({super.key, this.lang = 'en'});

  @override
  State<MallOrdersPage> createState() => _MallOrdersPageState();
}

class _MallOrdersPageState extends State<MallOrdersPage> {
  static const Color _accent = Color(0xFF1E7B44);
  static const _cancellable = ['placed', 'paid', 'confirmed', 'packed', 'processing'];

  bool _loading = true;
  List<Map<String, dynamic>> _orders = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ApiService.getMyMallOrders();
    if (!mounted) return;
    setState(() {
      _orders = rows;
      _loading = false;
    });
  }

  String _statusLabel(String s) => switch (s) {
        'placed' => trLang(widget.lang, 'Placed', 'प्लेस्ड', 'प्लेस्ड'),
        'paid' => trLang(widget.lang, 'Confirmed', 'पुष्टि हुई', 'निश्चित'),
        'confirmed' => trLang(widget.lang, 'Confirmed', 'पुष्टि हुई', 'निश्चित'),
        'packed' => trLang(widget.lang, 'Packed', 'पैक हुआ', 'पॅक झाला'),
        'shipped' => trLang(widget.lang, 'Shipped', 'भेजा गया', 'पाठवला'),
        'delivered' || 'closed' => trLang(widget.lang, 'Delivered', 'डिलीवर हुआ', 'डिलिव्हर झाला'),
        'cancelled' => trLang(widget.lang, 'Cancelled', 'रद्द', 'रद्द'),
        'returned' => trLang(widget.lang, 'Returned', 'वापस', 'परत'),
        _ => s,
      };

  Future<void> _cancel(Map<String, dynamic> order) async {
    final id = strOf(order, ['id', 'orderId']);
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trLang(widget.lang, 'Cancel this order?', 'यह ऑर्डर रद्द करें?', 'ही ऑर्डर रद्द करायची?'),
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: reasonCtrl,
          decoration: farmerInputDeco(
              trLang(widget.lang, 'Reason (optional)', 'कारण (वैकल्पिक)', 'कारण (ऐच्छिक)')),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Back', 'वापस', 'मागे'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE11D48), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Cancel Order', 'ऑर्डर रद्द करें', 'ऑर्डर रद्द करा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = id);
    try {
      await ApiService.cancelMallOrder(id, reason: reasonCtrl.text.trim());
      if (mounted) {
        farmerToast(
          context,
          trLang(
            widget.lang,
            'Order cancelled. Any payment made will be refunded to the original method.',
            'ऑर्डर रद्द हुई। किया गया भुगतान मूल माध्यम से वापस मिलेगा।',
            'ऑर्डर रद्द झाली. केलेले पेमेंट मूळ पद्धतीने परत मिळेल.',
          ),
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

  Future<void> _invoice(Map<String, dynamic> order) async {
    final id = strOf(order, ['id', 'orderId']);
    setState(() => _busyId = id);
    final bytes = await ApiService.downloadOrderInvoice(id);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (bytes == null) {
      farmerToast(
        context,
        trLang(widget.lang, 'Invoice unavailable for this order.', 'इस ऑर्डर का इनवॉइस उपलब्ध नहीं।', 'या ऑर्डरचे इनव्हॉइस उपलब्ध नाही.'),
        Colors.red.shade700,
      );
      return;
    }
    downloadBytes('invoice-$id.pdf', bytes, mimeType: 'application/pdf');
    farmerToast(
      context,
      trLang(widget.lang, 'Invoice downloaded.', 'इनवॉइस डाउनलोड हुआ।', 'इनव्हॉइस डाउनलोड झाले.'),
      _accent,
    );
  }

  Future<void> _reorder(Map<String, dynamic> order) async {
    final id = strOf(order, ['id', 'orderId']);
    setState(() => _busyId = id);
    final ok = await ApiService.reorderMallOrder(id);
    if (!mounted) return;
    setState(() => _busyId = null);
    farmerToast(
      context,
      ok
          ? trLang(widget.lang, 'Items added back to your cart.', 'आइटम आपके कार्ट में वापस जोड़े गए।', 'आयटम तुमच्या कार्टमध्ये पुन्हा जोडले.')
          : trLang(widget.lang, 'Could not reorder — please try again.', 'रीऑर्डर नहीं हुआ — फिर प्रयास करें।', 'रीऑर्डर झाले नाही — पुन्हा प्रयत्न करा.'),
      ok ? _accent : Colors.red.shade700,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'My Orders', 'मेरे ऑर्डर', 'माझ्या ऑर्डर'),
      subtitle: trLang(
        widget.lang,
        'Agri Market orders — track, cancel, invoice & reorder',
        'Agri Market ऑर्डर — ट्रैक, रद्द, इनवॉइस और रीऑर्डर',
        'Agri Market ऑर्डर — ट्रॅक, रद्द, इनव्हॉइस व रीऑर्डर',
      ),
      icon: Icons.receipt_long_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading orders…', 'ऑर्डर लोड हो रहे हैं…', 'ऑर्डर लोड होत आहेत…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : _orders.isEmpty
              ? farmerEmptyState(
                  Icons.receipt_long_outlined,
                  trLang(widget.lang, 'No orders yet', 'अभी कोई ऑर्डर नहीं', 'अजून कोणतीही ऑर्डर नाही'),
                  trLang(
                    widget.lang,
                    'Orders you place on the Agri Market will appear here.',
                    'Agri Market पर किए गए ऑर्डर यहां दिखेंगे।',
                    'Agri Market वर केलेल्या ऑर्डर येथे दिसतील.',
                  ),
                  _accent,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _orders.map((o) {
                    final id = strOf(o, ['id', 'orderId']);
                    final status = strOf(o, ['status'], 'placed');
                    final items = o['items'] is List ? (o['items'] as List) : const [];
                    final total = o['totalRupees'] ?? o['total'] ?? o['amount'];
                    final cancellable = _cancellable.contains(status);
                    final reorderable = status == 'delivered' || status == 'closed';
                    return farmerCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${trLang(widget.lang, 'Order', 'ऑर्डर', 'ऑर्डर')} #$id',
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                                ),
                              ),
                              farmerStatusChip(
                                _statusLabel(status),
                                status == 'cancelled'
                                    ? const Color(0xFF64748B)
                                    : (status == 'delivered' || status == 'closed')
                                        ? const Color(0xFF059669)
                                        : const Color(0xFFB45309),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (items.isNotEmpty) '${items.length} ${trLang(widget.lang, 'items', 'आइटम', 'आयटम')}',
                              if (total is num) '₹${total.round()}',
                              strOf(o, ['createdAt', 'placedAt']).split('T').first,
                            ].where((e) => e.isNotEmpty).join(' · '),
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _busyId == id ? null : () => _invoice(o),
                                icon: const Icon(Icons.download_rounded, size: 13),
                                label: Text(trLang(widget.lang, 'Invoice (PDF)', 'इनवॉइस (PDF)', 'इनव्हॉइस (PDF)')),
                                style: _smallOutline(),
                              ),
                              if (cancellable)
                                OutlinedButton.icon(
                                  onPressed: _busyId == id ? null : () => _cancel(o),
                                  icon: const Icon(Icons.cancel_outlined, size: 13),
                                  label: Text(trLang(widget.lang, 'Cancel Order', 'ऑर्डर रद्द करें', 'ऑर्डर रद्द करा')),
                                  style: _smallOutline(color: const Color(0xFFE11D48)),
                                ),
                              if (reorderable)
                                ElevatedButton.icon(
                                  onPressed: _busyId == id ? null : () => _reorder(o),
                                  icon: const Icon(Icons.replay_rounded, size: 13),
                                  label: Text(trLang(widget.lang, 'Reorder', 'फिर मंगाएं', 'पुन्हा मागवा')),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _accent,
                                    foregroundColor: Colors.white,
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
                  }).toList(),
                ),
    );
  }

  ButtonStyle _smallOutline({Color color = const Color(0xFF475569)}) {
    return OutlinedButton.styleFrom(
      foregroundColor: color,
      side: const BorderSide(color: Color(0xFFE2E8F0)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    );
  }
}
