// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Bills & Payments (All Services / Vendor Desk)
// Unified on /v1/milk-seller/* store (Option A, user decision 2026-12-21):
// clients `mcl_`, bills `mbill_`, bill payments `POST /bills/{id}/payments`
// (BillPaymentIn {amount, method, note} in rupees) — the SAME store as Clients,
// Punch Sheet, Monthly Billing and Pay, Passbook and Delivery Analytics.
// Previously this page used KYC-gated /v1/milk-vendor/* (`mvc_` / vendor bill
// ids) so clients added in Clients never appeared and Create bill failed.
// Payments tab aggregates each bill's `payments[]` list (with paidAmountRupees
// fallback when itemized rows are absent — gapmodule0 #52; no global
// /milk-seller/payments endpoint and no void endpoint on milk-seller bills).
// Create bill: Client* · Cycle (Monthly) · Adjustment/discount ₹ · Period start*
// · Period end* · Notes → live client-side Preview from REAL
// /v1/milk-seller/deliveries rows → Generate posts BillGenerateIn
// {clientId, month, adjustmentsRupees, note} (immutable monthly snapshot;
// duplicate client+month guarded with Open existing bill, ₹0 bill confirmed).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../../utils/bill_share_url.dart';
import '../farmer/farmer_page_common.dart';
import 'milk_custom_bills.dart';
import 'milk_bill_detail_sheet.dart';
import 'milk_clients_page.dart';
import 'milk_route_observer.dart';

class MilkBillsPage extends StatefulWidget {
  final String lang;
  final bool embedded;
  const MilkBillsPage({super.key, this.lang = 'en', this.embedded = false});

  @override
  State<MilkBillsPage> createState() => _MilkBillsPageState();
}

