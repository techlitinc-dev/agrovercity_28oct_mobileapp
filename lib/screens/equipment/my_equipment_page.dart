// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — My Equipment
// Web parity: /equipment/machines — machine registry: fleet cards (model,
// hourly/daily rate, availability, pricing-rules chip), add/edit machine
// via the web "Add Equipment" form (POST|PUT /v1/equipment — Equipment Name,
// Type, District / Operating Area, Operator Option, Rate, Pricing Unit,
// Per-Day Rate, Capacity / Spec, Min Booking Qty, Fuel included, Travel
// charge, Photo → POST /v1/uploads, Notes; submit "List Equipment";
// required: name, type, hourlyRate), pricing rules (PUT .../pricing-rules),
// availability slots per machine (E4-E7).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';
import 'equipment_schedule_page.dart';
import '../../widgets/media_picker_sheet.dart';

class MyEquipmentPage extends StatefulWidget {
  final String lang;
  const MyEquipmentPage({super.key, this.lang = 'en'});

  @override
  State<MyEquipmentPage> createState() => _MyEquipmentPageState();
}

class _MyEquipmentPageState extends State<MyEquipmentPage> {
  static const Color _accent = Color(0xFF7B1FA2);

  bool _loading = true;
  List<Map<String, dynamic>> _fleet = [];
  List<String> _typeSuggestions = [];
  String? _busyId;
  String? _loadError;

