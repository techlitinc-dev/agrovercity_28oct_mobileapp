// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Clients (unified on /v1/milk-seller/* store)
// Option A (user decision 2026-12-21): All Services Clients now uses the SAME
// `milk-seller` client store (`mcl_` IDs) as Punch Sheet, Monthly Billing and
// Pay, Bills & Payments, Passbook and Delivery Analytics — clients added here
// appear immediately on all of them (no KYC gate). Existing `milk-vendor`
// (`mvc_`) clients are mirrored once via ApiService.syncMilkVendorClientsToSeller.
// Statuses on this store: active | archived → filter All / Active / Archived.
// Each card has a dedicated aligned twin 2-block row: Calendar and History
// (identical 44 px height, radius 12, fill, border, icon & font), and a separate
// aligned secondary action row (Edit / Archive or Reactivate).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';
import 'milk_route_observer.dart';

class MilkClientsPage extends StatefulWidget {
  final String lang;
  final bool embedded;
  const MilkClientsPage({super.key, this.lang = 'en', this.embedded = false});

  @override
  State<MilkClientsPage> createState() => _MilkClientsPageState();
}

class _MilkClientsPageState extends State<MilkClientsPage> implements RouteAware {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  List<Map<String, dynamic>> _clients = [];
  String? _busyId;
  String? _loadError;
  String _statusFilter = 'all'; // all | active | archived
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

  String _normStatus(Map<String, dynamic> c) =>
      strOf(c, ['status'], 'active').toLowerCase() == 'active' ? 'active' : 'archived';

