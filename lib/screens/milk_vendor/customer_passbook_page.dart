// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Customer Passbook
// Web parity: /milkSeller/clients — customer picker + ledger: deliveries
// (litres per day) and payments, list-row passbook style. API:
// deliveries?clientId (MV8), payments?clientId (MV12), client calendar (MV6).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class CustomerPassbookPage extends StatefulWidget {
  final String lang;
  const CustomerPassbookPage({super.key, this.lang = 'en'});

  @override
  State<CustomerPassbookPage> createState() => _CustomerPassbookPageState();
}

class _CustomerPassbookPageState extends State<CustomerPassbookPage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _entries = [];
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final clients = await ApiService.getMilkClients();
    if (!mounted) return;
    final id = _selectedId ?? (clients.isNotEmpty ? strOf(clients.first, ['id', 'clientId']) : null);
    List<Map<String, dynamic>> deliveries = [];
    List<Map<String, dynamic>> payments = [];
    if (id != null) {
      final results = await Future.wait([
        ApiService.getMilkDeliveries(clientId: id),
        ApiService.getMilkPayments(clientId: id),
      ]);
      deliveries = results[0];
      payments = results[1];
    }
    if (!mounted) return;
    final merged = <Map<String, dynamic>>[
      ...deliveries.map((d) => {
            'kind': 'delivery',
            'date': strOf(d, ['date', 'deliveryDate'], ''),
            'liters': numOf(d, ['liters', 'litres']) ?? 0,
            'id': strOf(d, ['id', 'deliveryId', 'entryId']),
          }),
      ...payments.map((p) => {
            'kind': 'payment',
            'date': strOf(p, ['date', 'paymentDate'], ''),
            'amountRupees': numOf(p, ['amountRupees', 'amount']) ?? 0,
            'id': strOf(p, ['id', 'paymentId']),
          }),
    ]..sort((a, b) => strOf(b, ['date']).compareTo(strOf(a, ['date'])));
    setState(() {
      _clients = clients;
      _selectedId = id;
      _entries = merged;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_clients.isNotEmpty)
                            farmerCard(
                              child: DropdownButtonFormField<String>(
                                initialValue: _selectedId,
                                decoration: farmerInputDeco(trLang(widget.lang, 'Customer', 'ग्राहक', 'ग्राहक')),
                                items: [
                                  for (final c in _clients)
                                    DropdownMenuItem(
                                      value: strOf(c, ['id', 'clientId']),
                                      child: Text(strOf(c, ['name'], '—'),
                                          style: GoogleFonts.inter(fontSize: 12)),
                                    ),
                                ],
                                onChanged: (v) async {
                                  if (v == null) return;
                                  setState(() => _selectedId = v);
                                  await _load();
                                },
                              ),
                            ),
                          if (_entries.isEmpty)
                            farmerEmptyState(
                              Icons.menu_book_outlined,
                              trLang(widget.lang, 'No passbook entries', 'कोई पासबुक प्रविष्टि नहीं',
                                  'कोणतीही पासबुक नोंद नाही'),
                              trLang(widget.lang, 'Deliveries and payments for the selected customer appear here.',
                                  'चुने ग्राहक की डिलीवरी व भुगतान यहाँ दिखेंगे।', 'निवडलेल्या ग्राहकाच्या डिलिव्हरी व देयके येथे दिसतील.'),
                              _accent,
                            )
                          else
                            for (final e in _entries) _buildEntryRow(e),
                        ],
                      ),
              ),
            ),
          ),
        ],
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
                child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Customer Passbook', 'ग्राहक पासबुक', 'ग्राहक पासबुक'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Deliveries & payments ledger', 'डिलीवरी व भुगतान खाता', 'डिलिव्हरी व देयके खाता'),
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

  Widget _buildEntryRow(Map<String, dynamic> e) {
    final isDelivery = strOf(e, ['kind']) == 'delivery';
    return farmerCard(
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDelivery ? const Color(0xFFFFF8E1) : const Color(0xFFE8F5E9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isDelivery ? Icons.water_drop_rounded : Icons.payments_rounded,
              color: isDelivery ? _accent : const Color(0xFF047857),
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strOf(e, ['date'], '—'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                ),
                Text(
                  isDelivery
                      ? trLang(widget.lang, 'Milk delivery', 'दूध डिलीवरी', 'दूध डिलिव्हरी')
                      : trLang(widget.lang, 'Payment received', 'भुगतान मिला', 'देयक मिळाले'),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          Text(
            isDelivery
                ? '+${(numOf(e, ['liters']) ?? 0).toStringAsFixed(1)}${trLang(widget.lang, 'L', 'ली', 'लि')}'
                : '₹${(numOf(e, ['amountRupees']) ?? 0).round()}',
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: isDelivery ? const Color(0xFF1D4ED8) : const Color(0xFF047857),
            ),
          ),
        ],
      ),
    );
  }
}
