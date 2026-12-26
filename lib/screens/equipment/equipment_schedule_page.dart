// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — Equipment Schedule
// Web parity: /equipment/availability — machine picker + 7-day strip of slot
// windows (GET /v1/equipment/{id}/slots?date=YYYY-MM-DD; available = green,
// pending = amber Requested, booked = sky Accepted).
// 2026-12-21 (user request): manual date & time scheduling — "Set
// Availability" lets the owner pick a date range + start/end time and save
// an Available batch (machine `slotTemplate` via PUT /v1/equipment/{id}),
// an Unavailable / blocked batch (`blockedDates` via PUT
// /v1/equipment/{id}/pricing-rules), or Pause / Resume the listing.
// Saved custom windows and blocked ranges are shown alongside live server
// slot statuses (never fabricated bookings).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class EquipmentSchedulePage extends StatefulWidget {
  final String? machineId;
  final String? machineName;
  final String lang;
  const EquipmentSchedulePage({super.key, this.machineId, this.machineName, this.lang = 'en'});

  @override
  State<EquipmentSchedulePage> createState() => _EquipmentSchedulePageState();
}

class _DaySchedule {
  final String date;
  final List<Map<String, dynamic>> serverSlots;
  final List<Map<String, dynamic>> customWindows;
  final List<Map<String, dynamic>> blockedRanges;
  const _DaySchedule({
    required this.date,
    required this.serverSlots,
    required this.customWindows,
    required this.blockedRanges,
  });
}

class _EquipmentSchedulePageState extends State<EquipmentSchedulePage> {
  static const Color _accent = Color(0xFF7B1FA2);

  bool _loading = true;
  List<Map<String, dynamic>> _fleet = [];
  Map<String, dynamic>? _machine;
  List<_DaySchedule> _days = [];
  String? _selectedId;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.machineId;
    _load();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _dayLabel(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${wd[d.weekday - 1]}, ${d.day} ${mo[d.month - 1]}';
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final fleet = await ApiService.getEquipmentFleet();
    if (!mounted) return;
    Map<String, dynamic>? machine;
    for (final m in fleet) {
      if (strOf(m, ['id', 'equipmentId']) == _selectedId) {
        machine = m;
        break;
      }
    }
    machine ??= fleet.isNotEmpty ? fleet.first : null;
    final id = machine != null ? strOf(machine, ['id', 'equipmentId']) : '';
    final now = DateTime.now();
    final dates = [for (var i = 0; i < 7; i++) _iso(now.add(Duration(days: i)))];
    final days = <_DaySchedule>[];
    if (id.isNotEmpty && machine != null) {
      final slotsByDay = await Future.wait([
        for (final d in dates) ApiService.getEquipmentSlots(id, date: d),
      ]);
      for (var i = 0; i < dates.length; i++) {
        days.add(_buildDay(machine, dates[i], slotsByDay[i]));
      }
    }
    if (!mounted) return;
    setState(() {
      _fleet = fleet;
      _machine = machine;
      _selectedId = id.isEmpty ? null : id;
      _days = days;
      _loadError = ApiService.lastLoadError(ApiService.tagEquipmentList);
      _loading = false;
    });
  }

