// ==========================================================================
// FARMER PAGE (docs/02) — Farmer Cockpit
// Web parity: FarmerHome (`/farmer`) — overview cards (Active Lots / Mandi
// Rates / Booked Transport / Coins & Rewards), quick actions (AI Crop Doctor,
// Post Crop Lot, Book a Vehicle, Rent Yantra, Farm Diary), Buyers Are Looking
// For Your Crops, Nearby Mandi Live Rates, Today's Farm Action, Agronomist
// Advisory. Data: GET /v1/dashboard/home (+ /v1/mandi/vyapari-rates,
// /v1/intelligence, /v1/tasks/today fallbacks), tasks done/dismiss wired to
// POST /v1/tasks/{id}/done|dismiss.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import 'farmer_page_common.dart';
import 'ai_crop_doctor_page.dart';
import 'book_vehicle_page.dart';
import 'farm_diary_page.dart';
import 'mandi_prices_page.dart';
import 'my_produce_page.dart';
import 'rent_machinery_page.dart';
import 'vyapari_requirements_page.dart';

class FarmerCockpitPage extends StatefulWidget {
  final String lang;
  const FarmerCockpitPage({super.key, this.lang = 'en'});

  @override
  State<FarmerCockpitPage> createState() => _FarmerCockpitPageState();
}

class _FarmerCockpitPageState extends State<FarmerCockpitPage> {
  bool _isLoading = true;
  Map<String, dynamic> _cockpit = {};
  UserModel? _user;

  // Web FarmerHome state
  List<Map<String, dynamic>> _rates = [];
  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _buyerDemands = [];
  String _advisoryText = '';
  int _coins = 0;

  @override
  void initState() {
    super.initState();
    _loadUser();
    _loadData();
  }

