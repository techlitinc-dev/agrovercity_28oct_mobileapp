// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Todays Schedule / Vendor Desk
// Web parity: /milkSeller/vendor (VendorDesk) — 2026-12-19 (user decision):
// the desk keeps TWO tabs only:
//   · Today — date (Today = MM/DD/YYYY) + Morning/Evening shift + Refresh,
//     Scheduled / Delivered / Milk delivered / Collection value chips and
//     the per-client punch rows with the idempotent Save Day bulk CTA
//   · Settings — business profile + billing defaults → PUT /profile (MV3)
// (the Clients / Bills / Milk & Rates tabs were removed from the desk — the
// pages themselves stay: dashboard go-to grid, landing services, persona
// router and dev routes all still open them)
// API: /today?date&shift (MV1), clients (MV4), profile (MV3).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class TodaysSchedulePage extends StatefulWidget {
  final String lang;
  const TodaysSchedulePage({super.key, this.lang = 'en'});

  @override
  State<TodaysSchedulePage> createState() => _TodaysSchedulePageState();
}

class _TodaysSchedulePageState extends State<TodaysSchedulePage> {
  static const Color _accent = Color(0xFFC68A00);

  int _tab = 0;
  // The header refresh button reloads whichever tab is active.
  final GlobalKey<_TodayTabState> _todayKey = GlobalKey<_TodayTabState>();

