// ==========================================================================
// FARMER PAGE (docs/02) — converted from modal sheet to dedicated page
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/load_error_state.dart';
import 'farmer_page_common.dart';

class MyCropsPage extends StatefulWidget {
  final String lang;
  const MyCropsPage({super.key, this.lang = 'en'});

  @override
  State<MyCropsPage> createState() => _MyCropsPageState();
}

class _MyCropsPageState extends State<MyCropsPage> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _crops = [];
  String? _loadError;

  // NPK Calculator tab — web parity (/farmer/crops "NPK Calculator" tab,
  // "Fertiliser Recommendation (NPK)" form → POST /v1/advisory/npk).
  // N/P/K start empty (2026-12-17) — no demo 40/20/10 gets submitted.
  int _tab = 0;
  final _nCtrl = TextEditingController();
  final _pCtrl = TextEditingController();
  final _kCtrl = TextEditingController();
  String _npkCrop = 'onion';
  String _npkSoil = 'black';
  bool _npkBusy = false;
  Map<String, dynamic>? _npkResult;

  // NPK "Other" crop (2026-12-15): the Crop dropdown lists the 5 web-standard
  // crops, the farmer's own crop cycles, and "Other" — selecting it reveals a
  // free-text field so any crop name can be typed (POST /v1/advisory/npk
  // accepts any string, live-probed). `_npkOther` is the dropdown's sentinel
  // value for that option.
  static const String _npkOther = '__other__';
  final _npkOtherCtrl = TextEditingController();

  static const Map<String, String> _npkCrops = {
    'wheat': 'Wheat',
    'onion': 'Onion',
    'soybean': 'Soybean',
    'tomato': 'Tomato',
    'cotton': 'Cotton',
  };
  static const Map<String, String> _npkSoils = {
    'black': 'Black (regur)',
    'red': 'Red / laterite',
    'alluvial': 'Alluvial',
    'clay': 'Clay',
  };

  @override
  void initState() {
    super.initState();
    _loadCrops();
  }

  @override
  void dispose() {
    _nCtrl.dispose();
    _pCtrl.dispose();
    _kCtrl.dispose();
    _npkOtherCtrl.dispose();
    super.dispose();
  }

  /// Distinct crop names from the farmer's own crop cycles (My Crops tab),
  /// excluding the 5 web-standard NPK options — these become the "My Crops"
  /// group of the NPK Crop dropdown.
  List<String> get _userCropOptions {
    final std = _npkCrops.values.map((v) => v.toLowerCase()).toSet();
    final out = <String>[];
    for (final c in _crops) {
      final name = (c['crop'] ?? c['name'] ?? '').toString().trim();
      if (name.isEmpty || std.contains(name.toLowerCase())) continue;
      if (!out.contains(name)) out.add(name);
    }
    return out;
  }

  /// Display label for the currently selected NPK crop (used on the result
  /// header) — standard label, the user's crop name, or the typed Other name.
  String get _npkCropLabel {
    if (_npkCrop == _npkOther) return _npkOtherCtrl.text.trim();
    return _npkCrops[_npkCrop] ?? _npkCrop;
  }

  Future<void> _loadCrops() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    final list = await ApiService.getMyCropsData();
    if (mounted) {
      setState(() {
        _crops = list;
        _loadError = ApiService.lastLoadError(ApiService.tagFarmerCrops);
        _isLoading = false;
      });
    }
  }

  void _confirmDeleteCrop(Map<String, dynamic> crop) {
    final cropName = widget.lang == 'mr'
        ? strOf(crop, ['nameMr', 'name', 'cropName', 'crop'], '—')
        : strOf(crop, ['name', 'cropName', 'crop'], '—');
    final cycleId = strOf(crop, ['id', 'cycleId', 'cropCycleId']);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          _t(en: 'Delete Crop?', hi: 'फसल हटाएँ?', mr: 'पीक हटवायचे?'),
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Text(
          _t(
            en: '"$cropName" will be marked as deleted and removed from your list. The record stays with the admin for audit.',
            hi: '"$cropName" को हटा दिया जाएगा और आपकी सूची से हटा दिया जाएगा। रिकॉर्ड ऑडिट हेतु एडमिन के पास रहेगा।',
            mr: '"$cropName" हटवले जाईल आणि तुमच्या यादीतून काढले जाईल. ऑडिटसाठी नोंद प्रशासनाकडे राहील.',
          ),
          style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t(en: 'Cancel', hi: 'रद्द', mr: 'रद्द करा')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              if (cycleId.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(_t(
                        en: 'Cannot delete this crop (no cycle id).',
                        hi: 'यह फसल नहीं हटा सकते (साइकिल आईडी नहीं)।',
                        mr: 'हे पीक हटवू शकत नाही (सायकल आयडी नाही).')),
                    backgroundColor: Colors.red.shade700,
                  ),
                );
                return;
              }
              try {
                await ApiService.deleteMyCropCycle(cycleId);
                await _loadCrops();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(_t(
                        en: 'Crop deleted.',
                        hi: 'फसल हटा दी गई।',
                        mr: 'पीक हटवले.',
                      )),
                      backgroundColor: AppColors.primaryGreen,
                    ),
                  );
                }
              } on ApiException catch (e) {
                if (mounted) {
                  final isRole = e.code == 'FORBIDDEN_ROLE';
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(isRole
                          ? _t(
                              en: 'My Crops is a Farmer feature — switch to your Farmer profile (Switch Persona) and try again.',
                              hi: 'मेरी फसलें किसान सुविधा है — कृपया अपनी किसान प्रोफ़ाइल पर स्विच करें (स्विच परसोना) और पुनः प्रयास करें।',
                              mr: 'माझी पिके ही शेतकरी सुविधा आहे — कृपया तुमच्या शेतकरी प्रोफाइलवर स्विच करा (स्विच परसोना) आणि पुन्हा प्रयत्न करा.',
                            )
                          : e.message),
                      backgroundColor: Colors.red.shade700,
                    ),
                  );
                }
              }
            },
            child: Text(_t(en: 'Delete', hi: 'हटाएँ', mr: 'हटवा')),
          ),
        ],
      ),
    );
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  void _showAddCropDialog() {
    // Empty fields with per-field hints (2026-12-15) — no pre-filled demo
    // values; whatever the farmer types is what gets saved.
    final nameCtrl = TextEditingController();
    final acresCtrl = TextEditingController();
    final varietyCtrl = TextEditingController();
    final districtCtrl = TextEditingController();
    StorageService.getUser().then((u) {
      if (u != null && (u.district ?? '').isNotEmpty && districtCtrl.text.isEmpty) {
        districtCtrl.text = u.district!;
      }
    });
    String season = '';
    DateTime? plannedDate;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
        title: Text(
          _t(en: 'Add New Crop Cycle', hi: 'नई फसल जोड़ें', mr: 'नवीन पीक नोंदवा'),
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: _t(en: 'Crop Name *', hi: 'फसल का नाम *', mr: 'पिकाचे नाव *'),
                hintText: _t(en: 'Enter crop name', hi: 'फसल का नाम लिखें', mr: 'पिकाचे नाव लिहा'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: varietyCtrl,
              decoration: InputDecoration(
                labelText: _t(en: 'Variety', hi: 'किस्म / वाण', mr: 'वाण / व्हरायटी'),
                hintText: _t(en: 'Enter variety (optional)', hi: 'किस्म लिखें (वैकल्पिक)', mr: 'वाण लिहा (ऐच्छिक)'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: acresCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _t(en: 'Acres Area', hi: 'क्षेत्र (एकड़)', mr: 'क्षेत्र (एकर)'),
                hintText: _t(en: 'Enter area in acres', hi: 'क्षेत्र एकड़ में लिखें', mr: 'क्षेत्र एकरमध्ये लिहा'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: districtCtrl,
              decoration: InputDecoration(
                labelText: _t(en: 'District *', hi: 'जिला *', mr: 'जिल्हा *'),
                hintText: _t(en: 'Enter district', hi: 'जिला लिखें', mr: 'जिल्हा लिहा'),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: season.isEmpty ? null : season,
              decoration: InputDecoration(
                labelText: _t(en: 'Season (optional)', hi: 'मौसम (वैकल्पिक)', mr: 'हंगाम (ऐच्छिक)'),
              ),
              items: [
                DropdownMenuItem(
                  value: '',
                  child: Text(_t(en: 'Auto-detect', hi: 'स्वतः पहचानें', mr: 'स्वयं ओळखा')),
                ),
                const DropdownMenuItem(value: 'kharif', child: Text('Kharif')),
                const DropdownMenuItem(value: 'rabi', child: Text('Rabi')),
                const DropdownMenuItem(value: 'zaid', child: Text('Zaid')),
              ],
              onChanged: (v) => setDlg(() => season = v ?? ''),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: plannedDate ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) setDlg(() => plannedDate = picked);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: _t(en: 'Planned Sowing Date (optional)', hi: 'बुवाई की नियोजित तिथि (वैकल्पिक)',
                      mr: 'पेरणीची नियोजित तारीख (ऐच्छिक)'),
                ),
                child: Text(
                  plannedDate == null
                      ? _t(en: 'Tap to pick', hi: 'चुनने के लिए टैप करें', mr: 'निवडण्यासाठी टॅप करा')
                      : '${plannedDate!.year}-${plannedDate!.month.toString().padLeft(2, '0')}-${plannedDate!.day.toString().padLeft(2, '0')}',
                  style: GoogleFonts.inter(
                    color: plannedDate == null ? Colors.grey : null,
                  ),
                ),
              ),
            ),
          ],
        ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t(en: 'Cancel', hi: 'रद्द', mr: 'रद्द करा')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              // Required-field validation — never submit empty/junk defaults.
              if (nameCtrl.text.trim().isEmpty || districtCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(_t(
                      en: 'Crop Name and District are required.',
                      hi: 'फसल का नाम और जिला आवश्यक हैं।',
                      mr: 'पिकाचे नाव आणि जिल्हा आवश्यक आहे.',
                    )),
                    backgroundColor: Colors.red.shade700,
                  ),
                );
                return;
              }
              Navigator.pop(ctx);
              try {
                await ApiService.addMyCropCycle({
                  'name': nameCtrl.text.trim(),
                  'variety': varietyCtrl.text.trim(),
                  'acres': double.tryParse(acresCtrl.text.trim()),
                  'district': districtCtrl.text.trim(),
                  // Always send an explicit lowercase season — "Auto-detect"
                  // resolves here (same calendar rule as the web: Kharif
                  // Jun–Oct, Zaid Mar–May, else Rabi). Omitting it makes the
                  // server auto-detect with a capitalized season, and the
                  // case-sensitive crop_cycle id then splits one physical
                  // crop into two rows (user_Onion_Rabi + user_Onion_rabi).
                  'season': season.isNotEmpty
                      ? season
                      : () {
                          final m = DateTime.now().month;
                          if (m >= 6 && m <= 10) return 'kharif';
                          if (m >= 3 && m <= 5) return 'zaid';
                          return 'rabi';
                        }(),
                  if (plannedDate != null)
                    'plannedDate':
                        '${plannedDate!.year}-${plannedDate!.month.toString().padLeft(2, '0')}-${plannedDate!.day.toString().padLeft(2, '0')}',
                });
                await _loadCrops();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(_t(
                        en: 'Crop cycle added successfully!',
                        hi: 'फसल सफलतापूर्वक जोड़ी गई!',
                        mr: 'नवीन पीक यशस्वीपणे जोडले गेले!',
                      )),
                      backgroundColor: AppColors.primaryGreen,
                    ),
                  );
                }
              } on ApiException catch (e) {
                if (mounted) {
                  final isRole = e.code == 'FORBIDDEN_ROLE';
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(isRole
                          ? _t(
                              en: 'My Crops is a Farmer feature — switch to your Farmer profile (Switch Persona) and try again.',
                              hi: 'मेरी फसलें किसान सुविधा है — कृपया अपनी किसान प्रोफ़ाइल पर स्विच करें (स्विच परसोना) और पुनः प्रयास करें।',
                              mr: 'माझी पिके ही शेतकरी सुविधा आहे — कृपया तुमच्या शेतकरी प्रोफाइलवर स्विच करा (स्विच परसोना) आणि पुन्हा प्रयत्न करा.',
                            )
                          : e.message),
                      backgroundColor: Colors.red.shade700,
                    ),
                  );
                }
              }
            },
            child: Text(_t(en: 'Save Crop', hi: 'सहेजें', mr: 'जतन करा')),
          ),
        ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadCrops,
      lang: widget.lang,
      title: _t(
        en: 'My Crops (माझी पिके)',
        hi: 'मेरी फसलें (My Crops)',
        mr: 'माझी पिके (My Crops)',
      ),
      subtitle: _t(
        en: 'Active field cycles, days to harvest & schedules',
        hi: 'सक्रिय फसल चक्र, कटाई के दिन व सिंचन',
        mr: 'शेतातील उभी पिके, तोडणीचे दिवस व नियोजन',
      ),
      icon: Icons.grass_rounded,
      iconColor: const Color(0xFFB45309),
      scrollable: false,
      child: Column(
        children: [
          farmerTabPills(
            tabs: [
              _t(en: 'My Crops', hi: 'मेरी फसलें', mr: 'माझी पिके'),
              _t(en: 'NPK Calculator', hi: 'NPK कैलकुलेटर', mr: 'NPK कॅल्क्युलेटर'),
            ],
            selected: _tab,
            color: const Color(0xFFB45309),
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _tab == 1
                ? _buildNpkTab()
                : _isLoading
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: CircularProgressIndicator(color: AppColors.primaryGreen),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                        child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_crops.length} ${_t(en: 'Active Crops Standing', hi: 'सक्रिय फसलें', mr: 'सक्रिय उभी पिके')}',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _showAddCropDialog,
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text(_t(en: 'Add Crop', hi: 'फसल जोड़ें', mr: 'पीक जोडा')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (_loadError != null && _crops.isEmpty)
                  LoadErrorState(
                    message: _loadError!,
                    onRetry: _loadCrops,
                    retryLabel: _t(en: 'Retry', hi: 'पुनः प्रयास', mr: 'पुन्हा प्रयत्न'),
                  )
                else if (_crops.isEmpty)
                  farmerEmptyState(
                    Icons.grass_rounded,
                    _t(en: 'No crops yet', hi: 'अभी कोई फसल नहीं', mr: 'अजून पीक नाही'),
                    _t(
                      en: 'Tap "Add Crop" to record your first crop cycle.',
                      hi: 'अपना पहला फसल चक्र जोड़ने के लिए "फसल जोड़ें" दबाएँ।',
                      mr: 'तुमची पहिली पीक नोंदणी करण्यासाठी "पीक जोडा" दाबा.',
                    ),
                    const Color(0xFF2E7D32),
                  )
                else
                  ..._crops.map((c) {
                  final progress = (c['progress'] as num?)?.toDouble() ?? 0.5;
                  final color = Color(c['colorHex'] ?? 0xFF2E7D32);
                  final cropName = widget.lang == 'mr'
                      ? strOf(c, ['nameMr', 'name', 'cropName', 'crop'], '—')
                      : strOf(c, ['name', 'cropName', 'crop'], '—');
                  final stageText = widget.lang == 'mr'
                      ? strOf(c, ['stageMr', 'stage', 'currentStage', 'status'], '—')
                      : strOf(c, ['stage', 'currentStage', 'status'], '—');
                  final nextActionText = widget.lang == 'mr'
                      ? strOf(c, ['nextActionMr', 'nextAction'])
                      : strOf(c, ['nextAction']);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x06000000),
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.eco_rounded, color: color, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cropName,
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    '${strOf(c, ['variety'], '—')} • ${c['acres'] ?? c['areaAcres'] ?? c['area'] ?? '—'} ${_t(en: 'Acres', hi: 'एकड़', mr: 'एकर')}',
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (c['healthScore'] != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${c['healthScore']}% Health',
                                  style: GoogleFonts.inter(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF15803D),
                                  ),
                                ),
                              ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: _t(en: 'Delete crop', hi: 'फसल हटाएँ', mr: 'पीक हटवा'),
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 18, color: Color(0xFF94A3B8)),
                              onPressed: () => _confirmDeleteCrop(c),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Progress Bar
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              stageText,
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF334155),
                              ),
                            ),
                            Text(
                              '${c['daysElapsed'] ?? '—'}/${c['totalCycleDays'] ?? '—'} Days',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor: const Color(0xFFE2E8F0),
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                            minHeight: 6,
                          ),
                        ),

                        if (nextActionText.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFF1F5F9)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.alarm_on_rounded, size: 14, color: Color(0xFF0288D1)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${_t(en: 'Next Action', hi: 'अगला कार्य', mr: 'पुढील काम')}: $nextActionText',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: const Color(0xFF334155),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ),
                    ),
          ),
        ],
      ),
    );
  }

  /// NPK Calculator tab — "Fertiliser Recommendation (NPK)" form + dosage
  /// result card (web parity: /farmer/crops → NPK Calculator).
  Widget _buildNpkTab() {
    const accent = Color(0xFF2E7D32);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        farmerCard(
          borderColor: const Color(0xFFA5D6A7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.science_rounded, color: accent, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _t(
                        en: 'Fertiliser Recommendation (NPK)',
                        hi: 'उर्वरक सिफारिश (NPK)',
                        mr: 'खत शिफारस (NPK)',
                      ),
                      style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _t(
                  en: 'Enter soil N-P-K (kg/ha) to get Urea, DAP & MOP dosage per acre.',
                  hi: 'मिट्टी का N-P-K (किग्रा/हेक्टेयर) डालें — प्रति एकड़ यूरिया, DAP व MOP मात्रा पाएं।',
                  mr: 'मातीचे N-P-K (किलो/हेक्टर) भरा — प्रति एकर यूरिया, DAP व MOP प्रमाण मिळवा.',
                ),
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(
                        _t(en: 'N (kg/ha)', hi: 'N (किग्रा/हेक्टेयर)', mr: 'N (किलो/हेक्टर)'),
                        hint: _t(en: 'e.g. 40', hi: 'जैसे 40', mr: 'उदा. 40'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _pCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(
                        _t(en: 'P (kg/ha)', hi: 'P (किग्रा/हेक्टेयर)', mr: 'P (किलो/हेक्टर)'),
                        hint: _t(en: 'e.g. 20', hi: 'जैसे 20', mr: 'उदा. 20'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _kCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(
                        _t(en: 'K (kg/ha)', hi: 'K (किग्रा/हेक्टेयर)', mr: 'K (किलो/हेक्टर)'),
                        hint: _t(en: 'e.g. 10', hi: 'जैसे 10', mr: 'उदा. 10'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _npkCrop,
                decoration: farmerInputDeco(_t(en: 'Crop', hi: 'फसल', mr: 'पीक')),
                items: [
                  // Web-standard NPK crops (MyCropsView parity).
                  ..._npkCrops.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))),
                  // Crops the farmer added in My Crops (2026-12-15).
                  if (_userCropOptions.isNotEmpty) ...[
                    DropdownMenuItem(
                      enabled: false,
                      child: Text(
                        _t(en: '— My Crops —', hi: '— मेरी फसलें —', mr: '— माझी पिके —'),
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                      ),
                    ),
                    ..._userCropOptions.map((c) => DropdownMenuItem(value: c, child: Text(c))),
                  ],
                  DropdownMenuItem(
                    value: _npkOther,
                    child: Text(_t(en: 'Other…', hi: 'अन्य…', mr: 'इतर…')),
                  ),
                ],
                onChanged: (v) => setState(() => _npkCrop = v ?? 'onion'),
              ),
              // Free-text crop name, shown only for the "Other" option.
              if (_npkCrop == _npkOther) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _npkOtherCtrl,
                  decoration: farmerInputDeco(
                    _t(en: 'Crop Name *', hi: 'फसल का नाम *', mr: 'पिकाचे नाव *'),
                    hint: _t(en: 'Enter crop name', hi: 'फसल का नाम लिखें', mr: 'पिकाचे नाव लिहा'),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _npkSoil,
                decoration: farmerInputDeco(_t(en: 'Soil Type', hi: 'मिट्टी का प्रकार', mr: 'मातीचा प्रकार')),
                items: _npkSoils.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                    .toList(),
                onChanged: (v) => setState(() => _npkSoil = v ?? 'black'),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _npkBusy
                    ? null
                    : () async {
                        // Resolve the crop: "Other" sends the typed name (any
                        // string the server accepts — validated non-empty).
                        final crop = _npkCrop == _npkOther
                            ? _npkOtherCtrl.text.trim()
                            : _npkCrop;
                        if (crop.isEmpty) {
                          farmerToast(
                            context,
                            _t(
                              en: 'Enter a crop name for "Other".',
                              hi: '"अन्य" के लिए फसल का नाम लिखें।',
                              mr: '"इतर"साठी पिकाचे नाव लिहा.',
                            ),
                            Colors.red.shade700,
                          );
                          return;
                        }
                        setState(() {
                          _npkBusy = true;
                          _npkResult = null;
                        });
                        try {
                          final result = await ApiService.getNpkAdvice(
                            n: double.tryParse(_nCtrl.text) ?? 0,
                            p: double.tryParse(_pCtrl.text) ?? 0,
                            k: double.tryParse(_kCtrl.text) ?? 0,
                            crop: crop,
                            soilType: _npkSoil,
                          );
                          setState(() => _npkResult = result);
                        } on ApiException catch (e) {
                          if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                        } finally {
                          if (mounted) setState(() => _npkBusy = false);
                        }
                      },
                icon: _npkBusy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.calculate_rounded, size: 16),
                label: Text(_t(en: 'Get Recommendation', hi: 'सिफारिश पाएं', mr: 'शिफारस मिळवा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  textStyle: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
        if (_npkResult != null) ...[
          const SizedBox(height: 4),
          farmerCard(
            borderColor: const Color(0xFFA5D6A7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _t(
                    en: 'Dosage per Acre ($_npkCropLabel • ${_npkSoils[_npkSoil]})',
                    hi: 'प्रति एकड़ मात्रा ($_npkCropLabel • ${_npkSoils[_npkSoil]})',
                    mr: 'प्रति एकर प्रमाण ($_npkCropLabel • ${_npkSoils[_npkSoil]})',
                  ),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _npkDoseTile(
                        _t(en: 'Urea', hi: 'यूरिया', mr: 'युरिया'),
                        _npkResult!['ureaKgPerAcre'],
                        const Color(0xFF0369A1),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _npkDoseTile(
                        'DAP',
                        _npkResult!['dapKgPerAcre'],
                        const Color(0xFFB45309),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _npkDoseTile(
                        'MOP',
                        _npkResult!['mopKgPerAcre'],
                        const Color(0xFF6D28D9),
                      ),
                    ),
                  ],
                ),
                if ((_npkResult!['recommendations'] as List?)?.isNotEmpty == true) ...[
                  const Divider(height: 20, color: Color(0xFFF1F5F9)),
                  ...(_npkResult!['recommendations'] as List).map((r) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 15, color: accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              r.toString(),
                              style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF334155)),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _npkDoseTile(String label, dynamic value, Color color) {
    final num? v = value is num ? value : num.tryParse('$value');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            v != null ? v.toStringAsFixed(1) : '—',
            style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w900, color: color),
          ),
          Text(
            _t(en: 'kg/acre', hi: 'किग्रा/एकड़', mr: 'किलो/एकर'),
            style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}