  static const _types = [
    'Tractor', 'Rotavator', 'Harvester', 'Thresher', 'Sprayer',
    'Cultivator', 'Seed Drill', 'Trolley', 'Mud Loader', 'Other',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final results = await Future.wait([
      ApiService.getEquipmentFleet(),
      ApiService.getEquipmentList(),
    ]);
    if (!mounted) return;
    final listed = results[1];
    final derived = listed
        .map((m) => strOf(m, ['type']))
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    setState(() {
      _fleet = results[0];
      // Web derives the Type suggestions from the public browse list.
      _typeSuggestions = {..._types, ...derived}.toList()..sort();
      _loadError = ApiService.lastLoadError(ApiService.tagEquipmentList);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : _loadError != null && _fleet.isEmpty
                        ? LoadErrorState(
                            message: _loadError!,
                            onRetry: _load,
                            retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
                          )
                        : _fleet.isEmpty
                            ? farmerEmptyState(
                                Icons.agriculture_outlined,
                                trLang(widget.lang, 'No machines yet', 'अभी कोई मशीन नहीं',
                                    'अजून कोणतेही यंत्र नाही'),
                                trLang(
                                  widget.lang,
                                  'Add a machine with its hourly rate — farmers book it from Rent Yantra.',
                                  'अपनी मशीन जोड़ें — किसान इसे Rent Yantra से बुक करेंगे।',
                                  'तुमचे यंत्र जोडा — शेतकरी ते Rent Yantra मधून बुक करतील.',
                                ),
                                _accent,
                              )
                            : Column(
                                children: [
                                  for (final m in _fleet) _buildMachineCard(m),
                                ],
                              ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _accent,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(
          trLang(widget.lang, 'Add Equipment', 'उपकरण जोड़ें', 'उपकरण जोडा'),
          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        onPressed: () => _showMachineForm(),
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
                child: const Icon(Icons.precision_manufacturing_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'My Equipment', 'मेरी मशीनें', 'माझी यंत्रे'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Machine registry', 'मशीन रजिस्ट्री', 'यंत्र नोंदणी'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
                    const SizedBox(width: 8),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: Color(0xFF00E676), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text('Live',
                        style: GoogleFonts.inter(
                            fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMachineCard(Map<String, dynamic> m) {
    final id = strOf(m, ['id', 'equipmentId']);
    final name = strOf(m, ['name', 'model'], '—');
    final type = strOf(m, ['type'], '');
    final hourly = numOf(m, ['hourlyRate']);
    final location = strOf(m, ['location']);
    final active = m['active'] != false && m['isActive'] != false;

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3E5F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.agriculture_rounded, color: _accent, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: GoogleFonts.inter(
                            fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text(
                      [type, if (location.isNotEmpty) location].join(' · '),
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              farmerStatusChip(
                active
                    ? trLang(widget.lang, 'Active', 'सक्रिय', 'सक्रिय')
                    : trLang(widget.lang, 'Paused', 'रुकी', 'थांबले'),
                active ? const Color(0xFF047857) : const Color(0xFF64748B),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _chip(Icons.schedule_rounded,
                  hourly != null ? '₹${hourly.round()}/${trLang(widget.lang, 'hr', 'घं', 'तास')}' : '—'),
              if (m['dailyRate'] != null)
                _chip(Icons.calendar_today_rounded, '₹${numOf(m, ['dailyRate'])!.round()}/${trLang(widget.lang, 'day', 'दिन', 'दिवस')}'),
              if (m['pricingRule'] != null || m['pricingRules'] != null)
                _chip(Icons.rule_rounded, trLang(widget.lang, 'Pricing rules', 'मूल्य नियम', 'भाव नियम')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => EquipmentSchedulePage(machineId: id, machineName: name, lang: widget.lang)),
                  ),
                  icon: const Icon(Icons.calendar_month_rounded, size: 15),
                  label: Text(trLang(widget.lang, 'Schedule', 'अनुसूची', 'वेळापत्रक'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: _busyId == id ? null : () => _showMachineForm(existing: m),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: Text(trLang(widget.lang, 'Edit', 'संपादित', 'सुधारा'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _busyId == id ? null : () => _toggleActive(m),
                icon: Icon(active ? Icons.power_settings_new_rounded : Icons.check_circle_outline_rounded,
                    size: 17, color: active ? const Color(0xFFB45309) : const Color(0xFF047857)),
                tooltip: active
                    ? trLang(widget.lang, 'Deactivate', 'निष्क्रिय करें', 'निष्क्रिय करा')
                    : trLang(widget.lang, 'Activate', 'सक्रिय करें', 'सक्रिय करा'),
              ),
              IconButton(
                onPressed: _busyId == id ? null : () => _showPricingRules(m),
                icon: const Icon(Icons.rule_rounded, size: 17, color: _accent),
                tooltip: trLang(widget.lang, 'Pricing rules', 'मूल्य नियम', 'भाव नियम'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _toggleActive(Map<String, dynamic> m) async {
    final id = strOf(m, ['id', 'equipmentId']);
    final nextActive = !(m['active'] != false && m['isActive'] != false);
    setState(() => _busyId = id);
    try {
      await ApiService.saveEquipment({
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
        if (m['slotTemplate'] is List) 'slotTemplate': m['slotTemplate'],
        'active': nextActive,
      }, equipmentId: id);
      if (mounted) {
        farmerToast(
          context,
          nextActive
              ? trLang(widget.lang, 'Listing activated.', 'लिस्टिंग सक्रिय हुई।', 'यादी सक्रिय झाली.')
              : trLang(widget.lang, 'Listing deactivated.', 'लिस्टिंग निष्क्रिय हुई।', 'यादी निष्क्रिय झाली.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3E5F5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _accent),
          const SizedBox(width: 4),
          Text(text,
              style: GoogleFonts.inter(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF4A148C))),
        ],
      ),
    );
  }

  // Web /equipment/machines "Add Equipment" sheet (EquipmentUpsertRequest).
  void _showMachineForm({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: strOf(existing ?? {}, ['name', 'model']));
    final typeCtrl = TextEditingController(text: strOf(existing ?? {}, ['type']));
    final locationCtrl = TextEditingController(text: strOf(existing ?? {}, ['location']));
    final hourlyCtrl = TextEditingController(
        text: numOf(existing ?? {}, ['hourlyRate'])?.toString() ?? '');
    final ratePerDayCtrl =
        TextEditingController(text: numOf(existing ?? {}, ['ratePerDay'])?.toString() ?? '');
    final capacityCtrl = TextEditingController(text: strOf(existing ?? {}, ['capacity']));
    final minQtyCtrl =
        TextEditingController(text: numOf(existing ?? {}, ['minBookingQty'])?.toString() ?? '');
    final travelCtrl = TextEditingController(text: strOf(existing ?? {}, ['travelCharge']));
    final notesCtrl = TextEditingController(text: strOf(existing ?? {}, ['notes']));
    var operatorOption = strOf(existing ?? {}, ['operatorOption'], 'withoutOperator');
    if (!const ['withoutOperator', 'withOperator', 'both'].contains(operatorOption)) {
      operatorOption = 'withoutOperator';
    }
    var pricingUnit = strOf(existing ?? {}, ['pricingUnit'], 'perHour');
    if (!const ['perHour', 'perAcre', 'perDay'].contains(pricingUnit)) {
      pricingUnit = 'perHour';
    }
    var fuelIncluded = existing?['fuelIncluded'] == true;
    // The Autocomplete field exposes its controller via fieldViewBuilder.
    var typeFieldCtrl = typeCtrl;
    var photoUrl = existing != null && existing['photos'] is List && (existing['photos'] as List).isNotEmpty
        ? (existing['photos'] as List).first.toString()
        : strOf(existing ?? {}, ['photoUrl']);
    var uploading = false;
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEdit
                ? trLang(widget.lang, 'Edit Equipment', 'उपकरण संपादित करें', 'उपकरण सुधारा')
                : trLang(widget.lang, 'Add Equipment', 'उपकरण जोड़ें', 'उपकरण जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Equipment Name *', 'उपकरण का नाम *', 'उपकरणाचे नाव *'),
                    icon: Icons.agriculture_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                Autocomplete<String>(
                  initialValue: TextEditingValue(text: typeCtrl.text),
                  optionsBuilder: (v) {
                    final q = v.text.toLowerCase();
                    return _typeSuggestions.where((t) => q.isEmpty || t.toLowerCase().contains(q));
                  },
                  fieldViewBuilder: (fCtx, ctrl, focus, onSubmit) {
                    typeFieldCtrl = ctrl;
                    return TextField(
                      controller: ctrl,
                      focusNode: focus,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Type *', 'प्रकार *', 'प्रकार *'),
                        hint: trLang(widget.lang, 'Tractor, Rotavator…', 'ट्रैक्टर, रोटावेटर…', 'ट्रॅक्टर, रोटाव्हेटर…'),
                      ),
                    );
                  },
                  onSelected: (v) => typeFieldCtrl.text = v,
                  optionsViewBuilder: (oCtx, onSel, opts) => Align(
                    alignment: Alignment.topLeft,
                    child: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(10),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280, maxHeight: 180),
                        child: ListView.builder(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: opts.length,
                          itemBuilder: (_, i) => ListTile(
                            dense: true,
                            title: Text(opts.elementAt(i), style: GoogleFonts.inter(fontSize: 12)),
                            onTap: () => onSel(opts.elementAt(i)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'District / Operating Area *', 'जिला / संचालन क्षेत्र *',
                        'जिल्हा / चालवणी क्षेत्र *'),
                    icon: Icons.place_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: operatorOption,
                  decoration: farmerInputDeco(
                      trLang(widget.lang, 'Operator Option *', 'ऑपरेटर विकल्प *', 'ऑपरेटर पर्याय *')),
                  items: [
                    for (final e in const [
                      ('withoutOperator', 'Without operator', 'बिना ऑपरेटर', 'ऑपरेटरशिवाय'),
                      ('withOperator', 'With operator', 'ऑपरेटर सहित', 'ऑपरेटरसह'),
                      ('both', 'Operator optional', 'ऑपरेटर वैकल्पिक', 'ऑपरेटर ऐच्छिक'),
                    ])
                      DropdownMenuItem(
                          value: e.$1,
                          child: Text(trLang(widget.lang, e.$2, e.$3, e.$4),
                              style: GoogleFonts.inter(fontSize: 12))),
                  ],
                  onChanged: (v) => setDlg(() => operatorOption = v ?? operatorOption),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: hourlyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Rate (₹) *', 'भाव (₹) *', 'भाव (₹) *'),
                    icon: Icons.currency_rupee_rounded,
                    hint: trLang(widget.lang, 'Enter your rate', 'अपना भाव दर्ज करें', 'तुमचा दर टाका'),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: pricingUnit,
                  decoration: farmerInputDeco(
                      trLang(widget.lang, 'Pricing Unit *', 'मूल्य इकाई *', 'भाव एकक *')),
                  items: [
                    for (final e in const [
                      ('perHour', 'Per hour', 'प्रति घंटा', 'प्रति तास'),
                      ('perAcre', 'Per acre', 'प्रति एकड़', 'प्रति एकर'),
                      ('perDay', 'Per day', 'प्रति दिन', 'प्रति दिवस'),
                    ])
                      DropdownMenuItem(
                          value: e.$1,
                          child: Text(trLang(widget.lang, e.$2, e.$3, e.$4),
                              style: GoogleFonts.inter(fontSize: 12))),
                  ],
                  onChanged: (v) => setDlg(() => pricingUnit = v ?? pricingUnit),
                ),
                if (pricingUnit == 'perDay') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: ratePerDayCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Per-Day Rate (₹)', 'प्रतिदिन भाव (₹)', 'प्रतिदिवस भाव (₹)'),
                      icon: Icons.currency_rupee_rounded,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: capacityCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Capacity / Spec', 'क्षमता / स्पेस', 'क्षमता / स्पेस'),
                    hint: trLang(widget.lang, 'e.g. 45 HP', 'जैसे 45 HP', 'उदा. 45 HP'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: minQtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Min Booking Qty', 'न्यूनतम बुकिंग मात्रा', 'किमान बुकिंग मात्रा'),
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: _accent,
                  value: fuelIncluded,
                  onChanged: (v) => setDlg(() => fuelIncluded = v),
                  title: Text(trLang(widget.lang, 'Fuel included', 'ईंधन सहित', 'इंधनसह'),
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
                TextField(
                  controller: travelCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Travel charge (optional)', 'यात्रा शुल्क (वैकल्पिक)', 'प्रवास शुल्क (ऐच्छिक)'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                // 2026-12-19: both options — system camera or gallery.
                                final picked = await pickImageWithSource(ctx, maxWidth: 1400, maxHeight: 1400);
                                if (picked == null) return;
                                setDlg(() => uploading = true);
                                try {
                                  final bytes = await picked.readAsBytes();
                                  final url = await ApiService.uploadAvatarImage(
                                      bytes: bytes, filename: picked.name);
                                  setDlg(() {
                                    uploading = false;
                                    photoUrl = url;
                                  });
                                } catch (e) {
                                  setDlg(() => uploading = false);
                                  if (ctx.mounted) {
                                    farmerToast(
                                        ctx,
                                        e is ApiException ? e.message : 'Upload failed',
                                        Colors.red.shade700);
                                  }
                                }
                              },
                        icon: uploading
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.photo_outlined, size: 15),
                        label: Text(
                          uploading
                              ? trLang(widget.lang, 'Uploading…', 'अपलोड हो रहा…', 'अपलोड होत आहे…')
                              : photoUrl.isNotEmpty
                                  ? trLang(widget.lang, 'Change Photo', 'फोटो बदलें', 'फोटो बदला')
                                  : trLang(
                                      widget.lang, 'Upload Photo', 'फोटो अपलोड करें', 'फोटो अपलोड करा'),
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    if (photoUrl.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          photoUrl,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.image_outlined, size: 20, color: Color(0xFF94A3B8)),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Notes', 'टिप्पणी', 'टीप')),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
              ],
            ),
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
                      final hourly = num.tryParse(hourlyCtrl.text.trim());
                      if (nameCtrl.text.trim().isEmpty ||
                          typeFieldCtrl.text.trim().isEmpty ||
                          locationCtrl.text.trim().isEmpty ||
                          hourly == null ||
                          hourly <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang,
                            'Name, type, operating area and rate are required.',
                            'नाम, प्रकार, संचालन क्षेत्र व भाव आवश्यक हैं।',
                            'नाव, प्रकार, चालवणी क्षेत्र व भाव आवश्यक आहे.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        // Mirrors the web submit (EquipmentUpsertRequest):
                        // perAcreRate only for perAcre, ratePerDay only for perDay.
                        final payload = <String, dynamic>{
                          'name': nameCtrl.text.trim(),
                          'type': typeFieldCtrl.text.trim(),
                          'hourlyRate': hourly,
                          'location': locationCtrl.text.trim(),
                          'operatorOption': operatorOption,
                          'capacity': capacityCtrl.text.trim(),
                          'pricingUnit': pricingUnit,
                          'fuelIncluded': fuelIncluded,
                          'travelCharge': travelCtrl.text.trim(),
                          'notes': notesCtrl.text.trim(),
                          'photos': photoUrl.trim().isNotEmpty ? [photoUrl.trim()] : <String>[],
                        };
                        if (pricingUnit == 'perAcre') payload['perAcreRate'] = hourly;
                        if (pricingUnit == 'perDay') {
                          final day = num.tryParse(ratePerDayCtrl.text.trim());
                          if (day != null && day > 0) payload['ratePerDay'] = day;
                        }
                        final minQty = num.tryParse(minQtyCtrl.text.trim());
                        if (minQty != null && minQty > 0) payload['minBookingQty'] = minQty;
                        await ApiService.saveEquipment(
                          payload,
                          equipmentId: isEdit ? strOf(existing, ['id', 'equipmentId']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            isEdit
                                ? trLang(widget.lang, 'Equipment updated.', 'उपकरण अपडेट हुआ।',
                                    'उपकरण अपडेट झाले.')
                                : trLang(
                                    widget.lang,
                                    'Equipment listed — it appears after the document review.',
                                    'उपकरण सूचीबद्ध — दस्तावेज़ समीक्षा के बाद दिखेगा।',
                                    'उपकरण नोंदवले — दस्तऐवज तपासणीनंतर दिसेल.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        final kyc = e.message.toLowerCase().contains('kyc');
                        setDlg(() {
                          busy = false;
                          error = kyc
                              ? trLang(
                                  widget.lang,
                                  'Complete your identity verification (KYC) to list equipment — see Profile & Verification.',
                                  'उपकरण सूचीबद्ध करने के लिए अपना पहचान सत्यापन (KYC) पूरा करें — प्रोफ़ाइल और सत्यापन देखें।',
                                  'उपकरण नोंदवण्यासाठी तुमचे ओळख पडताळणी (KYC) पूर्ण करा — प्रोफाइल आणि पडताळणी पहा.')
                              : e.message;
                        });
                      }
                    },
              child: Text(
                trLang(
                  widget.lang,
                  isEdit ? 'Save changes' : 'List Equipment',
                  isEdit ? 'परिवर्तन सहेजें' : 'उपकरण सूचीबद्ध करें',
                  isEdit ? 'बदल जतन करा' : 'उपकरण नोंदवा',
                ),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPricingRules(Map<String, dynamic> m) {
    final id = strOf(m, ['id', 'equipmentId']);
    final minCtrl = TextEditingController();
    final dailyCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            '${trLang(widget.lang, 'Pricing rules', 'मूल्य नियम', 'भाव नियम')} — ${strOf(m, ['name', 'model'])}',
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: minCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Minimum hours per booking (optional)', 'न्यूनतम घंटे (वैकल्पिक)', 'किमान तास (ऐच्छिक)'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: dailyCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Daily rate (₹, optional)', 'दैनिक भाव (₹, वैकल्पिक)', 'दैनंदिन भाव (₹, ऐच्छिक)'),
                  icon: Icons.currency_rupee_rounded,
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
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{};
                        final minH = num.tryParse(minCtrl.text.trim());
                        final daily = num.tryParse(dailyCtrl.text.trim());
                        if (minH != null) payload['minHours'] = minH;
                        if (daily != null) payload['dailyRate'] = daily;
                        if (payload.isEmpty) {
                          setDlg(() {
                            busy = false;
                            error = trLang(widget.lang, 'Enter at least one rule.',
                                'कम से कम एक नियम दर्ज करें।', 'किमान एक नियम टाका.');
                          });
                          return;
                        }
                        await ApiService.saveEquipmentPricingRules(id, payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Pricing rules saved.', 'मूल्य नियम सहेजे गए।', 'भाव नियम जतन झाले.'),
                            _accent,
                          );
                        }
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }
}