  _DaySchedule _buildDay(Map<String, dynamic> machine, String iso, List<Map<String, dynamic>> serverSlots) {
    final custom = <Map<String, dynamic>>[];
    final blocked = <Map<String, dynamic>>[];
    if (machine['slotTemplate'] is List) {
      for (final raw in (machine['slotTemplate'] as List).whereType<Map>()) {
        final m = Map<String, dynamic>.from(raw);
        final d = strOf(m, ['date']);
        if (d == iso) custom.add(m);
      }
    }
    final pricing = machine['pricing'] is Map ? Map<String, dynamic>.from(machine['pricing'] as Map) : <String, dynamic>{};
    // Server read-back shapes (live-verified 2026-12-23): the PUT response
    // and fleet rows carry the rules under `pricingRules` (older builds used
    // `pricing` / top-level `blockedDates`) — check every home.
    final pricingRules = machine['pricingRules'] is Map
        ? Map<String, dynamic>.from(machine['pricingRules'] as Map)
        : <String, dynamic>{};
    final blockedRaw = machine['blockedDates'] is List
        ? machine['blockedDates']
        : (pricing['blockedDates'] is List
            ? pricing['blockedDates']
            : pricingRules['blockedDates']);
    if (blockedRaw is List) {
      for (final raw in blockedRaw) {
        if (raw is String) {
          if (raw == iso) blocked.add({'date': iso});
        } else if (raw is Map) {
          final m = Map<String, dynamic>.from(raw);
          final from = strOf(m, ['fromDate', 'date', 'startDate']);
          final to = strOf(m, ['toDate', 'endDate']).isEmpty ? from : strOf(m, ['toDate', 'endDate']);
          if (from.isNotEmpty && iso.compareTo(from) >= 0 && iso.compareTo(to) <= 0) {
            blocked.add(m);
          }
        }
      }
    }
    return _DaySchedule(date: iso, serverSlots: serverSlots, customWindows: custom, blockedRanges: blocked);
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked == null || !mounted) return;
    final id = _selectedId;
    if (id == null || _machine == null) return;
    final dates = [for (var i = 0; i < 7; i++) _iso(picked.add(Duration(days: i)))];
    setState(() => _loading = true);
    final slotsByDay = await Future.wait([
      for (final d in dates) ApiService.getEquipmentSlots(id, date: d),
    ]);
    if (!mounted) return;
    setState(() {
      _days = [
        for (var i = 0; i < dates.length; i++) _buildDay(_machine!, dates[i], slotsByDay[i]),
      ];
      _loading = false;
    });
  }

  Future<void> _openBatchEditor() async {
    final m = _machine;
    if (m == null) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _AvailabilityBatchDialog(
        lang: widget.lang,
        machine: m,
        initialDate: _days.isNotEmpty ? _days.first.date : _iso(DateTime.now()),
      ),
    );
    if (saved == true && mounted) {
      farmerToast(
        context,
        trLang(widget.lang, 'Availability saved.', 'उपलब्धता सहेजी गई।', 'उपलब्धता जतवली.'),
        _accent,
      );
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _machine;
    final active = m != null && m['active'] != false && m['isActive'] != false;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                children: [
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.only(top: 60),
                      child: Center(child: CircularProgressIndicator(color: _accent)),
                    )
                  else if (_fleet.isEmpty)
                    farmerEmptyState(
                      Icons.agriculture_outlined,
                      trLang(widget.lang, 'No equipment yet', 'अभी कोई उपकरण नहीं', 'अजून यंत्र नाही'),
                      trLang(widget.lang, 'Add equipment under My Equipment to set its availability.',
                          'उपलब्धता तय करने के लिए My Equipment में उपकरण जोड़ें।',
                          'उपलब्धता ठरवण्यासाठी My Equipment मध्ये यंत्र जोडा.'),
                      _accent,
                    )
                  else ...[
                    if (_loadError != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(_loadError!, style: GoogleFonts.inter(fontSize: 11, color: Colors.red.shade700)),
                      ),
                    farmerCard(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedId,
                        isExpanded: true,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Machine', 'मशीन', 'यंत्र')),
                        items: [
                          for (final f in _fleet)
                            DropdownMenuItem(
                              value: strOf(f, ['id', 'equipmentId']),
                              child: Text(strOf(f, ['name', 'model'], '—'),
                                  style: GoogleFonts.inter(fontSize: 12)),
                            ),
                        ],
                        onChanged: (v) async {
                          if (v == null) return;
                          _selectedId = v;
                          await _load();
                        },
                      ),
                    ),
                    if (m != null) ...[
                      const SizedBox(height: 10),
                      farmerCard(
                        borderColor: _accent.withValues(alpha: 0.25),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    strOf(m, ['name', 'model'], '—'),
                                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                  ),
                                ),
                                farmerStatusChip(
                                  active
                                      ? trLang(widget.lang, 'Active', 'सक्रिय', 'सक्रिय')
                                      : trLang(widget.lang, 'Inactive', 'निष्क्रिय', 'निष्क्रिय'),
                                  active ? const Color(0xFF047857) : const Color(0xFF64748B),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                strOf(m, ['type']),
                                '₹${(numOf(m, ['hourlyRate']) ?? 0).round()}/${strOf(m, ['pricingUnit']) == 'perDay' ? 'day' : strOf(m, ['pricingUnit']) == 'perAcre' ? 'acre' : 'hr'}',
                                if (strOf(m, ['location']).isNotEmpty) strOf(m, ['location']),
                              ].join(' · '),
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 42,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _accent,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      onPressed: _openBatchEditor,
                                      icon: const Icon(Icons.edit_calendar_rounded, size: 16),
                                      label: Text(
                                        trLang(widget.lang, 'Set Availability', 'उपलब्धता तय करें', 'उपलब्धता ठरवा'),
                                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 42,
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF475569),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    onPressed: _pickCustomDate,
                                    child: Text(trLang(widget.lang, 'Pick date', 'तारीख चुनें', 'तारीख निवडा'),
                                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (final d in _days) _buildDayCard(d, active),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayCard(_DaySchedule d, bool machineActive) {
    final hasContent = d.serverSlots.isNotEmpty || d.customWindows.isNotEmpty || d.blockedRanges.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: farmerCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_dayLabel(d.date),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
            const SizedBox(height: 6),
            if (!hasContent)
              Text(
                machineActive
                    ? trLang(widget.lang, 'No windows published.', 'कोई समय सीमा प्रकाशित नहीं।', 'कोणतीही वेळ खिडकी प्रकाशित नाही.')
                    : trLang(widget.lang, 'Machine inactive — not bookable.', 'मशीन निष्क्रिय — बुकिंग उपलब्ध नहीं।', 'यंत्र निष्क्रिय — बुकिंग उपलब्ध नाही.'),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
              ),
            for (final b in d.blockedRanges) _slotChip(
              label: [
                trLang(widget.lang, 'Unavailable', 'अनुपलब्ध', 'अनुपलब्ध'),
                if (strOf(b, ['startTime']).isNotEmpty)
                  '${strOf(b, ['startTime'])} – ${strOf(b, ['endTime'])}',
                if (strOf(b, ['reason']).isNotEmpty) strOf(b, ['reason']),
              ].join(' · '),
              status: 'blocked',
            ),
            for (final c in d.customWindows) _slotChip(
              label: [
                strOf(c, ['slotName'], '${strOf(c, ['startTime'])} – ${strOf(c, ['endTime'])}'),
                trLang(widget.lang, 'Available', 'उपलब्ध', 'उपलब्ध'),
              ].join(' · '),
              status: 'available',
            ),
            for (final s in d.serverSlots) _slotChip(
              label: [
                strOf(s, ['slotName', 'label', 'name'],
                    '${strOf(s, ['fromTime', 'startTime'])} – ${strOf(s, ['toTime', 'endTime'])}'),
                if (numOf(s, ['priceRupees']) != null) '₹${numOf(s, ['priceRupees'])!.round()}',
              ].join(' · '),
              status: strOf(s, ['status'], s['booked'] == true ? 'booked' : 'available').toLowerCase(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _slotChip({required String label, required String status}) {
    final (bg, fg, border, text) = switch (status) {
      'available' || 'open' => (
          const Color(0xFFECFDF5),
          const Color(0xFF047857),
          const Color(0xFFA7F3D0),
          trLang(widget.lang, 'Available', 'उपलब्ध', 'उपलब्ध'),
        ),
      'booked' || 'accepted' || 'approved' => (
          const Color(0xFFF0F9FF),
          const Color(0xFF0369A1),
          const Color(0xFFBAE6FD),
          trLang(widget.lang, 'Accepted', 'स्वीकृत', 'स्वीकृत'),
        ),
      'pending' || 'requested' || 'countered' => (
          const Color(0xFFFFFBEB),
          const Color(0xFFB45309),
          const Color(0xFFFDE68A),
          trLang(widget.lang, 'Requested', 'अनुरोधित', 'विनंती'),
        ),
      _ => (
          const Color(0xFFF8FAFC),
          const Color(0xFF64748B),
          const Color(0xFFE2E8F0),
          trLang(widget.lang, 'Unavailable', 'अनुपलब्ध', 'अनुपलब्ध'),
        ),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
          ),
          Text(text, style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w800, color: fg)),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF6A1B9A), Color(0xFF7B1FA2), Color(0xFF8E24AA)],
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
                child: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Equipment Schedule', 'उपकरण अनुसूची', 'यंत्र वेळापत्रक'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Availability calendar', 'उपलब्धता कैलेंडर', 'उपलब्धता दिनदर्शिका'),
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Refresh', 'रीफ्रेश', 'रिफ्रेश'),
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

class _AvailabilityBatchDialog extends StatefulWidget {
  final String lang;
  final Map<String, dynamic> machine;
  final String initialDate;

  const _AvailabilityBatchDialog({
    required this.lang,
    required this.machine,
    required this.initialDate,
  });

  @override
  State<_AvailabilityBatchDialog> createState() => _AvailabilityBatchDialogState();
}

class _AvailabilityBatchDialogState extends State<_AvailabilityBatchDialog> {
  static const Color _accent = Color(0xFF7B1FA2);

  late String _mode; // available | unavailable | toggleActive
  late String _fromDate;
  late String _toDate;
  late String _startTime;
  late String _endTime;
  late final TextEditingController _labelCtrl;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final active = widget.machine['active'] != false && widget.machine['isActive'] != false;
    _mode = 'available';
    _fromDate = widget.initialDate;
    _toDate = widget.initialDate;
    _startTime = '06:00';
    _endTime = '18:00';
    _labelCtrl = TextEditingController();
    if (!active) _mode = 'toggleActive';
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate(bool isFrom) async {
    final cur = DateTime.tryParse(isFrom ? _fromDate : _toDate) ?? DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: cur,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (d == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _fromDate = _iso(d);
        if (_toDate.compareTo(_fromDate) < 0) _toDate = _fromDate;
      } else {
        _toDate = _iso(d);
        if (_fromDate.compareTo(_toDate) > 0) _fromDate = _toDate;
      }
    });
  }

  Future<void> _pickTime(bool isStart) async {
    final parts = (isStart ? _startTime : _endTime).split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 6,
        minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
      ),
    );
    if (picked != null && mounted) {
      final hm = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      setState(() {
        if (isStart) {
          _startTime = hm;
        } else {
          _endTime = hm;
        }
      });
    }
  }

  bool get _validTimeRange {
    final s = int.tryParse(_startTime.split(':').first)! * 60 + int.parse(_startTime.split(':')[1]);
    final e = int.tryParse(_endTime.split(':').first)! * 60 + int.parse(_endTime.split(':')[1]);
    return e > s;
  }

  Future<void> _save() async {
    if (_mode != 'toggleActive' && _toDate.compareTo(_fromDate) < 0) {
      setState(() => _error = trLang(widget.lang, 'End date must be on or after start date.',
          'समाप्ति तारीख शुरुआत के बाद या उसी दिन होनी चाहिए।', 'शेवटची तारीख सुरुवातीच्या दिवशी किंवा नंतरची असावी.'));
      return;
    }
    if (_mode == 'available' && !_validTimeRange) {
      setState(() => _error = trLang(widget.lang, 'End time must be after start time.',
          'समाप्ति समय शुरुआत के बाद होना चाहिए।', 'शेवटची वेळ सुरुवातीच्या नंतरची असावी.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final m = widget.machine;
    final id = strOf(m, ['id', 'equipmentId']);
    try {
      if (_mode == 'available') {
        final template = <Map<String, dynamic>>[
          if (m['slotTemplate'] is List)
            ...(m['slotTemplate'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
        ];
        var day = DateTime.parse(_fromDate);
        final last = DateTime.parse(_toDate);
        final label = _labelCtrl.text.trim().isEmpty
            ? '$_startTime – $_endTime'
            : _labelCtrl.text.trim();
        while (!day.isAfter(last)) {
          final iso = _iso(day);
          template.removeWhere((e) =>
              strOf(e, ['date']) == iso &&
              strOf(e, ['startTime']) == _startTime &&
              strOf(e, ['endTime']) == _endTime);
          template.add({
            'date': iso,
            'slotName': label,
            'startTime': _startTime,
            'endTime': _endTime,
            'status': 'available',
          });
          day = day.add(const Duration(days: 1));
        }
        // Server contract (_validate_slot_template): 1–62 entries. A long
        // picked range on top of an existing template overflowed the cap and
        // every save 422'd with INVALID_SLOT_TEMPLATE (the user's "request
        // validation failed") — drop the oldest windows beyond 62.
        if (template.length > 62) {
          final windows = template.where((e) => strOf(e, ['date']).isNotEmpty).toList()
            ..sort((a, b) => strOf(a, ['date']).compareTo(strOf(b, ['date'])));
          final keepDates = windows.map((e) => strOf(e, ['date'])).toSet().toList()
            ..sort();
          final dropped = keepDates.take(template.length - 62).toSet();
          template.removeWhere((e) => dropped.contains(strOf(e, ['date'])));
        }
        await ApiService.saveEquipment(_machinePayload(m, slotTemplate: template, active: true), equipmentId: id);
      } else if (_mode == 'unavailable') {
        final existing = m['pricing'] is Map ? Map<String, dynamic>.from(m['pricing'] as Map) : <String, dynamic>{};
        // Server contract (LIVE-verified 2026-12-23): `blockedDates` is an
        // array of SINGLE YYYY-MM-DD STRINGS — sending range objects
        // {fromDate, toDate} 422s with "blockedDates must be YYYY-MM-DD"
        // (the user's "request validation failed"). Expand the picked
        // from-to range into individual dates, merged with the existing
        // string entries (legacy object entries are dropped — the server
        // would reject them). The optional reason has no server field.
        final blockedSet = <String>{
          if (existing['blockedDates'] is List)
            for (final e in (existing['blockedDates'] as List))
              if (e is String && e.length >= 10) e.substring(0, 10),
          if (m['blockedDates'] is List && existing['blockedDates'] == null)
            for (final e in (m['blockedDates'] as List))
              if (e is String && e.length >= 10) e.substring(0, 10),
        };
        var blockDay = DateTime.parse(_fromDate);
        final lastBlockDay = DateTime.parse(_toDate);
        while (!blockDay.isAfter(lastBlockDay)) {
          blockedSet.add(_iso(blockDay));
          blockDay = blockDay.add(const Duration(days: 1));
        }
        final blocked = blockedSet.toList()..sort();
        // Only forward discounts that satisfy the server's pricing-rules
        // validation (label required, percent 1–100, validUntil YYYY-MM-DD) —
        // legacy/seed entries missing a label made every unavailable-save
        // 422 with "each discount needs a label".
        final rawDiscounts = existing['discounts'] is List ? (existing['discounts'] as List) : const [];
        final validDiscounts = <Map<String, dynamic>>[
          for (final d in rawDiscounts)
            if (d is Map &&
                strOf(Map<String, dynamic>.from(d), ['label']).trim().isNotEmpty &&
                numOf(Map<String, dynamic>.from(d), ['percent']) != null &&
                numOf(Map<String, dynamic>.from(d), ['percent'])! > 0 &&
                numOf(Map<String, dynamic>.from(d), ['percent'])! <= 100)
              Map<String, dynamic>.from(d),
        ];
        final rules = <String, dynamic>{
          if (numOf(existing, ['minBillingRupees']) != null) 'minBillingRupees': numOf(existing, ['minBillingRupees']),
          if (numOf(existing, ['travelChargePerKmRupees']) != null)
            'travelChargePerKmRupees': numOf(existing, ['travelChargePerKmRupees']),
          if (numOf(existing, ['idleChargePerHourRupees']) != null)
            'idleChargePerHourRupees': numOf(existing, ['idleChargePerHourRupees']),
          if (validDiscounts.isNotEmpty) 'discounts': validDiscounts,
          'blockedDates': blocked,
        };
        await ApiService.saveEquipmentPricingRules(id, rules);
      } else {
        final active = !(m['active'] != false && m['isActive'] != false);
        await ApiService.saveEquipment(_machinePayload(m, active: active), equipmentId: id);
      }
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
          _error = 'Could not save availability — please try again.';
        });
      }
    }
  }

  Map<String, dynamic> _machinePayload(Map<String, dynamic> m, {List<Map<String, dynamic>>? slotTemplate, required bool active}) {
    return {
      'name': strOf(m, ['name', 'model']),
      'type': strOf(m, ['type']),
      'hourlyRate': numOf(m, ['hourlyRate']) ?? 0,
      'location': strOf(m, ['location']),
      'operatorOption': strOf(m, ['operatorOption'], 'withoutOperator'),
      'capacity': strOf(m, ['capacity']),
      'pricingUnit': strOf(m, ['pricingUnit'], 'perHour'),
      if (numOf(m, ['perAcreRate']) != null) 'perAcreRate': numOf(m, ['perAcreRate']),
      if (numOf(m, ['ratePerDay']) != null) 'ratePerDay': numOf(m, ['ratePerDay']),
      if (m['fuelIncluded'] != null) 'fuelIncluded': m['fuelIncluded'],
      'travelCharge': strOf(m, ['travelCharge']),
      if (numOf(m, ['minBookingQty']) != null) 'minBookingQty': numOf(m, ['minBookingQty']),
      'notes': strOf(m, ['notes']),
      'photos': m['photos'] is List ? m['photos'] : <String>[],
      if (slotTemplate != null)
        'slotTemplate': slotTemplate
      else if (m['slotTemplate'] is List)
        'slotTemplate': m['slotTemplate'],
      'active': active,
    };
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final isActive = widget.machine['active'] != false && widget.machine['isActive'] != false;
    // Save stays enabled for a bad time range — the inline hint below and the
    // _save guard explain what's wrong. A silently disabled Save button was
    // the user-reported "Save batch not working" (label optional or not).
    final canSubmit = !_busy && (_mode == 'toggleActive' || _toDate.compareTo(_fromDate) >= 0);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(trLang(lang, 'Set Availability', 'उपलब्धता तय करें', 'उपलब्धता ठरवा'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              key: const ValueKey('availabilityMode'),
              initialValue: _mode,
              isExpanded: true,
              decoration: farmerInputDeco(trLang(lang, 'Batch type *', 'बैच प्रकार *', 'बॅच प्रकार *')),
              items: [
                DropdownMenuItem(
                    value: 'available',
                    child: Text(trLang(lang, 'Available (time window)', 'उपलब्ध (समय सीमा)', 'उपलब्ध (वेळ खिडकी)'),
                        style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(
                    value: 'unavailable',
                    child: Text(trLang(lang, 'Unavailable (block dates)', 'अनुपलब्ध (तारीखें ब्लॉक करें)', 'अनुपलब्ध (तारखा ब्लॉक करा)'),
                        style: GoogleFonts.inter(fontSize: 12))),
                DropdownMenuItem(
                    value: 'toggleActive',
                    child: Text(
                        isActive
                            ? trLang(lang, 'Pause entire machine listing', 'पूरी मशीन लिस्टिंग रोकें', 'संपूर्ण यंत्र यादी थांबवा')
                            : trLang(lang, 'Resume entire machine listing', 'मशीन लिस्टिंग फिर शुरू करें', 'यंत्र यादी पुन्हा सुरू करा'),
                        style: GoogleFonts.inter(fontSize: 12))),
              ],
              onChanged: _busy ? null : (v) => setState(() => _mode = v ?? 'available'),
            ),
            if (_mode != 'toggleActive') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('availabilityFromDate'),
                      onTap: _busy ? null : () => _pickDate(true),
                      child: InputDecorator(
                        decoration: farmerInputDeco(trLang(lang, 'From date *', 'से तारीख *', 'पासून तारीख *')),
                        child: Text(_fromDate, style: GoogleFonts.inter(fontSize: 12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('availabilityToDate'),
                      onTap: _busy ? null : () => _pickDate(false),
                      child: InputDecorator(
                        decoration: farmerInputDeco(trLang(lang, 'To date *', 'तक तारीख *', 'पर्यंत तारीख *')),
                        child: Text(_toDate, style: GoogleFonts.inter(fontSize: 12)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_mode == 'available') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('availabilityStartTime'),
                      onTap: _busy ? null : () => _pickTime(true),
                      child: InputDecorator(
                        decoration: farmerInputDeco(trLang(lang, 'Start time *', 'शुरू समय *', 'सुरुवातीची वेळ *'),
                            icon: Icons.schedule_rounded),
                        child: Text(_startTime, style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('availabilityEndTime'),
                      onTap: _busy ? null : () => _pickTime(false),
                      child: InputDecorator(
                        decoration: farmerInputDeco(trLang(lang, 'End time *', 'समाप्ति समय *', 'शेवटची वेळ *'),
                            icon: Icons.schedule_rounded),
                        child: Text(_endTime, style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (!_validTimeRange)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    trLang(lang, 'End time must be after start time.',
                        'समाप्ति समय शुरुआत के बाद होना चाहिए।', 'शेवटची वेळ सुरुवातीच्या नंतरची असावी.'),
                    style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.red.shade700),
                  ),
                ),
              TextField(
                controller: _labelCtrl,
                decoration: farmerInputDeco(
                  trLang(lang, 'Window label (optional)', 'समय सीमा नाम (वैकल्पिक)', 'वेळ खिडकी नाव (ऐच्छिक)'),
                  hint: trLang(lang, 'e.g. Morning slot', 'जैसे सुबह का स्लॉट', 'उदा. सकाळचा स्लॉट'),
                ),
              ),
            ],
            if (_mode == 'unavailable') ...[
              const SizedBox(height: 6),
              Text(
                trLang(lang, 'Each day in the range is blocked individually.',
                    'रेंज की हर तारीख अलग-अलग ब्लॉक होती है।', 'रेंजमधील प्रत्येक तारीख वेगवेगळी ब्लॉक होते.'),
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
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
          onPressed: canSubmit ? _save : null,
          child: Text(_busy
              ? trLang(lang, 'Saving…', 'सहेज रहे हैं…', 'जतवत आहोत…')
              : trLang(lang, 'Save batch', 'बैच सहेजें', 'बॅच जतवा')),
        ),
      ],
    );
  }
}
