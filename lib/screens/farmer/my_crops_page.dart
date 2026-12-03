// ==========================================================================
// FARMER PAGE (docs/02) — converted from modal sheet to dedicated page
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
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

  // NPK Calculator tab — web parity (/farmer/crops "NPK Calculator" tab,
  // "Fertiliser Recommendation (NPK)" form → POST /v1/advisory/npk)
  int _tab = 0;
  final _nCtrl = TextEditingController(text: '40');
  final _pCtrl = TextEditingController(text: '20');
  final _kCtrl = TextEditingController(text: '10');
  String _npkCrop = 'onion';
  String _npkSoil = 'black';
  bool _npkBusy = false;
  Map<String, dynamic>? _npkResult;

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

  Future<void> _loadCrops() async {
    setState(() => _isLoading = true);
    final list = await ApiService.getMyCropsData();
    if (mounted) {
      setState(() {
        _crops = list;
        _isLoading = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  void _showAddCropDialog() {
    final nameCtrl = TextEditingController(text: 'Pomegranate (डाळिंब - भगवा)');
    final acresCtrl = TextEditingController(text: '1.5');
    final varietyCtrl = TextEditingController(text: 'Bhagwa Super');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          _t(en: 'Add New Crop Cycle', hi: 'नई फसल जोड़ें', mr: 'नवीन पीक नोंदवा'),
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: _t(en: 'Crop Name', hi: 'फसल का नाम', mr: 'पिकाचे नाव'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: varietyCtrl,
              decoration: InputDecoration(
                labelText: _t(en: 'Variety', hi: 'किस्म / वाण', mr: 'वाण / व्हरायटी'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: acresCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _t(en: 'Acres Area', hi: 'क्षेत्र (एकड़)', mr: 'क्षेत्र (एकर)'),
              ),
            ),
          ],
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
              Navigator.pop(ctx);
              await ApiService.addMyCropCycle({
                'name': nameCtrl.text,
                'nameMr': nameCtrl.text,
                'variety': varietyCtrl.text,
                'acres': double.tryParse(acresCtrl.text) ?? 1.0,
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
            },
            child: Text(_t(en: 'Save Crop', hi: 'सहेजें', mr: 'जतन करा')),
          ),
        ],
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
                      decoration: farmerInputDeco(_t(en: 'N (kg/ha)', hi: 'N (किग्रा/हेक्टेयर)', mr: 'N (किलो/हेक्टर)')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _pCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(_t(en: 'P (kg/ha)', hi: 'P (किग्रा/हेक्टेयर)', mr: 'P (किलो/हेक्टर)')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _kCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(_t(en: 'K (kg/ha)', hi: 'K (किग्रा/हेक्टेयर)', mr: 'K (किलो/हेक्टर)')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _npkCrop,
                decoration: farmerInputDeco(_t(en: 'Crop', hi: 'फसल', mr: 'पीक')),
                items: _npkCrops.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                    .toList(),
                onChanged: (v) => setState(() => _npkCrop = v ?? 'onion'),
              ),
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
                        setState(() {
                          _npkBusy = true;
                          _npkResult = null;
                        });
                        try {
                          final result = await ApiService.getNpkAdvice(
                            n: double.tryParse(_nCtrl.text) ?? 0,
                            p: double.tryParse(_pCtrl.text) ?? 0,
                            k: double.tryParse(_kCtrl.text) ?? 0,
                            crop: _npkCrop,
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
                    en: 'Dosage per Acre (${_npkCrops[_npkCrop]} • ${_npkSoils[_npkSoil]})',
                    hi: 'प्रति एकड़ मात्रा (${_npkCrops[_npkCrop]} • ${_npkSoils[_npkSoil]})',
                    mr: 'प्रति एकर प्रमाण (${_npkCrops[_npkCrop]} • ${_npkSoils[_npkSoil]})',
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
