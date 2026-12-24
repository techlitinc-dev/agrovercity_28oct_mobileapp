// ==========================================================================
// SHARED MILK-SELLER BILL UI — Bill card (tappable), Bill Detail sheet,
// Record payment dialog, Share dialog & client-side PDF download.
// Used by Monthly Billing and Pay, Bills & Payments and Customer Passbook so
// all three share identical aligned shapes, real `GET /v1/milk-seller/bills/{id}`
// detail, and working actions on `/v1/milk-seller/bills/{id}/payments` & `/send`.
// Bill URL / share naming: contains customer full name and today's date
// (wa.me link text/query + PDF filename); real token URLs (when available)
// get `?customer=<full name>&date=<today>` appended (verified safe).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../../utils/bill_share_url.dart';
import '../../utils/file_download.dart';
import '../../utils/passbook_pdf.dart';
import '../farmer/farmer_page_common.dart';
import 'milk_custom_bills.dart';

const Color kMilkAccent = Color(0xFFC68A00);

num milkBillTotalRupees(Map<String, dynamic> b) {
  final s = b['summary'];
  if (s is Map) {
    final v = numOf(Map<String, dynamic>.from(s), ['totalRupees']);
    if (v != null) return v;
  }
  return numOf(b, ['totalRupees']) ?? 0;
}

String milkBillMoney(num v) =>
    v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

String milkBillQty(num v) =>
    v % 1 == 0 ? v.toStringAsFixed(0) : v.toString();

/// Exact due formatting — NEVER round up (100.50 stays "100.5"): the server
/// 409s "payment exceeds outstanding due" on any amount above the exact due.
String milkBillFormatDue(num d) {
  if (d == d.roundToDouble()) return d.round().toString();
  var s = d.toStringAsFixed(2);
  if (s.endsWith('0')) s = s.substring(0, s.length - 1);
  return s;
}

const List<String> _kMonthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

String milkBillMonthLabel(String ym) {
  final p = ym.split('-');
  if (p.length == 2) {
    final m = int.tryParse(p[1]) ?? 1;
    if (m >= 1 && m <= 12) return '${_kMonthNames[m - 1]} ${p[0]}';
  }
  return ym;
}

String milkBillFullDate(String raw) {
  if (raw.length >= 10) {
    final d = raw.substring(0, 10);
    final p = d.split('-');
    if (p.length == 3) {
      final m = int.tryParse(p[1]) ?? 0;
      final day = int.tryParse(p[2]) ?? 0;
      if (m >= 1 && m <= 12 && day >= 1) return '$day ${_kMonthNames[m - 1]} ${p[0]}';
    }
  }
  return raw.isEmpty ? '—' : raw;
}

String milkBillClientName(Map<String, dynamic> b, List<Map<String, dynamic>> clients) {
  final direct = strOf(b, ['clientName']);
  if (direct.isNotEmpty) return direct;
  final cid = strOf(b, ['clientId']);
  for (final c in clients) {
    if (strOf(c, ['id']) == cid && strOf(c, ['name']).isNotEmpty) {
      return strOf(c, ['name']);
    }
  }
  final alt = strOf(b, ['client', 'name']);
  return alt.isEmpty ? '—' : alt;
}

Color milkBillStatusColor(String status) {
  switch (status.toLowerCase()) {
    case 'paid':
      return const Color(0xFF047857);
    case 'sent':
      return const Color(0xFF0369A1);
    case 'partial':
      return const Color(0xFFB45309);
    case 'custom':
      // Device-local custom bill (gapmodule0 #58).
      return const Color(0xFF6D28D9);
    default:
      return const Color(0xFF64748B);
  }
}

class MilkSellerBillCard extends StatelessWidget {
  final Map<String, dynamic> bill;
  final List<Map<String, dynamic>> clients;
  final String lang;
  final String? busyId;
  final bool highlight;
  final VoidCallback onOpen;
  final VoidCallback onRecordPayment;
  final VoidCallback onSendBill;

  const MilkSellerBillCard({
    super.key,
    required this.bill,
    this.clients = const [],
    this.lang = 'en',
    this.busyId,
    this.highlight = false,
    required this.onOpen,
    required this.onRecordPayment,
    required this.onSendBill,
  });

