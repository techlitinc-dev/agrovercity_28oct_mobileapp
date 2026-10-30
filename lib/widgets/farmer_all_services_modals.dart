import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';

/// Helper to render consistent Agrovercity Modal Container
Widget _buildServicesSheetWrapper({
  required BuildContext context,
  required String title,
  required String subtitle,
  required IconData icon,
  required Color iconColor,
  required Widget child,
}) {
  final sheetHeight = MediaQuery.of(context).size.height * 0.88;

  return SizedBox(
    height: sheetHeight,
    child: Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 44,
                height: 4.5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: iconColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.inter(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                        Text(
                          subtitle,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: const Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  // Server live badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFA5D6A7)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF2E7D32),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '65.20.92.22',
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF2E7D32),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 22),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),

            // Scrollable body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: child,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ==========================================
// 1. FARMER COCKPIT MODAL SHEET
// ==========================================
class FarmerCockpitSheet extends StatefulWidget {
  final String lang;
  const FarmerCockpitSheet({super.key, this.lang = 'mr'});

  @override
  State<FarmerCockpitSheet> createState() => _FarmerCockpitSheetState();
}

class _FarmerCockpitSheetState extends State<FarmerCockpitSheet> {
  bool _isLoading = true;
  Map<String, dynamic> _cockpit = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final data = await ApiService.getFarmerCockpitData();
    if (mounted) {
      setState(() {
        _cockpit = data;
        _isLoading = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    return _buildServicesSheetWrapper(
      context: context,
      title: _t(
        en: 'Farmer Cockpit',
        hi: 'किसान कॉकपिट (Farmer Cockpit)',
        mr: 'शेतकरी कॉकपिट (Farmer Cockpit)',
      ),
      subtitle: _t(
        en: 'Live farm telemetry & control hub',
        hi: 'लाइव कृषि टेलीमेट्री एवं नियंत्रण केंद्र',
        mr: 'थेट शेती नियंत्रण केंद्र व टेलीमेट्री',
      ),
      icon: Icons.speed_rounded,
      iconColor: const Color(0xFF1E7B44),
      child: _isLoading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: AppColors.primaryGreen),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Farmer identity badge
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E7B44), Color(0xFF14532D)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
                        ),
                        child: const Icon(Icons.person, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _cockpit['farmerName'] ?? 'Rajesh Kumar',
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_cockpit['village']}, ${_cockpit['district']}',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.amber,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.stars_rounded, color: Color(0xFF5D4037), size: 14),
                            const SizedBox(width: 4),
                            Text(
                              '${_cockpit['agriCoins']} Coins',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF5D4037),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 2x2 Telemetry Metric Grid
                GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 2.1,
                  children: [
                    _buildCockpitPill(
                      label: _t(en: 'Total Land', hi: 'कुल भूमि', mr: 'एकूण जमीन'),
                      value: '${_cockpit['landAreaAcres']} Acres',
                      icon: Icons.landscape_outlined,
                      color: const Color(0xFF2E7D32),
                      bgColor: const Color(0xFFE8F5E9),
                    ),
                    _buildCockpitPill(
                      label: _t(en: 'Standing Crops', hi: 'सक्रिय फसलें', mr: 'उभी पिके'),
                      value: '${_cockpit['standingCropsCount']} Cycles',
                      icon: Icons.eco_outlined,
                      color: const Color(0xFFE65100),
                      bgColor: const Color(0xFFFFF3E0),
                    ),
                    _buildCockpitPill(
                      label: _t(en: 'Soil Health', hi: 'मृदा स्वास्थ्य', mr: 'माती आरोग्य'),
                      value: '88% Optimal',
                      icon: Icons.science_outlined,
                      color: const Color(0xFF0288D1),
                      bgColor: const Color(0xFFE1F5FE),
                    ),
                    _buildCockpitPill(
                      label: _t(en: 'Produce Lots', hi: 'फसल लॉट', mr: 'शेतमाल लॉट'),
                      value: '${_cockpit['activeLotsCount']} Listed',
                      icon: Icons.sell_outlined,
                      color: const Color(0xFF6A1B9A),
                      bgColor: const Color(0xFFF3E5F5),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Urgent Tasks Header
                Text(
                  _t(
                    en: 'Today\'s Recommended Farm Tasks',
                    hi: 'आज के अनुशंसित कृषि कार्य',
                    mr: 'आजची नियोजित शेती कामे (Farm Tasks)',
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 8),

                if (_cockpit['urgentTasks'] != null)
                  ...(_cockpit['urgentTasks'] as List).map((task) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.check_circle_outline_rounded,
                                color: Color(0xFF2E7D32), size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.lang == 'mr'
                                      ? (task['titleMr'] ?? task['title'])
                                      : task['title'],
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  task['desc'] ?? '',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              task['priority'] ?? 'High',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                const SizedBox(height: 12),

                // Refresh Status Button
                OutlinedButton.icon(
                  onPressed: _loadData,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(_t(
                    en: 'Refresh Cockpit Telemetry',
                    hi: 'कॉकपिट टेलीमेट्री रीफ्रेश करें',
                    mr: 'कॉकपिट टेलीमेट्री ताजी करा',
                  )),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryGreen,
                    side: const BorderSide(color: AppColors.primaryGreen),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildCockpitPill({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    color: const Color(0xFF475569),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 2. MY CROPS MODAL SHEET
// ==========================================
class MyCropsSheet extends StatefulWidget {
  final String lang;
  const MyCropsSheet({super.key, this.lang = 'mr'});

  @override
  State<MyCropsSheet> createState() => _MyCropsSheetState();
}

class _MyCropsSheetState extends State<MyCropsSheet> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _crops = [];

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
    return _buildServicesSheetWrapper(
      context: context,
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
      child: _isLoading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: AppColors.primaryGreen),
              ),
            )
          : Column(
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
                  final cropName = widget.lang == 'mr' ? (c['nameMr'] ?? c['name']) : c['name'];
                  final stageText = widget.lang == 'mr' ? (c['stageMr'] ?? c['stage']) : c['stage'];
                  final nextActionText =
                      widget.lang == 'mr' ? (c['nextActionMr'] ?? c['nextAction']) : c['nextAction'];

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
                                    '${c['variety']} • ${c['acres']} ${_t(en: 'Acres', hi: 'एकड़', mr: 'एकर')}',
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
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
                              '${c['daysElapsed']}/${c['totalCycleDays']} Days',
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
                    ),
                  );
                }),
              ],
            ),
    );
  }
}

