// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Monthly Billing and Pay (unified milk-seller)
// Single-purpose page (user decision 2026-12-21): outer desk tabs
// (Clients / Deliveries / Analytics / Bills) removed — no outer tab strip and
// no outer `Bills` tab name. Page header `Monthly Billing and Pay` + body
// (`Monthly Bills (N)` + Generate Bill button + tappable MilkSellerBillCard
// list) directly.
// Store: /v1/milk-seller/* (`mcl_` clients, `mbill_` bills — same store as
// Clients, Punch Sheet, Bills & Payments, Passbook). Existing `milk-vendor`
// clients mirrored via ApiService.syncMilkVendorClientsToSeller().
// Generate modal: Client* · Month* ("December 2026") · Adjustment ₹ (+/-) ·
// Note → BillGenerateIn {clientId, month, adjustmentsRupees, note} to
// POST /v1/milk-seller/bills/generate. Duplicate client+month guarded with an
// "Open existing bill" action; ₹0 bill requires explicit confirmation.
// Bills are immutable snapshots (no delete/cancel API) — never auto-created.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../../utils/bill_share_url.dart';
import '../farmer/farmer_page_common.dart';
import 'milk_bill_detail_sheet.dart';
import 'milk_clients_page.dart';
import 'milk_route_observer.dart';

class MonthlyBillingPage extends StatefulWidget {
  final String lang;

  /// When true, renders only the Monthly Bills header + cards body.
  final bool embedded;
  const MonthlyBillingPage({super.key, this.lang = 'en', this.embedded = false});

  @override
  State<MonthlyBillingPage> createState() => _MonthlyBillingPageState();
}