  @override
  Widget build(BuildContext context) {
    final id = strOf(bill, ['id']);
    final billNo = strOf(bill, ['billNumber']);
    final month = strOf(bill, ['month'], '—');
    final client = milkBillClientName(bill, clients);
    final status = strOf(bill, ['status'], 'draft').toLowerCase();
    final total = milkBillTotalRupees(bill);
    final paid = numOf(bill, ['paidAmountRupees']) ?? 0;
    final balance = total - paid;
    final actionable = const {'draft', 'sent', 'partial', 'custom'}.contains(status);
    final busy = busyId == id;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        elevation: 0,
        color: Colors.white,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: highlight ? kMilkAccent : kMilkAccent.withValues(alpha: 0.3),
            width: highlight ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            client,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF1E293B)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        farmerStatusChip(
                          status == 'custom'
                              ? trLang(lang, 'CUSTOM', 'कस्टम', 'कस्टम')
                              : status,
                          milkBillStatusColor(status),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF94A3B8)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      billNo.isNotEmpty ? billNo : id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF475569)),
                    ),
                    if (billNo.isNotEmpty && billNo != id)
                      Text(id, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
                    Text(
                      status == 'custom' && strOf(bill, ['periodStart']).isNotEmpty
                          ? '${strOf(bill, ['periodStart'])} → ${strOf(bill, ['periodEnd'])} · ${trLang(lang, 'on device', 'डिवाइस पर', 'डिवाइसवर')}'
                          : month,
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _miniMetric('Amount', '₹${milkBillMoney(total)}', const Color(0xFF1E293B))),
                        const SizedBox(width: 8),
                        Expanded(child: _miniMetric('Paid', '₹${milkBillMoney(paid)}', const Color(0xFF047857))),
                        const SizedBox(width: 8),
                        Expanded(child: _miniMetric('Balance', '₹${milkBillMoney(balance)}', const Color(0xFFB45309))),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: actionable
                  ? Row(
                      children: [
                        Expanded(
                          child: Tooltip(
                            message: 'Record payment',
                            child: OutlinedButton.icon(
                              style: _btnStyle(const Color(0xFF047857)),
                              onPressed: busy ? null : onRecordPayment,
                              icon: const Icon(Icons.currency_rupee_rounded, size: 14),
                              label: const Text('Record payment', maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Tooltip(
                            message: 'Send bill',
                            child: OutlinedButton.icon(
                              style: _btnStyle(const Color(0xFF0284C7)),
                              onPressed: busy ? null : onSendBill,
                              icon: const Icon(Icons.send_rounded, size: 14),
                              label: const Text('Send bill', maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ),
                      ],
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: _btnStyle(kMilkAccent),
                        onPressed: onOpen,
                        icon: const Icon(Icons.visibility_outlined, size: 15),
                        label: const Text('View bill details', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  ButtonStyle _btnStyle(Color color) => OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.4)),
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );

  Widget _miniMetric(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B))),
          const SizedBox(height: 2),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared Record payment dialog — POST /v1/milk-seller/bills/{id}/payments
// `{amount, method, note}` (rupees, BillPaymentIn `amount` required > 0).
// Returns true on success (and shows toast itself once).
// ---------------------------------------------------------------------------
Future<bool> showMilkSellerRecordPaymentDialog(
  BuildContext context, {
  required Map<String, dynamic> bill,
  String lang = 'en',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => _MilkRecordPaymentDialog(bill: bill, lang: lang),
  );
  return ok == true;
}

class _MilkRecordPaymentDialog extends StatefulWidget {
  final Map<String, dynamic> bill;
  final String lang;

  const _MilkRecordPaymentDialog({required this.bill, required this.lang});

  @override
  State<_MilkRecordPaymentDialog> createState() => _MilkRecordPaymentDialogState();
}

class _MilkRecordPaymentDialogState extends State<_MilkRecordPaymentDialog> {
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  String _method = 'cash';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final due = milkBillTotalRupees(widget.bill) - (numOf(widget.bill, ['paidAmountRupees']) ?? 0);
    // Exact due — NEVER round up: a due of 100.50 prefilled as 101 is rejected
    // by the server ("payment exceeds outstanding due").
    _amountCtrl = TextEditingController(text: due > 0 ? milkBillFormatDue(due) : '0');
    _noteCtrl = TextEditingController();
  }

  num get _due =>
      milkBillTotalRupees(widget.bill) - (numOf(widget.bill, ['paidAmountRupees']) ?? 0);

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amt = num.tryParse(_amountCtrl.text.trim());
    if (amt == null || amt <= 0) {
      setState(() => _error = trLang(widget.lang, 'Enter an amount more than 0.',
          '0 से अधिक राशि दर्ज करें।', '0 पेक्षा जास्त रक्कम टाका.'));
      return;
    }
    if (amt > _due + 0.001) {
      setState(() => _error = trLang(
            widget.lang,
            'Amount exceeds the outstanding due of ₹${milkBillFormatDue(_due)}.',
            'राशि बकाया देय ₹${milkBillFormatDue(_due)} से अधिक है।',
            'रक्कम थकबाकी देय ₹${milkBillFormatDue(_due)} पेक्षा जास्त आहे.',
          ));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final id = strOf(widget.bill, ['id']);
    if (MilkCustomBills.isCustomBillId(id)) {
      // Device-local custom bill (gapmodule0 #58) — ledger on this device.
      final updated = await MilkCustomBills.recordPayment(id,
          amount: amt, method: _method, note: _noteCtrl.text.trim());
      if (!mounted) return;
      if (updated == null) {
        setState(() {
          _busy = false;
          _error = 'Custom bill not found on this device.';
        });
        return;
      }
      farmerToast(context, 'Payment recorded against $id.', const Color(0xFF047857));
      Navigator.of(context).pop(true);
      return;
    }
    try {
      await ApiService.recordMilkSellerBillPayment(id, {
        'amount': amt,
        'method': _method,
        'note': _noteCtrl.text.trim(),
      });
      if (!mounted) return;
      farmerToast(context, 'Payment recorded against $id.', const Color(0xFF047857));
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
          _error = 'Payment could not be recorded — please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = strOf(widget.bill, ['id']);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('Record Payment — $id',
          style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _amountCtrl,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: farmerInputDeco(trLang(widget.lang, 'Amount ₹ *', 'राशि ₹ *', 'रक्कम ₹ *'),
                  icon: Icons.currency_rupee_rounded),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _method,
              isExpanded: true,
              decoration: farmerInputDeco(trLang(widget.lang, 'Method', 'भुगतान प्रकार', 'पद्धत')),
              items: [
                DropdownMenuItem(value: 'cash', child: Text('Cash', style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(value: 'upi', child: Text('UPI', style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(value: 'bank_transfer', child: Text('Bank Transfer', style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(value: 'other', child: Text('Other', style: GoogleFonts.inter(fontSize: 12))),
              ],
              onChanged: _busy ? null : (v) => setState(() => _method = v ?? 'cash'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              decoration: farmerInputDeco(trLang(widget.lang, 'Note', 'नोट', 'टीप')),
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
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: kMilkAccent, foregroundColor: Colors.white),
          onPressed: _busy ? null : _submit,
          child: Text(_busy
              ? trLang(widget.lang, 'Saving…', 'सहेज रहे हैं…', 'जतवत आहोत…')
              : trLang(widget.lang, 'Record payment', 'भुगतान दर्ज करें', 'पेमेंट नोंद करा')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Shared Bill Detail bottom sheet — live GET /bills/{id} with fallback map.
// ---------------------------------------------------------------------------
Future<void> showMilkSellerBillDetail(
  BuildContext context, {
  required Map<String, dynamic> bill,
  List<Map<String, dynamic>> clients = const [],
  String lang = 'en',
  VoidCallback? onChanged,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MilkBillDetailSheet(
      initialBill: bill,
      initialClients: clients,
      lang: lang,
      onChanged: onChanged,
    ),
  );
}

class _MilkBillDetailSheet extends StatefulWidget {
  final Map<String, dynamic> initialBill;
  final List<Map<String, dynamic>> initialClients;
  final String lang;
  final VoidCallback? onChanged;

  const _MilkBillDetailSheet({
    required this.initialBill,
    required this.initialClients,
    required this.lang,
    this.onChanged,
  });

  @override
  State<_MilkBillDetailSheet> createState() => _MilkBillDetailSheetState();
}

class _MilkBillDetailSheetState extends State<_MilkBillDetailSheet> {
  late Map<String, dynamic> _bill;
  late List<Map<String, dynamic>> _clients;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _bill = Map<String, dynamic>.from(widget.initialBill);
    _clients = List<Map<String, dynamic>>.from(widget.initialClients);
    _load();
  }

  Future<void> _load() async {
    final id = strOf(_bill, ['id']);
    Map<String, dynamic> fetched = const {};
    try {
      if (id.isNotEmpty) fetched = await ApiService.getMilkSellerBill(id);
    } catch (_) {}
    final clients = await ApiService.getMilkSellerClients(status: 'all');
    if (!mounted) return;
    setState(() {
      if (fetched.isNotEmpty && (fetched.containsKey('id') || fetched.containsKey('summary'))) {
          _bill = fetched;
        }
      if (clients.isNotEmpty) _clients = clients;
      _loading = false;
    });
  }

  String get _clientPhone {
    final direct = strOf(_bill, ['clientPhone']);
    if (direct.isNotEmpty) return direct;
    final cid = strOf(_bill, ['clientId']);
    for (final c in _clients) {
      if (strOf(c, ['id']) == cid) return strOf(c, ['phone']);
    }
    return '';
  }

  Future<void> _send() async {
    if (_busy) return;
    final id = strOf(_bill, ['id']);
    // Device-local custom bill — nothing to mark sent server-side; go
    // straight to WhatsApp (gapmodule0 #58).
    final custom = MilkCustomBills.isCustomBillId(id);
    setState(() => _busy = true);
    try {
      if (!custom) await ApiService.sendMilkSellerBill(id);
      if (!mounted) return;
      // WhatsApp-first delivery: mark sent server-side, then hand the bill to
      // WhatsApp on the customer's saved number with a prefilled message.
      final phone = _clientPhone;
      if (phone.isNotEmpty) {
        final today = DateTime.now();
        final todayIso =
            '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
        final total = milkBillTotalRupees(_bill);
        final paid = numOf(_bill, ['paidAmountRupees']) ?? 0;
        final msg = buildMilkBillShareMessage(
          customerFullName: milkBillClientName(_bill, _clients),
          todayIso: todayIso,
          billRef: strOf(_bill, ['billNumber'], strOf(_bill, ['id'])),
          monthText: milkBillMonthLabel(strOf(_bill, ['month'])),
          periodText: '${strOf(_bill, ['periodStart'], '—')} to ${strOf(_bill, ['periodEnd'], '—')}',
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
        farmerToast(
          context,
          trLang(widget.lang, 'Bill marked sent — add the customer WhatsApp number to share it.',
              'बिल भेजा गया — साझा करने के लिए ग्राहक का WhatsApp नंबर जोड़ें।', 'बिल पाठवले — शेअर करण्यासाठी ग्राहकाचा WhatsApp नंबर जोडा.'),
          const Color(0xFF0369A1),
        );
      }
      await _load();
      widget.onChanged?.call();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recordPayment() async {
    final ok = await showMilkSellerRecordPaymentDialog(context, bill: _bill, lang: widget.lang);
    if (ok && mounted) {
      await _load();
      widget.onChanged?.call();
    }
  }

  Future<void> _downloadPdf() async {
    final clientName = milkBillClientName(_bill, _clients);
    final billRef = strOf(_bill, ['billNumber'], strOf(_bill, ['id'], 'bill'));
    final total = milkBillTotalRupees(_bill);
    final paid = numOf(_bill, ['paidAmountRupees']) ?? 0;
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final slug = clientName
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final safeName = slug.isEmpty ? 'customer' : slug;
    final fileName = 'milk_bill_${safeName}_$todayIso.pdf';

    final summary = _bill['summary'] is Map
        ? Map<String, dynamic>.from(_bill['summary'] as Map)
        : <String, dynamic>{};
    final lineItems = <Map<String, dynamic>>[
      if (_bill['lineItems'] is List)
        ...(_bill['lineItems'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final sections = <PdfTableSection>[];
    if (lineItems.isNotEmpty) {
      sections.add(PdfTableSection(
        title: 'Line items (${lineItems.length})',
        headers: const ['Date', 'Qty (L)', 'Rate', 'Amount'],
        widths: const [151, 110, 130, 140],
        rightAlign: const [false, true, true, true],
        rows: [
          for (final it in lineItems)
            [
              strOf(it, ['date', 'deliveryDate'], '—'),
              milkBillQty(numOf(it, ['quantityLiters']) ?? 0),
              'Rs. ${milkBillMoney(numOf(it, ['ratePerLiter']) ?? 0)}',
              'Rs. ${milkBillMoney(numOf(it, ['amountRupees']) ?? 0)}',
            ],
        ],
      ));
    }
    sections.add(PdfTableSection(
      title: 'Bill summary',
      headers: const ['Item', 'Amount'],
      widths: const [391, 140],
      rightAlign: const [false, true],
      rows: [
        ['Subtotal', 'Rs. ${milkBillMoney(numOf(summary, ['subtotalRupees']) ?? total)}'],
        ['Previous balance', 'Rs. ${milkBillMoney(numOf(summary, ['previousBalanceRupees']) ?? 0)}'],
        [
          'Adjustments',
          'Rs. ${milkBillMoney(numOf(summary, ['adjustmentsRupees']) ?? numOf(_bill, ['adjustmentsRupees']) ?? 0)}'
        ],
        ['Total amount', 'Rs. ${milkBillMoney(total)}'],
        ['Paid', 'Rs. ${milkBillMoney(paid)}'],
      ],
      footerRow: ['Balance', 'Rs. ${milkBillMoney(total - paid)}'],
    ));

    final bytes = PassbookPdf.buildDocument(
      title: 'Milk Bill — $billRef',
      headerLines: [
        'Customer: $clientName',
        if (_clientPhone.isNotEmpty) 'Phone: $_clientPhone',
        'Month: ${strOf(_bill, ['month'], '—')}',
        'Period: ${strOf(_bill, ['periodStart'], '—')} to ${strOf(_bill, ['periodEnd'], '—')}',
        'Bill date: ${milkBillFullDate(strOf(_bill, ['generatedAt']))} | Share date: $todayIso',
        'Status: ${strOf(_bill, ['status'], 'draft')}',
      ],
      sections: sections,
      generatedAt: now,
    );

    final saved = await saveBytesToDownloads(fileName, bytes, mimeType: 'application/pdf');
    if (!mounted) return;
    farmerToast(
      context,
      saved != null
          ? trLang(widget.lang, 'PDF downloaded: $fileName', 'PDF डाउनलोड हुआ: $fileName', 'PDF डाउनलोड झाले: $fileName')
          : trLang(widget.lang, 'PDF download cancelled — no file saved.', 'PDF डाउनलोड रद्द — कोई फ़ाइल सहेजी नहीं गई।', 'PDF डाउनलोड रद्द — कोणतीही फाइल जतन झाली नाही.'),
      saved != null ? const Color(0xFF047857) : const Color(0xFFB45309),
    );
  }

  Future<void> _openShare() async {
    final clientName = milkBillClientName(_bill, _clients);
    final today = DateTime.now();
    final todayIso =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final total = milkBillTotalRupees(_bill);
    final paid = numOf(_bill, ['paidAmountRupees']) ?? 0;
    final msg = buildMilkBillShareMessage(
      customerFullName: clientName,
      todayIso: todayIso,
      billRef: strOf(_bill, ['billNumber'], strOf(_bill, ['id'])),
      monthText: milkBillMonthLabel(strOf(_bill, ['month'])),
      periodText: '${strOf(_bill, ['periodStart'], '—')} to ${strOf(_bill, ['periodEnd'], '—')}',
      total: total,
      paid: paid,
      balance: total - paid,
    );
    await showDialog(
      context: context,
      builder: (_) => _MilkBillShareDialog(
        initialPhone: _clientPhone,
        message: msg,
        customerFullName: clientName,
        todayIso: todayIso,
        onDownloadPdf: _downloadPdf,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final id = strOf(_bill, ['id']);
    final billRef = strOf(_bill, ['billNumber'], id);
    final status = strOf(_bill, ['status'], 'draft').toLowerCase();
    final total = milkBillTotalRupees(_bill);
    final paid = numOf(_bill, ['paidAmountRupees']) ?? 0;
    final summary = _bill['summary'] is Map
        ? Map<String, dynamic>.from(_bill['summary'] as Map)
        : <String, dynamic>{};
    final lineItems = <Map<String, dynamic>>[
      if (_bill['lineItems'] is List)
        ...(_bill['lineItems'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final payments = <Map<String, dynamic>>[
      if (_bill['payments'] is List)
        ...(_bill['payments'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final actionable = const {'draft', 'sent', 'partial', 'custom'}.contains(status);

    Widget kv(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 124, child: Text(label, style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)))),
              Expanded(
                child: Text(value,
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
              ),
            ],
          ),
        );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
        decoration: const BoxDecoration(
          color: Color(0xFFF8FAFC),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Bill $billRef',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                  ),
                  farmerStatusChip(status, milkBillStatusColor(status)),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator(color: kMilkAccent)),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: kMilkAccent.withValues(alpha: 0.3)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                kv('Customer full name', milkBillClientName(_bill, _clients)),
                                kv('Client', milkBillClientName(_bill, _clients)),
                                if (_clientPhone.isNotEmpty) kv('Phone', _clientPhone),
                                kv('Bill ID', id),
                                kv('Month', strOf(_bill, ['month'], '—')),
                                kv('Period', '${strOf(_bill, ['periodStart'], '—')} to ${strOf(_bill, ['periodEnd'], '—')}'),
                                kv('Bill date', milkBillFullDate(strOf(_bill, ['generatedAt']))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                kv('Subtotal', '₹${milkBillMoney(numOf(summary, ['subtotalRupees']) ?? 0)}'),
                                kv('Previous balance', '₹${milkBillMoney(numOf(summary, ['previousBalanceRupees']) ?? 0)}'),
                                kv(
                                    'Adjustments',
                                    '₹${milkBillMoney(numOf(summary, ['adjustmentsRupees']) ?? numOf(_bill, ['adjustmentsRupees']) ?? 0)}'),
                                kv('Total litres', '${milkBillQty(numOf(summary, ['totalLiters']) ?? 0)} L'),
                                kv('Billed days', '${summary['billedDays'] ?? 0}'),
                                kv('Total amount', '₹${milkBillMoney(total)}'),
                                kv('Paid', '₹${milkBillMoney(paid)}'),
                                kv('Balance', '₹${milkBillMoney(total - paid)}'),
                                if (strOf(_bill, ['note']).isNotEmpty) kv('Note', strOf(_bill, ['note'])),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text('Line items (${lineItems.length})',
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155))),
                          const SizedBox(height: 4),
                          if (lineItems.isEmpty)
                            Text('No line items on this bill.',
                                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)))
                          else
                            for (var i = 0; i < lineItems.length; i++)
                              Container(
                                key: ValueKey('billLineItem_$i'),
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Text(strOf(lineItems[i], ['date', 'deliveryDate'], '—'),
                                          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600)),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text('${milkBillQty(numOf(lineItems[i], ['quantityLiters']) ?? 0)} L',
                                          style: GoogleFonts.inter(fontSize: 11)),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text('₹${milkBillMoney(numOf(lineItems[i], ['ratePerLiter']) ?? 0)}',
                                          style: GoogleFonts.inter(fontSize: 11)),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text('₹${milkBillMoney(numOf(lineItems[i], ['amountRupees']) ?? 0)}',
                                          textAlign: TextAlign.right,
                                          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF047857))),
                                    ),
                                  ],
                                ),
                              ),
                          if (payments.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text('Payments (${payments.length})',
                                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155))),
                            const SizedBox(height: 4),
                            for (final p in payments)
                              Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '₹${milkBillMoney(numOf(p, ['amount', 'amountRupees']) ?? 0)} · ${strOf(p, ['method'], 'cash')} · ${strOf(p, ['paidAt', 'paymentDate', 'createdAt']).length >= 10 ? strOf(p, ['paidAt', 'paymentDate', 'createdAt']).substring(0, 10) : strOf(p, ['paidAt'], '—')}${strOf(p, ['note']).isNotEmpty ? ' · ${strOf(p, ['note'])}' : ''}',
                                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF047857)),
                                ),
                              ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              if (actionable)
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: kMilkAccent,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(0, 42),
                                    ),
                                    onPressed: _busy ? null : _recordPayment,
                                    icon: const Icon(Icons.currency_rupee_rounded, size: 15),
                                    label: Text(trLang(lang, 'Record payment', 'भुगतान दर्ज करें', 'पेमेंट नोंद करा'),
                                        maxLines: 1, overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                  ),
                                ),
                              if (actionable) const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF0284C7),
                                    side: const BorderSide(color: Color(0xFF7DD3FC)),
                                    minimumSize: const Size(0, 42),
                                  ),
                                  onPressed: _busy ? null : _send,
                                  icon: const Icon(Icons.send_rounded, size: 15),
                                  label: Text(trLang(lang, 'Send bill', 'बिल भेजें', 'बिल पाठवा'),
                                      maxLines: 1, overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFB91C1C),
                                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                                    minimumSize: const Size(0, 42),
                                  ),
                                  onPressed: _downloadPdf,
                                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                                  label: Text(trLang(lang, 'Download PDF', 'PDF डाउनलोड', 'PDF डाउनलोड'),
                                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF16A34A),
                                    side: const BorderSide(color: Color(0xFF86EFAC)),
                                    minimumSize: const Size(0, 42),
                                  ),
                                  onPressed: _openShare,
                                  icon: const Icon(Icons.ios_share_rounded, size: 16),
                                  label: Text(trLang(lang, 'Share link', 'लिंक शेयर करें', 'लिंक शेअर करा'),
                                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MilkBillShareDialog extends StatefulWidget {
  final String initialPhone;
  final String message;
  final String customerFullName;
  final String todayIso;
  final Future<void> Function() onDownloadPdf;

  const _MilkBillShareDialog({
    required this.initialPhone,
    required this.message,
    required this.customerFullName,
    required this.todayIso,
    required this.onDownloadPdf,
  });

  @override
  State<_MilkBillShareDialog> createState() => _MilkBillShareDialogState();
}

class _MilkBillShareDialogState extends State<_MilkBillShareDialog> {
  late final TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.initialPhone);
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    super.dispose();
  }

  String get _waUrl => buildMilkBillWhatsAppUrl(phone: _phoneCtrl.text.trim(), message: widget.message);

  @override
  Widget build(BuildContext context) {
    final waUrl = _waUrl;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text('Share bill — ${widget.customerFullName}',
          maxLines: 2,
          style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Public web token link for monthly bills (mbill_) is pending backend endpoint (gap #52). Below is a working WhatsApp bill link containing customer name & date (${widget.todayIso}), plus PDF download.',
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569), height: 1.35),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
              decoration: farmerInputDeco('Customer WhatsApp number', icon: Icons.phone_outlined),
            ),
            const SizedBox(height: 10),
            Text('Bill link URL (contains customer full name & date)',
                style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xFF334155))),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: SelectableText(waUrl,
                  maxLines: 4,
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF0369A1))),
            ),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.start,
      actionsOverflowAlignment: OverflowBarAlignment.start,
      actions: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
              onPressed: () async {
                try {
                  final ok = await launchUrl(Uri.parse(waUrl), mode: LaunchMode.externalApplication);
                  if (context.mounted) {
                    farmerToast(
                        context,
                        ok ? 'Opening WhatsApp…' : 'Could not open WhatsApp on this device.',
                        ok ? const Color(0xFF059669) : Colors.red.shade700);
                  }
                } catch (_) {
                  if (context.mounted) {
                    farmerToast(context, 'Could not open WhatsApp on this device.', Colors.red.shade700);
                  }
                }
              },
              icon: const Icon(Icons.chat_rounded, size: 15),
              label: const Text('WhatsApp', style: TextStyle(fontSize: 11.5)),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: waUrl));
                if (context.mounted) farmerToast(context, 'Bill link copied.', const Color(0xFF047857));
              },
              icon: const Icon(Icons.link_rounded, size: 15),
              label: const Text('Copy link', style: TextStyle(fontSize: 11.5)),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: widget.message));
                if (context.mounted) farmerToast(context, 'Bill details copied.', const Color(0xFF047857));
              },
              icon: const Icon(Icons.copy_rounded, size: 15),
              label: const Text('Copy details', style: TextStyle(fontSize: 11.5)),
            ),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onDownloadPdf();
              },
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
              label: const Text('PDF', style: TextStyle(fontSize: 11.5)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ],
    );
  }
}
