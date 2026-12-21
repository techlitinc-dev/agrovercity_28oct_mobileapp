// ==========================================================================
// DAY PUNCH VIEW — Punch Sheet daily customer register (milk-seller store)
// One saved record per active customer per day on /v1/milk-seller/deliveries
// (milk-seller store — native statuses delivered/missed/holiday, quantityLiters,
// note; POST /deliveries upserts by client+date; POST /deliveries/bulk upserts
// with {date, markUnlistedMissed, entries}). Not KYC-gated.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'milk_route_observer.dart';

class _RowDraft {
  _RowDraft({
    required this.status,
    required String qty,
    required String note,
    required this.include,
  }) : qtyCtrl = TextEditingController(text: qty),
       noteCtrl = TextEditingController(text: note) {
    initialSnapshot = snapshot();
  }

  String status; // delivered | missed | holiday
  final TextEditingController qtyCtrl;
  final TextEditingController noteCtrl;
  bool include; // ticked for bulk Save (not part of edit-dirty fingerprint)
  late String initialSnapshot;

  String snapshot() => '$status|${qtyCtrl.text.trim()}|${noteCtrl.text.trim()}';
  bool get isDirty => snapshot() != initialSnapshot;

  void markClean() => initialSnapshot = snapshot();

  void dispose() {
    qtyCtrl.dispose();
    noteCtrl.dispose();
  }
}

class DayPunchView extends StatefulWidget {
  final String lang;
  final VoidCallback? onGoToBills;

  const DayPunchView({super.key, this.lang = 'en', this.onGoToBills});

  @override
  State<DayPunchView> createState() => _DayPunchViewState();
}

class _DayPunchViewState extends State<DayPunchView> implements RouteAware {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  late String _date; // YYYY-MM-DD
  List<Map<String, dynamic>> _clients = []; // active mcl_ clients
  List<Map<String, dynamic>> _dayRows = []; // server-saved rows for _date
  Map<String, Map<String, dynamic>> _savedByClient = {};
  final Map<String, _RowDraft> _drafts = {};

  final _searchCtrl = TextEditingController();
  String _statusFilter = 'all'; // all | delivered | missed | holiday
  String _savedFilter = 'all'; // all | saved | unsaved
  bool _markUnlistedMissed = false;
  bool _showMoreOptions = false;
  final Set<String> _noteOpen = {};

  String? _busyRowId;
  bool _savingBulk = false;
  String? _bannerError;
  final Map<String, String> _rowErrors = {};
  ModalRoute? _route;

  @override
  void initState() {
    super.initState();
    _date = _isoDay(DateTime.now());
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
    for (final d in _drafts.values) {
      d.dispose();
    }
    _searchCtrl.dispose();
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
    if (mounted) {
      ApiService.syncMilkVendorClientsToSeller().whenComplete(() {
        if (mounted) _load(preserveDirty: true);
      });
    }
  }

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

