// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Monthly Billing and Pay
// Web parity: /milkSeller/bills — the website renders the SAME MilkSellerDesk
// at all four desk routes; this route's title is "Monthly Billing and Pay"
// and it opens on the Bills tab. Standalone builds therefore return the
// desk; `embedded: true` keeps the Bills-tab BODY for the desk.
// 2026-12-19 (user request): the body is now the website's exact shape —
// **Generate Monthly Bill** (Client* · Month* picker "December 2026" ·
// Adjustment ₹ (+/-) · Note · Generate Bill) posting the live-verified
// contract (month + derived periodStart/periodEnd + adjustmentsPaisa +
// notes — gapmodule0 #42/#43) and the **Monthly Bills (N)** table with the
// columns Bill / Client / Month / Amount / Paid / Status / Actions (field
// names verified against a real bill row).
// API: POST /bills/preview (MV11), POST /bills (MV11), bill actions (MV12).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'punch_sheet_page.dart';

class MonthlyBillingPage extends StatefulWidget {
  final String lang;

  /// When true, renders only the generate + bills body (no desk) so the page
  /// can live as the Bills tab inside the Punch Sheet desk.
  final bool embedded;
  const MonthlyBillingPage({super.key, this.lang = 'en', this.embedded = false});

  @override
  State<MonthlyBillingPage> createState() => _MonthlyBillingPageState();
}

class _MonthlyBillingPageState extends State<MonthlyBillingPage> {
  static const Color _accent = Color(0xFFC68A00);
  static const _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  bool _loading = true;
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _bills = [];
  String? _busyId;
  String? _selectedClientId;
  String _month = ''; // YYYY-MM

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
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