// ==========================================
// 3. AI CROP PLAN MODAL SHEET
// ==========================================
class AiCropPlanSheet extends StatefulWidget {
  final String lang;
  const AiCropPlanSheet({super.key, this.lang = 'mr'});

  @override
  State<AiCropPlanSheet> createState() => _AiCropPlanSheetState();
}

class _AiCropPlanSheetState extends State<AiCropPlanSheet> {
  bool _isLoading = true;
  String _selectedCrop = 'Roma Tomato';
  final double _selectedAcres = 2.5;
  final String _selectedSeason = 'rabi';
  Map<String, dynamic> _plan = {};

  final List<String> _cropOptions = [
    'Roma Tomato',
    'Nashik Red Onion',
    'Yellow Soybean',
    'Bt Cotton',
    'Sharbati Wheat',
  ];

  @override
  void initState() {
    super.initState();
    _loadPlan();
  }

  Future<void> _loadPlan() async {
    setState(() => _isLoading = true);
    final data = await ApiService.getAiCropPlanData(
      crop: _selectedCrop,
      acres: _selectedAcres,
      season: _selectedSeason,
    );
    if (mounted) {
      setState(() {
        _plan = data;
        _isLoading = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    return _buildServicesSheetWrapper(
      context: context,
      title: _t(
        en: 'AI Crop Plan (AI पीक नियोजन)',
        hi: 'AI फसल योजना (Crop Plan)',
        mr: 'AI पीक नियोजन (Crop Plan)',
      ),
      subtitle: _t(
        en: 'Customized 90-day scientific farming roadmap',
        hi: '90-दिवसीय वैज्ञानिक कृषि कार्ययोजना',
        mr: '९०-दिवसीय शास्त्रोक्त पीक कृती आराखडा',
      ),
      icon: Icons.psychology_rounded,
      iconColor: const Color(0xFF1D4ED8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Crop Selector Row
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedCrop,
                      isExpanded: true,
                      icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF475569)),
                      items: _cropOptions.map((c) {
                        return DropdownMenuItem(
                          value: c,
                          child: Text(
                            c,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedCrop = val);
                          _loadPlan();
                        }
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEBF5FE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.landscape, color: Color(0xFF1D4ED8), size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '$_selectedAcres Ac',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1D4ED8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: Color(0xFF1D4ED8)),
              ),
            )
          else ...[
            // Profit & Yield Projections Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _t(en: 'Estimated Net Profit', hi: 'अनुमानित शुद्ध लाभ', mr: 'अंदाजे निव्वळ नफा'),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                          Text(
                            _plan['netProfitEstimate'] ?? '₹2,00,000',
                            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF22C55E),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'ROI: ${_plan['roiPercent'] ?? '228%'}',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white24, height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${_t(en: 'Exp. Yield', hi: 'उत्पादन', mr: 'उत्पादन')}: ${_plan['expectedYield']}',
                        style: GoogleFonts.inter(fontSize: 11, color: Colors.white),
                      ),
                      Text(
                        '${_t(en: 'Investment', hi: 'खर्च', mr: 'भांडवल')}: ${_plan['investmentEstimated']}',
                        style: GoogleFonts.inter(fontSize: 11, color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 4-Phase Roadmap
            Text(
              _t(
                en: '4-Phase Chronological Roadmap',
                hi: '4-चरणीय समयबद्ध कार्ययोजना',
                mr: '४-टप्प्यांची नियोजित कृती आराखडा (Roadmap)',
              ),
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 10),

            if (_plan['phases'] != null)
              ...(_plan['phases'] as List).map((phase) {
                final actions = widget.lang == 'mr'
                    ? (phase['actionsMr'] ?? phase['actions'])
                    : phase['actions'];

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              phase['badge'] ?? 'Phase',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF1D4ED8),
                              ),
                            ),
                          ),
                          Text(
                            phase['days'] ?? '',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.lang == 'mr'
                            ? (phase['nameMr'] ?? phase['name'])
                            : phase['name'],
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (actions is List)
                        ...actions.map((act) => Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('• ', style: TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.bold)),
                                  Expanded(
                                    child: Text(
                                      act.toString(),
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        color: const Color(0xFF475569),
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )),
                    ],
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }
}

// ==========================================
// 4. AI CROP DOCTOR MODAL SHEET
// ==========================================
class AiCropDoctorSheet extends StatefulWidget {
  final String lang;
  const AiCropDoctorSheet({super.key, this.lang = 'mr'});

