// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Punch Sheet / Milk Seller Desk
// Web parity: /milkSeller/punch (MilkSellerDesk) — four tabs:
//   · Clients   — "Delivery Clients (N)" + Add client (embedded clients body)
//   · Deliveries— "Delivery Entries" with from/to date pickers (mm/dd/yyyy),
//     per-entry rows (litres + status + correction) and "Bulk Mark Day"
//   · Bills     — "Monthly Bills" + Generate Bill (embedded billing body)
//   · Analytics — Month liters / billed / collected / outstanding / top
//     clients / 6-month trend (embedded analytics body)
// API: clients (MV4), deliveries?from&to (MV7), bulk POST /deliveries/bulk
// (MV8), PATCH correction (MV9), analytics (MV2).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'milk_analytics_page.dart';
import 'milk_clients_page.dart';
import 'monthly_billing_page.dart';

class MilkPunchSheetPage extends StatefulWidget {
  final String lang;

  /// Page title — the website renders this same desk at four routes with
  /// different titles (Punch Sheet / Customer Passbook / Monthly Billing and
  /// Pay / Delivery Analytics).
  final String titleEn;
  final String titleHi;
  final String titleMr;

  /// Which tab opens first (0 Clients · 1 Deliveries · 2 Bills · 3 Analytics).
  final int initialTab;
  const MilkPunchSheetPage({
    super.key,
    this.lang = 'en',
    this.titleEn = 'Punch Sheet',
    this.titleHi = 'पंच शीट',
    this.titleMr = 'पंच शीट',
    this.initialTab = 1,
  });

  @override
  State<MilkPunchSheetPage> createState() => _MilkPunchSheetPageState();
}

class _MilkPunchSheetPageState extends State<MilkPunchSheetPage> {
  static const Color _accent = Color(0xFFC68A00);

  late int _tab;
  List<Map<String, dynamic>> _clients = [];

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _loadClients();
  }

  Future<void> _loadClients() async {
    final clients = await ApiService.getMilkClients();
    if (mounted) setState(() => _clients = clients);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      '${trLang(widget.lang, 'Clients', 'ग्राहक', 'ग्राहक')} (${_clients.length})',
      trLang(widget.lang, 'Deliveries', 'डिलीवरी', 'डिलिव्हरी'),
      trLang(widget.lang, 'Bills', 'बिल', 'बिल'),
      trLang(widget.lang, 'Analytics', 'एनालिटिक्स', 'ॲनालिटिक्स'),
    ];
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          farmerTabPills(
            tabs: tabs,
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _tab == 0
                ? _buildClientsTab()
                : _tab == 1
                    ? _DeliveriesTab(lang: widget.lang, clients: _clients)
                    : _tab == 2
                        ? MonthlyBillingPage(lang: widget.lang, embedded: true)
                        : MilkAnalyticsPage(lang: widget.lang, embedded: true),
          ),
        ],
      ),
    );
  }

  Widget _buildClientsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(
            '${trLang(widget.lang, 'Delivery Clients', 'डिलीवरी ग्राहक', 'डिलिव्हरी ग्राहक')} (${_clients.length})',
            style: GoogleFonts.inter(
                fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
          ),
        ),
        Expanded(
          child: MilkClientsPage(
            lang: widget.lang,
            embedded: true,
          ),
        ),
      ],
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
                child: const Icon(Icons.edit_note_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, widget.titleEn, widget.titleHi, widget.titleMr),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Milk Seller Desk', 'दूध विक्रेता डेस्क', 'दूध विक्रेता डेस्क'),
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
}

// ---------------------------------------------------------------------------
// Deliveries tab — date-range entries + Bulk Mark Day (website desk parity)
// ---------------------------------------------------------------------------
class _DeliveriesTab extends StatefulWidget {
  final String lang;
  final List<Map<String, dynamic>> clients;
  const _DeliveriesTab({required this.lang, required this.clients});

  @override
  State<_DeliveriesTab> createState() => _DeliveriesTabState();
}