  @override
  Widget build(BuildContext context) {
    final tabs = [
      trLang(widget.lang, 'Today', 'आज', 'आज'),
      trLang(widget.lang, 'Settings', 'सेटिंग', 'सेटिंग'),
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
                ? _TodayTab(key: _todayKey, lang: widget.lang)
                : _SettingsTab(lang: widget.lang),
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
                child: const Icon(Icons.event_note_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Todays Schedule', 'आज की सूची', 'आजची यादी'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Milk Vendor desk', 'दूध विक्रेता डेस्क', 'दूध विक्रेता डेस्क'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              FarmerRefreshButton(
                onRefresh: () async {
                  await _todayKey.currentState?.reload();
                },
                lang: widget.lang,
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Today tab — the daily delivery run (website TodayTab parity)
// ---------------------------------------------------------------------------
class _TodayTab extends StatefulWidget {
  final String lang;
  const _TodayTab({super.key, required this.lang});

  @override
  State<_TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<_TodayTab> {
  static const Color _accent = Color(0xFFC68A00);

  /// Header refresh hook (the host page's top refresh button).
  Future<void> reload() => _load();

  String get _lang => widget.lang;

  bool _loading = true;
  String _date = '';
  String _shift = 'morning';
  bool _shiftChosen = false; // 2026-12-19: once the user picks a shift, the
  // profile default must not override it on reload (the old _load reset it).
  String _statusFilter = 'all'; // 2026-12-19: All / Active / Paused / Deactivated
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _clients = [];
  final Map<String, double> _litres = {};
  final Set<String> _saved = {};
  final Set<String> _skipped = {};
  final Map<String, String> _entryIds = {}; // clientId → delivery entryId
  final Map<String, String> _productIds = {}; // clientId → productId
  final Map<String, num> _rates = {}; // clientId → ratePaisaPerUnit
  final Map<String, String> _statuses = {}; // clientId → status
  String? _busyId;
  bool _savingDay = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = '${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}/${now.year}';
    _load();
  }

  String _isoDate() {
    final p = _date.split('/');
    return '${p[2]}-${p[0]}-${p[1]}';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final profile = await ApiService.getMilkVendorProfile();
    if (!_shiftChosen && mounted) {
      _shift = strOf(profile, ['defaultShift'], 'morning');
    }
    final results = await Future.wait([
      ApiService.getMilkToday(date: _isoDate(), shift: _shift),
      // status=all: server default is active-only, which hid paused/inactive
      // clients from the All/Paused/Deactivated filter pills (2026-12-21 fix).
      ApiService.getMilkClients(status: 'all'),
    ]);
    if (!mounted) return;
    final today = results[0] as Map<String, dynamic>;
    // Per-client day rows from the server carry the authoritative product,
    // resolved rate, saved state (entryId) and skipped/delivered status.
    final dayRows = <String, Map<String, dynamic>>{};
    for (final r in [
      if (today['rows'] is List) ...(today['rows'] as List).whereType<Map>(),
      if (today['rows'] is! List && today['deliveries'] is List) ...(today['deliveries'] as List).whereType<Map>(),
      if (today['data'] is List) ...(today['data'] as List).whereType<Map>(),
    ]) {
      final row = Map<String, dynamic>.from(r);
      dayRows[strOf(row, ['clientId'])] = row;
    }
    final clients = results[1] as List<Map<String, dynamic>>;
    setState(() {
      _summary = today['summary'] is Map
          ? Map<String, dynamic>.from(today['summary'] as Map)
          : <String, dynamic>{};
      _clients = clients;
      _saved.clear();
      _skipped.clear();
      _litres.clear();
      _entryIds.clear();
      _productIds.clear();
      _rates.clear();
      _statuses.clear();
      for (final c in clients) {
        final id = strOf(c, ['id', 'clientId']);
        _statuses[id] = c['status']?.toString() ?? 'active';
        final day = dayRows[id];
        final productId = strOf(day ?? {}, ['productId']).isNotEmpty
            ? strOf(day ?? {}, ['productId'])
            : strOf(c, ['defaultProductId']);
        if (productId.isNotEmpty) _productIds[id] = productId;
        final rate = numOf(day ?? {}, ['resolvedRatePaisaPerUnit']) ??
            numOf(c, ['ratePaisaPerUnit']);
        if (rate != null) _rates[id] = rate;
        final entryId = strOf(day ?? {}, ['entryId']);
        final rowStatus = strOf(day ?? {}, ['status']);
        if (entryId.isNotEmpty) _entryIds[id] = entryId;
        if (rowStatus == 'skipped') {
          _skipped.add(id);
          _litres[id] = 0;
        } else if (entryId.isNotEmpty || rowStatus == 'delivered') {
          _saved.add(id);
          _litres[id] = (numOf(day ?? {}, ['quantityMilliLitres']) ?? 0) / 1000;
        } else {
          _litres[id] = numOf(c, ['defaultLiters', 'defaultQuantityLiters'])?.toDouble() ?? 0;
        }
      }
      _loading = false;
    });
  }

  Future<void> _pickDate() async {
    final p = _date.split('/');
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(int.parse(p[2]), int.parse(p[0]), int.parse(p[1])),
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _date =
          '${picked.month.toString().padLeft(2, '0')}/${picked.day.toString().padLeft(2, '0')}/${picked.year}');
      await _load();
    }
  }

  /// Delivery save contract (live-verified 2026-12-19): quantityMilliLitres
  /// (liters is ignored), productId from the vendor's own products, and a
  /// rate — explicit ratePaisaPerUnit here (resolved from the day row).
  Future<void> _saveRow(String clientId) async {
    if (_statuses[clientId] != 'active') return; // paused/deactivated are read-only
    final liters = _litres[clientId] ?? 0;
    final productId = _productIds[clientId] ?? '';
    final rate = _rates[clientId];
    if (productId.isEmpty) {
      farmerToast(
        context,
        trLang(_lang, 'This client has no product — edit the client to set one first.',
            'इस ग्राहक का कोई उत्पाद नहीं — पहले ग्राहक संपादित कर उत्पाद चुनें।', 'या ग्राहकाकडे उत्पाद नाही — आधी ग्राहक सुधारून उत्पाद निवडा.'),
        Colors.red.shade700,
      );
      return;
    }
    if (rate == null) {
      farmerToast(
        context,
        trLang(_lang, 'No rate found — set a rate in Milk & Rates first.',
            'कोई भाव नहीं — पहले दूध व भाव में भाव तय करें।', 'भाव सापडला नाही — आधी दूध व भावमध्ये भाव ठरवा.'),
        Colors.red.shade700,
      );
      return;
    }
    setState(() => _busyId = clientId);
    try {
      final entryId = _entryIds[clientId];
      if (entryId != null) {
        // Already saved today → update via the correction PATCH
        // (a re-POST would 409 DUPLICATE_DELIVERY).
        await ApiService.correctMilkDelivery(entryId, {
          'quantityMilliLitres': (liters * 1000).round(),
          'ratePaisaPerUnit': rate,
          'correctionReason': 'quantity updated',
        });
      } else {
        final newId = await ApiService.addMilkDelivery({
          'clientId': clientId,
          'date': _isoDate(),
          'shift': _shift,
          'productId': productId,
          'quantityMilliLitres': (liters * 1000).round(),
          'ratePaisaPerUnit': rate,
        });
        if (newId.isNotEmpty) _entryIds[clientId] = newId;
      }
      if (mounted) {
        setState(() => _saved.add(clientId));
        farmerToast(
          context,
          trLang(_lang, entryId != null ? 'Delivery updated.' : 'Delivery saved.',
              entryId != null ? 'डिलीवरी अपडेट हुई।' : 'डिलीवरी सहेजी गई।',
              entryId != null ? 'डिलिव्हरी अपडेट झाली.' : 'डिलिव्हरी जतन झाली.'),
          _accent,
        );
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// Skip the client for this date/shift (server status 'skipped').
  Future<void> _skipRow(String clientId) async {
    final productId = _productIds[clientId] ?? '';
    setState(() => _busyId = clientId);
    try {
      await ApiService.addMilkDelivery({
        'clientId': clientId,
        'date': _isoDate(),
        'shift': _shift,
        if (productId.isNotEmpty) 'productId': productId,
        'quantityMilliLitres': 0,
        'status': 'skipped',
      });
      if (mounted) {
        setState(() => _skipped.add(clientId));
        farmerToast(
          context,
          trLang(_lang, 'Client skipped for today.', 'आज के लिए ग्राहक छोड़ा गया।', 'आजसाठी ग्राहक वगळला.'),
          const Color(0xFF64748B),
        );
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// 2026-12-19 status filter (All / Active / Paused / Deactivated); 2026-12-21
  /// fix: deactivated clients carry server status 'inactive' (not 'deactivated').
  List<Map<String, dynamic>> get _visibleClients => _clients.where((c) {
        final s = _statuses[strOf(c, ['id', 'clientId'])] ?? 'active';
        return _statusFilter == 'all' ||
            (_statusFilter == 'active' && s == 'active') ||
            (_statusFilter == 'paused' && s == 'paused') ||
            (_statusFilter == 'deactivated' && (s == 'inactive' || s == 'deactivated'));
      }).toList();

  bool _isActive(Map<String, dynamic> c) =>
      (_statuses[strOf(c, ['id', 'clientId'])] ?? 'active') == 'active';

  Future<void> _saveDay() async {
    final pending = _clients
        .where((c) =>
            _isActive(c) &&
            !_saved.contains(strOf(c, ['id', 'clientId'])) &&
            !_skipped.contains(strOf(c, ['id', 'clientId'])))
        .toList();
    if (pending.isEmpty) {
      farmerToast(
        context,
        trLang(_lang, 'All deliveries already saved.', 'सभी डिलीवरी पहले से सहेजी गईं।', 'सर्व डिलिव्हरी आधीच जतन.'),
        _accent,
      );
      return;
    }
    // Same contract as per-row saves — abort with a clear message instead
    // of a partial silent failure.
    for (final c in pending) {
      final id = strOf(c, ['id', 'clientId']);
      if ((_productIds[id] ?? '').isEmpty || _rates[id] == null) {
        farmerToast(
          context,
          trLang(_lang, '${strOf(c, ['name'], id)} has no product/rate — fix it in the client or Milk & Rates first.',
              '${strOf(c, ['name'], id)} का उत्पाद/भाव नहीं — पहले ग्राहक या दूध व भाव में ठीक करें।',
              '${strOf(c, ['name'], id)} कडे उत्पाद/भाव नाही — आधी ग्राहक किंवा दूध व भावमध्ये दुरुस्त करा.'),
          Colors.red.shade700,
        );
        return;
      }
    }
    final entries = pending
        .map((c) => {
              'clientId': strOf(c, ['id', 'clientId']),
              'productId': _productIds[strOf(c, ['id', 'clientId'])],
              'quantityMilliLitres': ((_litres[strOf(c, ['id', 'clientId'])] ?? 0) * 1000).round(),
              'ratePaisaPerUnit': _rates[strOf(c, ['id', 'clientId'])],
            })
        .toList();
    setState(() => _savingDay = true);
    try {
      await ApiService.bulkSaveMilkDeliveries(entries, date: _isoDate(), shift: _shift);
      if (mounted) {
        setState(() {
          for (final c in pending) {
            _saved.add(strOf(c, ['id', 'clientId']));
          }
        });
        farmerToast(
          context,
          trLang(_lang, 'Day saved (${entries.length} deliveries).',
              'दिन सहेजा गया (${entries.length} डिलीवरी।)', 'दिवस जतन झाला (${entries.length} डिलिव्हरी.)'),
          const Color(0xFF047857),
        );
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _savingDay = false);
    }
  }

  String _fmtMl(num? mL) => '${((mL ?? 0) / 1000).toStringAsFixed(1)}L';

  @override
  Widget build(BuildContext context) {
    final activeClients = _clients.where(_isActive).toList();
    final activeTotal = activeClients.length;
    final savedCount = activeClients
        .where((c) => _saved.contains(strOf(c, ['id', 'clientId'])))
        .length;
    final scheduled = _summary['requiredCount'] ?? activeTotal;
    final delivered = _summary['deliveredCount'] ?? savedCount;
    return _loading
        ? const Center(child: CircularProgressIndicator(color: _accent))
        : RefreshIndicator(
            onRefresh: _load,
            color: _accent,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              child: Column(
                children: [
                  Row(
                    children: [
                      InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _accent.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${trLang(_lang, 'Today', 'आज', 'आज')} = $_date',
                                style: GoogleFonts.inter(
                                    fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.calendar_today_rounded, size: 13, color: _accent),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _accent.withValues(alpha: 0.4)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _shift,
                            icon: Icon(Icons.expand_more_rounded, size: 14, color: _accent),
                            style: GoogleFonts.inter(
                                fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                            items: [
                              DropdownMenuItem(value: 'morning', child: Text(trLang(_lang, 'Morning', 'सुबह', 'सकाळ'))),
                              DropdownMenuItem(value: 'evening', child: Text(trLang(_lang, 'Evening', 'शाम', 'संध्याकाळ'))),
                            ],
                            onChanged: (v) async {
                              setState(() {
                                _shift = v ?? _shift;
                                _shiftChosen = true; // don't let reload reset it
                              });
                              await _load();
                            },
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: trLang(_lang, 'Refresh', 'रिफ्रेश', 'रिफ्रेश'),
                        onPressed: _load,
                        icon: Icon(Icons.refresh_rounded, color: _accent),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  farmerCard(
                    borderColor: _accent.withValues(alpha: 0.25),
                    child: Row(
                      children: [
                        _chip(trLang(_lang, 'Scheduled', 'निर्धारित', 'नियोजित'), '$scheduled'),
                        _chip(trLang(_lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर'), '$delivered'),
                        _chip(trLang(_lang, 'Milk delivered', 'दूध डिलीवर्ड', 'दूध डिलिव्हर'),
                            _fmtMl(numOf(_summary, ['totalQuantityMilliLitres']))),
                        _chip(
                            trLang(_lang, 'Collection value', 'वसूली मूल्य', 'वसुली मूल्य'),
                            '₹${((numOf(_summary, ['collectionValuePaisa']) ?? 0) / 100).round()}'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // 2026-12-19 (user request): status filter pills.
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      key: const ValueKey('todayStatusFilter'),
                      children: [
                        for (final (key, labelEn, labelHi, labelMr) in [
                          ('all', 'All', 'सभी', 'सर्व'),
                          ('active', 'Active', 'सक्रिय', 'सक्रिय'),
                          ('paused', 'Paused', 'रुके', 'थांबवलेले'),
                          ('deactivated', 'Deactivated', 'निष्क्रिय', 'निष्क्रिय'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: GestureDetector(
                              onTap: () => setState(() => _statusFilter = key),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _statusFilter == key ? _accent : Colors.white,
                                  border: Border.all(
                                      color: _statusFilter == key ? _accent : const Color(0xFFE2E8F0)),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  trLang(_lang, labelEn, labelHi, labelMr),
                                  style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: _statusFilter == key ? Colors.white : const Color(0xFF64748B)),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_clients.isEmpty)
                    farmerEmptyState(
                      Icons.water_drop_outlined,
                      trLang(_lang, 'No clients yet', 'अभी कोई ग्राहक नहीं', 'अजून कोणतेही ग्राहक नाही'),
                      trLang(_lang, 'Add clients from Milk Clients (dashboard) — today’s run builds from them.',
                          'मिल्क क्लाइंट (डैशबोर्ड) से ग्राहक जोड़ें — आज की रन उन्हीं से बनेगी।', 'मिल्क क्लायंट (डॅशबोर्ड) मधून ग्राहक जोडा — आजची रन त्यांतूनच बनेल.'),
                      _accent,
                    )
                  else if (_visibleClients.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        trLang(_lang, 'No clients in this filter.', 'इस फ़िल्टर में कोई ग्राहक नहीं।', 'या फिल्टरमध्ये ग्राहक नाहीत.'),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
                      ),
                    )
                  else ...[
                    for (final c in _visibleClients) _buildClientRow(c),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF047857),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: _savingDay ? null : _saveDay,
                        icon: _savingDay
                            ? const SizedBox(
                                width: 18, height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.save_rounded, size: 18),
                        label: Text(
                          trLang(_lang, 'Save Day → ($savedCount/$activeTotal)',
                              'दिन सहेजें → ($savedCount/$activeTotal)', 'दिवस जतन करा → ($savedCount/$activeTotal)'),
                          style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
  }

  Widget _chip(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: _accent),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(label,
              style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF64748B)),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildClientRow(Map<String, dynamic> c) {
    final id = strOf(c, ['id', 'clientId']);
    final name = strOf(c, ['name'], '—');
    final milkType = strOf(c, ['milkType', 'productName', 'defaultProduct'], 'Cow');
    final status = _statuses[id] ?? 'active';
    final isSaved = _saved.contains(id);
    final isSkipped = _skipped.contains(id);
    final liters = _litres[id] ?? 0;
    final isReadOnly = status != 'active';

    if (isReadOnly) {
      // Paused / deactivated clients are visible via the filter but cannot
      // be punched (2026-12-19).
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: farmerCard(
          borderColor: const Color(0xFFE2E8F0),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFF1F5F9),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: GoogleFonts.inter(
                      fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF94A3B8)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: GoogleFonts.inter(
                            fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF94A3B8)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    farmerStatusChip(
                      status == 'paused'
                          ? trLang(_lang, 'Paused', 'रुका हुआ', 'थांबवलेले')
                          : trLang(_lang, 'Deactivated', 'निष्क्रिय', 'निष्क्रिय'),
                      status == 'paused' ? const Color(0xFFB45309) : Colors.red.shade600,
                    ),
                  ],
                ),
              ),
              Text(
                trLang(_lang, 'Read only', 'केवल देखें', 'फक्त पाहा'),
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: farmerCard(
        borderColor: isSaved
            ? const Color(0xFFA5D6A7)
            : isSkipped
                ? const Color(0xFFE2E8F0)
                : _accent.withValues(alpha: 0.25),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: isSkipped ? const Color(0xFFF1F5F9) : const Color(0xFFFFF8E1),
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isSkipped ? const Color(0xFF94A3B8) : _accent),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: GoogleFonts.inter(
                          fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  farmerStatusChip(
                    isSkipped
                        ? trLang(_lang, 'Skipped today', 'आज छोड़ा', 'आज वगळले')
                        : milkType.isEmpty
                            ? 'Cow'
                            : milkType,
                    isSkipped ? const Color(0xFF64748B) : const Color(0xFF1D4ED8),
                  ),
                ],
              ),
            ),
            if (!isSkipped) _stepper(id, liters),
            const SizedBox(width: 8),
            if (isSkipped)
              const Icon(Icons.block_rounded, size: 16, color: Color(0xFF94A3B8))
            else ...[
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isSaved ? const Color(0xFF047857) : _accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                ),
                onPressed: _busyId == id ? null : () => _saveRow(id),
                child: Text(
                  isSaved ? trLang(_lang, 'Update', 'अपडेट', 'अपडेट') : trLang(_lang, 'Save', 'सहेजें', 'जतन'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
              if (!isSaved) ...[
                const SizedBox(width: 4),
                TextButton(
                  onPressed: _busyId == id ? null : () => _skipRow(id),
                  child: Text(trLang(_lang, 'Skip', 'छोड़ें', 'वगळा'),
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF64748B))),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _stepper(String clientId, double liters) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => setState(() => _litres[clientId] = ((liters - 0.5) * 2).clamp(0, 100) / 2),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 26, height: 26,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _accent.withValues(alpha: 0.4)),
            ),
            child: Icon(Icons.remove_rounded, size: 15, color: _accent),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            liters.toStringAsFixed(1),
            style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
          ),
        ),
        InkWell(
          onTap: () => setState(() => _litres[clientId] = ((liters + 0.5) * 2).clamp(0, 100) / 2),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 26, height: 26,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _accent.withValues(alpha: 0.4)),
            ),
            child: Icon(Icons.add_rounded, size: 15, color: _accent),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Settings tab — business profile + billing defaults (website SettingsTab)
// ---------------------------------------------------------------------------
class _SettingsTab extends StatefulWidget {
  final String lang;
  const _SettingsTab({required this.lang});

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  bool _saving = false;
  final _businessName = TextEditingController();
  final _displayName = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _address = TextEditingController();
  final _billPrefix = TextEditingController();
  final _upiId = TextEditingController();
  final _paymentInstructions = TextEditingController();
  final _defaultBillNotes = TextEditingController();
  String _billingCycle = 'monthly';
  String _shift = 'morning';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final p = await ApiService.getMilkVendorProfile();
    if (!mounted) return;
    setState(() {
      _businessName.text = strOf(p, ['businessName']);
      _displayName.text = strOf(p, ['displayName']);
      _phone.text = strOf(p, ['phone']);
      _whatsapp.text = strOf(p, ['whatsappNumber']);
      _address.text = strOf(p, ['address']);
      _billPrefix.text = strOf(p, ['billPrefix']);
      _upiId.text = strOf(p, ['upiId']);
      _paymentInstructions.text = strOf(p, ['paymentInstructions']);
      _defaultBillNotes.text = strOf(p, ['defaultBillNotes']);
      final cyc = strOf(p, ['defaultBillingCycle'], 'monthly');
      _billingCycle = ['monthly', 'fifteenDays', 'weekly', 'custom'].contains(cyc) ? cyc : 'monthly';
      final sh = strOf(p, ['defaultShift'], 'morning');
      _shift = sh == 'evening' ? 'evening' : 'morning';
      _loading = false;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ApiService.saveMilkVendorProfile({
        'businessName': _businessName.text.trim(),
        'displayName': _displayName.text.trim(),
        'phone': _phone.text.trim(),
        'whatsappNumber': _whatsapp.text.trim(),
        'address': _address.text.trim(),
        'billPrefix': _billPrefix.text.trim(),
        'upiId': _upiId.text.trim(),
        'paymentInstructions': _paymentInstructions.text.trim(),
        'defaultBillNotes': _defaultBillNotes.text.trim(),
        'defaultBillingCycle': _billingCycle,
        'defaultShift': _shift,
      });
      if (mounted) {
        farmerToast(
            context,
            trLang(widget.lang, 'Settings saved', 'सेटिंग सहेजी गई', 'सेटिंग जतन झाली'),
            const Color(0xFF047857));
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _accent));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.storefront_rounded, trLang(widget.lang, 'Business profile', 'व्यावसायिक प्रोफाइल', 'व्यावसायिक प्रोफाइल')),
          farmerCard(
            child: Column(
              children: [
                TextField(
                  controller: _businessName,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Business name', 'व्यावसायिक नाम', 'व्यावसायिक नाव'),
                      hint: 'Sharma Dairy'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _displayName,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Display name', 'प्रदर्शन नाम', 'प्रदर्शन नाव')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Phone', 'फ़ोन', 'फोन')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _whatsapp,
                  keyboardType: TextInputType.phone,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'WhatsApp (with country code)', 'व्हाट्सऐप (देश कोड सहित)', 'व्हॉट्सअ‍ॅप (देश कोडसह)'),
                    hint: '+919812345678',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _address,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Address', 'पता', 'पत्ता')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _sectionTitle(Icons.tune_rounded, trLang(widget.lang, 'Billing defaults', 'बिलिंग डिफ़ॉल्ट', 'बिलिंग डिफॉल्ट')),
          farmerCard(
            child: Column(
              children: [
                TextField(
                  controller: _billPrefix,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Bill prefix', 'बिल उपसर्ग', 'बिल उपसर्ग')),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _billingCycle,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Default billing cycle', 'डिफ़ॉल्ट बिलिंग चक्र', 'डिफॉल्ट बिलिंग चक्र')),
                  items: [
                    DropdownMenuItem(value: 'monthly', child: Text(trLang(widget.lang, 'Monthly', 'मासिक', 'मासिक'), style: GoogleFonts.inter(fontSize: 12))),
                    DropdownMenuItem(value: 'fifteenDays', child: Text(trLang(widget.lang, 'Fifteen days', 'पंद्रह दिन', 'पंधरा दिवस'), style: GoogleFonts.inter(fontSize: 12))),
                    DropdownMenuItem(value: 'weekly', child: Text(trLang(widget.lang, 'Weekly', 'साप्ताहिक', 'साप्ताहिक'), style: GoogleFonts.inter(fontSize: 12))),
                    DropdownMenuItem(value: 'custom', child: Text(trLang(widget.lang, 'Custom', 'कस्टम', 'कस्टम'), style: GoogleFonts.inter(fontSize: 12))),
                  ],
                  onChanged: (v) => setState(() => _billingCycle = v ?? _billingCycle),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _shift,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Default shift', 'डिफ़ॉल्ट शिफ्ट', 'डिफॉल्ट शिफ्ट')),
                  items: [
                    DropdownMenuItem(value: 'morning', child: Text(trLang(widget.lang, 'Morning', 'सुबह', 'सकाळ'), style: GoogleFonts.inter(fontSize: 12))),
                    DropdownMenuItem(value: 'evening', child: Text(trLang(widget.lang, 'Evening', 'शाम', 'संध्याकाळ'), style: GoogleFonts.inter(fontSize: 12))),
                  ],
                  onChanged: (v) => setState(() => _shift = v ?? _shift),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _upiId,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'UPI ID (text only, shown on bills)', 'UPI ID (केवल टेक्स्ट, बिल पर दिखे)', 'UPI ID (फक्त मजकूर, बिलावर दिसेल)'),
                    hint: 'name@upi',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _paymentInstructions,
                  maxLines: 2,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Payment instructions (shown on the bill)', 'भुगतान निर्देश (बिल पर दिखें)', 'देयक सूचना (बिलावर दिसतील)'),
                    hint: 'Please pay by UPI before the 5th of the month…',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _defaultBillNotes,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Default bill notes', 'डिफ़ॉल्ट बिल नोट्स', 'डिफॉल्ट बिल नोट्स')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 16, height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save_rounded, size: 18),
              label: Text(
                trLang(widget.lang, 'Save settings', 'सेटिंग सहेजें', 'सेटिंग जतन करा'),
                style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: _accent),
          const SizedBox(width: 6),
          Text(title,
              style: GoogleFonts.inter(
                  fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155))),
        ],
      ),
    );
  }
}
