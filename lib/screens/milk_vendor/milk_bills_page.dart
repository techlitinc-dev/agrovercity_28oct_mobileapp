// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Bills & Payments + Monthly Billing and Pay
// Web parity: /milkSeller/vendor/bills + /milkSeller/bills — bill cards
// (month, litres, amount) with Share Link / Share PDF row actions, record
// payment, void; generate flow (preview → generate) with revise/cancel.
// API: MV10-MV13.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MilkBillsPage extends StatefulWidget {
  final String lang;

  /// When true, renders only the tab pills + list body + action button (no
  /// Scaffold/header/FAB) so the page can live as a tab inside the Vendor Desk.
  final bool embedded;
  const MilkBillsPage({super.key, this.lang = 'en', this.embedded = false});

  @override
  State<MilkBillsPage> createState() => _MilkBillsPageState();
}

class _MilkBillsPageState extends State<MilkBillsPage> {
  static const Color _accent = Color(0xFFC68A00);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _bills = [];
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _payments = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getMilkBills(),
      ApiService.getMilkClients(),
      ApiService.getMilkPayments(),
    ]);
    if (!mounted) return;
    setState(() {
      _bills = results[0];
      _clients = results[1];
      _payments = results[2];
      _loading = false;
    });
  }

  Future<void> _act(String id, Future<void> Function() call, String msg) async {
    setState(() => _busyId = id);
    try {
      await call();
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
    final tabPills = farmerTabPills(
      tabs: [
        trLang(widget.lang, 'Bills (${_bills.length})', 'बिल (${_bills.length})', 'बिल (${_bills.length})'),
        trLang(widget.lang, 'Payments (${_payments.length})', 'भुगतान (${_payments.length})', 'देयके (${_payments.length})'),
      ],
      selected: _tab,
      color: _accent,
      onTap: (i) => setState(() => _tab = i),
    );
    final body = RefreshIndicator(
      onRefresh: _load,
      color: _accent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        child: _loading
            ? const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator(color: _accent)),
              )
            : _tab == 0 ? _buildBills() : _buildPayments(),
      ),
    );
    if (widget.embedded) {
      return Column(
        children: [
          tabPills,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                onPressed: _tab == 0 ? _showGenerateBill : _showRecordPayment,
                icon: Icon(_tab == 0 ? Icons.receipt_long_rounded : Icons.payments_rounded, size: 17),
                label: Text(
                  _tab == 0
                      ? trLang(widget.lang, 'Create bill', 'बिल बनाएं', 'बिल बनवा')
                      : trLang(widget.lang, 'Record Payment', 'भुगतान दर्ज करें', 'देयक नोंदवा'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          tabPills,
          Expanded(child: body),
        ],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              backgroundColor: _accent,
              icon: const Icon(Icons.receipt_long_rounded, color: Colors.white),
              label: Text(
                trLang(widget.lang, 'Generate Bill', 'बिल बनाएं', 'बिल बनवा'),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              onPressed: _showGenerateBill,
            )
          : FloatingActionButton.extended(
              backgroundColor: _accent,
              icon: const Icon(Icons.payments_rounded, color: Colors.white),
              label: Text(
                trLang(widget.lang, 'Record Payment', 'भुगतान दर्ज करें', 'देयक नोंदवा'),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              onPressed: _showRecordPayment,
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
                child: const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Bills & Payments', 'बिल और भुगतान', 'बिल व देयके'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Monthly bills & collections', 'मासिक बिल व वसूली', 'मासिक बिल व वसुली'),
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

  Widget _buildBills() {
    if (_bills.isEmpty) {
      return farmerEmptyState(
        Icons.receipt_long_outlined,
        trLang(widget.lang, 'No bills yet', 'अभी कोई बिल नहीं', 'अजून कोणतेही बिल नाही'),
        trLang(widget.lang, 'Generate a monthly bill for a client — share it as a link or PDF.',
            'ग्राहक का मासिक बिल बनाएं — लिंक या PDF साझा करें।', 'ग्राहकाचे मासिक बिल बनवा — लिंक किंवा PDF शेअर करा.'),
        _accent,
      );
    }
    return Column(
      children: [
        for (final b in _bills) _buildBillCard(b),
      ],
    );
  }

  Widget _buildBillCard(Map<String, dynamic> b) {
    final id = strOf(b, ['id', 'billId']);
    final client = strOf(b, ['clientName', 'client', 'name'], '—');
    final month = strOf(b, ['month', 'period', 'billMonth'], '—');
    final liters = numOf(b, ['totalLiters', 'liters']);
    final amount = numOf(b, ['amountRupees', 'amount', 'totalRupees']);
    final status = strOf(b, ['status'], 'open').toLowerCase();

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('$client · $month',
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              farmerStatusChip(status, status == 'paid' ? const Color(0xFF047857) : const Color(0xFFB45309)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (liters != null)
                _chip(Icons.water_drop_outlined, '${liters.toStringAsFixed(liters % 1 == 0 ? 0 : 1)}${trLang(widget.lang, 'L', 'ली', 'लि')}'),
              if (amount != null)
                _chip(Icons.currency_rupee_rounded, '₹${amount.round()}'),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: _busyId == id
                      ? null
                      : () => _act(id, () => ApiService.milkBillAction(id, 'share-link'),
                          trLang(widget.lang, 'Share link created.', 'साझा लिंक बना।', 'शेअर लिंक तयार.')),
                  icon: const Icon(Icons.link_rounded, size: 14),
                  label: Text(trLang(widget.lang, 'Share Link', 'लिंक भेजें', 'लिंक पाठवा'),
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 6),
              if (status != 'cancelled') ...[
                IconButton(
                  tooltip: trLang(widget.lang, 'Share PDF', 'PDF भेजें', 'PDF पाठवा'),
                  onPressed: _busyId == id ? null : () => _sharePdf(id),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 16, color: Color(0xFFB91C1C)),
                ),
                IconButton(
                  tooltip: trLang(widget.lang, 'Share Event', 'साझा घटना', 'शेअर इव्हेंट'),
                  onPressed: _busyId == id ? null : () => _shareEventSheet(id),
                  icon: const Icon(Icons.ios_share_rounded, size: 16, color: Color(0xFF1D4ED8)),
                ),
                IconButton(
                  tooltip: trLang(widget.lang, 'Revise', 'संशोधित', 'सुधारा'),
                  onPressed: _busyId == id
                      ? null
                      : () => _act(id, () => ApiService.milkBillAction(id, 'revise'),
                          trLang(widget.lang, 'Bill revised.', 'बिल संशोधित।', 'बिल सुधारले.')),
                  icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF64748B)),
                ),
                IconButton(
                  tooltip: trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द'),
                  onPressed: _busyId == id
                      ? null
                      : () => _act(id, () => ApiService.milkBillAction(id, 'cancel'),
                          trLang(widget.lang, 'Bill cancelled.', 'बिल रद्द।', 'बिल रद्द.')),
                  icon: Icon(Icons.close_rounded, size: 16, color: Colors.red.shade400),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPayments() {
    if (_payments.isEmpty) {
      return farmerEmptyState(
        Icons.payments_outlined,
        trLang(widget.lang, 'No payments recorded', 'कोई भुगतान दर्ज नहीं', 'कोणतेही देयक नोंदले नाही'),
        trLang(widget.lang, 'Record a collection to settle a bill.', 'बिल चुकता करने के लिए वसूली दर्ज करें।', 'बिल सोडवण्यासाठी वसुली नोंदवा.'),
        _accent,
      );
    }
    return Column(
      children: [
        for (final p in _payments)
          farmerCard(
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.payments_rounded, color: Color(0xFF047857), size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strOf(p, ['clientName', 'client'], '—'),
                          style: GoogleFonts.inter(
                              fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      Text(strOf(p, ['date', 'paymentDate'], ''),
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
                    ],
                  ),
                ),
                Text('₹${(numOf(p, ['amountRupees', 'amount']) ?? 0).round()}',
                    style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF047857))),
                if (strOf(p, ['status'], '').toLowerCase() != 'voided')
                  IconButton(
                    tooltip: trLang(widget.lang, 'Void', 'रद्द', 'रद्द'),
                    onPressed: _busyId == strOf(p, ['id', 'paymentId'])
                        ? null
                        : () => _act(strOf(p, ['id', 'paymentId']),
                            () => ApiService.voidMilkPayment(strOf(p, ['id', 'paymentId'])),
                            trLang(widget.lang, 'Payment voided.', 'भुगतान रद्द।', 'देयक रद्द.')),
                    icon: Icon(Icons.undo_rounded, size: 16, color: Colors.red.shade400),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _accent),
          const SizedBox(width: 4),
          Text(text,
              style: GoogleFonts.inter(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF7A5A00))),
        ],
      ),
    );
  }

  Future<void> _sharePdf(String billId) async {
    setState(() => _busyId = billId);
    final ok = await ApiService.openMilkBillPdf(billId);
    if (!mounted) return;
    setState(() => _busyId = null);
    farmerToast(
      context,
      ok
          ? trLang(widget.lang, 'Bill PDF is ready.', 'बिल PDF तैयार है।', 'बिल PDF तयार आहे.')
          : trLang(widget.lang, 'PDF is unavailable for this bill yet.', 'इस बिल के लिए PDF अभी उपलब्ध नहीं।',
              'या बिलसाठी PDF अजून उपलब्ध नाही.'),
      ok ? const Color(0xFF047857) : Colors.red.shade700,
    );
  }

  void _shareEventSheet(String billId) {
    var busy = false;
    final channels = [
      ('whatsapp', trLang(widget.lang, 'WhatsApp', 'WhatsApp', 'WhatsApp')),
      ('sms', trLang(widget.lang, 'SMS', 'SMS', 'SMS')),
      ('link', trLang(widget.lang, 'Copy Link', 'लिंक कॉपी', 'लिंक कॉपी')),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                trLang(widget.lang, 'Record a share event', 'साझा घटना दर्ज करें', 'शेअर इव्हेंट नोंदवा'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
              ),
              const SizedBox(height: 12),
              for (final (channel, label) in channels)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: busy
                        ? null
                        : () async {
                            setSheet(() => busy = true);
                            try {
                              await ApiService.milkBillAction(billId, 'share-event', channel: channel);
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                farmerToast(
                                  context,
                                  trLang(widget.lang, 'Share recorded ($channel).', 'साझा दर्ज ($channel)।',
                                      'शेअर नोंद ($channel).'),
                                  _accent,
                                );
                              }
                            } on ApiException catch (e) {
                              setSheet(() => busy = false);
                              if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                            }
                          },
                    icon: const Icon(Icons.ios_share_rounded, size: 15),
                    label: Text(label,
                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Website-parity Create bill (2026-12-19 rebuild): Client*, Cycle
  /// (read-only from the client), Adjustment/discount ₹, Period start/end
  /// date pickers, Notes, and a live Preview block fed by POST /bills/preview
  /// (periodStart/periodEnd are server-required — gapmodule0 #42; the
  /// adjustment ships as adjustmentsPaisa and IS honored by the server,
  /// live-verified).
  void _showGenerateBill() {
    String? clientId;
    final adjustCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    final now = DateTime.now();
    var periodStart = '${now.year}-${now.month.toString().padLeft(2, '0')}-01';
    var periodEnd = now.toIso8601String().substring(0, 10);
    Map<String, dynamic>? preview;
    var previewBusy = false;
    var busy = false;
    String? error;

    Future<void> refreshPreview(StateSetter setDlg) async {
      if (clientId == null || clientId!.isEmpty) return;
      setDlg(() => previewBusy = true);
      try {
        final p = await ApiService.previewMilkBill({
          'clientId': clientId,
          'month': periodStart.substring(0, 7),
          'periodStart': periodStart,
          'periodEnd': periodEnd,
          'adjustmentsPaisa': ((num.tryParse(adjustCtrl.text.trim()) ?? 0) * 100).round(),
        });
        setDlg(() {
          preview = p;
          previewBusy = false;
        });
      } on ApiException catch (_) {
        setDlg(() => previewBusy = false);
      }
    }

    // Cycle label resolves from the preview's client first, then the
    // selected client map (both live inside the dialog builder).
    String cycleLabel(Map<String, dynamic>? clientMap) {
      final cyc = strOf(clientMap ?? {}, ['billingCycle']);
      if (cyc.isEmpty) return trLang(widget.lang, '—', '—', '—');
      const map = {
        'weekly': 'Weekly', 'fifteenDays': 'Fifteen days', 'monthly': 'Monthly', 'custom': 'Custom',
      };
      return map[cyc] ?? cyc;
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final selected = clientId == null
              ? null
              : () {
                  for (final c in _clients) {
                    if (strOf(c, ['id', 'clientId']) == clientId) return c;
                  }
                  return null;
                }();
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(trLang(widget.lang, 'Create bill', 'बिल बनाएं', 'बिल बनवा'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_clients.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: clientId,
                      isExpanded: true,
                      decoration: farmerInputDeco(trLang(widget.lang, 'Client *', 'ग्राहक *', 'ग्राहक *')),
                      items: [
                        for (final c in _clients)
                          DropdownMenuItem(
                            value: strOf(c, ['id', 'clientId']),
                            child: Text(strOf(c, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                          ),
                      ],
                      onChanged: (v) async {
                        setDlg(() {
                          clientId = v;
                          preview = null;
                        });
                        await refreshPreview(setDlg);
                      },
                    )
                  else
                    TextField(
                      onChanged: (v) => setDlg(() {}),
                      decoration: farmerInputDeco(trLang(widget.lang, 'Client *', 'ग्राहक *', 'ग्राहक *')),
                    ),
                  const SizedBox(height: 10),
                  InputDecorator(
                    decoration: farmerInputDeco(trLang(widget.lang, 'Cycle', 'चक्र', 'चक्र')),
                    child: Text(
                      cycleLabel(preview?['client'] is Map
                          ? Map<String, dynamic>.from(preview!['client'] as Map)
                          : selected),
                      style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF64748B)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: adjustCtrl,
                    onChanged: (_) async => refreshPreview(setDlg),
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Adjustment / discount (₹, − for discount)',
                          'समायोजन / छूट (₹, − छूट के लिए)', 'समायोजन / सूट (₹, − सूटसाठी)'),
                      icon: Icons.currency_rupee_rounded,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Builder(
                          builder: (inner) => InkWell(
                            onTap: () async {
                              final d = await showDatePicker(
                                  context: inner,
                                  initialDate: DateTime.tryParse(periodStart) ?? now,
                                  firstDate: DateTime(2024),
                                  lastDate: DateTime(now.year + 2));
                              if (d != null) {
                                setDlg(() {
                                  periodStart =
                                      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                                  preview = null;
                                });
                                await refreshPreview(setDlg);
                              }
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: InputDecorator(
                              decoration: farmerInputDeco(
                                  trLang(widget.lang, 'Period start *', 'अवधि प्रारंभ *', 'कालावधी सुरुवात *'),
                                  icon: Icons.calendar_month_rounded),
                              child: Text(periodStart, style: GoogleFonts.inter(fontSize: 12)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Builder(
                          builder: (inner) => InkWell(
                            onTap: () async {
                              final d = await showDatePicker(
                                  context: inner,
                                  initialDate: DateTime.tryParse(periodEnd) ?? now,
                                  firstDate: DateTime(2024),
                                  lastDate: DateTime(now.year + 2));
                              if (d != null) {
                                setDlg(() {
                                  periodEnd =
                                      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                                  preview = null;
                                });
                                await refreshPreview(setDlg);
                              }
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: InputDecorator(
                              decoration: farmerInputDeco(
                                  trLang(widget.lang, 'Period end *', 'अवधि समाप्ति *', 'कालावधी समाप्ती *'),
                                  icon: Icons.calendar_month_rounded),
                              child: Text(periodEnd, style: GoogleFonts.inter(fontSize: 12)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: farmerInputDeco(
                        trLang(widget.lang, 'Notes (shown on bill)', 'नोट्स (बिल पर दिखें)', 'नोट्स (बिलावर दिसतील)')),
                  ),
                  const SizedBox(height: 12),
                  // ---- Live preview (website parity) ----
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: previewBusy
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Center(
                                child: CircularProgressIndicator(color: _accent, strokeWidth: 2)),
                          )
                        : preview == null
                            ? Text(
                                trLang(widget.lang, 'Pick a client to preview the bill.',
                                    'बिल देखने के लिए ग्राहक चुनें।', 'बिल पाहण्यासाठी ग्राहक निवडा.'),
                                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(trLang(widget.lang, 'PREVIEW', 'पूर्वावलोकन', 'पूर्वावलोकन'),
                                      style: GoogleFonts.inter(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF94A3B8))),
                                  const SizedBox(height: 6),
                                  for (final (label, value) in [
                                    (
                                      trLang(widget.lang, 'Deliveries', 'डिलीवरी', 'डिलिव्हरी'),
                                      trLang(widget.lang, '${(preview!['lineItems'] as List? ?? []).length} entries',
                                          '${(preview!['lineItems'] as List? ?? []).length} प्रविष्टियां', '${(preview!['lineItems'] as List? ?? []).length} नोंदी')
                                    ),
                                    (
                                      trLang(widget.lang, 'Delivery total', 'डिलीवरी योग', 'डिलिव्हरी बेरीज'),
                                      '₹${((numOf(preview!, ['deliveryTotalPaisa']) ?? 0) / 100).round()}'
                                    ),
                                    (
                                      trLang(widget.lang, 'Adjustments', 'समायोजन', 'समायोजन'),
                                      '₹${((numOf(preview!, ['adjustmentsPaisa']) ?? 0) / 100).round()}'
                                    ),
                                    (
                                      trLang(widget.lang, 'Opening balance', 'प्रारंभिक शेष', 'सुरुवातीची शिल्लक'),
                                      '₹${((numOf(preview!, ['openingBalancePaisa']) ?? 0) / 100).round()}'
                                    ),
                                    (
                                      trLang(widget.lang, 'Payments recorded', 'दर्ज भुगतान', 'नोंदलेली देयके'),
                                      '− ₹${((numOf(preview!, ['paymentsAppliedPaisa']) ?? 0) / 100).round()}'
                                    ),
                                    (
                                      trLang(widget.lang, 'Balance', 'शेष', 'शिल्लक'),
                                      '₹${((numOf(preview!, ['balancePaisa']) ?? 0) / 100).round()}'
                                    ),
                                  ])
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 2),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(label,
                                                style: GoogleFonts.inter(
                                                    fontSize: 10.5, color: const Color(0xFF64748B))),
                                          ),
                                          Text(value,
                                              style: GoogleFonts.inter(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: const Color(0xFF0F172A))),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                onPressed: busy
                    ? null
                    : () async {
                        if (clientId == null || clientId!.isEmpty) {
                          setDlg(() => error = trLang(
                              widget.lang, 'Pick a client.', 'ग्राहक चुनें।', 'ग्राहक निवडा.'));
                          return;
                        }
                        setDlg(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await ApiService.generateMilkBill({
                            'clientId': clientId,
                            'month': periodStart.substring(0, 7),
                            'periodStart': periodStart,
                            'periodEnd': periodEnd,
                            'adjustmentsPaisa':
                                ((num.tryParse(adjustCtrl.text.trim()) ?? 0) * 100).round(),
                            if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Bill generated.', 'बिल बना।', 'बिल तयार.'),
                              const Color(0xFF047857),
                            );
                          }
                          await _load();
                        } on ApiException catch (e) {
                          setDlg(() {
                            busy = false;
                            error = e.message;
                          });
                        }
                      },
                child: Text(trLang(widget.lang, 'Generate', 'बनाएं', 'बनवा')),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Website-parity Record payment (2026-12-19 rebuild): disclaimer, Client*,
  /// Amount ₹*, Date* picker, Method (Cash/UPI/Bank), External reference,
  /// Notes. Contract fix: the server REQUIRES `amountPaisa` (the old
  /// `amountRupees` failed live with INVALID_AMOUNT — gapmodule0 #42/#43);
  /// stored shape {amountPaisa, paymentDate, method, externalReference,
  /// notes} verified 201.
  void _showRecordPayment() {
    String? clientId;
    final amountCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final now = DateTime.now();
    var paymentDate = now.toIso8601String().substring(0, 10);
    var method = 'cash';
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Record payment', 'भुगतान दर्ज करें', 'देयक नोंदवा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  trLang(
                    widget.lang,
                    'This records money the customer paid you directly (cash/UPI/bank), outside Agrovercity. It is never marked "verified".',
                    'यह ग्राहक द्वारा सीधे दी गई राशि (कैश/UPI/बैंक) दर्ज करता है — Agrovercity के बाहर। इसे कभी "सत्यापित" नहीं माना जाता।',
                    'हे ग्राहकाने थेट दिलेली रक्कम (रोख/UPI/बँक) नोंदवते — Agrovercity च्या बाहेर. ही कधीही "सत्यापित" मानली जात नाही.',
                  ),
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B), height: 1.4),
                ),
                const SizedBox(height: 12),
                if (_clients.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: clientId,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Client *', 'ग्राहक *', 'ग्राहक *')),
                    items: [
                      for (final c in _clients)
                        DropdownMenuItem(
                          value: strOf(c, ['id', 'clientId']),
                          child: Text(strOf(c, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                        ),
                    ],
                    onChanged: (v) => setDlg(() => clientId = v),
                  )
                else
                  TextField(
                    onChanged: (v) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Client *', 'ग्राहक *', 'ग्राहक *')),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  onChanged: (_) => setDlg(() {}),
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Amount (₹) *', 'राशि (₹) *', 'रक्कम (₹) *'),
                      icon: Icons.currency_rupee_rounded),
                ),
                const SizedBox(height: 10),
                Builder(
                  builder: (inner) => InkWell(
                    onTap: () async {
                      final d = await showDatePicker(
                          context: inner,
                          initialDate: DateTime.tryParse(paymentDate) ?? now,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(now.year + 2));
                      if (d != null) {
                        setDlg(() => paymentDate =
                            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: InputDecorator(
                      decoration: farmerInputDeco(
                          trLang(widget.lang, 'Date *', 'तारीख *', 'तारीख *'),
                          icon: Icons.calendar_month_rounded),
                      child: Text(paymentDate, style: GoogleFonts.inter(fontSize: 12.5)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: method,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Method', 'तरीका', 'पद्धत')),
                  items: [
                    for (final (val, en, hi, mr) in [
                      ('cash', 'Cash', 'नकद', 'रोख'),
                      ('upi', 'UPI', 'UPI', 'UPI'),
                      ('bank', 'Bank', 'बैंक', 'बँक'),
                    ])
                      DropdownMenuItem(
                          value: val,
                          child: Text(trLang(widget.lang, en, hi, mr),
                              style: GoogleFonts.inter(fontSize: 12))),
                  ],
                  onChanged: (v) => setDlg(() => method = v ?? 'cash'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refCtrl,
                  decoration: farmerInputDeco(
                      trLang(widget.lang, 'External reference (optional)', 'बाहरी संदर्भ (वैकल्पिक)', 'बाह्य संदर्भ (ऐच्छिक)')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Notes', 'नोट्स', 'नोट्स')),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      final amount = num.tryParse(amountCtrl.text.trim());
                      if (clientId == null || amount == null || amount <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Pick a client and a valid amount.', 'ग्राहक व मान्य राशि चुनें।', 'ग्राहक व वैध रक्कम निवडा.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'clientId': clientId,
                          'amountPaisa': (amount * 100).round(),
                          'paymentDate': paymentDate,
                          'method': method,
                        };
                        if (refCtrl.text.trim().isNotEmpty) {
                          payload['externalReference'] = refCtrl.text.trim();
                        }
                        if (notesCtrl.text.trim().isNotEmpty) {
                          payload['notes'] = notesCtrl.text.trim();
                        }
                        await ApiService.addMilkPayment(payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Payment recorded.', 'भुगतान दर्ज हुआ।', 'देयक नोंदले.'),
                            const Color(0xFF047857),
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Record payment', 'भुगतान दर्ज', 'देयक नोंदवा')),
            ),
          ],
        ),
      ),
    );
  }
}