class _MilkBillsPageState extends State<MilkBillsPage> implements RouteAware {
  static const Color _accent = Color(0xFFC68A00);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _bills = [];
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _payments = [];
  String? _busyId;
  ModalRoute? _route;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = ModalRoute.of(context);
    if (_route != r) {
      if (_route != null) milkRouteObserver.unsubscribe(this);
      _route = r;
      if (r is PageRoute<dynamic>) milkRouteObserver.subscribe(this, r);
    }
  }

  @override
  void dispose() {
    milkRouteObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPop() {}

  @override
  void didPush() {}

  @override
  void didPushNext() {}

  @override
  void didPopNext() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    await ApiService.syncMilkVendorClientsToSeller();
    final results = await Future.wait([
      ApiService.getMilkSellerBills(),
      ApiService.getMilkSellerClients(status: 'all'),
    ]);
    if (!mounted) return;
    final serverBills = results[0];
    // Merge device-local custom bills (gapmodule0 #58) alongside server
    // bills, newest first — both render through the same cards.
    final customBills = await MilkCustomBills.load();
    final merged = [...customBills, ...serverBills]
      ..sort((a, b) => strOf(b, ['createdAt']).compareTo(strOf(a, ['createdAt'])));
    if (!mounted) return;
    setState(() {
      _bills = merged;
      _clients = results[1];
      _payments = _aggregatePayments(merged);
      _loading = false;
    });
  }

  List<Map<String, dynamic>> _aggregatePayments(List<Map<String, dynamic>> bills) {
    final out = <Map<String, dynamic>>[];
    for (final b in bills) {
      final clientName = milkBillClientName(b, _clients);
      final billRef = strOf(b, ['billNumber'], strOf(b, ['id']));
      final p = b['payments'];
      num itemized = 0;
      if (p is List) {
        for (final item in p.whereType<Map>()) {
          final m = Map<String, dynamic>.from(item);
          final amt = numOf(m, ['amount', 'amountRupees']) ??
              ((numOf(m, ['amountPaisa']) ?? 0) / 100);
          itemized += amt;
          out.add({
            ...m,
            '_clientName': strOf(m, ['clientName']).isEmpty ? clientName : strOf(m, ['clientName']),
            '_billRef': billRef,
            '_date': strOf(m, ['paidAt', 'date', 'createdAt']),
            '_amount': amt,
          });
        }
      }
      final paid = numOf(b, ['paidAmountRupees']) ?? 0;
      if (paid > 0 && itemized < paid - 0.001) {
        out.add({
          '_clientName': clientName,
          '_billRef': billRef,
          '_date': strOf(b, ['updatedAt', 'sentAt', 'generatedAt']),
          '_amount': paid - itemized,
          '_unitemized': true,
          '_method': '',
          'note': '',
        });
      }
    }
    out.sort((a, b) => strOf(b, ['_date']).compareTo(strOf(a, ['_date'])));
    return out;
  }

  /// WhatsApp-first share for any bill map (server or custom device bill).
  Future<void> _shareBillViaWhatsApp(Map<String, dynamic> bill, String id) async {
    final cid = strOf(bill, ['clientId']);
    String phone = strOf(bill, ['clientPhone']);
    if (phone.isEmpty && cid.isNotEmpty) {
      for (final c in _clients) {
        if (strOf(c, ['id']) == cid) {
          phone = strOf(c, ['phone']);
          break;
        }
      }
    }
    if (phone.isEmpty) {
      farmerToast(
        context,
        trLang(widget.lang, 'Add the customer WhatsApp number to share it.',
            'साझा करने के लिए ग्राहक का WhatsApp नंबर जोड़ें।', 'शेअर करण्यासाठी ग्राहकाचा WhatsApp नंबर जोडा.'),
        const Color(0xFF0369A1),
      );
      return;
    }
    final today = DateTime.now();
    final todayIso =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final total = milkBillTotalRupees(bill);
    final paid = numOf(bill, ['paidAmountRupees']) ?? 0;
    final msg = buildMilkBillShareMessage(
      customerFullName: milkBillClientName(bill, _clients),
      todayIso: todayIso,
      billRef: strOf(bill, ['billNumber'], strOf(bill, ['id'], id)),
      monthText: strOf(bill, ['month']).isNotEmpty
          ? milkBillMonthLabel(strOf(bill, ['month']))
          : trLang(widget.lang, 'Custom period', 'कस्टम अवधि', 'कस्टम कालावधी'),
      periodText: '${strOf(bill, ['periodStart'], '—')} to ${strOf(bill, ['periodEnd'], '—')}',
      total: total,
      paid: paid,
      balance: total - paid,
    );
    final url = buildMilkBillWhatsAppUrl(phone: phone, message: msg);
    var launched = false;
    try {
      launched = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      launched = false;
    }
    if (mounted) {
      farmerToast(
        context,
        launched ? 'Opening WhatsApp…' : 'WhatsApp could not be opened on this device.',
        launched ? const Color(0xFF047857) : Colors.red.shade700,
      );
    }
  }

  Future<void> _sendBill(String id) async {
    // Device-local custom bill — nothing to mark sent server-side; share
    // straight away (gapmodule0 #58).
    if (MilkCustomBills.isCustomBillId(id)) {
      setState(() => _busyId = id);
      try {
        final bill = _bills.firstWhere(
          (b) => strOf(b, ['id']) == id,
          orElse: () => const <String, dynamic>{},
        );
        await _shareBillViaWhatsApp(bill, id);
      } finally {
        if (mounted) setState(() => _busyId = null);
      }
      return;
    }
    setState(() => _busyId = id);
    try {
      await ApiService.sendMilkSellerBill(id);
      if (!mounted) return;
      // WhatsApp-first delivery (user decision): mark sent server-side, then
      // hand the bill to WhatsApp on the customer's saved number with a
      // prefilled bill message — same flow as Monthly Billing & bill detail.
      final bill = _bills.firstWhere(
        (b) => strOf(b, ['id']) == id,
        orElse: () => const <String, dynamic>{},
      );
      await _shareBillViaWhatsApp(bill, id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _recordPaymentOnBill(Map<String, dynamic> b) async {
    final ok = await showMilkSellerRecordPaymentDialog(context, bill: b, lang: widget.lang);
    if (ok && mounted) await _load();
  }

  void _openBillDetail(Map<String, dynamic> b) {
    showMilkSellerBillDetail(
      context,
      bill: b,
      clients: _clients,
      lang: widget.lang,
      onChanged: () {
        _load();
      },
    );
  }

  Future<void> _openClients() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MilkClientsPage(lang: widget.lang)),
    );
    if (mounted) await _load();
  }

  Future<void> _showGenerateBill() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _CreateSellerBillDialog(
        lang: widget.lang,
        initialClients: _clients,
        initialBills: _bills,
      ),
    );
    if (!mounted) return;
    if (ok == true) {
      farmerToast(context, trLang(widget.lang, 'Bill generated.', 'बिल बना।', 'बिल तयार.'), const Color(0xFF047857));
    }
    await _load();
  }

  Future<void> _showRecordPaymentPicker() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _BillPaymentPickerDialog(lang: widget.lang, bills: _bills),
    );
    if (ok == true && mounted) {
      farmerToast(context, trLang(widget.lang, 'Payment recorded.', 'भुगतान दर्ज हुआ।', 'देयक नोंदले.'), const Color(0xFF047857));
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final switchBar = Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        key: const ValueKey('billsTabSwitch'),
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            _seg('billsSwitch_bills', trLang(lang, 'Bills (${_bills.length})', 'बिल (${_bills.length})', 'बिल (${_bills.length})'), Icons.receipt_long_rounded, 0),
            const SizedBox(width: 4),
            _seg('billsSwitch_payments', trLang(lang, 'Payments (${_payments.length})', 'भुगतान (${_payments.length})', 'देयके (${_payments.length})'), Icons.payments_rounded, 1),
          ],
        ),
      ),
    );
    final actionButton = Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: SizedBox(
        height: 44,
        width: double.infinity,
        child: _tab == 0
            ? ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _showGenerateBill,
                icon: const Icon(Icons.receipt_long_rounded, size: 17),
                label: Text(trLang(lang, 'Create bill', 'बिल बनाएं', 'बिल बनवा'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800)),
              )
            : ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _showRecordPaymentPicker,
                icon: const Icon(Icons.payments_rounded, size: 17),
                label: Text(trLang(lang, 'Record Payment', 'भुगतान दर्ज करें', 'देयक नोंदवा'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800)),
              ),
      ),
    );
    final body = RefreshIndicator(
      onRefresh: _load,
      color: _accent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: _loading
            ? const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator(color: _accent)),
              )
            : _tab == 0
                ? _buildBills()
                : _buildPayments(),
      ),
    );

    if (widget.embedded) {
      return Column(
        children: [
          switchBar,
          actionButton,
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          switchBar,
          actionButton,
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _seg(String key, String label, IconData icon, int idx) {
    final selected = _tab == idx;
    // Clients-page recipe (the user's "perfect fill" reference): a plain
    // GestureDetector with NO ink — the gold fill stays untouched on tap,
    // fading in over 160 ms via the AnimatedContainer.
    return Expanded(
      child: GestureDetector(
        key: ValueKey(key),
        onTap: () => setState(() => _tab = idx),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: selected ? _accent : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: selected ? Colors.white : const Color(0xFF64748B)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
        ),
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
                      style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Monthly bills & collections', 'मासिक बिल व वसूली', 'मासिक बिल व वसुली'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBills() {
    if (_bills.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          farmerEmptyState(
            Icons.receipt_long_outlined,
            trLang(widget.lang, 'No bills yet', 'अभी कोई बिल नहीं', 'अजून कोणतेही बिल नाही'),
            trLang(widget.lang, 'Generate a monthly bill for a client — share it as a link or PDF.',
                'ग्राहक का मासिक बिल बनाएं — लिंक या PDF साझा करें।', 'ग्राहकाचे मासिक बिल बनवा — लिंक किंवा PDF शेअर करा.'),
            _accent,
          ),
          if (_clients.isEmpty)
            Row(
              children: [
                Expanded(
                  child: Text('No clients yet — clients added in Clients appear here.',
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B))),
                ),
                TextButton(
                  onPressed: _openClients,
                  child: Text('Open Clients', style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent)),
                ),
              ],
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final b in _bills)
          MilkSellerBillCard(
            bill: b,
            clients: _clients,
            lang: widget.lang,
            busyId: _busyId,
            onOpen: () => _openBillDetail(b),
            onRecordPayment: () => _recordPaymentOnBill(b),
            onSendBill: () => _sendBill(strOf(b, ['id'])),
          ),
      ],
    );
  }

  Widget _buildPayments() {
    if (_payments.isEmpty) {
      return farmerEmptyState(
        Icons.payments_outlined,
        trLang(widget.lang, 'No payments recorded', 'कोई भुगतान दर्ज नहीं', 'कोणतेही देयक नोंदले नाही'),
        trLang(widget.lang, 'Record payment on a bill to settle it.', 'बिल चुकता करने के लिए भुगतान दर्ज करें।', 'बिल सोडवण्यासाठी भुगतान नोंदवा.'),
        _accent,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in _payments)
          farmerCard(
            borderColor: _accent.withValues(alpha: 0.22),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.payments_rounded, color: Color(0xFF047857), size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strOf(p, ['_clientName'], '—'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      Text(
                        [
                          if (strOf(p, ['_date']).length >= 10) strOf(p, ['_date']).substring(0, 10),
                          if (strOf(p, ['_method', 'method']).isNotEmpty) strOf(p, ['method']),
                          'Bill ${strOf(p, ['_billRef'])}',
                          if (p['_unitemized'] == true) 'total paid',
                        ].join(' · '),
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Text('₹${milkBillMoney(numOf(p, ['_amount']) ?? 0)}',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF047857))),
              ],
            ),
          ),
      ],
    );
  }
}