  @override
  State<AiCropDoctorSheet> createState() => _AiCropDoctorSheetState();
}

class _AiCropDoctorSheetState extends State<AiCropDoctorSheet> {
  bool _isLoading = true;
  bool _isScanning = false;
  Map<String, dynamic> _doctorData = {};

  @override
  void initState() {
    super.initState();
    _loadDoctor();
  }

  Future<void> _loadDoctor() async {
    setState(() => _isLoading = true);
    final data = await ApiService.getAiCropDoctorData();
    if (mounted) {
      setState(() {
        _doctorData = data;
        _isLoading = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  Future<void> _startInstantLeafScan() async {
    setState(() => _isScanning = true);
    await Future.delayed(const Duration(milliseconds: 1200));
    final scanResult = await ApiService.diagnoseCropPhoto(
      cropName: 'Roma Tomato (टोमॅटो)',
      symptomNotes: 'Yellow spots with brown concentric halo on lower leaves',
    );
    if (mounted) {
      setState(() => _isScanning = false);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.verified_rounded, color: Color(0xFF16A34A), size: 24),
              const SizedBox(width: 8),
              Text(
                _t(en: 'AI Diagnostic Result', hi: 'AI निदान परिणाम', mr: 'AI रोग निदान अहवाल'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${scanResult['crop']} • ${scanResult['disease']}',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Confidence: ${scanResult['confidence']}% • ${scanResult['severity']}',
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF16A34A), fontWeight: FontWeight.bold),
              ),
              const Divider(height: 16),
              Text(
                _t(en: 'Prescribed Spray Dosage:', hi: 'अनुशंसित फवारणी:', mr: 'शिफारस केलेली फवारणी:'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(
                scanResult['prescribedSpray'] ?? '',
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF334155)),
              ),
              const SizedBox(height: 8),
              Text(
                _t(en: 'Organic Alternative:', hi: 'जैविक उपाय:', mr: 'जैविक / सेंद्रिय उपाय:'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF15803D)),
              ),
              const SizedBox(height: 2),
              Text(
                scanResult['organicAlternative'] ?? '',
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF15803D)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_t(en: 'Close', hi: 'बंद करें', mr: 'बंद करा')),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _buildServicesSheetWrapper(
      context: context,
      title: _t(
        en: 'AI Crop Doctor (AI पीक डॉक्टर)',
        hi: 'AI फसल डॉक्टर (Crop Doctor)',
        mr: 'AI पीक डॉक्टर (Crop Doctor)',
      ),
      subtitle: _t(
        en: 'Instant leaf disease scan, diagnosis & prescription',
        hi: 'पत्तियों की फोटो से त्वरित रोग पहचान व उपचार',
        mr: 'पानांच्या फोटोवरून तत्काळ रोग निदान व औषध योजना',
      ),
      icon: Icons.health_and_safety_rounded,
      iconColor: const Color(0xFFBE123C),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Camera Scan Banner Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF991B1B), Color(0xFFDC2626)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t(
                          en: 'Take Crop Leaf Photo',
                          hi: 'फसल की पत्ती का फोटो लें',
                          mr: 'पिकाच्या बाधित पानाचा फोटो काढा',
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _t(
                          en: 'Detect 120+ pests & fungal blights in 3 seconds',
                          hi: '120+ कीट व रोगों की 3 सेकंड में पहचान',
                          mr: '१२०+ कीड व बुरशीजन्य रोगांचे ३ सेकंदात अचूक निदान',
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _isScanning ? null : _startInstantLeafScan,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF991B1B),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        child: _isScanning
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                _t(en: 'Scan Now (स्कॅन करा)', hi: 'अभी स्कैन करें', mr: 'आत्ता स्कॅन करा'),
                                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Text(
            _t(
              en: 'Recent Diagnostic Reports & Nashik Alerts',
              hi: 'हाल के निदान एवं नाशिक अलर्ट',
              mr: 'अलीकडील निदान अहवाल व नाशिक परिसर अलर्ट',
            ),
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 8),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(color: Color(0xFFDC2626)),
              ),
            )
          else if (_doctorData['recentScans'] != null)
            ...(_doctorData['recentScans'] as List).map((scan) {
              final color = Color(scan['severityColor'] ?? 0xFFE65100);
              final symptoms = widget.lang == 'mr' ? (scan['symptomsMr'] ?? scan['symptoms']) : scan['symptoms'];
              final organic = widget.lang == 'mr' ? (scan['organicRemedyMr'] ?? scan['organicRemedy']) : scan['organicRemedy'];
              final chemical = widget.lang == 'mr' ? (scan['chemicalRemedyMr'] ?? scan['chemicalRemedy']) : scan['chemicalRemedy'];

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          scan['cropName'] ?? '',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${scan['confidence']}% Match',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scan['detectedDisease'] ?? '',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_t(en: 'Symptoms', hi: 'लक्षण', mr: 'लक्षणे')}: $symptoms',
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569)),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🌿 ${_t(en: 'Bio Treatment', hi: 'जैविक उपचार', mr: 'सेंद्रिय / जैविक उपचार')}: $organic',
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF15803D)),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '🧪 ${_t(en: 'Prescription Spray', hi: 'कीटनाशक फवारणी', mr: 'शिफारस फवारणी')}: $chemical',
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF0F172A)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ==========================================
// 5. LIVE MANDI PRICES MODAL SHEET
// ==========================================
class LiveMandiPricesSheet extends StatefulWidget {
  final String lang;
  const LiveMandiPricesSheet({super.key, this.lang = 'mr'});