  List<Map<String, dynamic>> get _visibleClients => _clients.where((c) {
        if (_statusFilter == 'all') return true;
        return _normStatus(c) == _statusFilter;
      }).toList();

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    await ApiService.syncMilkVendorClientsToSeller();
    final clients = await ApiService.getMilkSellerClients(status: 'all');
    if (!mounted) return;
    setState(() {
      _clients = clients;
      _loading = false;
    });
  }

  Future<void> _addOrEditClient({Map<String, dynamic>? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _MilkSellerClientFormDialog(
        lang: widget.lang,
        existing: existing,
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _toggleArchive(Map<String, dynamic> c) async {
    final id = strOf(c, ['id']);
    final isActive = _normStatus(c) == 'active';
    if (isActive) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Archive client?', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Text('Archive "${strOf(c, ['name'])}"? Archived clients stop appearing in active punch lists but stay in history.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Archive'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busyId = id);
    try {
      await ApiService.saveMilkSellerClient({'status': isActive ? 'archived' : 'active'}, clientId: id);
      if (mounted) {
        farmerToast(context, isActive ? 'Client archived.' : 'Client reactivated.', const Color(0xFF047857));
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showCalendar(Map<String, dynamic> c) {
    showDialog(
      context: context,
      builder: (_) => _ClientCalendarDialog(
        clientId: strOf(c, ['id']),
        name: strOf(c, ['name'], 'Client'),
      ),
    );
  }

  void _showHistory(Map<String, dynamic> c) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ClientHistorySheet(
        client: c,
        lang: widget.lang,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
            : _loadError != null && _clients.isEmpty
                ? LoadErrorState(
                    message: _loadError!,
                    onRetry: _load,
                    retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildFilterBar(),
                      const SizedBox(height: 10),
                      if (_clients.isEmpty)
                        farmerEmptyState(
                          Icons.people_alt_outlined,
                          trLang(widget.lang, 'No clients yet', 'अभी कोई ग्राहक नहीं', 'अजून कोणतेही ग्राहक नाही'),
                          trLang(widget.lang, 'Tap Add Client below to add your first milk customer.',
                              'ग्राहक जोड़ने के लिए नीचे Add Client दबाएं।', 'ग्राहक जोडण्यासाठी खाली Add Client दाबा.'),
                          _accent,
                        )
                      else if (_visibleClients.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            trLang(widget.lang, 'No clients in this filter.', 'इस फ़िल्टर में कोई ग्राहक नहीं।', 'या फिल्टरमध्ये ग्राहक नाहीत.'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        for (final c in _visibleClients) _buildClientCard(c),
                    ],
                  ),
      ),
    );
    if (widget.embedded) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: _addClientButton(fullWidth: true),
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
          Expanded(child: body),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        onPressed: () => _addOrEditClient(),
        icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
        label: Text(trLang(widget.lang, 'Add Client', 'ग्राहक जोड़ें', 'ग्राहक जोडा'),
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _addClientButton({bool fullWidth = false}) {
    final b = ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 40),
      ),
      onPressed: () => _addOrEditClient(),
      icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
      label: Text(trLang(widget.lang, 'Add Client', 'ग्राहक जोड़ें', 'ग्राहक जोडा'),
          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: b) : b;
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
                child: const Icon(Icons.people_alt_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(trLang(widget.lang, 'Clients', 'ग्राहक', 'ग्राहक'),
                        style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text(
                      trLang(widget.lang, 'Shared with Punch Sheet & Bills · ${_clients.length} clients',
                          'Punch Sheet और Bills के साथ साझा · ${_clients.length} ग्राहक',
                          'Punch Sheet आणि Bills शी सामायिक · ${_clients.length} ग्राहक'),
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    const items = [('all', 'All'), ('active', 'Active'), ('archived', 'Archived')];
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: GestureDetector(
                key: ValueKey('clientFilter_${items[i].$1}'),
                onTap: () => setState(() => _statusFilter = items[i].$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    color: _statusFilter == items[i].$1 ? _accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    items[i].$2,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _statusFilter == items[i].$1 ? Colors.white : const Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClientCard(Map<String, dynamic> c) {
    final id = strOf(c, ['id']);
    final name = strOf(c, ['name'], '—');
    final active = _normStatus(c) == 'active';
    final phone = strOf(c, ['phone']);
    final qty = numOf(c, ['defaultQuantityLiters']) ?? 0;
    final rate = numOf(c, ['ratePerLiter']) ?? 0;
    final qtyStr = qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toString();

    Widget twinButton(String key, IconData icon, String label, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          key: ValueKey(key),
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _accent.withValues(alpha: 0.45)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: _accent),
                const SizedBox(width: 6),
                Text(label,
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF334155))),
              ],
            ),
          ),
        ),
      );
    }

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFFFF8E1),
                child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      [
                        if (phone.isNotEmpty) phone,
                        '${qtyStr}L · ₹${rate % 1 == 0 ? rate.toStringAsFixed(0) : rate}/L',
                      ].join(' · '),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              farmerStatusChip(active ? 'Active' : 'Archived',
                  active ? const Color(0xFF047857) : const Color(0xFF64748B)),
            ],
          ),
          const SizedBox(height: 10),
          // Dedicated aligned twin blocks: Calendar & History.
          Row(
            children: [
              twinButton('clientCalendarBtn_$id', Icons.calendar_month_rounded, trLang(widget.lang, 'Calendar', 'कैलेंडर', 'दिनदर्शिका'), () => _showCalendar(c)),
              const SizedBox(width: 10),
              twinButton('clientHistoryBtn_$id', Icons.history_rounded, trLang(widget.lang, 'History', 'इतिहास', 'इतिहास'), () => _showHistory(c)),
            ],
          ),
          const SizedBox(height: 8),
          // Separate aligned secondary action row (never squeezes Calendar/History).
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  ),
                  onPressed: _busyId == id ? null : () => _addOrEditClient(existing: c),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: Text(trLang(widget.lang, 'Edit', 'संपादित', 'संपादित करा'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: active ? const Color(0xFFB45309) : const Color(0xFF047857),
                    side: BorderSide(color: active ? Colors.amber.shade300 : Colors.green.shade300),
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  ),
                  onPressed: _busyId == id ? null : () => _toggleArchive(c),
                  icon: Icon(active ? Icons.archive_outlined : Icons.unarchive_outlined, size: 15),
                  label: Text(active
                      ? trLang(widget.lang, 'Archive', 'संग्रहित करें', 'संग्रहित करा')
                      : trLang(widget.lang, 'Reactivate', 'पुनः सक्रिय करें', 'पुन्हा सक्रिय करा'),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add / Edit client dialog on milk-seller ClientCreateIn / ClientUpdateIn.
// Controllers owned by State (disposed in State.dispose).
// ---------------------------------------------------------------------------
class _MilkSellerClientFormDialog extends StatefulWidget {
  final String lang;
  final Map<String, dynamic>? existing;

  const _MilkSellerClientFormDialog({required this.lang, this.existing});

  @override
  State<_MilkSellerClientFormDialog> createState() => _MilkSellerClientFormDialogState();
}

class _MilkSellerClientFormDialogState extends State<_MilkSellerClientFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addrCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _notesCtrl;
  late String _slot;
  late String _milkType;
  late String _startDate;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e != null ? strOf(e, ['name']) : '');
    _phoneCtrl = TextEditingController(text: e != null ? strOf(e, ['phone']) : '');
    _addrCtrl = TextEditingController(text: e != null ? strOf(e, ['address']) : '');
    final qty = e != null ? numOf(e, ['defaultQuantityLiters']) : null;
    final rate = e != null ? numOf(e, ['ratePerLiter']) : null;
    _qtyCtrl = TextEditingController(text: qty == null ? '' : (qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toString()));
    _rateCtrl = TextEditingController(text: rate == null ? '' : (rate % 1 == 0 ? rate.toStringAsFixed(0) : rate.toString()));
    _notesCtrl = TextEditingController(text: e != null ? strOf(e, ['notes']) : '');
    final s = e != null ? strOf(e, ['deliverySlot'], 'Morning') : 'Morning';
    _slot = s.toLowerCase().contains('even') ? 'Evening' : 'Morning';
    final m = e != null ? strOf(e, ['milkType'], 'Cow') : 'Cow';
    _milkType = (m == 'Buffalo' || m == 'Mixed') ? m : 'Cow';
    final sd = e != null ? strOf(e, ['startDate']) : '';
    if (sd.length >= 10) {
      _startDate = sd.substring(0, 10);
    } else {
      final n = DateTime.now();
      _startDate = '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final qty = num.tryParse(_qtyCtrl.text.trim());
    final rate = num.tryParse(_rateCtrl.text.trim());
    if (name.isEmpty) {
      setState(() => _error = 'Enter customer name.');
      return;
    }
    if (qty == null || qty <= 0 || qty > 100) {
      setState(() => _error = 'Enter default quantity between 0 and 100 L.');
      return;
    }
    if (rate == null || rate <= 0) {
      setState(() => _error = 'Enter rate per liter more than 0.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final payload = <String, dynamic>{
      'name': name,
      'address': _addrCtrl.text.trim(),
      'deliverySlot': _slot,
      'milkType': _milkType,
      'defaultQuantityLiters': qty,
      'ratePerLiter': rate,
      'startDate': _startDate,
      'notes': _notesCtrl.text.trim(),
      if (_phoneCtrl.text.trim().isNotEmpty) 'phone': _phoneCtrl.text.trim(),
    };
    try {
      final id = widget.existing != null ? strOf(widget.existing!, ['id']) : null;
      await ApiService.saveMilkSellerClient(payload, clientId: id == null || id.isEmpty ? null : id);
      if (!mounted) return;
      farmerToast(context, id == null ? 'Client added.' : 'Client updated.', const Color(0xFF047857));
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
          _error = 'Could not save client — please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final lang = widget.lang;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(isEdit ? 'Edit Client' : trLang(lang, 'Add Client', 'ग्राहक जोड़ें', 'ग्राहक जोडा'),
          style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w800)),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameCtrl,
                onChanged: (_) => setState(() {}),
                decoration: farmerInputDeco(trLang(lang, 'Name *', 'नाम *', 'नाव *'),
                    hint: trLang(lang, 'Enter customer name', 'ग्राहक का नाम लिखें', 'ग्राहकाचे नाव लिहा')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: farmerInputDeco('Phone', hint: trLang(lang, 'Enter phone number', 'फ़ोन नंबर लिखें', 'फोन क्रमांक लिहा')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _addrCtrl,
                decoration: farmerInputDeco('Address', hint: trLang(lang, 'Enter address / village', 'पता / गाँव लिखें', 'पत्ता / गाव लिहा')),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _slot,
                      isExpanded: true,
                      decoration: farmerInputDeco('Delivery Slot'),
                      items: const [
                        DropdownMenuItem(value: 'Morning', child: Text('Morning')),
                        DropdownMenuItem(value: 'Evening', child: Text('Evening')),
                      ],
                      onChanged: _busy ? null : (v) => setState(() => _slot = v ?? 'Morning'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _milkType,
                      isExpanded: true,
                      decoration: farmerInputDeco('Milk Type'),
                      items: const [
                        DropdownMenuItem(value: 'Cow', child: Text('Cow')),
                        DropdownMenuItem(value: 'Buffalo', child: Text('Buffalo')),
                        DropdownMenuItem(value: 'Mixed', child: Text('Mixed')),
                      ],
                      onChanged: _busy ? null : (v) => setState(() => _milkType = v ?? 'Cow'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _qtyCtrl,
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: farmerInputDeco('Default Qty (L) *', hint: trLang(lang, 'Enter quantity', 'मात्रा लिखें', 'प्रमाण लिहा')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _rateCtrl,
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: farmerInputDeco('Rate ₹/L *', hint: trLang(lang, 'Enter rate', 'दर लिखें', 'दर लिहा')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _busy
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.tryParse(_startDate) ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null && mounted) {
                          setState(() => _startDate =
                              '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
                        }
                      },
                child: InputDecorator(
                  decoration: farmerInputDeco('Start Date', icon: Icons.calendar_today_rounded),
                  child: Text(_startDate),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: farmerInputDeco('Notes', hint: trLang(lang, 'Enter note (optional)', 'नोट लिखें (वैकल्पिक)', 'नोट लिहा (ऐच्छिक)')),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC68A00), foregroundColor: Colors.white),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Save Client'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Real monthly punch calendar on GET /v1/milk-seller/clients/{id}/calendar?month=
// ---------------------------------------------------------------------------
class _ClientCalendarDialog extends StatefulWidget {
  final String clientId;
  final String name;

  const _ClientCalendarDialog({required this.clientId, required this.name});

  @override
  State<_ClientCalendarDialog> createState() => _ClientCalendarDialogState();
}

class _ClientCalendarDialogState extends State<_ClientCalendarDialog> {
  static const Color _accent = Color(0xFFC68A00);
  late String _month;
  bool _loading = true;
  Map<String, dynamic> _cal = {};
  int _req = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    _fetch();
  }

  Future<void> _fetch() async {
    final myReq = ++_req;
    final m = _month;
    setState(() => _loading = true);
    final d = await ApiService.getMilkSellerClientCalendar(widget.clientId, m);
    if (!mounted || myReq != _req) return;
    setState(() {
      _cal = d;
      _loading = false;
    });
  }

  String _monthLabel() {
    const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final p = _month.split('-');
    final m = int.tryParse(p[1]) ?? 1;
    return '${names[(m - 1).clamp(0, 11)]} ${p[0]}';
  }

  void _shift(int delta) {
    final p = _month.split('-');
    var y = int.tryParse(p[0]) ?? DateTime.now().year;
    var m = (int.tryParse(p[1]) ?? 1) + delta;
    if (m < 1) {
      m = 12;
      y--;
    } else if (m > 12) {
      m = 1;
      y++;
    }
    setState(() {
      _month = '$y-${m.toString().padLeft(2, '0')}';
    });
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final days = <Map<String, dynamic>>[
      if (_cal['days'] is List)
        ...(_cal['days'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final summary = _cal['summary'] is Map ? Map<String, dynamic>.from(_cal['summary'] as Map) : <String, dynamic>{};
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Delivery calendar — ${widget.name}',
                  maxLines: 2,
                  style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
                  Text(_monthLabel(), style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800)),
                  IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right_rounded)),
                ],
              ),
              if (_loading)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: _accent)))
              else ...[
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    Text('${summary['deliveredDays'] ?? 0} delivered', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF047857))),
                    Text('${summary['missedDays'] ?? 0} missed', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFFB91C1C))),
                    Text('${numOf(summary, ['totalLiters']) ?? 0} L', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 7,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 0.85,
                  children: [for (final day in days) _dayCell(day)],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    _legend(const Color(0xFFD1FAE5), 'Delivered'),
                    _legend(const Color(0xFFFFE4E6), 'Missed'),
                    _legend(const Color(0xFFE0F2FE), 'Holiday'),
                    _legend(const Color(0xFFF8FAFC), 'Unmarked'),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayCell(Map<String, dynamic> day) {
    final date = strOf(day, ['date']);
    final status = strOf(day, ['status'], 'unmarked').toLowerCase();
    final dayNum = date.length >= 10 ? int.tryParse(date.substring(8, 10)) ?? 0 : 0;
    final qty = numOf(day, ['quantityLiters']) ?? 0;
    Color bg = const Color(0xFFF8FAFC);
    Color fg = const Color(0xFF64748B);
    if (status == 'delivered') {
      bg = const Color(0xFFD1FAE5);
      fg = const Color(0xFF065F46);
    } else if (status == 'missed') {
      bg = const Color(0xFFFFE4E6);
      fg = const Color(0xFFBE123C);
    } else if (status == 'holiday') {
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF0369A1);
    }
    return Tooltip(
      message: '$date — $status',
      child: Container(
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.black12)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$dayNum', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
            if (status == 'delivered')
              Text('${qty % 1 == 0 ? qty.toStringAsFixed(0) : qty}L',
                  style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.w600, color: fg)),
          ],
        ),
      ),
    );
  }

  Widget _legend(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2), border: Border.all(color: Colors.black12))),
          const SizedBox(width: 4),
          Text(label, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
        ],
      );
}