  /// Custom month picker — "December 2026" style (year arrows + 12-month
  /// grid), no third-party dependency.
  Future<String?> _pickMonth(BuildContext context, String initial) async {
    var y = int.tryParse(initial.split('-').first) ?? DateTime.now().year;
    var m = int.tryParse(initial.split('-').length > 1 ? initial.split('-')[1] : '') ?? DateTime.now().month;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                  onPressed: () => setDlg(() => y--),
                  icon: const Icon(Icons.chevron_left_rounded)),
              Text('$y', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900)),
              IconButton(
                  onPressed: () => setDlg(() => y++),
                  icon: const Icon(Icons.chevron_right_rounded)),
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
                        border: Border.all(
                            color: i == m ? _accent : const Color(0xFFE2E8F0)),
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
    return result;
  }

  Future<void> _generate() async {
    final clientId = _selectedClientId;
    if (clientId == null || clientId.isEmpty) {
      farmerToast(
          context,
          trLang(widget.lang, 'Pick a client.', 'ग्राहक चुनें।', 'ग्राहक निवडा.'),
          Colors.red.shade700);
      return;
    }
    setState(() => _busyId = 'generate');
    try {
      final adjustCtrl = _adjustCtrl.text.trim();
      final period = ApiService.milkBillPeriod(_month);
      final payload = <String, dynamic>{
        'clientId': clientId,
        'month': _month,
        'periodStart': period.$1,
        'periodEnd': period.$2,
        'adjustmentsPaisa': ((num.tryParse(adjustCtrl.isEmpty ? '0' : adjustCtrl) ?? 0) * 100).round(),
      };
      if (_notesCtrl.text.trim().isNotEmpty) payload['notes'] = _notesCtrl.text.trim();
      await ApiService.generateMilkBill(payload);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Bill generated.', 'बिल बना।', 'बिल तयार.'),
          const Color(0xFF047857),
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  final _adjustCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _adjustCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clientId = _selectedClientId;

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ---- Generate Monthly Bill (website parity) ----
                  farmerCard(
                    borderColor: _accent.withValues(alpha: 0.25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          trLang(widget.lang, 'Generate Monthly Bill', 'मासिक बिल बनाएं', 'मासिक बिल बनवा'),
                          style: GoogleFonts.inter(
                              fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                        ),
                        const SizedBox(height: 10),
                        if (_clients.isNotEmpty)
                          DropdownButtonFormField<String>(
                            initialValue: clientId,
                            isExpanded: true,
                            decoration: farmerInputDeco(trLang(widget.lang, 'Client *', 'ग्राहक *', 'ग्राहक *')),
                            items: [
                              for (final c in _clients)
                                DropdownMenuItem(
                                  value: strOf(c, ['id', 'clientId']),
                                  child: Text(strOf(c, ['name'], '—'),
                                      style: GoogleFonts.inter(fontSize: 12)),
                                ),
                            ],
                            onChanged: (v) => setState(() => _selectedClientId = v),
                          )
                        else
                          TextField(
                            onChanged: (_) => setState(() {}),
                            decoration: farmerInputDeco(trLang(widget.lang, 'Client *', 'ग्राहक *', 'ग्राहक *')),
                          ),
                        const SizedBox(height: 10),
                        Builder(
                          builder: (inner) => InkWell(
                            onTap: () async {
                              final picked = await _pickMonth(inner, _month);
                              if (picked != null) setState(() => _month = picked);
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: InputDecorator(
                              decoration: farmerInputDeco(
                                  trLang(widget.lang, 'Month *', 'माह *', 'महिना *'),
                                  icon: Icons.calendar_month_rounded),
                              child: Text(
                                (() {
                                  final p = _month.split('-');
                                  return p.length == 2
                                      ? '${_monthNames[(int.tryParse(p[1]) ?? 1) - 1]} ${p[0]}'
                                      : _month;
                                })(),
                                style: GoogleFonts.inter(fontSize: 12.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _adjustCtrl,
                          onChanged: (_) => setState(() {}),
                          keyboardType: TextInputType.number,
                          decoration: farmerInputDeco(
                              trLang(widget.lang, 'Adjustment ₹ (+/-)', 'समायोजन ₹ (+/-)', 'समायोजन ₹ (+/-)'),
                              icon: Icons.currency_rupee_rounded),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _notesCtrl,
                          maxLines: 2,
                          decoration: farmerInputDeco(trLang(widget.lang, 'Note', 'नोट', 'टीप')),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: _busyId == 'generate' || clientId == null ? null : _generate,
                            icon: _busyId == 'generate'
                                ? const SizedBox(
                                    width: 16, height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.receipt_long_rounded, size: 17),
                            label: Text(
                              trLang(widget.lang, 'Generate Bill', 'बिल बनाएं', 'बिल बनवा'),
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // ---- Monthly Bills (N) — website table ----
                  Text(
                    trLang(widget.lang, 'Monthly Bills (${_bills.length})', 'मासिक बिल (${_bills.length})', 'मासिक बिले (${_bills.length})'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                  ),
                  const SizedBox(height: 8),
                  if (_bills.isEmpty)
                    farmerEmptyState(
                      Icons.receipt_long_outlined,
                      trLang(widget.lang, 'No bills yet', 'अभी कोई बिल नहीं', 'अजून कोणतेही बिल नाही'),
                      trLang(widget.lang, 'Generate a monthly bill above.',
                          'ऊपर मासिक बिल बनाएं।', 'वरील मासिक बिल बनवा.'),
                      _accent,
                    )
                  else
                    farmerCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _tableHeader(),
                          const Divider(height: 1, color: Color(0xFFF1F5F9)),
                          for (final b in _bills) _buildBillRow(b),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
    if (widget.embedded) return body;
    // Website parity: the standalone route IS the desk, titled "Monthly
    // Billing and Pay", opening on the Bills tab.
    return MilkPunchSheetPage(
      lang: widget.lang,
      titleEn: 'Monthly Billing and Pay',
      titleHi: 'मासिक बिलिंग व भुगतान',
      titleMr: 'मासिक बिलिंग व देयक',
      initialTab: 2,
    );
  }

  Widget _tableHeader() {
    Widget h(String label, [int flex = 1]) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Text(label.toUpperCase(),
                style: GoogleFonts.inter(
                    fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
          ),
        );
    return Container(
      color: const Color(0xFFF8FAFC),
      child: Row(
        children: [
          h(trLang(widget.lang, 'Bill', 'बिल', 'बिल'), 2),
          h(trLang(widget.lang, 'Client', 'ग्राहक', 'ग्राहक'), 2),
          h(trLang(widget.lang, 'Month', 'माह', 'महिना')),
          h(trLang(widget.lang, 'Amount', 'राशि', 'रक्कम')),
          h(trLang(widget.lang, 'Paid', 'भुगतान', 'देयक')),
          h(trLang(widget.lang, 'Status', 'स्थिति', 'स्थिती')),
          h(trLang(widget.lang, 'Actions', 'कार्य', 'कृती')),
        ],
      ),
    );
  }

  Widget _buildBillRow(Map<String, dynamic> b) {
    final id = strOf(b, ['id', 'billId']);
    final billNo = strOf(b, ['billNumber']).isNotEmpty ? strOf(b, ['billNumber']) : id;
    final client = strOf(b, ['clientName', 'client'], '—');
    final periodStart = strOf(b, ['periodStart']);
    final month = periodStart.length >= 7
        ? periodStart.substring(0, 7)
        : strOf(b, ['month', 'period'], '—');
    final amount = (numOf(b, ['grossTotalPaisa']) ?? 0) / 100;
    final paid = (numOf(b, ['paymentsAppliedPaisa']) ?? 0) / 100;
    final status = strOf(b, ['status'], '').toLowerCase();
    final statusColor = status == 'cancelled'
        ? Colors.red.shade600
        : status == 'sent' || status == 'shared'
            ? const Color(0xFF0369A1)
            : status == 'paid'
                ? const Color(0xFF047857)
                : const Color(0xFFB45309);

    Widget cell(Widget child, [int flex = 1]) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: child,
          ),
        );

    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Row(
        children: [
          cell(Text(billNo,
              style: GoogleFonts.robotoMono(fontSize: 8.5, color: const Color(0xFF64748B)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis), 2),
          cell(Text(client,
              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis), 2),
          cell(Text(month,
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)))),
          cell(Text('₹${amount.round()}',
              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w800, color: const Color(0xFF047857)))),
          cell(Text('₹${paid.round()}',
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF0369A1)))),
          cell(farmerStatusChip(status.isEmpty ? '—' : status, statusColor)),
          cell(Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: _busyId == id
                    ? null
                    : () => _act(id, 'share-link', trLang(widget.lang, 'Share link created.', 'साझा लिंक बना।', 'शेअर लिंक तयार.')),
                child: const Icon(Icons.link_rounded, size: 15, color: Color(0xFF1D4ED8)),
              ),
              if (status != 'cancelled')
                GestureDetector(
                  onTap: _busyId == id
                      ? null
                      : () => _act(id, 'cancel', trLang(widget.lang, 'Bill cancelled.', 'बिल रद्द।', 'बिल रद्द.')),
                  child: Icon(Icons.close_rounded, size: 15, color: Colors.red.shade400),
                ),
            ],
          )),
        ],
      ),
    );
  }
}