  String _money(num v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  String _normStatus(dynamic raw) {
    final s = (raw ?? 'delivered').toString().toLowerCase();
    if (s == 'missed' || s == 'holiday') return s;
    return 'delivered';
  }

  _RowDraft _buildDraftFromServer(
    Map<String, dynamic> c,
    Map<String, dynamic>? saved, {
    bool? keepInclude,
  }) {
    final status = saved != null ? _normStatus(saved['status']) : 'delivered';
    final clientDefaultQty = numOf(c, ['defaultQuantityLiters']) ?? 0;
    final qty = saved != null && status == 'delivered'
        ? (numOf(saved, ['quantityLiters']) ?? clientDefaultQty)
        : clientDefaultQty;
    final note = saved != null ? strOf(saved, ['note']) : '';
    final d = _RowDraft(
      status: status,
      qty: _qtyStr(qty),
      note: note,
      include: keepInclude ?? true,
    );
    d.markClean();
    return d;
  }

  Future<void> _load({
    Set<String> forceFresh = const {},
    bool preserveDirty = false,
  }) async {
    if (mounted) setState(() => _loading = true);
    await ApiService.syncMilkVendorClientsToSeller();
    final results = await Future.wait([
      ApiService.getMilkSellerClients(),
      ApiService.getMilkSellerDeliveries(fromDate: _date, toDate: _date),
    ]);
    if (!mounted) return;
    final clients = results[0];
    final rows = results[1];
    final savedMap = <String, Map<String, dynamic>>{};
    for (final r in rows) {
      final cid = strOf(r, ['clientId']);
      if (cid.isNotEmpty) savedMap[cid] = r;
    }

    final toDispose = <_RowDraft>[];
    final nextDrafts = <String, _RowDraft>{};
    for (final c in clients) {
      final cid = strOf(c, ['id']);
      final old = _drafts[cid];
      final keepOld =
          preserveDirty &&
          old != null &&
          !forceFresh.contains(cid) &&
          old.isDirty;
      if (keepOld) {
        nextDrafts[cid] = old;
      } else {
        nextDrafts[cid] = _buildDraftFromServer(
          c,
          savedMap[cid],
          keepInclude: old?.include,
        );
        if (old != null) toDispose.add(old);
      }
    }
    for (final entry in _drafts.entries) {
      if (!nextDrafts.containsKey(entry.key)) toDispose.add(entry.value);
    }
    setState(() {
      _clients = clients;
      _dayRows = rows;
      _savedByClient = savedMap;
      _drafts
        ..clear()
        ..addAll(nextDrafts);
      _loading = false;
      _bannerError = null;
    });
    if (toDispose.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final d in toDispose) {
          d.dispose();
        }
      });
    }
  }

  List<Map<String, dynamic>> get _visibleClients {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _clients.where((c) {
      final cid = strOf(c, ['id']);
      final d = _drafts[cid];
      if (d == null) return false;
      if (q.isNotEmpty) {
        final hay =
            '${strOf(c, ['name'])} ${strOf(c, ['phone'])} ${strOf(c, ['address'])}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      if (_statusFilter != 'all' && d.status != _statusFilter) return false;
      final saved = _savedByClient[cid];
      final isSavedClean = saved != null && !d.isDirty;
      if (_savedFilter == 'saved' && !isSavedClean) return false;
      if (_savedFilter == 'unsaved' && isSavedClean) return false;
      return true;
    }).toList();
  }

  List<Map<String, dynamic>> get _tickedClients => _clients
      .where((c) => _drafts[strOf(c, ['id'])]?.include == true)
      .toList();

  num? _parseValidQtyOrError(String cid, _RowDraft d) {
    if (d.status != 'delivered') {
      _rowErrors.remove(cid);
      return null;
    }
    final txt = d.qtyCtrl.text.trim();
    if (txt.isEmpty) {
      _rowErrors.remove(cid);
      return null;
    }
    final q = num.tryParse(txt);
    if (q == null || q <= 0 || q > 100) {
      _rowErrors[cid] = trLang(
        widget.lang,
        'Liters must be more than 0 (max 100) — or leave blank for default.',
        'लीटर 0 से अधिक (अधिकतम 100) — या डिफ़ॉल्ट के लिए खाली छोड़ें।',
        'लिटर 0 पेक्षा जास्त (जास्तीत जास्त 100) — किंवा डिफॉल्टसाठी रिकामे सोडा.',
      );
      return null;
    }
    _rowErrors.remove(cid);
    return q;
  }

  Map<String, dynamic> _payloadFor(Map<String, dynamic> c, _RowDraft d) {
    final cid = strOf(c, ['id']);
    final payload = <String, dynamic>{
      'clientId': cid,
      'date': _date,
      'status': d.status,
      'note': d.noteCtrl.text.trim(),
    };
    if (d.status == 'delivered' && d.qtyCtrl.text.trim().isNotEmpty) {
      payload['quantityLiters'] = num.parse(d.qtyCtrl.text.trim());
    }
    return payload;
  }

  bool _rowHasError(_RowDraft d) =>
      d.status == 'delivered' &&
      d.qtyCtrl.text.trim().isNotEmpty &&
      (num.tryParse(d.qtyCtrl.text.trim()) == null ||
          num.parse(d.qtyCtrl.text.trim()) <= 0 ||
          num.parse(d.qtyCtrl.text.trim()) > 100);

  Future<void> _saveRow(Map<String, dynamic> c) async {
    final cid = strOf(c, ['id']);
    final d = _drafts[cid];
    if (d == null || _busyRowId != null || _savingBulk) return;
    if (_rowHasError(d)) {
      setState(() {
        _parseValidQtyOrError(cid, d);
      });
      return;
    }
    setState(() {
      _busyRowId = cid;
      _rowErrors.remove(cid);
      _bannerError = null;
    });
    try {
      await ApiService.recordMilkSellerDelivery(_payloadFor(c, d));
      await _load(forceFresh: {cid}, preserveDirty: true);
      if (mounted) {
        farmerToast(
          context,
          'Record saved for ${strOf(c, ['name'], cid)}.',
          const Color(0xFF047857),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _rowErrors[cid] = e.message);
      }
    } finally {
      if (mounted) setState(() => _busyRowId = null);
    }
  }

  Future<void> _saveBulk() async {
    if (_savingBulk || _busyRowId != null) return;
    final ticked = _tickedClients;
    if (ticked.isEmpty) {
      setState(
        () => _bannerError = trLang(
          widget.lang,
          'Tick at least one customer to include in bulk save (or use per-row Save).',
          'समूह सहेजने के लिए कम से कम एक ग्राहक चुनें।',
          'समूह जतनासाठी किमान एक ग्राहक निवडा.',
        ),
      );
      return;
    }
    _rowErrors.clear();
    var hasError = false;
    for (final c in ticked) {
      final cid = strOf(c, ['id']);
      final d = _drafts[cid]!;
      if (_rowHasError(d)) {
        _parseValidQtyOrError(cid, d);
        hasError = true;
      }
    }
    if (hasError) {
      setState(
        () => _bannerError = trLang(
          widget.lang,
          'Fix the highlighted customer quantities before saving.',
          'सहेजने से पहले चिह्नित ग्राहक मात्राएँ सुधारें।',
          'जतन करण्यापूर्वी चिन्हांकित ग्राहक मात्रा दुरुस्त करा.',
        ),
      );
      return;
    }

    setState(() {
      _savingBulk = true;
      _bannerError = null;
    });
    final entries = [
      for (final c in ticked)
        _payloadFor(c, _drafts[strOf(c, ['id'])]!)..remove('date'),
    ];
    try {
      final res = await ApiService.bulkRecordMilkSellerDeliveries(
        date: _date,
        markUnlistedMissed: _markUnlistedMissed,
        entries: entries,
      );
      await _load();
      if (mounted) {
        final cCount = res['created'] ?? 0;
        final uCount = res['updated'] ?? 0;
        farmerToast(
          context,
          'Bulk saved ${entries.length} entries (created $cCount, updated $uCount).',
          const Color(0xFF047857),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _bannerError = e.message);
    } finally {
      if (mounted) setState(() => _savingBulk = false);
    }
  }

  Future<void> _changeDate(String newIso) async {
    if (newIso == _date) return;
    final dirtyCount = _drafts.values.where((d) => d.isDirty).length;
    if (dirtyCount > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            trLang(
              widget.lang,
              'Discard unsaved changes?',
              'असहेजे बदल हटाएं?',
              'न जतवलेले बदल हटवायचे?',
            ),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Text(
            trLang(
              widget.lang,
              '$dirtyCount customer row(s) have unsaved edits on ${_mmddyyyy(_date)}. Switching date will lose them unless saved first.',
              '$dirtyCount ग्राहक पंक्तियों में असहेजे बदल हैं। तारीख बदलने पर वे खो जाएंगे।',
              '$dirtyCount ग्राहक ओळींमध्ये न जतवलेले बदल आहेत. तारीख बदलल्यास ते हारतील.',
            ),
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: const Color(0xFF475569),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Stay', 'रहें', 'थांबा')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                trLang(
                  widget.lang,
                  'Discard & switch',
                  'बदल हटाकर बदलें',
                  'हटवून बदला',
                ),
              ),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    _date = newIso;
    _rowErrors.clear();
    await _load();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date) ?? now,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) await _changeDate(_isoDay(picked));
  }

  Future<void> _stepDay(int delta) async {
    final cur = DateTime.tryParse(_date) ?? DateTime.now();
    await _changeDate(_isoDay(cur.add(Duration(days: delta))));
  }

  void _markAllDelivered() {
    setState(() {
      for (final c in _visibleClients) {
        final cid = strOf(c, ['id']);
        final d = _drafts[cid];
        if (d == null) continue;
        d.status = 'delivered';
        d.qtyCtrl.text = _qtyStr(numOf(c, ['defaultQuantityLiters']) ?? 0);
        d.include = true;
      }
      _bannerError = null;
    });
  }

  void _resetEdits() {
    setState(() {
      for (final c in _clients) {
        final cid = strOf(c, ['id']);
        final old = _drafts[cid];
        if (old == null || !old.isDirty) continue;
        final fresh = _buildDraftFromServer(
          c,
          _savedByClient[cid],
          keepInclude: old.include,
        );
        _drafts[cid] = fresh;
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    });
  }

  Widget _miniStat(String label, String value) {
    return Expanded(
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: _accent)),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
          ],
        ),
      ),
    );
  }

  InputDecoration _compactDeco(String label, {IconData? icon, String? hint}) {
    return farmerInputDeco(label, icon: icon, hint: hint).copyWith(
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    var delivered = 0, missed = 0, holiday = 0;
    num liters = 0, amount = 0;
    for (final r in _dayRows) {
      final st = strOf(r, ['status']);
      if (st == 'delivered') {
        delivered++;
        liters += numOf(r, ['quantityLiters']) ?? 0;
        amount += numOf(r, ['amountRupees']) ?? 0;
      } else if (st == 'missed') {
        missed++;
      } else if (st == 'holiday') {
        holiday++;
      }
    }
    final unsavedLocalCount = _drafts.values.where((d) => d.isDirty).length;
    final tickedCount = _tickedClients.length;
    final visible = _visibleClients;
    final activeFilterCount = (_statusFilter != 'all' ? 1 : 0) +
        (_savedFilter != 'all' ? 1 : 0) +
        (_markUnlistedMissed ? 1 : 0);

    return RefreshIndicator(
      onRefresh: _load,
      color: _accent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            farmerCard(
              borderColor: _accent.withValues(alpha: 0.3),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous day',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _stepDay(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: SizedBox(
                          height: 42,
                          child: InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(10),
                            child: InputDecorator(
                              decoration: _compactDeco(
                                trLang(widget.lang, 'Date *', 'तारीख *', 'तारीख *'),
                                icon: Icons.calendar_month_rounded,
                              ),
                              child: Text(
                                _mmddyyyy(_date),
                                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next day',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _stepDay(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _miniStat(trLang(widget.lang, 'Saved rows', 'सहेजे गए', 'जतवलेले'), '${_savedByClient.length}/${_clients.length}'),
                      const SizedBox(width: 8),
                      _miniStat(trLang(widget.lang, 'Liters', 'लीटर', 'लिटर'), '${_qtyStr(liters)} L'),
                      const SizedBox(width: 8),
                      _miniStat(trLang(widget.lang, 'Amount', 'राशि', 'रक्कम'), '₹${_money(amount)}'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Delivered $delivered · Missed $missed · Holiday $holiday${unsavedLocalCount > 0 ? ' · $unsavedLocalCount unsaved' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                        ),
                      ),
                      InkWell(
                        key: const ValueKey('dayPunchMoreOptions'),
                        onTap: () => setState(() => _showMoreOptions = !_showMoreOptions),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'More options${activeFilterCount > 0 ? ' ($activeFilterCount)' : ''}',
                                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: _accent),
                              ),
                              Icon(_showMoreOptions ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                                  size: 16, color: _accent),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_showMoreOptions) ...[
                    const Divider(height: 14, color: Color(0xFFF1F5F9)),
                    DropdownButtonFormField<String>(
                      initialValue: _statusFilter,
                      isExpanded: true,
                      decoration: _compactDeco(
                        trLang(widget.lang, 'Filter by status', 'स्थिति फ़िल्टर', 'स्थिती फिल्टर'),
                      ),
                      items: [
                        DropdownMenuItem(value: 'all', child: Text('All statuses', style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'delivered', child: Text('Delivered', style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'missed', child: Text('Missed', style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'holiday', child: Text('Holiday', style: GoogleFonts.inter(fontSize: 12))),
                      ],
                      onChanged: (v) => setState(() => _statusFilter = v ?? 'all'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _savedFilter,
                      isExpanded: true,
                      decoration: _compactDeco(
                        trLang(widget.lang, 'Filter by save state', 'सहेजने की स्थिति', 'जतन स्थिती'),
                      ),
                      items: [
                        DropdownMenuItem(value: 'all', child: Text('All save states', style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'saved', child: Text('Saved only', style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'unsaved', child: Text('Not fully saved', style: GoogleFonts.inter(fontSize: 12))),
                      ],
                      onChanged: (v) => setState(() => _savedFilter = v ?? 'all'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 40,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF047857),
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                              ),
                              onPressed: _markAllDelivered,
                              icon: const Icon(Icons.done_all_rounded, size: 15),
                              label: Text('Mark all Delivered',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 40,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF475569),
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                              ),
                              onPressed: _resetEdits,
                              child: Text('Reset edits',
                                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    InkWell(
                      onTap: () => setState(() => _markUnlistedMissed = !_markUnlistedMissed),
                      child: Row(
                        children: [
                          Checkbox(
                            value: _markUnlistedMissed,
                            visualDensity: VisualDensity.compact,
                            activeColor: _accent,
                            onChanged: (v) => setState(() => _markUnlistedMissed = v ?? false),
                          ),
                          Expanded(
                            child: Text(
                              'Mark unlisted clients as missed',
                              style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF334155)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('dayPunchSearch'),
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: _compactDeco(
                trLang(widget.lang, 'Search by customer name', 'ग्राहक के नाम से खोजें', 'ग्राहक नावाने शोधा'),
                icon: Icons.search_rounded,
                hint: 'Name / phone / area',
              ),
            ),
            const SizedBox(height: 8),
            if (_bannerError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _bannerError!,
                  style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700, fontWeight: FontWeight.w600),
                ),
              ),
            SizedBox(
              height: 44,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _loading || _savingBulk || _busyRowId != null ? null : _saveBulk,
                icon: _savingBulk
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save_rounded, size: 17),
                label: Text(
                  _savingBulk ? 'Saving…' : 'Save $tickedCount Entries',
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$tickedCount of ${_clients.length} ticked',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                ),
                if (widget.onGoToBills != null)
                  TextButton(
                    onPressed: widget.onGoToBills,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    child: Text('Go to Bills',
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: _accent)),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator(color: _accent)),
              )
            else if (_clients.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No active customers yet — add customers in Clients first.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
                ),
              )
            else if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No customers match these filters.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
                ),
              )
            else
              for (final c in visible) _buildCustomerRow(c),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerRow(Map<String, dynamic> c) {
    final cid = strOf(c, ['id']);
    final d = _drafts[cid];
    if (d == null) return const SizedBox.shrink();
    final saved = _savedByClient[cid];
    final badgeText = saved == null
        ? 'Not saved'
        : d.isDirty
            ? 'Unsaved changes'
            : 'Saved';
    final badgeColor = saved == null
        ? const Color(0xFF64748B)
        : d.isDirty
            ? const Color(0xFFB45309)
            : const Color(0xFF047857);

    final name = strOf(c, ['name'], '—');
    final qtyPreview =
        num.tryParse(d.qtyCtrl.text.trim()) ?? (numOf(c, ['defaultQuantityLiters']) ?? 0);
    final rate = numOf(c, ['ratePerLiter']) ?? 0;
    final previewAmount = d.status == 'delivered' ? qtyPreview * rate : 0;
    final showNote = _noteOpen.contains(cid) || d.noteCtrl.text.trim().isNotEmpty;

    return KeyedSubtree(
      key: ValueKey('dayRow_$cid'),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: farmerCard(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          borderColor: _accent.withValues(alpha: 0.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: Checkbox(
                      value: d.include,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      activeColor: _accent,
                      onChanged: (v) => setState(() => d.include = v ?? true),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${_qtyStr(numOf(c, ['defaultQuantityLiters']) ?? 0)} L def · ₹${_money(d.status == 'delivered' ? previewAmount : 0)}',
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  farmerStatusChip(badgeText, badgeColor),
                  IconButton(
                    key: ValueKey('dayNoteToggle_$cid'),
                    tooltip: 'Note',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() {
                      if (_noteOpen.contains(cid)) {
                        _noteOpen.remove(cid);
                      } else {
                        _noteOpen.add(cid);
                      }
                    }),
                    icon: Icon(Icons.notes_rounded, size: 17, color: showNote ? _accent : const Color(0xFF94A3B8)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 11,
                    child: DropdownButtonFormField<String>(
                      initialValue: d.status,
                      isExpanded: true,
                      decoration: _compactDeco(trLang(widget.lang, 'Status', 'स्थिति', 'स्थिती')),
                      items: [
                        DropdownMenuItem(value: 'delivered', child: Text('Delivered', style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'missed', child: Text('Missed', style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'holiday', child: Text('Holiday', style: GoogleFonts.inter(fontSize: 12))),
                      ],
                      onChanged: (v) => setState(() => d.status = v ?? 'delivered'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 8,
                    child: TextField(
                      controller: d.qtyCtrl,
                      enabled: d.status == 'delivered',
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: GoogleFonts.inter(fontSize: 12.5),
                      decoration: _compactDeco('Liters', hint: 'Default'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 66,
                    height: 42,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _busyRowId == cid || _savingBulk ? null : () => _saveRow(c),
                      child: Text(_busyRowId == cid ? '…' : 'Save',
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
              if (showNote) ...[
                const SizedBox(height: 8),
                TextField(
                  key: ValueKey('dayNoteField_$cid'),
                  controller: d.noteCtrl,
                  onChanged: (_) => setState(() {}),
                  style: GoogleFonts.inter(fontSize: 12),
                  decoration: _compactDeco('Note'),
                ),
              ],
              if (saved != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Server: ${strOf(saved, ['status'])} · ${_qtyStr(numOf(saved, ['quantityLiters']) ?? 0)} L · ₹${_money(numOf(saved, ['amountRupees']) ?? 0)}',
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                  ),
                ),
              if (_rowErrors[cid] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _rowErrors[cid]!,
                    style: GoogleFonts.inter(fontSize: 11, color: Colors.red.shade700),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