class _MonthlyBillingPageState extends State<MonthlyBillingPage> implements RouteAware {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _bills = [];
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
      ApiService.getMilkSellerClients(status: 'all'),
      ApiService.getMilkSellerBills(),
    ]);
    if (!mounted) return;
    setState(() {
      _clients = results[0];
      _bills = results[1];
      _loading = false;
    });
  }

  Future<void> _openClients() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MilkClientsPage(lang: widget.lang)),
    );
    if (mounted) await _load();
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

  Future<void> _recordPayment(Map<String, dynamic> b) async {
    final ok = await showMilkSellerRecordPaymentDialog(context, bill: b, lang: widget.lang);
    if (ok && mounted) await _load();
  }

  Future<void> _sendBill(String id) async {
    setState(() => _busyId = id);
    try {
      await ApiService.sendMilkSellerBill(id);
      if (!mounted) return;
      final bill = _bills.firstWhere(
        (b) => strOf(b, ['id']) == id,
        orElse: () => const <String, dynamic>{},
      );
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
      if (phone.isNotEmpty) {
        final today = DateTime.now();
        final todayIso =
            '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
        final total = milkBillTotalRupees(bill);
        final paid = numOf(bill, ['paidAmountRupees']) ?? 0;
        final clientName = strOf(bill, ['clientName'], 'Customer');
        final msg = buildMilkBillShareMessage(
          customerFullName: clientName,
          todayIso: todayIso,
          billRef: strOf(bill, ['billNumber'], strOf(bill, ['id'], id)),
          monthText: milkBillMonthLabel(strOf(bill, ['month'])),
          periodText: '${strOf(bill, ['periodStart'], '—')} to ${strOf(bill, ['periodEnd'], '—')}',
          total: total,
          paid: paid,
          balance: total - paid,
        );
        final url = buildMilkBillWhatsAppUrl(phone: phone, message: msg);
        var ok = false;
        try {
          ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
              .timeout(const Duration(seconds: 5));
        } catch (_) {
          ok = false; // no WhatsApp / plugin unavailable or slow — bill is still sent
        }
        if (mounted) {
          farmerToast(
            context,
            ok ? 'Bill sent — opening WhatsApp…' : 'Bill sent — WhatsApp could not be opened on this device.',
            ok ? const Color(0xFF047857) : Colors.red.shade700,
          );
        }
      } else if (mounted) {
        farmerToast(context, 'Bill $id sent to client.', const Color(0xFF047857));
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _showGenerateForm() async {
    final generated = await showDialog<bool>(
      context: context,
      builder: (_) => _GenerateMonthlyBillDialog(
        lang: widget.lang,
        initialClients: _clients,
        initialBills: _bills,
      ),
    );
    if (generated == true && mounted) {
      farmerToast(context, trLang(widget.lang, 'Bill generated.', 'बिल बना।', 'बिल तयार.'), const Color(0xFF047857));
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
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
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          trLang(widget.lang, 'Monthly Bills (${_bills.length})',
                              'मासिक बिल (${_bills.length})', 'मासिक बिले (${_bills.length})'),
                          style: GoogleFonts.inter(
                              fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                        ),
                      ),
                      SizedBox(
                        height: 38,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: _showGenerateForm,
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: Text(trLang(widget.lang, 'Generate Bill', 'बिल बनाएं', 'बिल बनवा'),
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                  if (_clients.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              trLang(widget.lang, 'No clients yet — add clients in Clients first.',
                                  'अभी कोई ग्राहक नहीं — पहले ग्राहक जोड़ें।', 'अजून ग्राहक नाहीत — आधी ग्राहक जोडा.'),
                              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
                            ),
                          ),
                          TextButton(
                            onPressed: _openClients,
                            child: Text(trLang(widget.lang, 'Open Clients', 'ग्राहक खोलें', 'ग्राहक उघडा'),
                                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (_bills.isEmpty)
                    farmerEmptyState(
                      Icons.receipt_long_outlined,
                      trLang(widget.lang, 'No bills yet', 'अभी कोई बिल नहीं', 'अजून कोणतेही बिल नाही'),
                      trLang(widget.lang,
                          'Generate a monthly bill per client to start collections.',
                          'संग्रह शुरू करने के लिए मासिक बिल बनाएं।', 'संग्रह सुरू करण्यासाठी मासिक बिल तयार करा.'),
                      _accent,
                    )
                  else
                    for (final b in _bills)
                      MilkSellerBillCard(
                        bill: b,
                        clients: _clients,
                        lang: widget.lang,
                        busyId: _busyId,
                        onOpen: () => _openBillDetail(b),
                        onRecordPayment: () => _recordPayment(b),
                        onSendBill: () => _sendBill(strOf(b, ['id'])),
                      ),
                ],
              ),
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _header(context),
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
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
                      trLang(widget.lang, 'Monthly Billing and Pay', 'मासिक बिलिंग व भुगतान', 'मासिक बिलिंग व देयक'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Monthly bills & payments', 'मासिक बिल व भुगतान', 'मासिक बिल व देयके'),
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
}

class _GenerateMonthlyBillDialog extends StatefulWidget {
  final String lang;
  final List<Map<String, dynamic>> initialClients;
  final List<Map<String, dynamic>> initialBills;

  const _GenerateMonthlyBillDialog({
    required this.lang,
    required this.initialClients,
    required this.initialBills,
  });

  @override
  State<_GenerateMonthlyBillDialog> createState() => _GenerateMonthlyBillDialogState();
}

class _GenerateMonthlyBillDialogState extends State<_GenerateMonthlyBillDialog> {
  static const Color _accent = Color(0xFFC68A00);
  static const _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  late List<Map<String, dynamic>> _clients;
  late List<Map<String, dynamic>> _bills;
  late String _clientId;
  late String _month;
  late final TextEditingController _adjustCtrl;
  late final TextEditingController _noteCtrl;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _clients = List<Map<String, dynamic>>.from(widget.initialClients);
    _bills = List<Map<String, dynamic>>.from(widget.initialBills);
    final now = DateTime.now();
    _month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    _clientId = _defaultClientFor(_month);
    _adjustCtrl = TextEditingController(text: '0');
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _adjustCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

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

  String _monthLabel(String ym) {
    final p = ym.split('-');
    if (p.length == 2) {
      final m = int.tryParse(p[1]) ?? 1;
      if (m >= 1 && m <= 12) return '${_monthNames[m - 1]} ${p[0]}';
    }
    return ym;
  }

  (String, String) _monthRange(String ym) {
    final p = ym.split('-');
    final y = int.tryParse(p.first) ?? DateTime.now().year;
    final m = p.length > 1 ? (int.tryParse(p[1]) ?? DateTime.now().month) : DateTime.now().month;
    final mm = m.clamp(1, 12).toInt();
    final last = DateTime(y, mm + 1, 0).day;
    return ('$y-${mm.toString().padLeft(2, '0')}-01', '$y-${mm.toString().padLeft(2, '0')}-$last');
  }

  Future<void> _refreshData() async {
    final results = await Future.wait([
      ApiService.getMilkSellerClients(status: 'all'),
      ApiService.getMilkSellerBills(),
    ]);
    if (!mounted) return;
    setState(() {
      _clients = results[0];
      _bills = results[1];
      if (_clientId.isEmpty || _existingBillFor(_clientId, _month) != null) {
        _clientId = _defaultClientFor(_month);
      }
    });
  }

  Future<void> _openClients() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MilkClientsPage(lang: widget.lang)),
    );
    await _refreshData();
  }

  Future<void> _openExisting(Map<String, dynamic> bill) async {
    await showMilkSellerBillDetail(
      context,
      bill: bill,
      clients: _clients,
      lang: widget.lang,
      onChanged: _refreshData,
    );
    await _refreshData();
  }

  Future<String?> _pickMonth(BuildContext context, String initial) async {
    var y = int.tryParse(initial.split('-').first) ?? DateTime.now().year;
    var m = int.tryParse(initial.split('-').length > 1 ? initial.split('-')[1] : '') ?? DateTime.now().month;
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(onPressed: () => setDlg(() => y--), icon: const Icon(Icons.chevron_left_rounded)),
              Text('$y', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900)),
              IconButton(onPressed: () => setDlg(() => y++), icon: const Icon(Icons.chevron_right_rounded)),
            ],
          ),
          content: SizedBox(
            width: 300,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 1; i <= 12; i++)
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx, '$y-${i.toString().padLeft(2, '0')}'),
                    child: Container(
                      width: 68,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: i == m ? _accent : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: i == m ? _accent : const Color(0xFFE2E8F0)),
                      ),
                      child: Center(
                        child: Text(_monthNames[i - 1].substring(0, 3),
                            style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: i == m ? Colors.white : const Color(0xFF334155))),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final adjust = num.tryParse(_adjustCtrl.text.trim().isEmpty ? '0' : _adjustCtrl.text.trim());
    if (adjust == null) {
      setState(() => _error = trLang(widget.lang, 'Enter a valid adjustment.', 'मान्य समायोजन दर्ज करें।', 'वैध समायोजन टाका.'));
      return;
    }
    if (_clientId.isEmpty) {
      setState(() => _error = trLang(widget.lang, 'Pick a client.', 'ग्राहक चुनें।', 'ग्राहक निवडा.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final range = _monthRange(_month);
    final delivs = await ApiService.getMilkSellerDeliveries(
      clientId: _clientId,
      fromDate: range.$1,
      toDate: range.$2,
    );
    final deliveredCount = delivs
        .where((d) => strOf(d, ['status'], 'delivered').toLowerCase() == 'delivered')
        .length;
    if (!mounted) return;
    if (deliveredCount == 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (cctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Generate a ₹0 bill?', '₹0 का बिल बनाएं?', '₹0 बिल तयार करायचे?'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Text(
            trLang(
              widget.lang,
              'No delivered milk entries for this client in ${_monthLabel(_month)}. '
                  'Generating now creates a ₹0 bill that cannot be edited or deleted later, '
                  'and deliveries recorded afterwards will not be added to it.',
              'इस माह के लिए कोई डिलीवर्ड एंट्री नहीं है। ₹0 बिल बनने के बाद उसे बदला या हटाया नहीं जा सकता।',
              'या महिन्यात डिलिव्हर्ड नोंदी नाहीत. ₹0 बिल तयार झाल्यानंतर ते बदलता किंवा काढता येणार नाही.',
            ),
            style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF475569)),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(cctx, false),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(cctx, true),
              child: Text(trLang(widget.lang, 'Generate anyway', 'फिर भी बनाएं', 'तरीही तयार करा')),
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
        'month': _month,
        'adjustmentsRupees': adjust,
        'note': _noteCtrl.text.trim(),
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

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final existing = _existingBillFor(_clientId, _month);
    final canSubmit = !_busy && _clientId.isNotEmpty && existing == null;
    final hasClientItems = _clients.any((c) => strOf(c, ['id']) == _clientId);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(trLang(lang, 'Generate Monthly Bill', 'मासिक बिल बनाएं', 'मासिक बिल बनवा'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: hasClientItems ? _clientId : '',
              isExpanded: true,
              decoration: farmerInputDeco(trLang(lang, 'Client *', 'ग्राहक *', 'ग्राहक *')),
              items: [
                DropdownMenuItem(
                  value: '',
                  child: Text(trLang(lang, 'Select…', 'चुनें…', 'निवडा…'), style: GoogleFonts.inter(fontSize: 12)),
                ),
                for (final c in _clients)
                  DropdownMenuItem(
                    value: strOf(c, ['id']),
                    child: Text(strOf(c, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                  ),
              ],
              onChanged: _busy ? null : (v) => setState(() => _clientId = v ?? ''),
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (inner) => InkWell(
                onTap: _busy
                    ? null
                    : () async {
                        final picked = await _pickMonth(inner, _month);
                        if (picked != null && mounted) {
                          setState(() {
                            _month = picked;
                            if (_existingBillFor(_clientId, _month) != null || _clientId.isEmpty) {
                              _clientId = _defaultClientFor(_month);
                            }
                          });
                        }
                      },
                borderRadius: BorderRadius.circular(10),
                child: InputDecorator(
                  decoration: farmerInputDeco(trLang(lang, 'Month *', 'माह *', 'महिना *'),
                      icon: Icons.calendar_month_rounded),
                  child: Text(_monthLabel(_month), style: GoogleFonts.inter(fontSize: 12.5)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _adjustCtrl,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: farmerInputDeco(trLang(lang, 'Adjustment ₹ (+/-)', 'समायोजन ₹ (+/-)', 'समायोजन ₹ (+/-)'),
                  icon: Icons.currency_rupee_rounded),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: farmerInputDeco(trLang(lang, 'Note', 'नोट', 'टीप')),
            ),
            if (_clients.isEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      trLang(lang, 'No clients yet — add clients in Clients first.',
                          'पहले ग्राहक जोड़ें।', 'आधी ग्राहक जोडा.'),
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
                    ),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _openClients,
                    child: Text(trLang(lang, 'Open Clients', 'ग्राहक खोलें', 'ग्राहक उघडा'),
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent)),
                  ),
                ],
              ),
            ],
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
                      trLang(
                        lang,
                        'A bill already exists for this client in ${_monthLabel(_month)} '
                            '(₹${milkBillMoney(milkBillTotalRupees(existing))}, ${strOf(existing, ['status'], 'draft')}). '
                            'This month cannot be generated twice.',
                        'इस ग्राहक के लिए ${_monthLabel(_month)} का बिल पहले से मौजूद है। इसे दोबारा नहीं बनाया जा सकता।',
                        'या ग्राहकासाठी ${_monthLabel(_month)} चे बिल आधीच आहे. ते पुन्हा तयार करता येणार नाही.',
                      ),
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF92400E)),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => _openExisting(existing),
                        icon: const Icon(Icons.visibility_outlined, size: 15),
                        label: Text(trLang(lang, 'Open existing bill', 'मौजूदा बिल खोलें', 'अस्तित्वातील बिल उघडा'),
                            style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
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
          child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
          onPressed: canSubmit ? _submit : null,
          child: Text(_busy
              ? trLang(lang, 'Generating…', 'बन रहा है…', 'तयार होत आहे…')
              : trLang(lang, 'Generate Bill', 'बिल बनाएं', 'बिल बनवा')),
        ),
      ],
    );
  }
}
