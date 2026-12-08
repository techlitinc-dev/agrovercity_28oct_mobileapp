// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — My Equipment
// Web parity: /equipment/machines — machine registry: fleet cards (model,
// hourly/daily rate, availability, pricing-rules chip), add/edit machine
// (POST|PUT /v1/equipment — name, type, hourlyRate required), pricing
// rules (PUT .../pricing-rules), availability slots per machine (E4-E7).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'equipment_schedule_page.dart';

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
  String? _busyId;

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
    setState(() => _loading = true);
    final fleet = await ApiService.getEquipmentFleet();
    if (!mounted) return;
    setState(() {
      _fleet = fleet;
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
          trLang(widget.lang, 'Add Machine', 'मशीन जोड़ें', 'यंत्र जोडा'),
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

  void _showMachineForm({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: strOf(existing ?? {}, ['name', 'model']));
    final hourlyCtrl = TextEditingController(text: numOf(existing ?? {}, ['hourlyRate'])?.toString() ?? '');
    final capacityCtrl = TextEditingController(text: strOf(existing ?? {}, ['capacity']));
    final locationCtrl = TextEditingController(text: strOf(existing ?? {}, ['location']));
    var type = strOf(existing ?? {}, ['type']);
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEdit
                ? trLang(widget.lang, 'Edit machine', 'मशीन संपादित करें', 'यंत्र सुधारा')
                : trLang(widget.lang, 'Add machine', 'मशीन जोड़ें', 'यंत्र जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Name *', 'नाम *', 'नाव *'),
                    icon: Icons.agriculture_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: type.isEmpty ? null : type,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Type *', 'प्रकार *', 'प्रकार *')),
                  items: _types
                      .map((t) => DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => type = v ?? type,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: hourlyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Hourly rate (₹) *', 'घंटा भाव (₹) *', 'तास भाव (₹) *'),
                    icon: Icons.currency_rupee_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: capacityCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Capacity (optional)', 'क्षमता (वैकल्पिक)', 'क्षमता (ऐच्छिक)'),
                    hint: trLang(widget.lang, '40 HP, 8 ft…', '40 HP, 8 ft…', '40 HP, 8 ft…'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Location (optional)', 'स्थान (वैकल्पिक)', 'ठिकाण (ऐच्छिक)'),
                    icon: Icons.place_outlined,
                  ),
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
                      if (nameCtrl.text.trim().isEmpty || type.isEmpty || hourly == null || hourly <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Name, type and hourly rate are required.',
                            'नाम, प्रकार व घंटा भाव आवश्यक हैं।', 'नाव, प्रकार व तास भाव आवश्यक आहे.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'name': nameCtrl.text.trim(),
                          'type': type,
                          'hourlyRate': hourly,
                        };
                        if (capacityCtrl.text.trim().isNotEmpty) payload['capacity'] = capacityCtrl.text.trim();
                        if (locationCtrl.text.trim().isNotEmpty) payload['location'] = locationCtrl.text.trim();
                        await ApiService.saveEquipment(
                          payload,
                          equipmentId: isEdit ? strOf(existing, ['id', 'equipmentId']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            isEdit
                                ? trLang(widget.lang, 'Machine updated.', 'मशीन अपडेट हुई।', 'यंत्र अपडेट झाले.')
                                : trLang(widget.lang, 'Machine added.', 'मशीन जोड़ी गई।', 'यंत्र जोडले.'),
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
              child: Text(trLang(widget.lang, isEdit ? 'Save' : 'Add', isEdit ? 'सहेजें' : 'जोड़ें', isEdit ? 'जतन करा' : 'जोडा')),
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
