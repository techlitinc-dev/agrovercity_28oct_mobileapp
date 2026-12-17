// ==========================================================================
// FARMER PAGE (docs/02) — AI Crop Plan
// Web parity: AiCropPlanView (`/farmer/crop-plan`) — "Plan My Season" form
// (POST /v1/advisory/crop-plan) + confirm (POST /v1/advisory/crop-plan/confirm)
// + "My AI Plans" (GET /v1/farmer/crops where fromPlanner == true).
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';
import 'my_crops_page.dart';

class AiCropPlanPage extends StatefulWidget {
  final String lang;
  const AiCropPlanPage({super.key, this.lang = 'en'});

  @override
  State<AiCropPlanPage> createState() => _AiCropPlanPageState();
}

class _AiCropPlanPageState extends State<AiCropPlanPage> {
  static const Color _violet = Color(0xFF7C3AED);

  int _tab = 0;

  // Confirmed cycles (My AI Plans source) — GET /v1/farmer/crops
  bool _loadingCycles = true;
  List<Map<String, dynamic>> _cycles = [];

  // Plan My Season form — soil/irrigation are dropdown selections; plot size
  // and district are empty text fields (2026-12-17 — no web/demo defaults).
  String _soil = 'black';
  String _irrigation = 'drip';
  final _plotCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  String _season = ''; // '' = auto-detect from calendar
  final _historyCtrl = TextEditingController();
  final List<String> _cropHistory = [];

  // Generation state
  bool _generating = false;
  double _progress = 0;
  int _msgIdx = 0;
  Timer? _progressTimer;
  Timer? _msgTimer;
  Map<String, dynamic>? _result;
  String? _error;
  String? _notice;
  String? _confirmingCrop;
  final Set<String> _confirmedCrops = {};
  String? _expandedPlan;

  static const Map<String, String> _soils = {
    'black': 'Black (regur)',
    'red': 'Red / laterite',
    'alluvial': 'Alluvial',
    'clay': 'Clay',
  };
  static const Map<String, String> _irrigations = {
    'drip': 'Drip',
    'sprinkler': 'Sprinkler',
    'flood': 'Flood / canal',
    'rainfed': 'Rainfed',
  };

  @override
  void initState() {
    super.initState();
    _loadCycles();
  }