class _DeliveriesTabState extends State<_DeliveriesTab> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  late String _from;
  late String _to;
  List<Map<String, dynamic>> _entries = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final iso = now.toIso8601String().substring(0, 10);
    final monthStart = '${iso.substring(0, 8)}01';
    _from = _fmt(monthStart);
    _to = _fmt(iso);
    _load();
  }

  String _fmt(String iso) {
    final p = iso.split('-');
    return '${p[1]}/${p[2]}/${p[0]}';
  }

  String _iso(String mmddyyyy) {
    final p = mmddyyyy.split('/');
    return '${p[2]}-${p[0]}-${p[1]}';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final entries = await ApiService.getMilkDeliveries(from: _iso(_from), to: _iso(_to));
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _pick(bool isFrom) async {
    final cur = _iso(isFrom ? _from : _to).split('-');
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(int.parse(cur[0]), int.parse(cur[1]), int.parse(cur[2])),
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        final v = _fmt(picked.toIso8601String().substring(0, 10));
        if (isFrom) {
          _from = v;
        } else {
          _to = v;
        }
      });
      await _load();
    }
  }

  Future<void> _correct(Map<String, dynamic> delivery) async {
    final id = strOf(delivery, ['id', 'deliveryId', 'entryId']);
    final current = numOf(delivery, ['liters', 'litres']) ?? 0;
    final litresCtrl = TextEditingController(text: current.toStringAsFixed(1));
    final reasonCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Correct entry', 'प्रविष्टि सुधारें', 'नोंद सुधारा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: litresCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Litres *', 'लीटर *', 'लिटर *'),
                    icon: Icons.water_drop_outlined),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Reason (required) *', 'कारण (आवश्यक) *', 'कारण (आवश्यक) *'),
                  hint: trLang(widget.lang, 'Measured again at delivery…', 'डिलीवरी पर फिर मापा…', 'डिलिव्हरीवर पुन्हा मोजले…'),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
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
                      final liters = num.tryParse(litresCtrl.text.trim());
                      if (liters == null || liters < 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter valid litres.', 'मान्य लीटर दर्ज करें।', 'वैध लिटर टाका.'));
                        return;
                      }
                      if (reasonCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'A reason is mandatory for corrections.', 'सुधार के लिए कारण आवश्यक है।', 'दुरुस्तीसाठी कारण आवश्यक आहे.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.correctMilkDelivery(id, {
                          'liters': liters,
                          'reason': reasonCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Entry corrected.', 'प्रविष्टि सुधारी।', 'नोंद सुधारली.'),
                            _accent,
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
              child: Text(trLang(widget.lang, 'Correct', 'सुधारें', 'सुधारा')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _bulkMarkDay() async {
    final now = DateTime.now();
    var bulkDate = now.toIso8601String().substring(0, 10);
    var markMissed = false;
    final rows = widget.clients
        .where((c) => strOf(c, ['status'], 'active').toLowerCase() == 'active')
        .map((c) => {
              'clientId': strOf(c, ['id', 'clientId']),
              'name': strOf(c, ['name'], '—'),
              'liters': numOf(c, ['defaultLiters', 'defaultQuantityLiters']) ?? 0,
              'status': 'delivered',
            })
        .toList();
    var saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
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
                  trLang(widget.lang, 'Bulk Mark Day', 'बल्क मार्क डे', 'बल्क मार्क डे'),
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                ),
                Text(
                  trLang(widget.lang, "Mark a day's deliveries for all active clients at once.",
                      'सभी सक्रिय ग्राहकों के लिए एक दिन की डिलीवरी एक साथ चिह्नित करें।',
                      'सर्व सक्रिय ग्राहकांसाठी एका दिवसाच्या डिलिव्हरी एकाचवेळी चिन्हांकित करा.'),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final p = bulkDate.split('-');
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2])),
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2030),
                          );
                          if (picked != null) {
                            setSheet(() => bulkDate = picked.toIso8601String().substring(0, 10));
                          }
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          decoration: BoxDecoration(
                            border: Border.all(color: _accent.withValues(alpha: 0.4)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(_fmt(bulkDate),
                              style: GoogleFonts.inter(
                                  fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: Row(
                        children: [
                          Checkbox(
                            value: markMissed,
                            activeColor: _accent,
                            onChanged: (v) => setSheet(() => markMissed = v ?? false),
                          ),
                          Expanded(
                            child: Text(
                              trLang(widget.lang, 'Mark unlisted clients as missed', 'सूचीबद्ध न ग्राहकों को चूका चिह्नित करें', 'यादीतील नसलेल्या ग्राहकांना चुकीचे चिन्ह'),
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (var i = 0; i < rows.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(strOf(rows[i], ['name'], '—'),
                                    style: GoogleFonts.inter(
                                        fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF334155)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                              ),
                              DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: strOf(rows[i], ['status'], 'delivered'),
                                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                                  items: [
                                    DropdownMenuItem(value: 'delivered', child: Text(trLang(widget.lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर'))),
                                    DropdownMenuItem(value: 'missed', child: Text(trLang(widget.lang, 'Missed', 'छूटे', 'चुकले'))),
                                    DropdownMenuItem(value: 'holiday', child: Text(trLang(widget.lang, 'Holiday', 'छुट्टी', 'सुट्टी'))),
                                  ],
                                  onChanged: (v) => setSheet(() => rows[i] = {...rows[i], 'status': v ?? 'delivered'}),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: saving
                      ? null
                      : () async {
                          setSheet(() => saving = true);
                          try {
                            final entries = rows.map((r) {
                              final status = strOf(r, ['status'], 'delivered');
                              final e = <String, dynamic>{
                                'clientId': strOf(r, ['clientId']),
                                'status': status,
                              };
                              if (status == 'delivered') e['liters'] = numOf(r, ['liters']) ?? 0;
                              return e;
                            }).toList();
                            await ApiService.bulkSaveMilkDeliveries(entries, date: bulkDate);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              farmerToast(
                                context,
                                trLang(widget.lang, 'Day marked (${entries.length} clients).',
                                    'दिन चिह्नित (${entries.length} ग्राहक।)', 'दिवस चिन्हांकित (${entries.length} ग्राहक.)'),
                                const Color(0xFF047857),
                              );
                            }
                            await _load();
                          } on ApiException catch (e) {
                            setSheet(() => saving = false);
                            if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                          }
                        },
                  icon: saving
                      ? const SizedBox(
                          width: 16, height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.done_all_rounded, size: 18),
                  label: Text(
                    trLang(widget.lang, 'Save Day', 'दिन सहेजें', 'दिवस जतन करा'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: _dateField(trLang(widget.lang, 'From date', 'तारीख से', 'तारखेपासून'), _from, () => _pick(true)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _dateField(trLang(widget.lang, 'To date', 'तारीख तक', 'तारखेपर्यंत'), _to, () => _pick(false)),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                onPressed: _bulkMarkDay,
                icon: const Icon(Icons.event_available_rounded, size: 15),
                label: Text(trLang(widget.lang, 'Bulk Mark Day', 'बल्क मार्क डे', 'बल्क मार्क डे'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _accent))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: _accent,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${trLang(widget.lang, 'Delivery Entries', 'डिलीवरी प्रविष्टियां', 'डिलिव्हरी नोंदी')} (${_entries.length})',
                          style: GoogleFonts.inter(
                              fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                        ),
                        const SizedBox(height: 8),
                        if (_entries.isEmpty)
                          farmerEmptyState(
                            Icons.edit_note_rounded,
                            trLang(widget.lang, 'No delivery entries in this range.', 'इस सीमा में कोई डिलीवरी प्रविष्टि नहीं।', 'या कालावधीत कोणतीही डिलिव्हरी नोंद नाही.'),
                            trLang(widget.lang, 'Adjust the from/to dates or use Bulk Mark Day.',
                                'तारीखें बदलें या बल्क मार्क डे उपयोग करें।', 'तारखा बदला किंवा बल्क मार्क डे वापरा.'),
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
    );
  }

  Widget _dateField(String label, String value, VoidCallback onTap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
        const SizedBox(height: 3),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: _accent.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(value,
                      style: GoogleFonts.inter(
                          fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
                ),
                Icon(Icons.calendar_today_rounded, size: 13, color: _accent),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEntryRow(Map<String, dynamic> d) {
    final id = strOf(d, ['id', 'deliveryId', 'entryId']);
    final date = strOf(d, ['date', 'deliveryDate'], '—');
    final name = strOf(d, ['clientName', 'name'], '—');
    final liters = numOf(d, ['liters', 'litres']);
    final status = strOf(d, ['status'], 'delivered').toLowerCase();
    final corrected = d['corrected'] == true || d['isCorrected'] == true;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: farmerCard(
        borderColor: _accent.withValues(alpha: 0.25),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name.isNotEmpty ? name : date,
                      style: GoogleFonts.inter(
                          fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Row(
                    children: [
                      if (name.isNotEmpty)
                        Text(date,
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8))),
                      if (name.isNotEmpty) const SizedBox(width: 6),
                      farmerStatusChip(
                        status,
                        status == 'delivered'
                            ? const Color(0xFF047857)
                            : status == 'holiday'
                                ? const Color(0xFF0288D1)
                                : const Color(0xFFB91C1C),
                      ),
                      if (corrected) ...[
                        const SizedBox(width: 6),
                        farmerStatusChip(
                          trLang(widget.lang, 'Corrected', 'सुधारा', 'सुधारले'),
                          const Color(0xFFB45309),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Text(
              liters != null
                  ? '${liters.toStringAsFixed(liters % 1 == 0 ? 0 : 1)}${trLang(widget.lang, 'L', 'ली', 'लि')}'
                  : '—',
              style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: _accent),
            ),
            if (id.isNotEmpty)
              IconButton(
                tooltip: trLang(widget.lang, 'Correct', 'सुधारें', 'सुधारा'),
                onPressed: _busyId == id ? null : () => _correct(d),
                icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF64748B)),
              ),
          ],
        ),
      ),
    );
  }
}
