// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Monthly Billing and Pay
// Web parity: /milkSeller/bills — compute a client's month (preview →
// generate), then share / revise / cancel. API: POST /bills/preview (MV11),
// POST /bills (MV11), bill actions (MV12).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MonthlyBillingPage extends StatefulWidget {
  final String lang;
  const MonthlyBillingPage({super.key, this.lang = 'en'});

  @override
  State<MonthlyBillingPage> createState() => _MonthlyBillingPageState();
}

class _MonthlyBillingPageState extends State<MonthlyBillingPage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _bills = [];
  Map<String, dynamic>? _preview;
  String? _previewFor;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getMilkClients(),
      ApiService.getMilkBills(),
    ]);
    if (!mounted) return;
    setState(() {
      _clients = results[0];
      _bills = results[1];
      _loading = false;
    });
  }

  Future<void> _runPreview(String clientId, String month) async {
    setState(() {
      _busyId = 'preview';
      _preview = null;
      _previewFor = null;
    });
    try {
      final p = await ApiService.previewMilkBill({'clientId': clientId, 'month': month});
      if (!mounted) return;
      setState(() {
        _preview = p;
        _previewFor = '$_previewFor';
        _busyId = null;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _busyId = null);
        farmerToast(context, e.message, Colors.red.shade700);
      }
    }
  }

  Future<void> _generate(String clientId, String month) async {
    setState(() => _busyId = 'generate');
    try {
      await ApiService.generateMilkBill({'clientId': clientId, 'month': month});
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Bill generated & ready to share.', 'बिल बना, साझा करें।', 'बिल तयार, शेअर करा.'),
          const Color(0xFF047857),
        );
      }
      setState(() => _preview = null);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _act(String id, String action, String msg) async {
    setState(() => _busyId = id);
    try {
      await ApiService.milkBillAction(id, action);
      if (mounted) farmerToast(context, msg, _accent);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? clientId;
    final monthCtrl = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 7));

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
                          farmerCard(
                            borderColor: _accent.withValues(alpha: 0.25),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  trLang(widget.lang, 'Compute a month', 'माह का हिसाब', 'महिन्याचा हिशेब'),
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                ),
                                const SizedBox(height: 10),
                                if (_clients.isNotEmpty)
                                  DropdownButtonFormField<String>(
                                    initialValue: clientId,
                                    decoration: farmerInputDeco(trLang(widget.lang, 'Client', 'ग्राहक', 'ग्राहक')),
                                    items: [
                                      for (final c in _clients)
                                        DropdownMenuItem(
                                          value: strOf(c, ['id', 'clientId']),
                                          child: Text(strOf(c, ['name'], '—'),
                                              style: GoogleFonts.inter(fontSize: 12)),
                                        ),
                                    ],
                                    onChanged: (v) => clientId = v,
                                  ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: monthCtrl,
                                  decoration: farmerInputDeco(
                                    trLang(widget.lang, 'Month (YYYY-MM)', 'माह (YYYY-MM)', 'महिना (YYYY-MM)'),
                                    icon: Icons.calendar_month_rounded,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: _accent,
                                          side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                                          padding: const EdgeInsets.symmetric(vertical: 10),
                                        ),
                                        onPressed: _busyId == 'preview' || clientId == null
                                            ? null
                                            : () => _runPreview(clientId!, monthCtrl.text.trim()),
                                        child: Text(trLang(widget.lang, 'Preview', 'पूर्वावलोकन', 'पूर्वावलोकन'),
                                            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: _accent,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(vertical: 10),
                                        ),
                                        onPressed: _busyId == 'generate' || clientId == null
                                            ? null
                                            : () => _generate(clientId!, monthCtrl.text.trim()),
                                        child: Text(trLang(widget.lang, 'Generate Bill', 'बिल बनाएं', 'बिल बनवा'),
                                            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_preview != null) ...[
                                  const Divider(height: 18),
                                  _kv(trLang(widget.lang, 'Days', 'दिन', 'दिवस'), '${numOf(_preview!, ['days', 'deliveredDays']) ?? 0}'),
                                  _kv(trLang(widget.lang, 'Litres', 'लीटर', 'लिटर'), '${numOf(_preview!, ['totalLiters', 'liters']) ?? 0}'),
                                  _kv(trLang(widget.lang, 'Rate', 'भाव', 'भाव'), '₹${(numOf(_preview!, ['ratePerLiterRupees', 'rate']) ?? 0).round()}/${trLang(widget.lang, 'L', 'ली', 'लि')}'),
                                  _kv(trLang(widget.lang, 'Amount', 'राशि', 'रक्कम'),
                                      '₹${(numOf(_preview!, ['amountRupees', 'totalRupees', 'amount']) ?? 0).round()}'),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            trLang(widget.lang, 'Generated bills', 'बनाए गए बिल', 'बनवलेली बिले'),
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                          ),
                          const SizedBox(height: 8),
                          if (_bills.isEmpty)
                            farmerEmptyState(
                              Icons.receipt_long_outlined,
                              trLang(widget.lang, 'No bills yet', 'अभी कोई बिल नहीं', 'अजून कोणतेही बिल नाही'),
                              trLang(widget.lang, 'Compute a month above and generate the first bill.',
                                  'ऊपर माह का हिसाब लगाएं और पहला बिल बनाएं।', 'वरील महिन्याचा हिशेब घ्या व पहिले बिल बनवा.'),
                              _accent,
                            )
                          else
                            for (final b in _bills) _buildBillRow(b),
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
                child: const Icon(Icons.calculate_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Monthly Billing and Pay', 'मासिक बिलिंग व भुगतान', 'मासिक बिलिंग व देयक'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      trLang(widget.lang, 'Compute, generate & share', 'हिसाब, बिल व साझा', 'हिशेब, बिल व शेअर'),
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

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 90, child: Text(k, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)))),
          Expanded(child: Text(v, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)))),
        ],
      ),
    );
  }

  Widget _buildBillRow(Map<String, dynamic> b) {
    final id = strOf(b, ['id', 'billId']);
    final client = strOf(b, ['clientName', 'client'], '—');
    final month = strOf(b, ['month', 'period'], '—');
    final amount = numOf(b, ['amountRupees', 'amount', 'totalRupees']) ?? 0;
    final status = strOf(b, ['status'], '').toLowerCase();

    return farmerCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$client · $month',
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(status,
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
              ],
            ),
          ),
          Text('₹${amount.round()}',
              style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF047857))),
          IconButton(
            tooltip: trLang(widget.lang, 'Share Link', 'लिंक भेजें', 'लिंक पाठवा'),
            onPressed: _busyId == id
                ? null
                : () => _act(id, 'share-link', trLang(widget.lang, 'Share link created.', 'साझा लिंक बना।', 'शेअर लिंक तयार.')),
            icon: const Icon(Icons.link_rounded, size: 17, color: Color(0xFF1D4ED8)),
          ),
          if (status != 'cancelled')
            IconButton(
              tooltip: trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द'),
              onPressed: _busyId == id
                  ? null
                  : () => _act(id, 'cancel', trLang(widget.lang, 'Bill cancelled.', 'बिल रद्द।', 'बिल रद्द.')),
              icon: Icon(Icons.close_rounded, size: 17, color: Colors.red.shade400),
            ),
        ],
      ),
    );
  }
}