  @override
  void dispose() {
    _stopProgress();
    _plotCtrl.dispose();
    _districtCtrl.dispose();
    _historyCtrl.dispose();
    super.dispose();
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  // Web detectSeason(): Kharif Jun–Oct, Zaid Mar–May, else Rabi
  String _detectSeason() {
    final m = DateTime.now().month;
    if (m >= 6 && m <= 10) return 'Kharif';
    if (m >= 3 && m <= 5) return 'Zaid';
    return 'Rabi';
  }

  String get _resolvedSeason =>
      strOf(_result ?? {}, ['season'], _season.isNotEmpty ? _season : _detectSeason());

  List<Map<String, dynamic>> get _options {
    final opts = _result?['options'];
    if (opts is List) {
      return opts.whereType<Map>().map((o) => Map<String, dynamic>.from(o)).toList();
    }
    return [];
  }

  List<Map<String, dynamic>> get _aiPlans {
    final plans = _cycles.where((c) => c['fromPlanner'] == true).toList();
    plans.sort((a, b) =>
        strOf(b, ['createdAt']).compareTo(strOf(a, ['createdAt'])));
    return plans;
  }

  num _totalPlannedProfit() {
    num sum = 0;
    for (final c in _aiPlans) {
      final details = c['planDetails'];
      if (details is Map && details['expectedProfitPaisa'] is num) {
        sum += details['expectedProfitPaisa'] as num;
      }
    }
    return sum;
  }

  String _fmtPaisa(num paisa) {
    final r = (paisa / 100).round().toString();
    if (r.length <= 3) return '₹$r';
    final last3 = r.substring(r.length - 3);
    var head = r.substring(0, r.length - 3);
    final groups = <String>[];
    while (head.length > 2) {
      groups.insert(0, head.substring(head.length - 2));
      head = head.substring(0, head.length - 2);
    }
    if (head.isNotEmpty) groups.insert(0, head);
    return '₹${groups.join(',')},$last3';
  }

  Future<void> _loadCycles() async {
    setState(() => _loadingCycles = true);
    final list = await ApiService.getMyCropsData();
    if (mounted) {
      setState(() {
        _cycles = list;
        _loadingCycles = false;
      });
    }
  }

  List<String> _planMessages() => [
        _t(
          en: 'Analysing your soil, irrigation and season…',
          hi: 'आपकी मिट्टी, सिंचाई और मौसम का विश्लेषण हो रहा है…',
          mr: 'तुमच्या मातीचे, सिंचनाचे व हंगामाचे विश्लेषण होत आहे…',
        ),
        _t(
          en: 'Checking live mandi prices for your district…',
          hi: 'आपके जिले के मंडी भाव देखे जा रहे हैं…',
          mr: 'तुमच्या जिल्ह्यातील मंडी भाव पाहिले जात आहेत…',
        ),
        _t(
          en: 'Consulting the AI agronomist…',
          hi: 'AI कृषि विशेषज्ञ से सलाह ली जा रही है…',
          mr: 'AI कृषी तज्ज्ञांचा सल्ला घेतला जात आहे…',
        ),
        _t(
          en: 'Comparing profit, crop by crop, for your plot…',
          hi: 'आपके खेत के लिए फसलों का मुनाफा तुलना हो रहा है…',
          mr: 'तुमच्या शेतासाठी पिकांच्या नफ्याची तुलना होत आहे…',
        ),
        _t(
          en: 'Good planning is half the harvest — almost there!',
          hi: 'अच्छी योजना ही आधी फसल है — बस कुछ ही पल!',
          mr: 'चांगले नियोजन म्हणजे अर्धी काढणी — आणखी थोडे!',
        ),
      ];

  void _stopProgress() {
    _progressTimer?.cancel();
    _msgTimer?.cancel();
    _progressTimer = null;
    _msgTimer = null;
  }

  void _startProgress() {
    _stopProgress();
    _progress = 0;
    _msgIdx = 0;
    _progressTimer = Timer.periodic(const Duration(milliseconds: 150), (t) {
      if (!mounted) return;
      setState(() {
        _progress += (92 - _progress) * 0.05 < 0.5 ? 0.5 : (92 - _progress) * 0.05;
        if (_progress > 92) _progress = 92;
      });
    });
    _msgTimer = Timer.periodic(const Duration(milliseconds: 3500), (t) {
      if (!mounted) return;
      setState(() => _msgIdx = (_msgIdx + 1) % _planMessages().length);
    });
  }

  Future<void> _handlePlan() async {
    final acres = double.tryParse(_plotCtrl.text.trim()) ?? 0;
    if (acres <= 0) {
      farmerToast(
        context,
        _t(en: 'Enter a valid plot size in acres', hi: 'मान्य खेत का आकार (एकड़) दर्ज करें', mr: 'वैध शेत क्षेत्र (एकर) टाका'),
        const Color(0xFFDC2626),
      );
      return;
    }
    // The server requires the district ({crop, district} contract) — ask for
    // it instead of silently planning for a hardcoded one (2026-12-17).
    if (_districtCtrl.text.trim().isEmpty) {
      farmerToast(
        context,
        _t(en: 'Enter your district', hi: 'अपना जिला दर्ज करें', mr: 'तुमचा जिल्हा टाका'),
        const Color(0xFFDC2626),
      );
      return;
    }
    setState(() {
      _generating = true;
      _error = null;
      _notice = null;
    });
    _startProgress();
    var ok = false;
    try {
      final res = await ApiService.generateCropPlan(
        soil: _soil,
        irrigation: _irrigation,
        plotSizeAcres: acres,
        district: _districtCtrl.text.trim(),
        season: _season.isEmpty ? null : _season,
        cropHistory: _cropHistory,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _progress = 100;
        _notice = _t(
          en: '${_options.length} plan${_options.length == 1 ? '' : 's'} generated for the $_resolvedSeason season.',
          hi: '$_resolvedSeason मौसम के लिए ${_options.length} योजनाएँ बनीं।',
          mr: '$_resolvedSeason हंगामासाठी ${_options.length} योजना तयार झाल्या.',
        );
      });
      ok = true;
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      _stopProgress();
      if (mounted) {
        if (ok) {
          await Future.delayed(const Duration(milliseconds: 600));
          if (mounted) setState(() => _generating = false);
        } else {
          setState(() => _generating = false);
        }
      }
    }
  }