  @override
  State<LiveMandiPricesSheet> createState() => _LiveMandiPricesSheetState();
}

class _LiveMandiPricesSheetState extends State<LiveMandiPricesSheet> {
  bool _isLoading = false;
  bool _isRefreshing = false;
  String _selectedCommodity = 'All';
  List<Map<String, dynamic>> _mandiData = ApiService.catalogBenchmarkMandiData;
  Map<String, dynamic>? _mandiMeta;

  @override
  void initState() {
    super.initState();
    _loadMandi();
  }

  Future<void> _loadMandi({String? commodity}) async {
    if (_mandiData.isEmpty) {
      setState(() => _isLoading = true);
    }
    final selected = commodity ?? _selectedCommodity;
    final commodityParam =
        (selected == 'All' || selected == 'सर्व') ? null : selected;
    final meta = await ApiService.getLiveMandiDataWithMeta(
      district: 'Nashik',
      commodity: commodityParam,
    );
    if (mounted) {
      setState(() {
        _mandiMeta = meta;
        final list = meta['data'];
        if (list is List<Map<String, dynamic>>) {
          _mandiData = list;
        } else if (list is List) {
          _mandiData = List<Map<String, dynamic>>.from(list);
        }
        _isLoading = false;
        _isRefreshing = false;
      });
    }
  }