// ---------------------------------------------------------------------------
// History sheet — real timeline from client master + deliveries + bills +
// payments (newest first), no fake events.
// ---------------------------------------------------------------------------
class _ClientHistorySheet extends StatefulWidget {
  final Map<String, dynamic> client;
  final String lang;

  const _ClientHistorySheet({required this.client, required this.lang});

  @override
  State<_ClientHistorySheet> createState() => _ClientHistorySheetState();
}

class _ClientHistorySheetState extends State<_ClientHistorySheet> {
  bool _loading = true;
  final List<_HistEvent> _events = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = strOf(widget.client, ['id']);
    final results = await Future.wait([
      ApiService.getMilkSellerDeliveries(clientId: id),
      ApiService.getMilkSellerBills(clientId: id),
    ]);
    if (!mounted) return;
    final deliveries = results[0];
    final bills = results[1];
    final ev = <_HistEvent>[];

    final created = strOf(widget.client, ['createdAt'], strOf(widget.client, ['startDate']));
    final qty = numOf(widget.client, ['defaultQuantityLiters']) ?? 0;
    final rate = numOf(widget.client, ['ratePerLiter']) ?? 0;
    ev.add(_HistEvent(
      sortIso: created,
      icon: Icons.person_add_alt_1_rounded,
      color: const Color(0xFF047857),
      title: 'Client added',
      subtitle: '${strOf(widget.client, ['deliverySlot'], 'Morning')} · ${strOf(widget.client, ['milkType'], 'Cow')} · default ${qty % 1 == 0 ? qty.toStringAsFixed(0) : qty} L · ₹${rate % 1 == 0 ? rate.toStringAsFixed(0) : rate}/L',
    ));