class _CreateSellerBillDialog extends StatefulWidget {
  final String lang;
  final List<Map<String, dynamic>> initialClients;
  final List<Map<String, dynamic>> initialBills;

  const _CreateSellerBillDialog({
    required this.lang,
    required this.initialClients,
    required this.initialBills,
  });

  @override
  State<_CreateSellerBillDialog> createState() => _CreateSellerBillDialogState();
}

class _CreateSellerBillDialogState extends State<_CreateSellerBillDialog> {
  static const Color _accent = Color(0xFFC68A00);
  static const _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  late List<Map<String, dynamic>> _clients;
  late List<Map<String, dynamic>> _bills;
  late String _clientId;
  late String _periodStart;
  late String _periodEnd;
  // Cycle presets mirror the website's VendorDesk create-bill form
  // (weekly | fifteenDays | monthly) plus Custom for a fully manual from-to
  // (e.g. billing a previous month). Only 'custom' keeps manual pickers;
  // presets auto-fill the period window. The server contract bills ONE
  // calendar month (BillGenerateIn.month) — see _spansMonths / the note.
  String _cycle = 'monthly';
  late final TextEditingController _adjustCtrl;
  late final TextEditingController _notesCtrl;

  bool _previewBusy = false;
  Map<String, dynamic>? _preview;
  String? _previewError;
  int _previewReq = 0;

  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _clients = List<Map<String, dynamic>>.from(widget.initialClients);
    _bills = List<Map<String, dynamic>>.from(widget.initialBills);
    final now = DateTime.now();
    _periodStart = '${now.year}-${now.month.toString().padLeft(2, '0')}-01';
    final last = DateTime(now.year, now.month + 1, 0).day;
    _periodEnd = '${now.year}-${now.month.toString().padLeft(2, '0')}-${last.toString().padLeft(2, '0')}';
    _clientId = _defaultClientFor(_periodStart.substring(0, 7));
    _adjustCtrl = TextEditingController(text: '0');
    _notesCtrl = TextEditingController();
    if (_clientId.isNotEmpty) _refreshPreview();
  }

  @override
  void dispose() {
    _previewReq++;
    _adjustCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String get _monthKey => _periodStart.length >= 7 ? _periodStart.substring(0, 7) : '';

  String _monthLabel(String ym) {
    final p = ym.split('-');
    if (p.length == 2) {
      final m = int.tryParse(p[1]) ?? 1;
      if (m >= 1 && m <= 12) return '${_monthNames[m - 1]} ${p[0]}';
    }
    return ym;
  }

  /// True when the selected from-to crosses a month boundary — the server
  /// (BillGenerateIn.month) can only bill one calendar month, so Generate
  /// is blocked with an explanation instead of silently billing the
  /// from-month only.
  bool get _spansMonths =>
      _periodStart.length >= 7 && _periodEnd.length >= 7 &&
      _periodStart.substring(0, 7) != _periodEnd.substring(0, 7);

  /// True when the selected window is a proper subset of its month (Custom
  /// cycles) — the bill still covers the whole calendar month server-side.
  bool get _isPartialMonth {
    if (_spansMonths || _periodStart.length < 10 || _periodEnd.length < 10) return false;
    final mk = _periodStart.substring(0, 7);
    final first = '$mk-01';
    final lastDay = DateTime(int.parse(mk.substring(0, 4)), int.parse(mk.substring(5, 7)) + 1, 0).day;
    final last = '$mk-${lastDay.toString().padLeft(2, '0')}';
    return _periodStart != first || _periodEnd != last;
  }

  /// Website-parity cycle math: presets position the from-to window.
  void _applyCycle(String cycle) {
    final now = DateTime.now();
    switch (cycle) {
      case 'weekly':
        final monday = now.subtract(Duration(days: now.weekday - 1));
        final start = DateTime(monday.year, monday.month, monday.day);
        _periodStart = _isoDay(start);
        _periodEnd = _isoDay(start.add(const Duration(days: 6)));
      case 'fifteenDays':
        if (now.day <= 15) {
          _periodStart = _isoDay(DateTime(now.year, now.month, 1));
          _periodEnd = _isoDay(DateTime(now.year, now.month, 15));
        } else {
          _periodStart = _isoDay(DateTime(now.year, now.month, 16));
          _periodEnd = _isoDay(DateTime(now.year, now.month + 1, 0));
        }
      case 'custom':
        break; // from/to stay where the user put them
      default: // monthly
        _periodStart = _isoDay(DateTime(now.year, now.month, 1));
        _periodEnd = _isoDay(DateTime(now.year, now.month + 1, 0));
    }
  }

  String _mmddyyyy(String iso) {
    final p = iso.split('-');
    if (p.length == 3) return '${p[1].padLeft(2, '0')}/${p[2].padLeft(2, '0')}/${p[0]}';
    return iso;
  }

  String _isoDay(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _defaultClientFor(String month) {
    for (final c in _clients) {
      final cid = strOf(c, ['id']);
      if (_existingBillFor(cid, month) == null) return cid;
    }
    return _clients.isEmpty ? '' : strOf(_clients.first, ['id']);
  }

  Map<String, dynamic>? _existingBillFor(String clientId, String month) {
    if (clientId.isEmpty || month.isEmpty) return null;
    for (final b in _bills) {
      if (strOf(b, ['clientId']) == clientId && strOf(b, ['month']) == month) return b;
      if (strOf(b, ['id']) == 'mbill_${clientId}_$month') return b;
    }
    return null;
  }

  Future<void> _refreshPreview() async {
    final req = ++_previewReq;
    if (_clientId.isEmpty) {
      if (mounted) {
        setState(() {
          _preview = null;
          _previewError = null;
          _previewBusy = false;
        });
      }
      return;
    }
    setState(() {
      _previewBusy = true;
      _previewError = null;
    });
    try {
      final rows = await ApiService.getMilkSellerDeliveries(
        clientId: _clientId,
        fromDate: _periodStart,
        toDate: _periodEnd,
        throwOnError: true,
      );
      if (!mounted || req != _previewReq) return;
      final delivered = rows
          .where((d) => strOf(d, ['status'], 'delivered').toLowerCase() == 'delivered')
          .toList();
      num deliveryTotal = 0;
      for (final d in delivered) {
        deliveryTotal += numOf(d, ['amountRupees']) ??
            ((numOf(d, ['quantityLiters']) ?? 0) * (numOf(d, ['ratePerLiter']) ?? 0));
      }
      final adjust = num.tryParse(_adjustCtrl.text.trim()) ?? 0;
      num openingBalance = 0;
      for (final b in _bills) {
        if (strOf(b, ['clientId']) != _clientId) continue;
        final bm = strOf(b, ['month']);
        if (bm.isNotEmpty && bm.compareTo(_monthKey) < 0) {
          final bal = milkBillTotalRupees(b) - (numOf(b, ['paidAmountRupees']) ?? 0);
          if (bal > 0) openingBalance += bal;
        }
      }
      const paymentsRecorded = 0;
      final balance = deliveryTotal + adjust + openingBalance - paymentsRecorded;
      setState(() {
        _previewBusy = false;
        _preview = {
          'count': delivered.length,
          'deliveryTotal': deliveryTotal,
          'adjustments': adjust,
          'openingBalance': openingBalance,
          'paymentsRecorded': paymentsRecorded,
          'balance': balance,
          'month': _monthKey,
        };
      });
    } on ApiException catch (e) {
      if (!mounted || req != _previewReq) return;
      setState(() {
        _previewBusy = false;
        _preview = null;
        _previewError = e.message;
      });
    } catch (_) {
      if (!mounted || req != _previewReq) return;
      setState(() {
        _previewBusy = false;
        _preview = null;
        _previewError = 'Could not load bill preview — check connection and retry.';
      });
    }
  }

  Future<void> _openClients() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MilkClientsPage(lang: widget.lang)),
    );
    final clients = await ApiService.getMilkSellerClients(status: 'all');
    final bills = await ApiService.getMilkSellerBills();
    if (!mounted) return;
    setState(() {
      _clients = clients;
      _bills = bills;
      _clientId = _defaultClientFor(_monthKey);
    });
    await _refreshPreview();
  }

  Future<void> _openExisting(Map<String, dynamic> bill) async {
    await showMilkSellerBillDetail(
      context,
      bill: bill,
      clients: _clients,
      lang: widget.lang,
      onChanged: _reloadBillsOnly,
    );
    await _reloadBillsOnly();
  }

  Future<void> _reloadBillsOnly() async {
    final bills = await ApiService.getMilkSellerBills();
    if (!mounted) return;
    setState(() => _bills = bills);
  }

  Future<void> _pickPeriod(bool isStart) async {
    final now = DateTime.now();
    final cur = DateTime.tryParse(isStart ? _periodStart : _periodEnd) ?? now;
    final d = await showDatePicker(
      context: context,
      initialDate: cur,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 2),
    );
    if (d == null || !mounted) return;
    setState(() {
      _cycle = 'custom'; // a manual date pick overrides any preset window
      if (isStart) {
        _periodStart = _isoDay(d);
        if (_periodEnd.compareTo(_periodStart) < 0) _periodEnd = _periodStart;
      } else {
        _periodEnd = _isoDay(d);
        if (_periodStart.compareTo(_periodEnd) > 0) _periodStart = _periodEnd;
      }
    });
    await _refreshPreview();
  }

  Future<void> _submit() async {
    if (_clientId.isEmpty) {
      setState(() => _error = 'Pick a client.');
      return;
    }
    final adjust = num.tryParse(_adjustCtrl.text.trim().isEmpty ? '0' : _adjustCtrl.text.trim());
    if (adjust == null) {
      setState(() => _error = 'Enter a valid adjustment.');
      return;
    }
    final customDevice = _cycle == 'custom' && (_spansMonths || _isPartialMonth);
    if (!customDevice && _existingBillFor(_clientId, _monthKey) != null) {
      setState(() => _error = 'A bill already exists for this client in $_monthKey.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    if (customDevice) {
      await _createCustomBill(adjust);
      return;
    }
    final count = _preview != null && _preview!['month'] == _monthKey
        ? (_preview!['count'] as int? ?? 0)
        : -1;
    var zeroCheckCount = count;
    if (zeroCheckCount < 0) {
      final rows = await ApiService.getMilkSellerDeliveries(clientId: _clientId);
      zeroCheckCount = rows
          .where((d) =>
              strOf(d, ['status']) == 'delivered' &&
              strOf(d, ['date']).startsWith(_monthKey))
          .length;
    }
    if (!mounted) return;
    if (zeroCheckCount == 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (cctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Generate a ₹0 bill?',
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Text(
            'No delivered milk entries for this client in ${_monthLabel(_monthKey)}. '
            'Generating now creates a ₹0 bill that cannot be edited or deleted later, '
            'and deliveries recorded afterwards will not be added to it.',
            style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF475569)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(cctx, false), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(cctx, true),
              child: const Text('Generate anyway'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (ok != true) {
        setState(() => _busy = false);
        return;
      }
    }
    try {
      await ApiService.generateMilkSellerBill({
        'clientId': _clientId,
        'month': _monthKey,
        'adjustmentsRupees': adjust,
        'note': _notesCtrl.text.trim(),
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not generate bill — please try again.';
        });
      }
    }
  }

  /// Build the device-local custom bill: snapshot the EXACT selected range
  /// from real deliveries, stored under `local_<clientId>_<from>_<to>`.
  /// Regenerating the same period overwrites the snapshot but keeps any
  /// payments already recorded against it.
  Future<void> _createCustomBill(num adjust) async {
    try {
      final rows = await ApiService.getMilkSellerDeliveries(
        clientId: _clientId,
        fromDate: _periodStart,
        toDate: _periodEnd,
        throwOnError: true,
      );
      if (!mounted) return;
      final delivered = rows
          .where((d) => strOf(d, ['status'], 'delivered').toLowerCase() == 'delivered')
          .toList();
      if (delivered.isEmpty) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (cctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text('Create a ₹0 custom bill?',
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
            content: Text(
              'No delivered milk entries for this client between ${_mmddyyyy(_periodStart)} and ${_mmddyyyy(_periodEnd)}.',
              style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF475569)),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(cctx, false), child: const Text('Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(cctx, true),
                child: const Text('Create anyway'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (ok != true) {
          setState(() => _busy = false);
          return;
        }
      }
      final client = _clients.firstWhere(
        (c) => strOf(c, ['id']) == _clientId,
        orElse: () => const <String, dynamic>{},
      );
      final lineItems = [
        for (final d in delivered)
          <String, dynamic>{
            'date': strOf(d, ['date']),
            'quantityLiters': numOf(d, ['quantityLiters']) ?? 0,
            'ratePerLiter': numOf(d, ['ratePerLiter']) ?? 0,
            'amountRupees': numOf(d, ['amountRupees']) ?? 0,
            'note': strOf(d, ['note']),
          }
      ];
      await MilkCustomBills.upsert(
        clientId: _clientId,
        clientName: milkBillClientName({'clientId': _clientId}, _clients),
        phone: strOf(client, ['phone']),
        periodStart: _periodStart,
        periodEnd: _periodEnd,
        lineItems: lineItems,
        adjustmentsRupees: adjust,
        note: _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not create the custom bill — please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = _existingBillFor(_clientId, _monthKey);
    final canSubmit = !_busy && _clientId.isNotEmpty && existing == null && (!_spansMonths || _cycle == 'custom');
    final hasClientItem = _clients.any((c) => strOf(c, ['id']) == _clientId);
    final p = _preview;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(trLang(widget.lang, 'Create bill', 'बिल बनाएं', 'बिल बनवा'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: hasClientItem ? _clientId : '',
              isExpanded: true,
              decoration: farmerInputDeco(trLang(widget.lang, 'Client *', 'ग्राहक *', 'ग्राहक *')),
              items: [
                DropdownMenuItem(value: '', child: Text('Select…', style: GoogleFonts.inter(fontSize: 12))),
                for (final c in _clients)
                  DropdownMenuItem(
                    value: strOf(c, ['id']),
                    child: Text(strOf(c, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (v) {
                      setState(() {
                        _clientId = v ?? '';
                        _error = null;
                      });
                      _refreshPreview();
                    },
            ),
            if (_clients.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('No clients yet — add clients in Clients first.',
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _openClients,
                      child: const Text('Open Clients', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              key: const ValueKey('createBillCycle'),
              initialValue: _cycle,
              isExpanded: true,
              decoration: farmerInputDeco(trLang(widget.lang, 'Cycle', 'चक्र', 'चक्र')),
              items: [
                DropdownMenuItem(value: 'monthly', child: Text(trLang(widget.lang, 'Monthly', 'मासिक', 'मासिक'), style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(value: 'weekly', child: Text(trLang(widget.lang, 'Weekly', 'साप्ताहिक', 'साप्ताहिक'), style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(value: 'fifteenDays', child: Text(trLang(widget.lang, 'Fifteen days', 'पंद्रह दिन', 'पंधरा दिवस'), style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(value: 'custom', child: Text(trLang(widget.lang, 'Custom (pick from – to)', 'कस्टम (से – तक चुनें)', 'कस्टम (पासून – पर्यंत निवडा)'), style: GoogleFonts.inter(fontSize: 12))),
              ],
              onChanged: _busy
                  ? null
                  : (v) async {
                      setState(() => _cycle = v ?? 'monthly');
                      if (_cycle != 'custom') {
                        setState(() => _applyCycle(_cycle));
                      }
                      await _refreshPreview();
                    },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _adjustCtrl,
              onChanged: (_) {
                setState(() {});
                _refreshPreview();
              },
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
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
                  child: InkWell(
                    key: const ValueKey('createBillPeriodStart'),
                    onTap: _busy ? null : () => _pickPeriod(true),
                    borderRadius: BorderRadius.circular(10),
                    child: InputDecorator(
                      decoration: farmerInputDeco(trLang(widget.lang, 'Period start *', 'अवधि प्रारंभ *', 'कालावधी सुरुवात *')),
                      child: Text(_mmddyyyy(_periodStart), style: GoogleFonts.inter(fontSize: 12)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    key: const ValueKey('createBillPeriodEnd'),
                    onTap: _busy ? null : () => _pickPeriod(false),
                    borderRadius: BorderRadius.circular(10),
                    child: InputDecorator(
                      decoration: farmerInputDeco(trLang(widget.lang, 'Period end *', 'अवधि समाप्ति *', 'कालावधी समाप्ती *')),
                      child: Text(_mmddyyyy(_periodEnd), style: GoogleFonts.inter(fontSize: 12)),
                    ),
                  ),
                ),
              ],
            ),
            // Guard chain: cross-month spans block ONLY the server paths
            // (monthly cycles bill one calendar month); a Custom cycle turns
            // a non-whole-month range into a device-local custom bill
            // (gapmodule0 #58) — including ranges that span two months.
            if (_spansMonths && _cycle != 'custom') ...[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey('createBillSpanError'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Text(
                  trLang(
                    widget.lang,
                    'From and To are in different months — the server bills one calendar month at a time. Pick a from-to within a single month, or use the Custom cycle for a device bill.',
                    'से और तक अलग-अलग महीनों में हैं — सर्वर एक कैलेंडर माह का ही बिल बनाता है। एक ही महीने के भीतर तारीखें चुनें, या डिवाइस बिल के लिए Custom चक्र चुनें।',
                    'पासून व पर्यंत वेगळ्या महिन्यांत आहेत — सर्व्हर एकाच कॅलेंडर महिन्याचे बिल बनवतो. एकाच महिन्यातील तारखा निवडा, किंवा डिवाइस बिलसाठी Custom चक्र निवडा.',
                  ),
                  style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFFB91C1C)),
                ),
              ),
            ] else if (_isPartialMonth && _cycle != 'custom') ...[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey('createBillPartialMonthNote'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Text(
                  trLang(
                    widget.lang,
                    'The server bills a full calendar month — the generated bill will cover ${_monthLabel(_monthKey)} (the preview reflects your selected dates).',
                    'सर्वर पूरे कैलेंडर माह का बिल बनाता है — बनाया गया बिल ${_monthLabel(_monthKey)} का होगा (प्रीव्यू आपकी चुनी तारीखों को दिखाता है)।',
                    'सर्व्हर संपूर्ण कॅलेंडर महिन्याचे बिल बनवतो — तयार बिल ${_monthLabel(_monthKey)} चे असेल (प्रीव्यू तुमच्या निवडलेल्या तारखा दाखवतो).',
                  ),
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF92400E)),
                ),
              ),
            ],
            if (_cycle == 'custom' && (_isPartialMonth || _spansMonths)) ...[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey('createBillCustomNote'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Text(
                  trLang(
                    widget.lang,
                    'Custom bill for ${_mmddyyyy(_periodStart)} – ${_mmddyyyy(_periodEnd)}: created on this device — the server stores calendar months only (gapmodule0 #58). You can create many custom bills; payments are recorded on this device.',
                    'कस्टम बिल ${_mmddyyyy(_periodStart)} – ${_mmddyyyy(_periodEnd)}: इस डिवाइस पर बनता है — सर्वर केवल कैलेंडर माह सहेजता है (gapmodule0 #58)। कई कस्टम बिल बनाए जा सकते हैं; भुगतान इस डिवाइस पर दर्ज होता है।',
                    'कस्टम बिल ${_mmddyyyy(_periodStart)} – ${_mmddyyyy(_periodEnd)}: या डिवाइसवर बनते — सर्व्हर फक्त कॅलेंडर महिने जतन करतो (gapmodule0 #58). अनेक कस्टम बिल बनवता येतात; पेमेंट या डिवाइसवर नोंदवले जाते.',
                  ),
                  style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF1D4ED8)),
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: farmerInputDeco(
                  trLang(widget.lang, 'Notes (shown on bill)', 'नोट्स (बिल पर दिखें)', 'नोट्स (बिलावर दिसतील)')),
            ),
            const SizedBox(height: 12),
            Container(
              key: const ValueKey('createBillPreviewBox'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: _previewBusy
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Center(child: CircularProgressIndicator(color: _accent, strokeWidth: 2)),
                    )
                  : _previewError != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(_previewError!,
                                style: GoogleFonts.inter(fontSize: 11, color: Colors.red.shade700)),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: _refreshPreview,
                                child: const Text('Retry preview', style: TextStyle(fontSize: 11.5)),
                              ),
                            ),
                          ],
                        )
                      : p == null
                          ? Text(trLang(widget.lang, 'Pick a client to preview the bill.',
                              'बिल देखने के लिए ग्राहक चुनें।', 'बिल पाहण्यासाठी ग्राहक निवडा.'),
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)))
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(trLang(widget.lang, 'Preview', 'पूर्वावलोकन', 'पूर्वावलोकन'),
                                    style: GoogleFonts.inter(
                                        fontSize: 11, fontWeight: FontWeight.w800, color: const Color(0xFF475569))),
                                const SizedBox(height: 6),
                                for (final (label, value) in [
                                  (
                                    trLang(widget.lang, 'Deliveries', 'डिलीवरी', 'डिलिव्हरी'),
                                    '${p['count']} entries'
                                  ),
                                  (trLang(widget.lang, 'Delivery total', 'डिलीवरी योग', 'डिलिव्हरी बेरीज'), '₹${milkBillMoney(numOf(p, ['deliveryTotal']) ?? 0)}'),
                                  (trLang(widget.lang, 'Adjustments', 'समायोजन', 'समायोजन'), '₹${milkBillMoney(numOf(p, ['adjustments']) ?? 0)}'),
                                  (trLang(widget.lang, 'Opening balance', 'प्रारंभिक शेष', 'सुरुवातीची शिल्लक'), '₹${milkBillMoney(numOf(p, ['openingBalance']) ?? 0)}'),
                                  (trLang(widget.lang, 'Payments recorded', 'दर्ज भुगतान', 'नोंदलेली देयके'), '− ₹${milkBillMoney(numOf(p, ['paymentsRecorded']) ?? 0)}'),
                                  (trLang(widget.lang, 'Balance', 'शेष', 'शिल्लक'), '₹${milkBillMoney(numOf(p, ['balance']) ?? 0)}'),
                                ])
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 2),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(label,
                                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
                                        ),
                                        Text(value,
                                            style: GoogleFonts.inter(
                                                fontSize: 10.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                                      ],
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Text(
                                  'Monthly bill snapshots all deliveries in ${_monthLabel(strOf(p, ['month']))}.',
                                  style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                                ),
                              ],
                            ),
            ),
            if (existing != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'A bill already exists for this client in ${_monthLabel(_monthKey)} — this month cannot be generated twice.',
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF92400E)),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        onPressed: () => _openExisting(existing),
                        child: const Text('Open existing bill', style: TextStyle(fontSize: 11.5)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
          onPressed: canSubmit ? _submit : null,
          child: Text(_busy
              ? trLang(widget.lang, 'Generating…', 'बन रहा है…', 'तयार होत आहे…')
              : trLang(widget.lang, 'Generate', 'बनाएं', 'बनवा')),
        ),
      ],
    );
  }
}

class _BillPaymentPickerDialog extends StatefulWidget {
  final String lang;
  final List<Map<String, dynamic>> bills;

  const _BillPaymentPickerDialog({required this.lang, required this.bills});

  @override
  State<_BillPaymentPickerDialog> createState() => _BillPaymentPickerDialogState();
}

class _BillPaymentPickerDialogState extends State<_BillPaymentPickerDialog> {
  static const Color _accent = Color(0xFFC68A00);

  late List<Map<String, dynamic>> _actionable;
  String _billId = '';
  late final TextEditingController _amountCtrl;
  final _noteCtrl = TextEditingController();
  String _method = 'cash';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _actionable = widget.bills.where((b) {
      final st = strOf(b, ['status'], 'draft').toLowerCase();
      // 'custom' = device-local bill (gapmodule0 #58) — payments recorded
      // on-device; every other status is a server bill.
      return const {'draft', 'sent', 'partial', 'custom'}.contains(st) &&
          (milkBillTotalRupees(b) - (numOf(b, ['paidAmountRupees']) ?? 0)) > 0;
    }).toList();
    if (_actionable.isNotEmpty) {
      _billId = strOf(_actionable.first, ['id']);
    }
    // Exact due — NEVER round up: a due of 100.50 prefilled as 101 is rejected
    // by the server ("payment exceeds outstanding due").
    _amountCtrl = TextEditingController(text: _billId.isEmpty ? '' : milkBillFormatDue(_dueFor(_billId)));
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  num _dueFor(String id) {
    for (final b in _actionable) {
      if (strOf(b, ['id']) == id) {
        final d = milkBillTotalRupees(b) - (numOf(b, ['paidAmountRupees']) ?? 0);
        return d > 0 ? d : 0;
      }
    }
    return 0;
  }

  Future<void> _submit() async {
    final amt = num.tryParse(_amountCtrl.text.trim());
    if (_billId.isEmpty || amt == null || amt <= 0) {
      setState(() => _error = 'Pick a bill and enter an amount more than 0.');
      return;
    }
    final due = _dueFor(_billId);
    if (amt > due + 0.001) {
      // Block client-side with the exact due — the server 409s otherwise.
      setState(() => _error = trLang(
            widget.lang,
            'Amount exceeds the outstanding due of ₹${milkBillFormatDue(due)}.',
            'राशि बकाया देय ₹${milkBillFormatDue(due)} से अधिक है।',
            'रक्कम थकबाकी देय ₹${milkBillFormatDue(due)} पेक्षा जास्त आहे.',
          ));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    if (MilkCustomBills.isCustomBillId(_billId)) {
      // Device-local ledger — no server POST for custom bills.
      final updated = await MilkCustomBills.recordPayment(_billId,
          amount: amt, method: _method, note: _noteCtrl.text.trim());
      if (updated == null) {
        if (mounted) {
          setState(() {
            _busy = false;
            _error = 'Custom bill not found on this device.';
          });
        }
        return;
      }
      if (mounted) Navigator.of(context).pop(true);
      return;
    }
    try {
      await ApiService.recordMilkSellerBillPayment(_billId, {
        'amount': amt,
        'method': _method,
        'note': _noteCtrl.text.trim(),
      });
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not record payment — please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final hasItem = _actionable.any((b) => strOf(b, ['id']) == _billId);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(trLang(lang, 'Record payment', 'भुगतान दर्ज करें', 'देयक नोंदवा'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This records money the customer paid you directly (cash/UPI/bank), outside Agrovercity.',
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: hasItem ? _billId : '',
              isExpanded: true,
              decoration: farmerInputDeco(trLang(lang, 'Bill *', 'बिल *', 'बिल *')),
              items: [
                DropdownMenuItem(value: '', child: Text('Select bill…', style: GoogleFonts.inter(fontSize: 12))),
                for (final b in _actionable)
                  DropdownMenuItem(
                    value: strOf(b, ['id']),
                    child: Text(
                      '${milkBillClientName(b, const [])} · ${strOf(b, ['month'])} · ₹${milkBillMoney(_dueFor(strOf(b, ['id'])))}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 11.5),
                    ),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (v) => setState(() {
                        _billId = v ?? '';
                        _amountCtrl.text = _billId.isEmpty ? '' : milkBillFormatDue(_dueFor(_billId));
                      }),
            ),
            if (_actionable.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('No bills with pending balance. Generate a bill first.',
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: farmerInputDeco(trLang(lang, 'Amount (₹) *', 'राशि (₹) *', 'रक्कम (₹) *'),
                  icon: Icons.currency_rupee_rounded),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _method,
              isExpanded: true,
              decoration: farmerInputDeco(trLang(lang, 'Method', 'तरीका', 'पद्धत')),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('Cash')),
                DropdownMenuItem(value: 'upi', child: Text('UPI')),
                DropdownMenuItem(value: 'bank_transfer', child: Text('Bank Transfer')),
                DropdownMenuItem(value: 'other', child: Text('Other')),
              ],
              onChanged: _busy ? null : (v) => setState(() => _method = v ?? 'cash'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: farmerInputDeco(trLang(lang, 'Notes', 'नोट्स', 'नोट्स')),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
          onPressed: _busy || _actionable.isEmpty ? null : _submit,
          child: Text(_busy
              ? trLang(lang, 'Saving…', 'सहेज रहे हैं…', 'जतवत आहोत…')
              : trLang(lang, 'Record payment', 'भुगतान दर्ज', 'देयक नोंदवा')),
        ),
      ],
    );
  }
}
