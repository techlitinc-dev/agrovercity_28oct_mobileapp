// ==========================================================================
// WOMAN HUB PAGE (docs/03) — Kitchen Garden Planner
// Web parity: /womenHub/garden (womenhub/GardenPlannerView.tsx) — crops with
// the 5-stage growth tracker (one-tap advance), add/edit/delete crops,
// water/fertilizer reminders (add + mark done), yield log, templates.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class GardenPlannerPage extends StatefulWidget {
  final String lang;
  const GardenPlannerPage({super.key, this.lang = 'en'});

  @override
  State<GardenPlannerPage> createState() => _GardenPlannerPageState();
}

class _GardenPlannerPageState extends State<GardenPlannerPage> {
  static const Color _accent = Color(0xFF059669);
  static const _stages = ['sowing', 'sprout', 'vegetative', 'flowering', 'harvest'];
  static const _stageLabels = {
    'sowing': 'Sowing',
    'sprout': 'Sprout',
    'vegetative': 'Vegetative',
    'flowering': 'Flowering',
    'harvest': 'Harvest',
  };

  bool _loading = true;
  Map<String, dynamic> _data = {};
  List<Map<String, dynamic>> _templates = [];
  String? _busyId;

  List<Map<String, dynamic>> get _crops => _data['items'] is List
      ? List<Map<String, dynamic>>.from((_data['items'] as List).whereType<Map>())
      : <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getGardenCrops(),
      ApiService.getGardenTemplates(),
    ]);
    if (!mounted) return;
    setState(() {
      _data = results[0] as Map<String, dynamic>;
      _templates = results[1] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  Future<void> _run(String id, Future<void> Function() action, [String? okMsg]) async {
    setState(() => _busyId = id);
    try {
      await action();
      if (okMsg != null && mounted) farmerToast(context, okMsg, _accent);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final calendar = _data['calendar'] is Map
        ? Map<String, dynamic>.from(_data['calendar'] as Map)
        : <String, dynamic>{};
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Kitchen Garden Planner', 'किचन गार्डन प्लानर', 'किचन गार्डन प्लॅनर'),
      subtitle: trLang(
        widget.lang,
        'Seasonal planner, water/fertilizer reminders & yield log',
        'मौसमी प्लानर, पानी/खाद रिमाइंडर और उपज लॉग',
        'हंगामी प्लॅनर, पाणी/खत स्मरणपत्रे व उत्पादन नोंद',
      ),
      icon: Icons.yard_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading garden…', 'गार्डन लोड हो रहा है…', 'गार्डन लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (strOf(calendar, ['label']).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '${trLang(widget.lang, 'Indian calendar', 'भारतीय कैलेंडर', 'भारतीय कॅलेंडर')}: ${strOf(calendar, ['label'])}',
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFFB45309)),
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openCropForm(),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(trLang(widget.lang, 'Add Crop', 'फसल जोड़ें', 'पीक जोडा')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (_crops.isEmpty)
                  farmerEmptyState(
                    Icons.yard_outlined,
                    trLang(widget.lang, 'No crops yet', 'अभी कोई फसल नहीं', 'अजून पिके नाहीत'),
                    trLang(
                      widget.lang,
                      'Add your first kitchen-garden crop to start the growth tracker.',
                      'ग्रोथ ट्रैकर शुरू करने के लिए अपनी पहली किचन-गार्डन फसल जोड़ें।',
                      'ग्रोथ ट्रॅकर सुरू करण्यासाठी तुमचे पहिले किचन-गार्डन पीक जोडा.',
                    ),
                    _accent,
                  )
                else
                  ..._crops.map(_cropCard),
                if (_templates.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  farmerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(trLang(widget.lang, 'Garden templates', 'गार्डन टेम्पलेट', 'गार्डन टेम्पलेट'),
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                        const SizedBox(height: 6),
                        ..._templates.map((t) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('• ${strOf(t, ['name', 'title'], 'Template')}',
                                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569))),
                            )),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _cropCard(Map<String, dynamic> crop) {
    final id = strOf(crop, ['id', '_id']);
    final stage = strOf(crop, ['stage'], 'sowing');
    final stageIdx = _stages.indexOf(stage).clamp(0, _stages.length - 1);
    final reminders = crop['reminders'] is List
        ? List<Map<String, dynamic>>.from((crop['reminders'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final pendingReminders = reminders.where((r) => strOf(r, ['doneAt']).isEmpty).toList();
    final yields = crop['yields'] is List ? (crop['yields'] as List) : const [];
    final busy = _busyId == id;

    return farmerCard(
      borderColor: const Color(0xFFA7F3D0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strOf(crop, ['name'], trLang(widget.lang, 'Crop', 'फसल', 'पीक')),
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                    Text(
                      [
                        if (strOf(crop, ['nutritionTag', 'nutrition']).isNotEmpty)
                          strOf(crop, ['nutritionTag', 'nutrition']),
                        if (strOf(crop, ['season']).isNotEmpty) strOf(crop, ['season']),
                        if (strOf(crop, ['sownOn']).isNotEmpty)
                          '${trLang(widget.lang, 'sown', 'बुवाई', 'पेरणी')} ${strOf(crop, ['sownOn'])}',
                      ].where((e) => e.isNotEmpty).join(' · '),
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),
              if (busy)
                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              else
                Row(
                  children: [
                    IconButton(
                      onPressed: () => _openCropForm(existing: crop),
                      tooltip: trLang(widget.lang, 'Edit', 'संपादित करें', 'संपादित करा'),
                      icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF94A3B8)),
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      onPressed: () => _run(id, () => ApiService.deleteGardenCrop(id),
                          trLang(widget.lang, 'Crop removed.', 'फसल हटाई गई।', 'पीक हटवले.')),
                      tooltip: trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा'),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Color(0xFFE11D48)),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          // Growth-stage tracker (web verbatim pipeline)
          Row(
            children: [
              for (var i = 0; i < _stages.length; i++) ...[
                if (i > 0)
                  Expanded(
                    child: Container(
                      height: 3,
                      color: i <= stageIdx ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                    ),
                  ),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= stageIdx ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_stageLabels[stage] ?? stage}${stageIdx < _stages.length - 1 ? '  → ${_stageLabels[_stages[stageIdx + 1]]}' : ''}',
                  style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF065F46)),
                ),
              ),
              if (stageIdx < _stages.length - 1)
                ElevatedButton(
                  onPressed: busy
                      ? null
                      : () => _run(
                            id,
                            () => ApiService.setGardenCropStage(id, _stages[stageIdx + 1]),
                            trLang(widget.lang, 'Stage advanced to ${_stageLabels[_stages[stageIdx + 1]]}.',
                                'स्टेज ${_stageLabels[_stages[stageIdx + 1]]} पर बढ़ाया गया।',
                                'स्टेज ${_stageLabels[_stages[stageIdx + 1]]} वर नेहले.'),
                          ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                  child: Text(trLang(widget.lang, 'Advance Stage', 'स्टेज आगे बढ़ाएं', 'स्टेज पुढे नेहा')),
                ),
            ],
          ),
          if (pendingReminders.isNotEmpty) ...[
            const SizedBox(height: 6),
            ...pendingReminders.map((r) => Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${strOf(r, ['type'])} · ${trLang(widget.lang, 'due', 'देय', 'देय')} ${strOf(r, ['dueDate'])}',
                          style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF92400E)),
                        ),
                      ),
                      GestureDetector(
                        onTap: busy
                            ? null
                            : () => _run(
                                  id,
                                  () => ApiService.completeGardenCropReminder(id, strOf(r, ['id', '_id'])),
                                  trLang(widget.lang, 'Reminder done.', 'रिमाइंडर पूरा हुआ।', 'स्मरणपत्र पूर्ण झाले.'),
                                ),
                        child: Text(trLang(widget.lang, 'Mark done', 'पूरा करें', 'पूर्ण करा'),
                            style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF047857))),
                      ),
                    ],
                  ),
                )),
          ],
          if (yields.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${trLang(widget.lang, 'Yield log', 'उपज लॉग', 'उत्पादन नोंद')}: ${yields.length}',
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
              ),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _smallAction(Icons.water_drop_outlined, trLang(widget.lang, 'Water reminder', 'पानी रिमाइंडर', 'पाणी स्मरणपत्र'),
                  () => _openReminderForm(id, 'water')),
              _smallAction(Icons.grass_outlined, trLang(widget.lang, 'Fertilizer reminder', 'खाद रिमाइंडर', 'खत स्मरणपत्र'),
                  () => _openReminderForm(id, 'fertilizer')),
              _smallAction(Icons.scale_outlined, trLang(widget.lang, 'Log yield', 'उपज दर्ज करें', 'उत्पादन नोंदवा'),
                  () => _openYieldForm(id)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallAction(IconData icon, String label, VoidCallback onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 12),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF475569),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        textStyle: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _openCropForm({Map<String, dynamic>? existing}) {
    final editing = existing != null;
    final nameCtrl = TextEditingController(text: strOf(existing ?? {}, ['name']));
    final nutritionCtrl =
        TextEditingController(text: strOf(existing ?? {}, ['nutritionTag', 'nutrition']));
    final seasonCtrl = TextEditingController(text: strOf(existing ?? {}, ['season']));
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            editing
                ? trLang(widget.lang, 'Edit Crop', 'फसल संपादित करें', 'पीक संपादित करा')
                : trLang(widget.lang, 'Add Crop', 'फसल जोड़ें', 'पीक जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nameCtrl,
                onChanged: (_) => setDlg(() {}),
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Crop name *', 'फसल का नाम *', 'पीकाचे नाव *'),
                  hint: trLang(widget.lang, 'spinach, methi, tomato…', 'पालक, मेथी, टमाटर…', 'पालक, मेथी, टोमॅटो…'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nutritionCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Nutrition tag', 'न्यूट्रिशन टैग', 'पोषण टॅग'),
                  hint: trLang(widget.lang, 'iron, vitamin A…', 'आयरन, विटामिन A…', 'लोह, जीवनसत्त्वे A…'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: seasonCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Season', 'मौसम', 'हंगाम'),
                  hint: trLang(widget.lang, 'e.g. winter', 'जैसे सर्दी', 'उदा. हिवाळा'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || nameCtrl.text.trim().isEmpty)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.saveGardenCrop(
                          {
                            'name': nameCtrl.text.trim(),
                            if (nutritionCtrl.text.trim().isNotEmpty)
                              'nutritionTag': nutritionCtrl.text.trim(),
                            if (seasonCtrl.text.trim().isNotEmpty)
                              'season': seasonCtrl.text.trim(),
                          },
                          cropId: editing ? strOf(existing, ['id', '_id']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            editing
                                ? trLang(widget.lang, 'Crop updated.', 'फसल अपडेट हुई।', 'पीक अपडेट झाले.')
                                : trLang(widget.lang, 'Crop added to the planner.', 'फसल प्लानर में जोड़ी गई।', 'पीक प्लॅनरमध्ये जोडले.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  void _openReminderForm(String cropId, String type) {
    String dueDate = DateTime.now().add(const Duration(days: 2)).toIso8601String().substring(0, 10);
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('$type ${trLang(widget.lang, 'reminder', 'रिमाइंडर', 'स्मरणपत्र')}',
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Builder(
            builder: (inner) => InkWell(
              onTap: () async {
                final now = DateTime.now();
                final d = await showDatePicker(
                    context: inner, initialDate: now, firstDate: now, lastDate: DateTime(now.year + 2));
                if (d != null) {
                  setDlg(() => dueDate =
                      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                }
              },
              child: InputDecorator(
                decoration: farmerInputDeco(trLang(widget.lang, 'Due date', 'देय तिथि', 'देय तारीख'),
                    icon: Icons.calendar_month_rounded),
                child: Text(dueDate, style: GoogleFonts.inter(fontSize: 12)),
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.addGardenCropReminder(cropId, {'type': type, 'dueDate': dueDate});
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, '$type reminder set for $dueDate.',
                                '$type रिमाइंडर $dueDate के लिए सेट हुआ।', '$type स्मरणपत्र $dueDate साठी सेट झाले.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Set Reminder', 'रिमाइंडर सेट करें', 'स्मरणपत्र सेट करा')),
            ),
          ],
        ),
      ),
    );
  }

  void _openYieldForm(String cropId) {
    final qtyCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Log yield', 'उपज दर्ज करें', 'उत्पादन नोंदवा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setDlg(() {}),
                decoration: farmerInputDeco(trLang(widget.lang, 'Quantity (kg) *', 'मात्रा (किलो) *', 'प्रमाण (किलो) *')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Note (optional)', 'नोट (वैकल्पिक)', 'टीप (ऐच्छिक)')),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || (double.tryParse(qtyCtrl.text) ?? 0) <= 0)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.addGardenCropYield(cropId, {
                          'quantityKg': double.tryParse(qtyCtrl.text) ?? 0,
                          if (noteCtrl.text.trim().isNotEmpty) 'note': noteCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Yield logged.', 'उपज दर्ज हुई।', 'उत्पादन नोंदवले.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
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