    for (final d in deliveries) {
      final st = strOf(d, ['status'], 'delivered').toLowerCase();
      final qtyL = numOf(d, ['quantityLiters']) ?? 0;
      final amt = numOf(d, ['amountRupees']) ?? 0;
      final note = strOf(d, ['note']);
      final stLabel = st == 'delivered' ? 'Delivered' : (st == 'missed' ? 'Missed' : (st == 'holiday' ? 'Holiday' : st));
      ev.add(_HistEvent(
        sortIso: '${strOf(d, ['date'])}T${strOf(d, ['createdAt'])}',
        icon: st == 'delivered' ? Icons.local_shipping_rounded : Icons.event_busy_rounded,
        color: st == 'delivered' ? const Color(0xFF047857) : (st == 'missed' ? const Color(0xFFB91C1C) : const Color(0xFF0369A1)),
        title: '$stLabel — ${strOf(d, ['date'], '—')}',
        subtitle: '${st == 'delivered' ? '${qtyL % 1 == 0 ? qtyL.toStringAsFixed(0) : qtyL} L · ₹${amt % 1 == 0 ? amt.toStringAsFixed(0) : amt}' : stLabel}${note.isNotEmpty ? ' · $note' : ''}',
      ));
    }

    for (final b in bills) {
      final total = milkBillTotalFromMap(b);
      ev.add(_HistEvent(
        sortIso: strOf(b, ['generatedAt'], strOf(b, ['createdAt'])),
        icon: Icons.receipt_long_rounded,
        color: const Color(0xFF0369A1),
        title: 'Bill — ${strOf(b, ['month'], '—')}',
        subtitle: '₹${total % 1 == 0 ? total.toStringAsFixed(0) : total} · ${strOf(b, ['status'], 'draft')}',
      ));
      if (strOf(b, ['sentAt']).isNotEmpty) {
        ev.add(_HistEvent(
          sortIso: strOf(b, ['sentAt']),
          icon: Icons.send_rounded,
          color: const Color(0xFF0284C7),
          title: 'Bill sent',
          subtitle: 'Month ${strOf(b, ['month'], '—')}',
        ));
      }
      if (b['payments'] is List) {
        for (final p in (b['payments'] as List).whereType<Map>()) {
          final pm = Map<String, dynamic>.from(p);
          final amt = numOf(pm, ['amount', 'amountRupees']) ?? 0;
          ev.add(_HistEvent(
            sortIso: strOf(pm, ['paidAt', 'createdAt']),
            icon: Icons.currency_rupee_rounded,
            color: const Color(0xFF047857),
            title: 'Payment recorded — ₹${amt % 1 == 0 ? amt.toStringAsFixed(0) : amt}',
            subtitle: strOf(pm, ['method'], 'cash'),
          ));
        }
      }
    }