  Future<void> _handleConfirm(Map<String, dynamic> option) async {
    final crop = strOf(option, ['crop']);
    if (crop.isEmpty) return;
    setState(() {
      _confirmingCrop = crop;
      _error = null;
    });
    try {
      await ApiService.confirmCropPlan(
        crop: crop,
        district: _districtCtrl.text.trim(),
        season: _result?['season']?.toString(),
        rationale: strOf(option, ['rationale']),
        planDetails: option,
      );
      if (!mounted) return;
      setState(() {
        _confirmedCrops.add(crop.toLowerCase());
        _notice = _t(
          en: '$crop plan confirmed for $_resolvedSeason — tasks scheduled. Track it under My AI Plans.',
          hi: '$crop योजना $_resolvedSeason के लिए पक्की — कार्य निर्धारित। My AI Plans में देखें।',
          mr: '$crop योजना $_resolvedSeason साठी निश्चित — कृती नियोजित. My AI Plans मध्ये पाहा.',
        );
      });
      await _loadCycles();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _confirmingCrop = null);
    }
  }

  bool _isPlanned(String crop) {
    if (_confirmedCrops.contains(crop.toLowerCase())) return true;
    return _aiPlans.any((c) => strOf(c, ['crop']).toLowerCase() == crop.toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadCycles,
      lang: widget.lang,
      title: _t(
        en: 'AI Crop Plan (पीक नियोजन)',
        hi: 'AI फसल योजना (Crop Plan)',
        mr: 'AI पीक नियोजन (Crop Plan)',
      ),
      subtitle: _t(
        en: 'Gemini-planned crop cycles for your plot',
        hi: 'आपके खेत के लिए AI-नियोजित फसल चक्र',
        mr: 'तुमच्या शेतासाठी AI-नियोजित पीक चक्रे',
      ),
      icon: Icons.auto_awesome_rounded,
      iconColor: _violet,
      scrollable: false,
      child: Column(
        children: [
          farmerTabPills(
            tabs: [
              _t(en: 'Plan My Season', hi: 'मौसम की योजना', mr: 'हंगाम नियोजन'),
              _t(en: 'My AI Plans', hi: 'मेरी AI योजनाएं', mr: 'माझ्या AI योजना'),
            ],
            selected: _tab,
            color: _violet,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildStatsRow(),
                  const SizedBox(height: 12),
                  if (_error != null) _banner(_error!, const Color(0xFFDC2626), const Color(0xFFFEF2F2), const Color(0xFFFECACA)),
                  if (_notice != null) _noticeBanner(),
                  if (_tab == 0) ..._buildPlanTab() else ..._buildMyPlansTab(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _banner(String text, Color fg, Color bg, Color border) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Text(text, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg)),
    );
  }

  Widget _noticeBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _notice!,
              style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF047857)),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => _notice = null),
            child: Text(
              _t(en: 'Dismiss', hi: 'हटाएं', mr: 'काढा'),
              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF047857), decoration: TextDecoration.underline),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    final season = _resolvedSeason;
    return Row(
      children: [
        Expanded(
          child: _statCard(
            Icons.grass_rounded,
            '${_aiPlans.length}',
            _t(en: 'My AI Plans', hi: 'मेरी AI योजनाएं', mr: 'माझ्या AI योजना'),
            _t(en: 'confirmed crop cycles', hi: 'पक्की फसल चक्र', mr: 'निश्चित पीक चक्रे'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _statCard(
            Icons.calendar_month_rounded,
            season,
            _t(en: 'Season', hi: 'मौसम', mr: 'हंगाम'),
            _t(en: 'auto-detected from the calendar', hi: 'कैलेंडर से ऑटो-डिटेक्टेड', mr: 'कॅलेंडरवरून ऑटो-ओळखला'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _statCard(
            Icons.trending_up_rounded,
            _fmtPaisa(_totalPlannedProfit()),
            _t(en: 'Planned Profit', hi: 'नियोजित लाभ', mr: 'नियोजित नफा'),
            _t(en: 'across AI plans (indicative)', hi: 'AI योजनाओं में (सांकेतिक)', mr: 'AI योजनांमध्ये (सूचक)'),
          ),
        ),
      ],
    );
  }

  Widget _statCard(IconData icon, String value, String label, String hint) {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF94A3B8)),
          const SizedBox(height: 4),
          Text(value, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(label, style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF64748B))),
          Text(hint, style: GoogleFonts.inter(fontSize: 8.5, color: const Color(0xFF94A3B8))),
        ],
      ),
    );
  }

  // ============================ TAB 1: PLAN MY SEASON ============================

  List<Widget> _buildPlanTab() {
    return [
      farmerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, size: 16, color: _violet),
                const SizedBox(width: 6),
                Text(
                  _t(en: 'Plan My Season', hi: 'मौसम की योजना बनाएं', mr: 'हंगामाचे नियोजन करा'),
                  style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _dropdownField(
              label: _t(en: 'Soil Type', hi: 'मिट्टी का प्रकार', mr: 'मातीचा प्रकार'),
              value: _soil,
              items: _soils,
              onChanged: (v) => setState(() => _soil = v),
            ),
            const SizedBox(height: 10),
            _dropdownField(
              label: _t(en: 'Irrigation', hi: 'सिंचाई', mr: 'सिंचन'),
              value: _irrigation,
              items: _irrigations,
              onChanged: (v) => setState(() => _irrigation = v),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _plotCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: farmerInputDeco(
                _t(en: 'Plot Size (acres)', hi: 'खेत का आकार (एकड़)', mr: 'शेत क्षेत्र (एकर)'),
                hint: _t(en: 'e.g. 2', hi: 'जैसे 2', mr: 'उदा. 2'),
                icon: Icons.landscape_rounded,
              ),
              style: GoogleFonts.inter(fontSize: 13),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _districtCtrl,
              decoration: farmerInputDeco(
                _t(en: 'District', hi: 'जिला', mr: 'जिल्हा'),
                hint: _t(en: 'e.g. Nashik', hi: 'जैसे नाशिक', mr: 'उदा. नाशिक'),
                icon: Icons.location_on_outlined,
              ),
              style: GoogleFonts.inter(fontSize: 13),
            ),
            const SizedBox(height: 10),
            _dropdownField(
              label: _t(en: 'Season', hi: 'मौसम', mr: 'हंगाम'),
              value: _season,
              items: {
                '': _t(
                  en: 'Auto-detect (${_detectSeason()})',
                  hi: 'ऑटो-डिटेक्ट (${_detectSeason()})',
                  mr: 'ऑटो-ओळख (${_detectSeason()})',
                ),
                'Kharif': 'Kharif / खरीप',
                'Rabi': 'Rabi / रब्बी',
                'Zaid': 'Zaid / जायद',
              },
              onChanged: (v) => setState(() => _season = v),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _historyCtrl,
              decoration: farmerInputDeco(
                _t(en: 'Crop History (add last few crops)', hi: 'फसल इतिहास (पिछली फसलें जोड़ें)', mr: 'पीक इतिहास (मागील पिके जोडा)'),
                icon: Icons.history_rounded,
              ),
              style: GoogleFonts.inter(fontSize: 13),
              onSubmitted: (_) => _addHistoryChip(),
            ),
            if (_cropHistory.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _cropHistory.map((c) {
                  return Chip(
                    label: Text(c, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: _violet)),
                    backgroundColor: const Color(0xFFF5F3FF),
                    side: const BorderSide(color: Color(0xFFDDD6FE)),
                    deleteIcon: const Icon(Icons.close, size: 14, color: _violet),
                    onDeleted: () => setState(() => _cropHistory.remove(c)),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _generating ? null : _handlePlan,
              icon: _generating
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.auto_awesome_rounded, size: 16),
              label: Text(
                _generating
                    ? _t(en: 'Planning…', hi: 'योजना बन रही है…', mr: 'नियोजन चालू आहे…')
                    : _t(en: 'Generate AI Crop Plan', hi: 'AI फसल योजना बनाएं', mr: 'AI पीक योजना तयार करा'),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _violet,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _violet.withValues(alpha: 0.6),
                padding: const EdgeInsets.symmetric(vertical: 13),
                textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _t(
                en: 'Planned with Gemini Flash-Lite — the fastest, cheapest model • nothing is saved until you confirm',
                hi: 'Gemini Flash-Lite से योजना — सबसे तेज़, किफ़ायती मॉडल • जब तक आप पक्का न करें, कुछ सहेजा नहीं जाता',
                mr: 'Gemini Flash-Lite ने नियोजित — सर्वात जलद, स्वस्त मॉडेल • तुम्ही निश्चित न करेपर्यंत काहीही जतन होत नाही',
              ),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
            ),
          ],
        ),
      ),
      if (_generating) _buildProgressCard(),
      if (!_generating && _result == null && _error == null) _buildIntroHint(),
      if (!_generating && _result != null) ..._buildResults(),
    ];
  }

  void _addHistoryChip() {
    final v = _historyCtrl.text.trim();
    if (v.isEmpty || _cropHistory.contains(v)) return;
    setState(() {
      _cropHistory.add(v);
      _historyCtrl.clear();
    });
  }

  Widget _dropdownField({
    required String label,
    required String value,
    required Map<String, String> items,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF64748B)),
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600, color: const Color(0xFF0F172A)),
              items: items.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressCard() {
    final msgs = _planMessages();
    return farmerCard(
      child: Column(
        children: [
          const SizedBox(height: 4),
          const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(strokeWidth: 3, color: _violet),
          ),
          const SizedBox(height: 12),
          Text(
            msgs[_msgIdx % msgs.length],
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF475569)),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: _progress / 100,
              minHeight: 6,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: const AlwaysStoppedAnimation<Color>(_violet),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _t(en: 'Fastest Gemini model • usually ready in under 20 seconds', hi: 'सबसे तेज़ Gemini मॉडल • आमतौर पर 20 सेकंड से कम में तैयार', mr: 'सर्वात जलद Gemini मॉडेल • सहसा 20 सेकंदांच्या आत तयार'),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
          ),
        ],
      ),
    );
  }

  Widget _buildIntroHint() {
    return farmerCard(
      child: Column(
        children: [
          const SizedBox(height: 6),
          const Icon(Icons.auto_awesome_rounded, size: 34, color: Color(0xFFDDD6FE)),
          const SizedBox(height: 8),
          Text(
            _t(
              en: 'Tell the planner about your plot and press "Generate AI Crop Plan".',
              hi: 'योजनाकार को अपने खेत के बारे में बताएं और "AI फसल योजना बनाएं" दबाएं।',
              mr: 'नियोजकाला तुमच्या शेताबद्दल सांगा आणि "AI पीक योजना तयार करा" दाबा.',
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 4),
          Text(
            _t(
              en: 'You will get 2-3 detailed plans: variety, sowing window, cost, yield, profit, risks and a task checklist.',
              hi: 'आपको 2-3 विस्तृत योजनाएँ मिलेंगी: किस्म, बुवाई खिड़की, लागत, उपज, लाभ, जोखिम और कार्य सूची।',
              mr: 'तुम्हाला 2-3 सविस्तर योजना मिळतील: वाण, पेरणीची वेळ, खर्च, उत्पादन, नफा, धोके आणि कृती यादी.',
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  List<Widget> _buildResults() {
    final opts = _options;
    return [
      farmerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _t(
                      en: '${opts.length} plans for $_resolvedSeason season',
                      hi: '$_resolvedSeason मौसम के लिए ${opts.length} योजनाएँ',
                      mr: '$_resolvedSeason हंगामासाठी ${opts.length} योजना',
                    ),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                  ),
                ),
                if (_result?['cached'] == true)
                  farmerStatusChip(_t(en: 'cached', hi: 'कैश्ड', mr: 'कॅश्ड'), const Color(0xFF64748B)),
                const SizedBox(width: 6),
                farmerStatusChip(
                  _result?['source'] == 'ai' ? 'AI (Gemini)' : _t(en: 'fallback', hi: 'फ़ॉलबैक', mr: 'फॉलबॅक'),
                  _result?['source'] == 'ai' ? _violet : const Color(0xFFB45309),
                ),
              ],
            ),
            if (opts.length > 1) ...[
              const SizedBox(height: 12),
              _buildComparisonBars(opts),
            ],
          ],
        ),
      ),
      if (opts.isEmpty)
        farmerCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              _t(en: 'No suggestions available right now.', hi: 'अभी कोई सुझाव उपलब्ध नहीं है।', mr: 'सध्या कोणतीही शिफारस उपलब्ध नाही.'),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
            ),
          ),
        )
      else
        ...opts.map((o) => _optionCard(o)),
    ];
  }

  Widget _buildComparisonBars(List<Map<String, dynamic>> opts) {
    num maxVal = 1;
    for (final o in opts) {
      for (final k in ['expectedProfitPaisa', 'estimatedRevenuePaisa', 'estimatedCostPaisa']) {
        final v = o[k];
        if (v is num && v > maxVal) maxVal = v;
      }
    }
    Widget bar(String label, num value, Color color) {
      return Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(label, style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFF64748B))),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (value / maxVal).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: const Color(0xFFF1F5F9),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(_fmtPaisa(value), style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _t(en: 'Profit / Revenue / Cost comparison', hi: 'लाभ / आय / लागत तुलना', mr: 'नफा / उत्पन्न / खर्च तुलना'),
          style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF475569)),
        ),
        const SizedBox(height: 8),
        ...opts.map((o) {
          final profit = o['expectedProfitPaisa'] is num ? o['expectedProfitPaisa'] as num : 0;
          final revenue = o['estimatedRevenuePaisa'] is num ? o['estimatedRevenuePaisa'] as num : 0;
          final cost = o['estimatedCostPaisa'] is num ? o['estimatedCostPaisa'] as num : 0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strOf(o, ['crop'], 'Crop'), style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                const SizedBox(height: 3),
                bar(_t(en: 'Profit', hi: 'लाभ', mr: 'नफा'), profit, const Color(0xFF16A34A)),
                const SizedBox(height: 2),
                bar(_t(en: 'Revenue', hi: 'आय', mr: 'उत्पन्न'), revenue, const Color(0xFF2563EB)),
                const SizedBox(height: 2),
                bar(_t(en: 'Cost', hi: 'लागत', mr: 'खर्च'), cost, const Color(0xFFD97706)),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _optionCard(Map<String, dynamic> o) {
    final crop = strOf(o, ['crop'], 'Crop');
    final variety = strOf(o, ['variety']);
    final rationale = strOf(o, ['rationale']);
    final risks = o['risks'] is List ? (o['risks'] as List).map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : <String>[];
    final tasks = o['tasks'] is List ? (o['tasks'] as List).map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : <String>[];
    final profit = o['expectedProfitPaisa'] is num ? o['expectedProfitPaisa'] as num : 0;
    final planned = _isPlanned(crop);
    final confirming = _confirmingCrop == crop;

    final tiles = <(IconData, String, String)>[
      if (strOf(o, ['sowingWindow']).isNotEmpty)
        (Icons.calendar_month_rounded, _t(en: 'Sowing Window', hi: 'बुवाई खिड़की', mr: 'पेरणीची वेळ'), strOf(o, ['sowingWindow'])),
      if ((o['durationDays'] is num ? o['durationDays'] as num : 0) > 0)
        (Icons.timelapse_rounded, _t(en: 'Duration', hi: 'अवधि', mr: 'कालावधी'), '~${o['durationDays']} ${_t(en: 'days', hi: 'दिन', mr: 'दिवस')}'),
      if (strOf(o, ['waterRequirement']).isNotEmpty)
        (Icons.water_drop_rounded, _t(en: 'Water Need', hi: 'पानी की ज़रूरत', mr: 'पाण्याची गरज'), strOf(o, ['waterRequirement'])),
      if ((o['expectedYieldQuintalPerAcre'] is num ? o['expectedYieldQuintalPerAcre'] as num : 0) > 0)
        (Icons.grass_rounded, _t(en: 'Expected Yield', hi: 'अपेक्षित उपज', mr: 'अपेक्षित उत्पादन'), '${o['expectedYieldQuintalPerAcre']} qtl/acre'),
      if ((o['estimatedCostPaisa'] is num ? o['estimatedCostPaisa'] as num : 0) > 0)
        (Icons.payments_rounded, _t(en: 'Est. Cost', hi: 'अनुमानित लागत', mr: 'अंदाजे खर्च'), _fmtPaisa(o['estimatedCostPaisa'] as num)),
      if (strOf(o, ['marketOutlook']).isNotEmpty)
        (Icons.trending_up_rounded, _t(en: 'Market Outlook', hi: 'बाज़ार रुझान', mr: 'बाजार अंदाज'), strOf(o, ['marketOutlook'])),
    ];

    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(crop, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                        ),
                        if (planned) ...[
                          const SizedBox(width: 6),
                          farmerStatusChip(_t(en: 'Planned', hi: 'नियोजित', mr: 'नियोजित'), const Color(0xFF16A34A)),
                        ],
                      ],
                    ),
                    if (variety.isNotEmpty)
                      Text(variety, style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF64748B))),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_fmtPaisa(profit), style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w900, color: const Color(0xFF16A34A))),
                  Text(_t(en: 'est. profit', hi: 'अनु. लाभ', mr: 'अंद. नफा'), style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
                ],
              ),
            ],
          ),
          if (rationale.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(rationale, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569), height: 1.35)),
          ],
          if (tiles.isNotEmpty) ...[
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 3.1,
              children: tiles.map((t) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Icon(t.$1, size: 10, color: const Color(0xFF94A3B8)),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              t.$2.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8), letterSpacing: 0.3),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.$3,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          if (risks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded, size: 13, color: Color(0xFFD97706)),
                const SizedBox(width: 4),
                Text(_t(en: 'Key Risks', hi: 'मुख्य जोखिम', mr: 'मुख्य धोके'), style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w800, color: const Color(0xFFB45309))),
              ],
            ),
            const SizedBox(height: 4),
            ...risks.map((r) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• ', style: TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.bold, fontSize: 11)),
                      Expanded(child: Text(r, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569), height: 1.3))),
                    ],
                  ),
                )),
          ],
          if (tasks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.checklist_rounded, size: 13, color: _violet),
                const SizedBox(width: 4),
                Text(_t(en: 'Task Checklist', hi: 'कार्य सूची', mr: 'कृती यादी'), style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w800, color: _violet)),
              ],
            ),
            const SizedBox(height: 4),
            ...tasks.map((task) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle_outline_rounded, size: 12, color: Color(0xFF16A34A)),
                      const SizedBox(width: 4),
                      Expanded(child: Text(task, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569), height: 1.3))),
                    ],
                  ),
                )),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: planned || confirming ? null : () => _handleConfirm(o),
              icon: confirming
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(planned ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded, size: 16),
              label: Text(
                confirming
                    ? _t(en: 'Confirming…', hi: 'पक्का हो रहा है…', mr: 'निश्चित होत आहे…')
                    : planned
                        ? _t(en: 'Plan Confirmed', hi: 'योजना पक्की हुई', mr: 'योजना निश्चित झाली')
                        : _t(en: 'Confirm Plan — schedule tasks', hi: 'योजना पक्की करें — कार्य निर्धारित करें', mr: 'योजना निश्चित करा — कृती नियोजित करा'),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: planned ? const Color(0xFF16A34A) : _violet,
                disabledBackgroundColor: planned ? const Color(0xFF16A34A) : _violet.withValues(alpha: 0.6),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================ TAB 2: MY AI PLANS ============================

  List<Widget> _buildMyPlansTab() {
    if (_loadingCycles) {
      return [
        const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator(color: _violet)),
        ),
      ];
    }
    final plans = _aiPlans;
    if (plans.isEmpty) {
      return [
        farmerCard(
          child: farmerEmptyState(
            Icons.auto_awesome_rounded,
            _t(en: 'No AI plans yet', hi: 'अभी कोई AI योजना नहीं', mr: 'अजून कोणतीही AI योजना नाही'),
            _t(
              en: 'Generate one in Plan My Season and confirm the crop you like.',
              hi: 'मौसम की योजना में बनाएं और पसंद की फसल पक्की करें।',
              mr: 'हंगाम नियोजनात तयार करा आणि आवडलेले पीक निश्चित करा.',
            ),
            _violet,
          ),
        ),
      ];
    }
    return [
      Text(
        '${_t(en: 'My AI Plans', hi: 'मेरी AI योजनाएं', mr: 'माझ्या AI योजना')} (${plans.length})',
        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
      ),
      const SizedBox(height: 10),
      ...plans.asMap().entries.map((entry) => _planCard(entry.value, entry.key)),
    ];
  }

  Widget _planCard(Map<String, dynamic> c, int index) {
    final cycleId = strOf(c, ['id', 'cropCycleId'], '$index');
    final details = c['planDetails'] is Map ? Map<String, dynamic>.from(c['planDetails'] as Map) : <String, dynamic>{};
    final hasDetails = details.isNotEmpty;
    final expanded = _expandedPlan == cycleId;
    final profit = details['expectedProfitPaisa'] is num ? details['expectedProfitPaisa'] as num : 0;
    final duration = details['durationDays'] is num ? details['durationDays'] as num : 0;
    final yieldQ = details['expectedYieldQuintalPerAcre'] is num ? details['expectedYieldQuintalPerAcre'] as num : 0;
    final cost = details['estimatedCostPaisa'] is num ? details['estimatedCostPaisa'] as num : 0;
    final revenue = details['estimatedRevenuePaisa'] is num ? details['estimatedRevenuePaisa'] as num : 0;
    final season = strOf(c, ['season']);
    final plannedDate = strOf(c, ['plannedDate']);
    final variety = strOf(details, ['variety'], strOf(c, ['variety']));
    final stage = strOf(c, ['stage', 'status']);

    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strOf(c, ['crop'], 'Crop'), style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (season.isNotEmpty) '$season ${_t(en: 'season', hi: 'मौसम', mr: 'हंगाम')}',
                        if (plannedDate.isNotEmpty) '${_t(en: 'planned', hi: 'योजना', mr: 'नियोजित')} $plannedDate',
                        if (variety.isNotEmpty) variety,
                      ].join(' • '),
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              if (stage.isNotEmpty)
                farmerStatusChip(stage, stage.toLowerCase() == 'completed' ? const Color(0xFF16A34A) : const Color(0xFF2563EB)),
            ],
          ),
          if (hasDetails) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _miniTile(_t(en: 'Duration', hi: 'अवधि', mr: 'कालावधी'), duration > 0 ? '~$duration ${_t(en: 'days', hi: 'दिन', mr: 'दिवस')}' : '—')),
                const SizedBox(width: 6),
                Expanded(child: _miniTile(_t(en: 'Yield', hi: 'उपज', mr: 'उत्पादन'), yieldQ > 0 ? '$yieldQ qtl/acre' : '—')),
                const SizedBox(width: 6),
                Expanded(child: _miniTile(_t(en: 'Est. Profit', hi: 'अनु. लाभ', mr: 'अंद. नफा'), profit > 0 ? _fmtPaisa(profit) : '—')),
              ],
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => setState(() => _expandedPlan = expanded ? null : cycleId),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      expanded
                          ? _t(en: 'Hide plan details', hi: 'योजना विवरण छिपाएं', mr: 'योजना तपशील लपवा')
                          : _t(en: 'View plan details', hi: 'योजना विवरण देखें', mr: 'योजना तपशील पाहा'),
                      style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF475569)),
                    ),
                    Icon(expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: const Color(0xFF475569)),
                  ],
                ),
              ),
            ),
            if (expanded) ...[
              const SizedBox(height: 10),
              _detailRow(Icons.calendar_month_rounded, _t(en: 'Sowing window', hi: 'बुवाई खिड़की', mr: 'पेरणीची वेळ'), strOf(details, ['sowingWindow'])),
              _detailRow(Icons.water_drop_rounded, _t(en: 'Water', hi: 'पानी', mr: 'पाणी'), strOf(details, ['waterRequirement'])),
              _detailRow(Icons.payments_rounded, _t(en: 'Est. cost', hi: 'अनु. लागत', mr: 'अंद. खर्च'), cost > 0 ? _fmtPaisa(cost) : ''),
              _detailRow(Icons.savings_rounded, _t(en: 'Revenue', hi: 'आय', mr: 'उत्पन्न'), revenue > 0 ? _fmtPaisa(revenue) : ''),
              _detailRow(Icons.notes_rounded, _t(en: 'Rationale', hi: 'तर्क', mr: 'कारण'), strOf(details, ['rationale'], strOf(c, ['rationale']))),
            ],
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => MyCropsPage(lang: widget.lang)),
                );
              },
              icon: const Icon(Icons.grass_rounded, size: 14),
              label: Text(_t(en: 'Update stage in My Crops', hi: 'My Crops में चरण अपडेट करें', mr: 'My Crops मध्ये टप्पा अपडेट करा')),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF334155),
                side: const BorderSide(color: Color(0xFFCBD5E1)),
                padding: const EdgeInsets.symmetric(vertical: 9),
                textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8), letterSpacing: 0.3)),
          const SizedBox(height: 2),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF94A3B8)),
          const SizedBox(width: 6),
          Text('$label: ', style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
          Expanded(child: Text(value, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569), height: 1.3))),
        ],
      ),
    );
  }
}