  Future<void> _refreshMandiLive() async {
    setState(() => _isRefreshing = true);
    final meta = await ApiService.refreshLiveMandiData(district: 'Nashik');
    if (mounted) {
      setState(() {
        _mandiMeta = meta;
        final list = meta['data'];
        if (list is List<Map<String, dynamic>>) {
          _mandiData = list;
        } else if (list is List) {
          _mandiData = List<Map<String, dynamic>>.from(list);
        }
        _isRefreshing = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    final reportedDate = _mandiMeta?['reportedDate'] ?? '2026-10-30';
    final sourceName = _mandiMeta?['source'] ?? 'Open Government Data Platform India';

    final commodityFilters = [
      {'id': 'All', 'label': _t(en: 'All', hi: 'सभी', mr: 'सर्व')},
      {'id': 'Onion', 'label': _t(en: 'Onion', hi: 'प्याज', mr: 'कांदा')},
      {'id': 'Pomegranate', 'label': _t(en: 'Pomegranate', hi: 'अनार', mr: 'डाळिंब')},
      {'id': 'Tomato', 'label': _t(en: 'Tomato', hi: 'टमाटर', mr: 'टोमॅटो')},
      {'id': 'Soybean', 'label': _t(en: 'Soybean', hi: 'सोयाबीन', mr: 'सोयाबीन')},
      {'id': 'Cotton', 'label': _t(en: 'Cotton', hi: 'कपास', mr: 'कापूस')},
    ];

    return _buildServicesSheetWrapper(
      context: context,
      title: _t(
        en: 'Live Mandi Prices (थेट बाजार भाव)',
        hi: 'लाइव मंडी भाव (Live Mandi Prices)',
        mr: 'थेट बाजार भाव (Live Mandi Prices)',
      ),
      subtitle: _t(
        en: 'Open Govt APMC wholesale auction rates & arrivals',
        hi: 'शासकीय एपीएमसी थोक लिलाव दर एवं आवक',
        mr: 'शासकीय एपीएमसी घाऊक लिलाव दर व आवक',
      ),
      icon: Icons.storefront_rounded,
      iconColor: const Color(0xFFA16207),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section Title Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _t(
                    en: 'Nashik APMC Markets (नाशिक जिल्हा मंडी)',
                    hi: 'नाशिक जिला मंडियां',
                    mr: 'नाशिक जिल्हा बाजार समित्या (APMC)',
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF334155),
                  ),
                ),
              ),
              if (_isRefreshing)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFFA16207),
                  ),
                )
              else
                IconButton(
                  onPressed: _refreshMandiLive,
                  icon: const Icon(Icons.refresh_rounded,
                      size: 20, color: Color(0xFFA16207)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: _t(en: 'Sync Govt Rates', hi: 'मंडी दर रीफ्रेश करें', mr: 'थेट दर रीफ्रेश करा'),
                ),
            ],
          ),

          const SizedBox(height: 8),

          // Govt Official Source Metadata Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEFCE8),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFEF08A)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_rounded,
                    color: Color(0xFFA16207), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sourceName,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF713F12),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Reported: $reportedDate • 65.20.92.22:8000/v1/mandi/live',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          color: const Color(0xFF854D0E),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF08A),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Live APMC',
                    style: GoogleFonts.inter(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF713F12),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: commodityFilters.map((f) {
                final isSelected = _selectedCommodity == f['id'];
                return Padding(
                  padding: const EdgeInsets.only(right: 6.0),
                  child: InkWell(
                    onTap: () {
                      setState(() => _selectedCommodity = f['id']!);
                      _loadMandi(commodity: f['id']!);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFFA16207)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFFA16207)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Text(
                        f['label']!,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 10),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: Color(0xFFA16207)),
              ),
            )
          else if (_mandiData.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              child: Text(
                _t(
                  en: 'No mandi records found for selected filter.',
                  hi: 'चयनित फसल के लिए कोई मंडी रिकॉर्ड नहीं मिला।',
                  mr: 'निवडलेल्या पिकासाठी बाजार भाव उपलब्ध नाहीत.',
                ),
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
              ),
            )
          else
            ..._mandiData.map((item) {
              final isUp = item['isUp'] == true;
              final isGovLive = item['isGovLive'] == true;
              final trendColor =
                  isUp ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
              final modalPrice = item['modalPrice'] ?? 0;
              final minPrice = item['minPrice'] ?? modalPrice;
              final maxPrice = item['maxPrice'] ?? modalPrice;
              final variety = item['variety'] ?? '';
              final grade = item['grade'] ?? '';

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isGovLive
                      ? const Color(0xFFFFFDF5)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isGovLive
                        ? const Color(0xFFFDE047)
                        : const Color(0xFFE2E8F0),
                    width: isGovLive ? 1.2 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['commodity'] ?? '',
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item['market'] ?? '',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '₹$modalPrice',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            Text(
                              item['unit'] ?? '₹/Qtl',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    if (isGovLive || (variety.isNotEmpty && variety != 'Normal')) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (isGovLive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '🏛️ थेट शासकीय APMC नोंद',
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          if (isGovLive && variety.isNotEmpty)
                            const SizedBox(width: 6),
                          if (variety.isNotEmpty)
                            Text(
                              'प्रकार: $variety',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          if (grade.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text(
                              '• प्रत: $grade',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],

                    const Divider(height: 14, color: Color(0xFFFEF3C7)),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isUp
                                  ? Icons.trending_up_rounded
                                  : Icons.trending_down_rounded,
                              size: 16,
                              color: trendColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              item['trend'] ?? '',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: trendColor,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'किमान ₹$minPrice • कमाल ₹$maxPrice',
                            style: GoogleFonts.inter(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),

          const SizedBox(height: 6),

          // Bottom Quick Sync Action
          InkWell(
            onTap: _isRefreshing ? null : _refreshMandiLive,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFFEFCE8),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFEF08A)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.sync_rounded,
                      size: 16, color: Color(0xFFA16207)),
                  const SizedBox(width: 6),
                  Text(
                    _isRefreshing
                        ? _t(
                            en: 'Refreshing Mandi rates from server...',
                            hi: 'सर्वर से मंडी दर अपडेट हो रही है...',
                            mr: 'सर्व्हरवरून थेट दर रीफ्रेश होत आहेत...',
                          )
                        : _t(
                            en: 'Sync Live Mandi Rates (65.20.92.22:8000)',
                            hi: 'लाइव मंडी दर सिंक करें (65.20.92.22:8000)',
                            mr: 'थेट बाजार भाव रीफ्रेश करा (65.20.92.22:8000)',
                          ),
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFA16207),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 6. SELL PRODUCE LOTS MODAL SHEET
// ==========================================
class SellProduceLotsSheet extends StatefulWidget {
  final String lang;
  const SellProduceLotsSheet({super.key, this.lang = 'mr'});

  @override
  State<SellProduceLotsSheet> createState() => _SellProduceLotsSheetState();
}

class _SellProduceLotsSheetState extends State<SellProduceLotsSheet> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _lots = [];

  @override
  void initState() {
    super.initState();
    _loadLots();
  }

  Future<void> _loadLots() async {
    setState(() => _isLoading = true);
    final data = await ApiService.getSellProduceLots();
    if (mounted) {
      setState(() {
        _lots = data;
        _isLoading = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  void _showCreateLotDialog() {
    final cropCtrl = TextEditingController(text: 'Nashik Red Onion (उन्हाळ कांदा)');
    final qtyCtrl = TextEditingController(text: '50');
    final rateCtrl = TextEditingController(text: '2500');
    final villageCtrl = TextEditingController(text: 'Dindori, Nashik');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          _t(en: 'List New Produce Lot', hi: 'नया फसल लॉट सूचीबद्ध करें', mr: 'नवीन शेतमाल लॉट विक्रीस नोंदवा'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: cropCtrl,
                decoration: InputDecoration(
                  labelText: _t(en: 'Crop & Variety', hi: 'फसल व किस्म', mr: 'शेतमाल व वाण'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t(en: 'Quantity (Quintals)', hi: 'मात्रा (क्विंटल)', mr: 'प्रमाण (क्विंटल)'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t(en: 'Expected Base Rate (₹/Qtl)', hi: 'अपेक्षित भाव (₹/क्विंटल)', mr: 'अपेक्षित मूळ भाव (₹/क्विंटल)'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: villageCtrl,
                decoration: InputDecoration(
                  labelText: _t(en: 'Farm Pickup Location', hi: 'खेत से पिकअप स्थल', mr: 'शेत पिकअप ठिकाण'),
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
              backgroundColor: const Color(0xFFC2410C),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ApiService.createSellProduceLot({
                'crop': cropCtrl.text,
                'variety': 'Super Export Grade',
                'quantityQuintals': double.tryParse(qtyCtrl.text) ?? 50.0,
                'expectedRate': int.tryParse(rateCtrl.text) ?? 2500,
                'village': villageCtrl.text,
                'grade': 'Grade A',
              });
              await _loadLots();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(_t(
                      en: 'Lot published! Verified Vyaparis notified.',
                      hi: 'लॉट प्रकाशित! व्यापारियों को सूचित किया गया।',
                      mr: 'शेतमाल लॉट यशस्वीपणे नोंदवला! व्यापाऱ्यांना सूचना पाठवली.',
                    )),
                    backgroundColor: const Color(0xFFC2410C),
                  ),
                );
              }
            },
            child: Text(_t(en: 'Publish Lot', hi: 'लॉट प्रकाशित करें', mr: 'लॉट नोंदवा')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _buildServicesSheetWrapper(
      context: context,
      title: _t(
        en: 'Sell Produce Lots (शेतमाल विक्री लॉट)',
        hi: 'फसल लॉट बेचें (Sell Lots)',
        mr: 'शेतमाल विक्री लॉट (Sell Produce Lots)',
      ),
      subtitle: _t(
        en: 'Connect directly with certified APMC Vyaparis & FPOs',
        hi: 'प्रमाणित व्यापारियों व एफपीओ से सीधे जुड़ें',
        mr: 'प्रमाणित व्यापारी व खरेदीदारांशी थेट जोडा व लिलाव करा',
      ),
      icon: Icons.sell_rounded,
      iconColor: const Color(0xFFC2410C),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_lots.length} ${_t(en: 'Active Produce Lots', hi: 'सक्रिय लॉट', mr: 'सक्रिय विक्री लॉट')}',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF334155),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _showCreateLotDialog,
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                label: Text(_t(en: 'Sell New Lot', hi: 'नया लॉट बेचें', mr: 'नवीन लॉट नोंदवा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFC2410C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: Color(0xFFC2410C)),
              ),
            )
          else
            ..._lots.map((lot) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFED7AA)),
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
                            color: const Color(0xFFFFEDD5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.inventory_2_rounded, color: Color(0xFFC2410C), size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                lot['crop'] ?? '',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                '${lot['grade']} • ${lot['quantity']}',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            lot['status'] ?? 'Active',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF15803D),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16, color: Color(0xFFF1F5F9)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t(en: 'Farmer Base Rate', hi: 'आधार मूल्य', mr: 'अपेक्षित मूळ भाव'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                              ),
                              Text(
                                lot['expectedRate'] ?? '',
                                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _t(en: 'Top Vyapari Offer', hi: 'सर्वोच्च बोली', mr: 'सर्वोच्च लिलाव बोली'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF15803D), fontWeight: FontWeight.bold),
                              ),
                              Text(
                                lot['highestBid'] ?? 'No bids yet',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF15803D),
                                ),
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Text(
                          '${lot['village']} (${lot['pickupDistance'] ?? 'Direct Pickup'})',
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ==========================================
// 7. ALL SERVICES HUB MODAL SHEET ("See All")
// ==========================================
class AllServicesHubSheet extends StatelessWidget {
  final String lang;
  final Function(String serviceType) onSelectService;

  const AllServicesHubSheet({
    super.key,
    this.lang = 'mr',
    required this.onSelectService,
  });

  String _t({required String en, required String hi, required String mr}) {
    if (lang == 'hi') return hi;
    if (lang == 'mr') return mr;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    final services = [
      {
        'id': 'farmer_cockpit',
        'titleEn': 'Farmer Cockpit',
        'titleHi': 'किसान कॉकपिट',
        'titleMr': 'शेतकरी कॉकपिट',
        'descEn': 'Live telemetry, land area & farm status',
        'descHi': 'लाइव टेलीमेट्री, भूमि एवं कृषि स्थिति',
        'descMr': 'थेट शेती नियंत्रण केंद्र व टेलीमेट्री',
        'icon': Icons.speed_rounded,
        'color': const Color(0xFF1E7B44),
        'bgColor': const Color(0xFFEBF7EE),
      },
      {
        'id': 'my_crops',
        'titleEn': 'My Crops',
        'titleHi': 'मेरी फसलें',
        'titleMr': 'माझी पिके',
        'descEn': 'Standing field cycles, stage & irrigation',
        'descHi': 'सक्रिय फसलें, अवस्था एवं सिंचन',
        'descMr': 'उभी पिके, तोडणीचे दिवस व नियोजन',
        'icon': Icons.grass_rounded,
        'color': const Color(0xFFB45309),
        'bgColor': const Color(0xFFFFF3E3),
      },
      {
        'id': 'ai_crop_plan',
        'titleEn': 'AI Crop Plan',
        'titleHi': 'AI फसल योजना',
        'titleMr': 'AI पीक नियोजन',
        'descEn': '90-day roadmap, NPK dosage & ROI estimate',
        'descHi': '90-दिवसीय कार्ययोजना, उर्वरक एवं लाभ',
        'descMr': '९०-दिवसीय कृती आराखडा, खते व नफा अंदाज',
        'icon': Icons.psychology_rounded,
        'color': const Color(0xFF1D4ED8),
        'bgColor': const Color(0xFFEBF5FE),
      },
      {
        'id': 'ai_crop_doctor',
        'titleEn': 'AI Crop Doctor',
        'titleHi': 'AI फसल डॉक्टर',
        'titleMr': 'AI पीक डॉक्टर',
        'descEn': 'Photo scan diagnosis & bio prescriptions',
        'descHi': 'फोटो स्कैन रोग पहचान व जैविक उपचार',
        'descMr': 'पानांचा फोटो स्कॅन व सेंद्रिय औषध योजना',
        'icon': Icons.health_and_safety_rounded,
        'color': const Color(0xFFBE123C),
        'bgColor': const Color(0xFFFCEEEF),
      },
      {
        'id': 'live_mandi_prices',
        'titleEn': 'Live Mandi Prices',
        'titleHi': 'लाइव मंडी भाव',
        'titleMr': 'थेट बाजार भाव',
        'descEn': 'Real-time APMC wholesale auction ticker',
        'descHi': 'एपीएमसी थोक नीलामी भाव एवं आवक',
        'descMr': 'एपीएमसी घाऊक लिलाव भाव व आवक',
        'icon': Icons.storefront_rounded,
        'color': const Color(0xFFA16207),
        'bgColor': const Color(0xFFFFFCE6),
      },
      {
        'id': 'sell_produce_lots',
        'titleEn': 'Sell Produce Lots',
        'titleHi': 'फसल लॉट बेचें',
        'titleMr': 'शेतमाल विक्री लॉट',
        'descEn': 'List farm harvest for certified vyaparis',
        'descHi': 'व्यापारियों को सीधे फसल बेचें व बोली पाएं',
        'descMr': 'व्यापाऱ्यांना शेतमाल विक्रीस नोंदवा',
        'icon': Icons.sell_rounded,
        'color': const Color(0xFFC2410C),
        'bgColor': const Color(0xFFF8EFEA),
      },
    ];

    return _buildServicesSheetWrapper(
      context: context,
      title: _t(
        en: 'All Services (सर्व सेवा)',
        hi: 'सभी सेवाएं (All Services)',
        mr: 'सर्व सेवा (All Services Hub)',
      ),
      subtitle: _t(
        en: '6 Integrated core agricultural services • 65.20.92.22:8000',
        hi: '6 एकीकृत मुख्य कृषि सेवाएं • 65.20.92.22:8000',
        mr: '६ एकात्मिक शेतकरी सेवा • थेट सर्व्हर जोडणी',
      ),
      icon: Icons.grid_view_rounded,
      iconColor: AppColors.primaryGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...services.map((s) {
            final title = _t(
              en: s['titleEn'] as String,
              hi: s['titleHi'] as String,
              mr: s['titleMr'] as String,
            );
            final desc = _t(
              en: s['descEn'] as String,
              hi: s['descHi'] as String,
              mr: s['descMr'] as String,
            );
            final color = s['color'] as Color;
            final bgColor = s['bgColor'] as Color;
            final icon = s['icon'] as IconData;
            final id = s['id'] as String;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () {
                  Navigator.pop(context);
                  onSelectService(id);
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: color.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0A000000),
                              blurRadius: 4,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(icon, color: color, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              desc,
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

// Convenient Show Helpers
void showFarmerCockpitSheet(BuildContext context, {String lang = 'mr'}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => FarmerCockpitSheet(lang: lang),
  );
}

void showMyCropsSheet(BuildContext context, {String lang = 'mr'}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => MyCropsSheet(lang: lang),
  );
}

void showAiCropPlanSheet(BuildContext context, {String lang = 'mr'}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => AiCropPlanSheet(lang: lang),
  );
}

void showAiCropDoctorSheet(BuildContext context, {String lang = 'mr'}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => AiCropDoctorSheet(lang: lang),
  );
}

void showLiveMandiPricesSheet(BuildContext context, {String lang = 'mr'}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => LiveMandiPricesSheet(lang: lang),
  );
}

void showSellProduceLotsSheet(BuildContext context, {String lang = 'mr'}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => SellProduceLotsSheet(lang: lang),
  );
}

void showAllServicesHubSheet(
  BuildContext context, {
  String lang = 'mr',
  required Function(String serviceType) onSelectService,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => AllServicesHubSheet(
      lang: lang,
      onSelectService: onSelectService,
    ),
  );
}
