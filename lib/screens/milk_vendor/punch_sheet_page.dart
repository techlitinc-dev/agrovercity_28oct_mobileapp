// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Punch Sheet (single-purpose, user decision 2026-12-21)
// Outer desk tabs (Clients / Deliveries / Bills / Analytics) removed, and outer
// `Deliveries` tab name removed. Page shows Deliveries body directly with inner
// aligned `Day punch` (default) and `Entries` segmented switch.
// Clients come from the unified `milk-seller` store (synced with All Services
// Clients) so clients added in Clients appear here automatically.
// Backend: /v1/milk-seller/* (mcl_ clients, mdlv_ deliveries; native statuses
// delivered/missed/holiday; quantityLiters; upsert by client+date).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'day_punch_view.dart';
import 'milk_route_observer.dart';
import 'monthly_billing_page.dart';

class MilkPunchSheetPage extends StatelessWidget {
  final String lang;
  final String titleEn;
  final String titleHi;
  final String titleMr;

  const MilkPunchSheetPage({
    super.key,
    this.lang = 'en',
    this.titleEn = 'Punch Sheet',
    this.titleHi = 'पंच शीट',
    this.titleMr = 'पंच शीट',
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _header(context),
          Expanded(
            child: _DeliveriesTab(
              lang: lang,
              onGoToBills: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => MonthlyBillingPage(lang: lang)),
                ).then((_) {
                  // Day punch reloads on its own via RouteObserver didPopNext.
                });
              },
            ),
          ),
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
                child: const Icon(Icons.edit_note_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(lang, titleEn, titleHi, titleMr),
                      style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(lang, 'Daily customer deliveries', 'दैनिक ग्राहक डिलीवरी', 'दैनिक ग्राहक डिलिव्हरी'),
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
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

class _DeliveriesTab extends StatefulWidget {
  final String lang;
  final VoidCallback? onGoToBills;
  const _DeliveriesTab({required this.lang, this.onGoToBills});

  @override
  State<_DeliveriesTab> createState() => _DeliveriesTabState();
}

class _DeliveriesTabState extends State<_DeliveriesTab> implements RouteAware {
  static const Color _accent = Color(0xFFC68A00);

  int _subView = 0; // 0 = Day punch (default), 1 = Entries
  bool _loading = false;
  String _fromIso = '';
  String _toIso = '';
  List<Map<String, dynamic>> _entries = [];
  List<Map<String, dynamic>> _clients = [];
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

  List<Map<String, dynamic>> get _activeClients => _clients
      .where((c) => strOf(c, ['status'], 'active').toLowerCase() == 'active')
      .toList();

  String _isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _mmddyyyy(String iso) {
    final p = iso.split('-');
    if (p.length == 3 && p[0].length == 4) {
      return '${p[1].padLeft(2, '0')}/${p[2].padLeft(2, '0')}/${p[0]}';
    }
    return iso;
  }

  String _qtyStr(num q) => q % 1 == 0 ? q.toStringAsFixed(0) : q.toString();

  String _money(num v) => v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    await ApiService.syncMilkVendorClientsToSeller();
    final results = await Future.wait([
      ApiService.getMilkSellerClients(),
      ApiService.getMilkSellerDeliveries(
        fromDate: _fromIso.isEmpty ? null : _fromIso,
        toDate: _toIso.isEmpty ? null : _toIso,
      ),
    ]);
    if (!mounted) return;
    setState(() {
      _clients = results[0];
      _entries = results[1];
      _loading = false;
    });
  }

  Future<void> _pick(bool isFrom) async {
    final curIso = isFrom ? _fromIso : _toIso;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(curIso) ?? now,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromIso = _isoDay(picked);
        } else {
          _toIso = _isoDay(picked);
        }
      });
      await _load();
    }
  }

  void _switchView(int v) {
    if (_subView == v) return;
    setState(() => _subView = v);
    if (v == 1) _load();
  }

  Future<void> _recordEntry() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _RecordDeliveryEntryDialog(lang: widget.lang, activeClients: _activeClients),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _bulkMarkDay() async {
    if (_activeClients.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _BulkMarkDayDialog(lang: widget.lang, activeClients: _activeClients),
    );
    if (saved == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: _buildSwitchBar(),
        ),
        Expanded(
          child: _subView == 0
              ? DayPunchView(lang: widget.lang, onGoToBills: widget.onGoToBills)
              : _buildEntriesView(),
        ),
      ],
    );
  }

  Widget _buildSwitchBar() {
    Widget seg(String key, String label, IconData icon, int idx) {
      final selected = _subView == idx;
      return Expanded(
        child: InkWell(
          key: ValueKey(key),
          borderRadius: BorderRadius.circular(8),
          onTap: () => _switchView(idx),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: selected ? _accent : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: _accent.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15, color: selected ? Colors.white : const Color(0xFF64748B)),
                const SizedBox(width: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey('punchViewSwitch'),
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          seg('punchSwitch_day', 'Day punch', Icons.punch_clock_rounded, 0),
          seg('punchSwitch_entries', 'Entries', Icons.list_alt_rounded, 1),
        ],
      ),
    );
  }

  Widget _buildEntriesView() {
    return RefreshIndicator(
      onRefresh: _load,
      color: _accent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${trLang(widget.lang, 'Delivery Entries', 'डिलीवरी प्रविष्टियां', 'डिलिव्हरी नोंदी')} (${_entries.length})',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                  ),
                ),
                if (_fromIso.isNotEmpty || _toIso.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      setState(() {
                        _fromIso = '';
                        _toIso = '';
                      });
                      await _load();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF64748B),
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(trLang(widget.lang, 'Clear', 'साफ़ करें', 'साफ करा'),
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: _dateField(trLang(widget.lang, 'From date', 'तारीख से', 'तारखेपासून'), _fromIso, () => _pick(true))),
                const SizedBox(width: 8),
                Expanded(child: _dateField(trLang(widget.lang, 'To date', 'तारीख तक', 'तारखेपर्यंत'), _toIso, () => _pick(false))),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF334155),
                        backgroundColor: Colors.white,
                        side: BorderSide(color: _accent.withValues(alpha: 0.45)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: _loading || _activeClients.isEmpty ? null : _bulkMarkDay,
                      icon: const Icon(Icons.event_available_rounded, size: 16),
                      label: Text(trLang(widget.lang, 'Bulk Mark Day', 'बल्क मार्क डे', 'बल्क मार्क डे'),
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: _loading || _activeClients.isEmpty ? null : _recordEntry,
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text(trLang(widget.lang, 'Record Delivery Entry', 'डिलीवरी प्रविष्टि दर्ज करें', 'डिलिव्हरी नोंद नोंदवा'),
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ],
            ),
            if (!_loading && _activeClients.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  trLang(widget.lang, 'Add clients from All Services → Clients — they appear here automatically.',
                      'All Services → Clients से ग्राहक जोड़ें — वे यहाँ अपने आप दिखेंगे।',
                      'All Services → Clients मधून ग्राहक जोडा — ते येथे आपोआप दिसतील.'),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
              ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: _accent)))
            else if (_entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(trLang(widget.lang, 'No delivery entries in this range.', 'इस सीमा में कोई डिलीवरी प्रविष्टि नहीं।', 'या कालावधीत कोणतीही डिलिव्हरी नोंद नाही.'),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B))),
                ),
              )
            else
              for (final e in _entries) _buildEntryCard(e),
          ],
        ),
      ),
    );
  }

  Widget _dateField(String label, String iso, VoidCallback onTap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
        const SizedBox(height: 4),
        SizedBox(
          height: 42,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFCBD5E1)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(iso.isEmpty ? 'MM/DD/YYYY' : _mmddyyyy(iso),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600,
                            color: iso.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF1E293B))),
                  ),
                  Icon(Icons.calendar_today_rounded, size: 14, color: _accent),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEntryCard(Map<String, dynamic> d) {
    final date = strOf(d, ['date']);
    var name = strOf(d, ['clientName']);
    if (name.isEmpty) {
      final cid = strOf(d, ['clientId']);
      for (final c in _clients) {
        if (strOf(c, ['id']) == cid) {
          name = strOf(c, ['name']);
          break;
        }
      }
    }
    if (name.isEmpty) name = '—';
    final status = strOf(d, ['status'], 'delivered').toLowerCase();
    final liters = numOf(d, ['quantityLiters']) ?? 0;
    final amount = numOf(d, ['amountRupees']) ?? 0;
    final note = strOf(d, ['note']);
    final statusLabel = status == 'delivered'
        ? trLang(widget.lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर')
        : status == 'missed'
            ? trLang(widget.lang, 'Missed', 'छूटी', 'चुकली')
            : status == 'holiday'
                ? trLang(widget.lang, 'Holiday', 'छुट्टी', 'सुट्टी')
                : status;
    final statusColor = status == 'delivered'
        ? const Color(0xFF047857)
        : status == 'holiday'
            ? const Color(0xFF0288D1)
            : const Color(0xFFB91C1C);

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.22),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name,
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              farmerStatusChip(statusLabel, statusColor),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(date.isEmpty ? '—' : _mmddyyyy(date),
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B))),
              const SizedBox(width: 12),
              Text('${_qtyStr(liters)} L',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155))),
              const SizedBox(width: 12),
              Text('₹${_money(amount)}',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF047857))),
            ],
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(note, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Record Delivery Entry modal — safe controller disposal via State.dispose.
// ---------------------------------------------------------------------------
class _RecordDeliveryEntryDialog extends StatefulWidget {
  final String lang;
  final List<Map<String, dynamic>> activeClients;

  const _RecordDeliveryEntryDialog({required this.lang, required this.activeClients});

  @override
  State<_RecordDeliveryEntryDialog> createState() => _RecordDeliveryEntryDialogState();
}

class _RecordDeliveryEntryDialogState extends State<_RecordDeliveryEntryDialog> {
  late String _clientId;
  String _status = 'delivered';
  late String _date;
  late final TextEditingController _litersCtrl;
  late final TextEditingController _noteCtrl;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _clientId = widget.activeClients.isEmpty ? '' : strOf(widget.activeClients.first, ['id']);
    final now = DateTime.now();
    _date = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _litersCtrl = TextEditingController(text: '1');
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _litersCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _mmddyyyy(String iso) {
    final p = iso.split('-');
    if (p.length == 3 && p[0].length == 4) return '${p[1].padLeft(2, '0')}/${p[2].padLeft(2, '0')}/${p[0]}';
    return iso;
  }

  Future<void> _save() async {
    if (_clientId.isEmpty) {
      setState(() => _error = trLang(widget.lang, 'Pick a client.', 'ग्राहक चुनें।', 'ग्राहक निवडा.'));
      return;
    }
    num? qty;
    final litersText = _litersCtrl.text.trim();
    if (_status == 'delivered' && litersText.isNotEmpty) {
      qty = num.tryParse(litersText);
      if (qty == null || qty <= 0 || qty > 100) {
        setState(() => _error = trLang(widget.lang,
            'Liters must be more than 0 (max 100) — or leave blank for default.',
            'लीटर 0 से अधिक (अधिकतम 100) होने चाहिए — या डिफ़ॉल्ट के लिए खाली छोड़ें।',
            'लिटर 0 पेक्षा जास्त (जास्तीत जास्त 100) असावेत — किंवा डिफॉल्टसाठी रिकामे सोडा.'));
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final payload = <String, dynamic>{
      'clientId': _clientId,
      'date': _date,
      'status': _status,
      'note': _noteCtrl.text.trim(),
    };
    if (_status == 'delivered' && qty != null) payload['quantityLiters'] = qty;
    try {
      await ApiService.recordMilkSellerDelivery(payload);
      if (!mounted) return;
      farmerToast(context, trLang(widget.lang, 'Delivery recorded.', 'डिलीवरी दर्ज हुई।', 'डिलिव्हरी नोंदवली.'), const Color(0xFF047857));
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
          _error = 'Could not save delivery — please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(trLang(lang, 'Record Delivery Entry', 'डिलीवरी प्रविष्टि दर्ज करें', 'डिलिव्हरी नोंद नोंदवा'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _clientId,
              isExpanded: true,
              decoration: farmerInputDeco(trLang(lang, 'Client *', 'ग्राहक *', 'ग्राहक *')),
              items: [
                DropdownMenuItem(value: '', child: Text(trLang(lang, 'Select…', 'चुनें…', 'निवडा…'), style: GoogleFonts.inter(fontSize: 12))),
                for (final c in widget.activeClients)
                  DropdownMenuItem(value: strOf(c, ['id']), child: Text(strOf(c, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12))),
              ],
              onChanged: _busy ? null : (v) => setState(() => _clientId = v ?? ''),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: _busy
                  ? null
                  : () async {
                      final now = DateTime.now();
                      final d = await showDatePicker(
                        context: context,
                        initialDate: DateTime.tryParse(_date) ?? now,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(now.year + 2),
                      );
                      if (d != null && mounted) {
                        setState(() => _date =
                            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                      }
                    },
              borderRadius: BorderRadius.circular(10),
              child: InputDecorator(
                decoration: farmerInputDeco(trLang(lang, 'Date *', 'तारीख *', 'तारीख *'), icon: Icons.calendar_month_rounded),
                child: Text(_mmddyyyy(_date), style: GoogleFonts.inter(fontSize: 12.5)),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _status,
              isExpanded: true,
              decoration: farmerInputDeco(trLang(lang, 'Status', 'स्थिति', 'स्थिती')),
              items: [
                DropdownMenuItem(value: 'delivered', child: Text(trLang(lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर'), style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(value: 'missed', child: Text(trLang(lang, 'Missed', 'छूटी', 'चुकली'), style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(value: 'holiday', child: Text(trLang(lang, 'Holiday', 'छुट्टी', 'सुट्टी'), style: GoogleFonts.inter(fontSize: 12))),
              ],
              onChanged: _busy ? null : (v) => setState(() => _status = v ?? 'delivered'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _litersCtrl,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: farmerInputDeco(trLang(lang, 'Liters (blank = default)', 'लीटर (खाली = डिफ़ॉल्ट)', 'लिटर (रिकामे = डिफॉल्ट)'),
                  icon: Icons.water_drop_outlined),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: farmerInputDeco(trLang(lang, 'Note', 'नोट', 'टीप')),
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
          child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
          onPressed: _busy ? null : _save,
          child: Text(_busy
              ? trLang(lang, 'Saving…', 'सहेज रहे हैं…', 'जतवत आहोत…')
              : trLang(lang, 'Save Entry', 'प्रविष्टि सहेजें', 'नोंद जतन करा')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Bulk Mark Day modal — safe controller disposal via State.dispose.
// ---------------------------------------------------------------------------
class _BulkMarkDayDialog extends StatefulWidget {
  final String lang;
  final List<Map<String, dynamic>> activeClients;

  const _BulkMarkDayDialog({required this.lang, required this.activeClients});

  @override
  State<_BulkMarkDayDialog> createState() => _BulkMarkDayDialogState();
}

class _BulkRow {
  final String clientId;
  final String name;
  String status;
  final TextEditingController litersCtrl;

  _BulkRow({required this.clientId, required this.name, required this.status, required this.litersCtrl});

  void dispose() => litersCtrl.dispose();
}

class _BulkMarkDayDialogState extends State<_BulkMarkDayDialog> {
  late String _bulkDate;
  bool _markMissed = false;
  late final List<_BulkRow> _rows;
  bool _saving = false;
  String? _error;

  static const _accent = Color(0xFFC68A00);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _bulkDate = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _rows = [
      for (final c in widget.activeClients)
        _BulkRow(
          clientId: strOf(c, ['id']),
          name: strOf(c, ['name'], '—'),
          status: 'delivered',
          litersCtrl: TextEditingController(
              text: (numOf(c, ['defaultQuantityLiters']) ?? 0) % 1 == 0
                  ? (numOf(c, ['defaultQuantityLiters']) ?? 0).toStringAsFixed(0)
                  : (numOf(c, ['defaultQuantityLiters']) ?? 0).toString()),
        ),
    ];
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  String _mmddyyyy(String iso) {
    final p = iso.split('-');
    if (p.length == 3 && p[0].length == 4) return '${p[1].padLeft(2, '0')}/${p[2].padLeft(2, '0')}/${p[0]}';
    return iso;
  }

  Future<void> _save() async {
    final entries = <Map<String, dynamic>>[];
    for (final r in _rows) {
      final text = r.litersCtrl.text.trim();
      final e = <String, dynamic>{
        'clientId': r.clientId,
        'status': r.status,
        'note': '',
      };
      if (r.status == 'delivered' && text.isNotEmpty) {
        final q = num.tryParse(text);
        if (q == null || q <= 0 || q > 100) {
          setState(() => _error = trLang(widget.lang,
              'Each delivered quantity must be more than 0 L (max 100), or leave blank for default.',
              'प्रत्येक डिलीवर्ड मात्रा 0 से अधिक लीटर (अधिकतम 100) होनी चाहिए, या डिफ़ॉल्ट के लिए खाली छोड़ें।',
              'प्रत्येक डिलिव्हर केलेली मात्रा 0 पेक्षा जास्त लिटर (जास्तीत जास्त 100) असावी, किंवा डिफॉल्टसाठी रिकामी सोडा.'));
          return;
        }
        e['quantityLiters'] = q;
      }
      entries.add(e);
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.bulkRecordMilkSellerDeliveries(
        date: _bulkDate,
        markUnlistedMissed: _markMissed,
        entries: entries,
      );
      if (!mounted) return;
      farmerToast(
          context,
          trLang(widget.lang, 'Bulk entries saved for $_bulkDate.', 'समूह नोंदी सहेजी गईं।', 'समूह नोंदी जतन झाल्या.'),
          const Color(0xFF047857));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save bulk entries — please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(trLang(lang, 'Bulk Mark Day', 'बल्क मार्क डे', 'बल्क मार्क डे'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              trLang(lang, "Mark today's (or any day's) deliveries for all active clients at once",
                  'आज की (या किसी भी दिन की) डिलीवरी सभी सक्रिय ग्राहकों के लिए एक साथ चिह्नित करें',
                  'आजची (किंवा कोणत्याही दिवसाची) डिलीवरी सर्व सक्रिय ग्राहकांसाठी एकाचवेळी चिन्हांकित करा'),
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569)),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: _saving
                  ? null
                  : () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.tryParse(_bulkDate) ?? now,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null && mounted) {
                        setState(() => _bulkDate =
                            '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
                      }
                    },
              borderRadius: BorderRadius.circular(10),
              child: InputDecorator(
                decoration: farmerInputDeco(trLang(lang, 'Date', 'तारीख', 'तारीख'), icon: Icons.calendar_month_rounded),
                child: Text(_mmddyyyy(_bulkDate), style: GoogleFonts.inter(fontSize: 12.5)),
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: _saving ? null : () => setState(() => _markMissed = !_markMissed),
              child: Row(
                children: [
                  Checkbox(
                    value: _markMissed,
                    activeColor: _accent,
                    onChanged: _saving ? null : (v) => setState(() => _markMissed = v ?? false),
                  ),
                  Expanded(
                    child: Text(
                      trLang(lang, 'Mark unlisted clients as missed', 'सूचीबद्ध न ग्राहकों को चूका चिह्नित करें', 'यादीतील नसलेल्या ग्राहकांना चुकीचे चिन्ह'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF475569)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < _rows.length; i++) ...[
              if (i > 0) const Divider(height: 10, color: Color(0xFFF1F5F9)),
              Builder(
                builder: (_) {
                  final row = _rows[i];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(row.name,
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: row.status,
                              isExpanded: true,
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              items: [
                                DropdownMenuItem(value: 'delivered', child: Text(trLang(lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर'), style: GoogleFonts.inter(fontSize: 11.5))),
                                DropdownMenuItem(value: 'missed', child: Text(trLang(lang, 'Missed', 'छूटे', 'चुकले'), style: GoogleFonts.inter(fontSize: 11.5))),
                                DropdownMenuItem(value: 'holiday', child: Text(trLang(lang, 'Holiday', 'छुट्टी', 'सुट्टी'), style: GoogleFonts.inter(fontSize: 11.5))),
                              ],
                              onChanged: _saving ? null : (v) => setState(() => row.status = v ?? 'delivered'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 78,
                            child: TextField(
                              controller: row.litersCtrl,
                              enabled: row.status == 'delivered',
                              onChanged: (_) => setState(() {}),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: GoogleFonts.inter(fontSize: 12),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text('L', style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B))),
                        ],
                      ),
                    ],
                  );
                },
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
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save ${_rows.length} Entries'),
        ),
      ],
    );
  }
}