  Future<void> _loadUser() async {
    final user = await StorageService.getUser();
    if (mounted) setState(() => _user = user);
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    final data = await ApiService.getFarmerCockpitData();
    final home = await ApiService.getDashboardHome();

    // Rates: dashboard.home payload first, /v1/mandi/vyapari-rates fallback
    var rates = _listOf(home['vyapariRates'] ?? home['rates'] ?? home['mandiRates']);
    if (rates.isEmpty) rates = await ApiService.getVyapariRates();

    // Advisory: dashboard.home intelligence first, /v1/intelligence fallback
    var intel = home['intelligence'] is Map
        ? Map<String, dynamic>.from(home['intelligence'] as Map)
        : <String, dynamic>{};
    if (intel.isEmpty) intel = await ApiService.getIntelligenceFeed();
    final advisory = strOf(intel, ['advice', 'tip', 'summary', 'headline']);

    // Tasks: five newest open actions, newest first (web FarmerHome parity)
    final rawTasks = _listOf(home['tasks']);
    if (rawTasks.isEmpty) {
      rawTasks.addAll(await ApiService.getTasksToday());
    }
    rawTasks.sort((a, b) =>
        strOf(b, ['createdAt']).compareTo(strOf(a, ['createdAt'])));
    final tasks = rawTasks.take(5).toList();

    // Buyers looking for your crops: matches first, browse fallback, top 3
    var demands = await ApiService.getMatchedDemands();
    if (demands.isEmpty) demands = await ApiService.getBuyerDemands();
    demands = demands.take(3).toList();

    final coinsData = await ApiService.getKisanCoinsData();

    if (mounted) {
      setState(() {
        _cockpit = data;
        _rates = rates;
        _tasks = tasks;
        _buyerDemands = demands;
        _advisoryText = advisory;
        _coins = (coinsData['agriCoins'] as num?)?.toInt() ?? 0;
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> _listOf(dynamic v) {
    if (v is List) {
      return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  // Web taskTitle(): localized {en, hi} title object, else plain text.
  String _taskTitle(Map<String, dynamic> task) {
    final title = task['title'];
    if (title is String && title.isNotEmpty) return title;
    if (title is Map) {
      final localized = widget.lang == 'mr'
          ? (title['mr'] ?? title['hi'] ?? title['en'])
          : widget.lang == 'hi'
              ? (title['hi'] ?? title['en'])
              : title['en'];
      if (localized != null && localized.toString().isNotEmpty) {
        return localized.toString();
      }
    }
    return strOf(task, ['text'], _t(en: 'Farm task', hi: 'खेत का काम', mr: 'शेत काम'));
  }

  bool _taskDone(Map<String, dynamic> task) =>
      task['done'] == true || task['status'] == 'done';

  String _taskId(Map<String, dynamic> task, int index) =>
      strOf(task, ['taskId', 'id'], '$index');

  Future<void> _completeTask(int index) async {
    final task = _tasks[index];
    if (_taskDone(task)) return;
    setState(() => task['done'] = true);
    await ApiService.completeFarmTask(_taskId(task, index));
  }

  Future<void> _dismissTask(int index) async {
    final task = _tasks[index];
    setState(() => _tasks.removeAt(index));
    await ApiService.dismissFarmTask(_taskId(task, index));
  }

  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: () async => Future.wait([_loadUser(), _loadData()]),
      lang: widget.lang,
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
                _buildIdentityBadge(),
                const SizedBox(height: 14),
                _buildTelemetryGrid(),
                const SizedBox(height: 14),
                _buildOverviewCards(),
                const SizedBox(height: 6),
                _buildQuickActions(),
                if (_buyerDemands.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _buildBuyersLooking(),
                ],
                const SizedBox(height: 6),
                _buildMandiLiveRates(),
                const SizedBox(height: 6),
                _buildTodaysFarmAction(),
                const SizedBox(height: 6),
                _buildAgronomistAdvisory(),
                const SizedBox(height: 10),
                _buildLiveActivity(),
                const SizedBox(height: 12),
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

  // ============================ IDENTITY + TELEMETRY (existing) ============================

  Widget _buildIdentityBadge() {
    return Container(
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
                  _user?.name ?? '',
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_user?.village ?? ''}, ${_user?.district ?? ''}',
                  style: GoogleFonts.inter(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.85)),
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
                  '${_user?.agriCoins ?? 0} Coins',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF5D4037)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryGrid() {
    final pills = (_cockpit['metricPills'] as List?) ?? [];
    if (pills.isEmpty) return const SizedBox.shrink();
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 2.1,
      children: pills.take(4).map<Widget>((p) {
        final pill = p as Map<String, dynamic>;
        return _buildCockpitPill(
          label: pill['label']?.toString() ?? '',
          value: pill['value']?.toString() ?? '',
          icon: Icons.insights_rounded,
          color: const Color(0xFF2E7D32),
          bgColor: const Color(0xFFE8F5E9),
        );
      }).toList(),
    );
  }

  // ============================ 1. OVERVIEW CARDS (web FarmerHome) ============================

  Widget _buildOverviewCards() {
    final cards = [
      (
        _t(en: 'Active Lots', hi: 'सक्रिय लॉट', mr: 'सक्रिय लॉट'),
        _t(en: 'My Lots', hi: 'मेरे लॉट', mr: 'माझे लॉट'),
        _t(en: 'Post & manage produce listings', hi: 'उत्पाद लिस्टिंग पोस्ट व प्रबंधित करें', mr: 'मालाच्या लिस्टिंग पोस्ट करा व सांभाळा'),
        Icons.inventory_2_rounded,
        const Color(0xFFB45309),
        () => _open(MyProducePage(lang: widget.lang)),
      ),
      (
        _t(en: 'Mandi Rates', hi: 'मंडी भाव', mr: 'मंडी भाव'),
        _rates.isNotEmpty
            ? _t(en: '${_rates.length} Commodities', hi: '${_rates.length} फसलें', mr: '${_rates.length} वस्तू')
            : _t(en: 'Mandi', hi: 'मंडी', mr: 'मंडी'),
        _t(en: 'Vyapari buying rates · tap for government prices', hi: 'व्यापारी खरीद भाव · सरकारी भाव हेतु टैप करें', mr: 'व्यापारी खरेदी भाव · शासकीय भावांसाठी टॅप करा'),
        Icons.storefront_rounded,
        const Color(0xFF2E7D32),
        () => _open(MandiPricesPage(lang: widget.lang)),
      ),
      (
        _t(en: 'Booked Transport', hi: 'बुक किया परिवहन', mr: 'बुक केलेली वाहतूक'),
        _t(en: 'Book a Vehicle', hi: 'वाहन बुक करें', mr: 'वाहन बुक करा'),
        _t(en: 'Post demand & compare transporter offers', hi: 'मांग पोस्ट करें व ट्रांसपोर्टर ऑफर तुलना करें', mr: 'मागणी पोस्ट करा व वाहतूकदार ऑफरची तुलना करा'),
        Icons.local_shipping_rounded,
        const Color(0xFF1D4ED8),
        () => _open(BookVehiclePage(lang: widget.lang)),
      ),
      (
        _t(en: 'Coins & Rewards', hi: 'कॉइन व इनाम', mr: 'कॉइन्स व बक्षीस'),
        _coins > 0 ? '$_coins' : '—',
        _t(en: 'Redeemable on Agri Market', hi: 'एग्री मार्केट पर रिडीम करें', mr: 'अग्री मार्केटवर रिडीम करा'),
        Icons.stars_rounded,
        const Color(0xFFB45309),
        // Display-only: the standalone Coins page was removed from the farmer
        // persona (web sidebar has no Coins entry); balance stays live.
        null,
      ),
    ];

    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.35,
      children: cards.map((c) {
        return InkWell(
          onTap: c.$6,
          borderRadius: BorderRadius.circular(16),
          child: farmerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.$1.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8), letterSpacing: 0.4),
                      ),
                    ),
                    Icon(c.$4, size: 15, color: c.$5),
                  ],
                ),
                const Spacer(),
                Text(c.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                const SizedBox(height: 2),
                Text(c.$3, maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF64748B), height: 1.25)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ============================ 2. QUICK ACTIONS (web FarmerHome) ============================

  Widget _buildQuickActions() {
    final actions = [
      (
        _t(en: 'AI Crop Doctor', hi: 'AI फसल डॉक्टर', mr: 'AI पीक डॉक्टर'),
        _t(en: 'Scan leaf & disease', hi: 'पत्ती व रोग स्कैन करें', mr: 'पान व रोग स्कॅन करा'),
        Icons.health_and_safety_rounded,
        const Color(0xFFE11D48),
        () => _open(AiCropDoctorPage(lang: widget.lang)),
      ),
      (
        _t(en: 'Post Crop Lot', hi: 'फसल लॉट पोस्ट करें', mr: 'पीक लॉट पोस्ट करा'),
        _t(en: 'Sell direct to buyer', hi: 'सीधे खरीदार को बेचें', mr: 'थेट खरेदीदाराला विका'),
        Icons.sell_rounded,
        const Color(0xFF2E7D32),
        () => _open(MyProducePage(lang: widget.lang)),
      ),
      (
        _t(en: 'Book a Vehicle', hi: 'वाहन बुक करें', mr: 'वाहन बुक करा'),
        _t(en: 'Demand & transporter applications', hi: 'मांग व ट्रांसपोर्टर आवेदन', mr: 'मागणी व वाहतूकदार अर्ज'),
        Icons.local_shipping_rounded,
        const Color(0xFF1D4ED8),
        () => _open(BookVehiclePage(lang: widget.lang)),
      ),
      (
        _t(en: 'Rent Yantra', hi: 'यंत्र किराए पर', mr: 'यंत्र भाड्याने'),
        _t(en: 'Tractor & rotavator', hi: 'ट्रैक्टर व रोटावेटर', mr: 'ट्रॅक्टर व रोटाव्हेटर'),
        Icons.agriculture_rounded,
        const Color(0xFF7C3AED),
        () => _open(RentMachineryPage(lang: widget.lang)),
      ),
      (
        _t(en: 'Farm Diary', hi: 'फार्म डायरी', mr: 'शेत डायरी'),
        _t(en: 'P&L & cashbook', hi: 'P&L व कैशबुक', mr: 'P&L व कॅशबुक'),
        Icons.menu_book_rounded,
        const Color(0xFF0F766E),
        () => _open(FarmDiaryPage(lang: widget.lang)),
      ),
    ];

    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t(en: 'Quick Actions', hi: 'त्वरित कार्य', mr: 'जलद कृती'),
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
          const SizedBox(height: 10),
          ...actions.map((a) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: a.$5,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: a.$4.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(a.$3, size: 18, color: a.$4),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.$1, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                            Text(a.$2, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF94A3B8)),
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

  // ============================ 3. BUYERS ARE LOOKING (web FarmerHome) ============================

  Widget _buildBuyersLooking() {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _t(en: 'Buyers Are Looking For Your Crops', hi: 'खरीदार आपकी फसलें ढूंढ रहे हैं', mr: 'खरेदीदार तुमची पिके शोधत आहेत'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
              ),
              GestureDetector(
                onTap: () => _open(VyapariRequirementsPage(lang: widget.lang)),
                child: Text(
                  _t(en: 'View all →', hi: 'सभी देखें →', mr: 'सर्व पाहा →'),
                  style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._buyerDemands.map((d) {
            final crop = strOf(d, ['crop', 'commodity'], _t(en: 'Crop', hi: 'फसल', mr: 'पीक'));
            final qty = d['quantity'];
            final unit = strOf(d, ['unit'], 'q');
            final price = d['targetPrice'] ?? d['maxPrice'];
            final priceUnit = strOf(d, ['targetUnit', 'unit'], 'q');
            final buyer = strOf(d, ['buyerCompany', 'companyName', 'buyerName'], _t(en: 'Buyer', hi: 'खरीदार', mr: 'खरेदीदार'));
            final district = strOf(d, ['district']);
            final neededBy = strOf(d, ['neededBy']);
            final sub = [
              if (qty is num) '$qty $unit',
              if (price is num) '${_t(en: 'up to', hi: 'अधिकतम', mr: 'कमाल')} ₹${price.round()}/$priceUnit',
              buyer,
              if (district.isNotEmpty) district,
              if (neededBy.isNotEmpty) '${_t(en: 'by', hi: 'तक', mr: 'पर्यंत')} $neededBy',
            ].join(' · ');
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.person_search_rounded, size: 16, color: Color(0xFF2E7D32)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(crop, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                        Text(sub, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B), height: 1.3)),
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

  // ============================ 4. NEARBY MANDI LIVE RATES (web FarmerHome) ============================

  Widget _buildMandiLiveRates() {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up_rounded, size: 17, color: Color(0xFF2E7D32)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _t(en: 'Nearby Mandi Live Rates', hi: 'नज़दीकी मंडी लाइव भाव', mr: 'जवळच्या मंडी थेट भाव'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
              ),
              GestureDetector(
                onTap: () => _open(MandiPricesPage(lang: widget.lang)),
                child: Text(
                  _t(en: 'Full Analytics →', hi: 'पूरा विश्लेषण →', mr: 'संपूर्ण विश्लेषण →'),
                  style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_rates.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  _t(
                    en: 'Live rates unavailable right now. Try again in a few minutes.',
                    hi: 'लाइव भाव अभी उपलब्ध नहीं हैं। कुछ मिनटों में फिर कोशिश करें।',
                    mr: 'थेट भाव सध्या उपलब्ध नाहीत. काही मिनिटांनी पुन्हा प्रयत्न करा.',
                  ),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF94A3B8)),
                ),
              ),
            )
          else
            ..._rates.take(3).map((item) {
              final commodity = strOf(item, ['commodity', 'crop'], _t(en: 'Commodity', hi: 'फसल', mr: 'वस्तू'));
              final mandi = strOf(item, ['mandi', 'mandiName', 'market']);
              final variety = strOf(item, ['variety']);
              final price = item['modalPrice'] ?? item['price'] ?? item['modal'];
              final trend = item['trendPercentage'] ?? item['trend'];
              final trendNum = trend is num ? trend : num.tryParse('${trend ?? ''}');
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(commodity, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                          Text(
                            [if (mandi.isNotEmpty) mandi, if (variety.isNotEmpty) variety].join(' • '),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          price is num ? '₹${price.round()}/q' : '—',
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                        ),
                        if (trendNum != null)
                          Text(
                            '${trendNum >= 0 ? '+' : ''}${trendNum.toStringAsFixed(1)}%',
                            style: GoogleFonts.inter(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: trendNum >= 0 ? const Color(0xFF16A34A) : const Color(0xFFE11D48),
                            ),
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

  // ============================ 5. TODAY'S FARM ACTION (web FarmerHome) ============================

  Widget _buildTodaysFarmAction() {
    final doneCount = _tasks.where(_taskDone).length;
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_available_rounded, size: 17, color: Color(0xFF2E7D32)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _t(en: "Today's Farm Action", hi: 'आज की खेत कार्यवाही', mr: 'आजची शेत कृती'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
              ),
              farmerStatusChip(
                '$doneCount/${_tasks.length} ${_t(en: 'Done', hi: 'पूर्ण', mr: 'पूर्ण')}',
                const Color(0xFF2E7D32),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  _t(
                    en: 'No pending tasks. You are all caught up!',
                    hi: 'कोई लंबित कार्य नहीं। आप सब अपडेट हैं!',
                    mr: 'कोणतीही प्रलंबित कृती नाही. तुम्ही सर्व काही पूर्ण केले आहे!',
                  ),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
                ),
              ),
            )
          else
            ..._tasks.asMap().entries.map((entry) {
              final i = entry.key;
              final task = entry.value;
              final done = _taskDone(task);
              final time = strOf(task, ['dueAt', 'time'], _t(en: 'Today', hi: 'आज', mr: 'आज'));
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: done ? const Color(0xFFF8FAFC) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: done ? const Color(0xFFE2E8F0) : const Color(0xFFDDE7DF)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      button: true,
                      label: 'Mark done',
                      child: GestureDetector(
                        onTap: () => _completeTask(i),
                        child: Container(
                          width: 20,
                          height: 20,
                          margin: const EdgeInsets.only(top: 1),
                          decoration: BoxDecoration(
                            color: done ? const Color(0xFF2E7D32) : Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: done ? const Color(0xFF2E7D32) : const Color(0xFFCBD5E1),
                            ),
                          ),
                          child: done ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _taskTitle(task),
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: done ? const Color(0xFF94A3B8) : const Color(0xFF1E293B),
                              decoration: done ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(time, style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8))),
                        ],
                      ),
                    ),
                    if (!done)
                      IconButton(
                        onPressed: () => _dismissTask(i),
                        tooltip: 'Dismiss task',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                        icon: const Icon(Icons.close_rounded, size: 15, color: Color(0xFFCBD5E1)),
                      ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  // ============================ 6. AGRONOMIST ADVISORY (web FarmerHome) ============================

  Widget _buildAgronomistAdvisory() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDFA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF99F6E4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.smart_toy_rounded, size: 19, color: Color(0xFF0F766E)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(en: 'Agronomist Advisory', hi: 'कृषि विशेषज्ञ सलाह', mr: 'कृषी तज्ज्ञ सल्ला'),
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF134E4A)),
                ),
                const SizedBox(height: 3),
                Text(
                  _advisoryText.isNotEmpty
                      ? _advisoryText
                      : _t(
                          en: 'No advisory available right now.',
                          hi: 'अभी कोई सलाह उपलब्ध नहीं है।',
                          mr: 'सध्या कोणतीही सल्ला उपलब्ध नाही.',
                        ),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF115E59), height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================ LIVE ACTIVITY (existing) ============================

  Widget _buildLiveActivity() {
    final activity = (_cockpit['liveActivity'] as List?) ?? [];
    if (activity.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _t(en: 'Live Farm Activity', hi: 'लाइव खेत की गतिविधि', mr: 'थेट शेती कार्यवाही'),
          style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
        ),
        const SizedBox(height: 8),
        ...activity.take(5).map<Widget>((a) {
          final item = a as Map<String, dynamic>;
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
                  child: const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF2E7D32), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title']?.toString() ?? '',
                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item['timestamp']?.toString() ?? '',
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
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
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  value,
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: color),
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