    final st = strOf(widget.client, ['status'], 'active').toLowerCase();
    if (st != 'active') {
      ev.add(_HistEvent(
        sortIso: strOf(widget.client, ['archivedAt', 'updatedAt']),
        icon: Icons.archive_outlined,
        color: const Color(0xFF64748B),
        title: 'Client archived',
        subtitle: 'Archived clients stay in history',
      ));
    }

    ev.sort((a, b) => b.sortIso.compareTo(a.sortIso));
    setState(() {
      _events
        ..clear()
        ..addAll(ev);
      _loading = false;
    });
  }

  static num milkBillTotalFromMap(Map<String, dynamic> b) {
    final s = b['summary'];
    if (s is Map) {
      final v = numOf(Map<String, dynamic>.from(s), ['totalRupees']);
      if (v != null) return v;
    }
    return numOf(b, ['totalRupees']) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final name = strOf(widget.client, ['name'], 'Client');
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
            child: Row(
              children: [
                Expanded(child: Text('History — $name', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)))),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, size: 20)),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: _loading
                ? const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: Color(0xFFC68A00))))
                : _events.isEmpty
                    ? const Padding(padding: EdgeInsets.all(24), child: Text('No history yet.'))
                    : ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        itemCount: _events.length,
                        itemBuilder: (_, i) {
                          final e = _events[i];
                          final dateShort = e.sortIso.length >= 10 ? e.sortIso.substring(0, 10) : '';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(color: e.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                                  child: Icon(e.icon, size: 17, color: e.color),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(e.title, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                                      const SizedBox(height: 2),
                                      Text(e.subtitle, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
                                    ],
                                  ),
                                ),
                                if (dateShort.isNotEmpty)
                                  Text(dateShort, style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF94A3B8))),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _HistEvent {
  final String sortIso;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _HistEvent({
    required this.sortIso,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });
}
