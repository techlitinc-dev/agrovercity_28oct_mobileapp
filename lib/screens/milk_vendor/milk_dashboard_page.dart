// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Dashboard
// Web parity: /milkSeller/dashboard (MilkVendorDashboard) — eight stat
// cards (Scheduled today · Delivered · Milk delivered · Collection value ·
// Active clients · Open bills · Outstanding · Billed this month), a
// "Due today" card (pending deliveries + "Open Todays Schedule →") and a
// "Go to" quick-link grid. API: profile (MV3) + /today?date&shift (MV1) +
// /clients (MV4) + /bills (MV10). KYC-gated on pendingKyc → zeros.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'milk_analytics_page.dart';
import 'milk_and_rates_page.dart';
import 'milk_bills_page.dart';
import 'milk_clients_page.dart';
import 'punch_sheet_page.dart';
import 'todays_schedule_page.dart';

class MilkDashboardPage extends StatefulWidget {
  final String lang;
  const MilkDashboardPage({super.key, this.lang = 'en'});

  @override
  State<MilkDashboardPage> createState() => _MilkDashboardPageState();
}

class _MilkDashboardPageState extends State<MilkDashboardPage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  Map<String, dynamic> _profile = {};
  Map<String, dynamic> _today = {};
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _bills = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _todayStr() => DateTime.now().toIso8601String().substring(0, 10);

  Future<void> _load() async {
    setState(() => _loading = true);
    final profile = await ApiService.getMilkVendorProfile();
    final shift = strOf(profile, ['defaultShift'], 'morning');
    final results = await Future.wait([
      ApiService.getMilkToday(date: _todayStr(), shift: shift),
      ApiService.getMilkClients(),
      ApiService.getMilkBills(),
    ]);
    if (!mounted) return;
    final today = results[0] as Map<String, dynamic>;
    final clients = results[1] as List<Map<String, dynamic>>;
    final bills = results[2] as List<Map<String, dynamic>>;
    setState(() {
      _profile = profile;
      _today = today;
      _clients = clients;
      _bills = bills;
      _loading = false;
    });
  }

  String _ml(num? milliLitres) =>
      '${((milliLitres ?? 0) / 1000).toStringAsFixed(1)}${trLang(widget.lang, 'L', 'ली', 'लि')}';

  String _rupees(num? paisa) => '₹${((paisa ?? 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final summary = _today['summary'] is Map
        ? Map<String, dynamic>.from(_today['summary'] as Map)
        : <String, dynamic>{};
    final rows = <Map<String, dynamic>>[
      if (_today['rows'] is List)
        ...(_today['rows'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      if (_today['rows'] is! List && _today['deliveries'] is List)
        ...(_today['deliveries'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    final pending = rows.where((r) =>
        strOf(r, ['entryId', 'id']).isEmpty &&
        strOf(r, ['status']).toLowerCase() != 'skipped').toList();
    final activeClients =
        _clients.where((c) => strOf(c, ['status'], 'active').toLowerCase() == 'active').length;
    final monthPrefix = _todayStr().substring(0, 7);
    final openBills = _bills.where((b) =>
        strOf(b, ['status']).toLowerCase() != 'cancelled' &&
        (numOf(b, ['balancePaisa']) ?? 0) > 0).toList();
    final outstandingPaisa =
        openBills.fold<num>(0, (a, b) => a + (numOf(b, ['balancePaisa']) ?? 0));
    final monthBilledPaisa = _bills.where((b) =>
        strOf(b, ['status']).toLowerCase() != 'cancelled' &&
        strOf(b, ['periodEnd']).startsWith(monthPrefix)).fold<num>(
        0, (a, b) => a + (numOf(b, ['grossTotalPaisa', 'totalPaisa']) ?? 0));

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
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_profile.isNotEmpty && _profile['kycVerified'] == false)
                            farmerCard(
                              borderColor: Colors.amber.shade300,
                              child: Row(
                                children: [
                                  Icon(Icons.gpp_maybe_rounded, size: 16, color: Colors.amber.shade700),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      trLang(widget.lang,
                                          'Vendor KYC is not verified yet — billing and payments unlock once verification completes.',
                                          'विक्रेता KYC अभी सत्यापित नहीं है — सत्यापन के बाद बिलिंग और भुगतान खुलेंगे।',
                                          'विक्रेता KYC अजून सत्यापित नाही — सत्यापनानंतर बिलिंग व देयके सुरू होतील.'),
                                      style: GoogleFonts.inter(
                                          fontSize: 11, color: Colors.amber.shade800),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Row(
                            children: [
                              _stat(trLang(widget.lang, 'Scheduled today', 'आज निर्धारित', 'आज नियोजित'),
                                  '${summary['requiredCount'] ?? rows.length}'),
                              _stat(trLang(widget.lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर'),
                                  '${summary['deliveredCount'] ?? 0}'),
                              _stat(trLang(widget.lang, 'Milk delivered', 'दूध डिलीवर्ड', 'दूध डिलिव्हर'),
                                  _ml(numOf(summary, ['totalQuantityMilliLitres']))),
                              _stat(trLang(widget.lang, 'Collection value', 'वसूली मूल्य', 'वसुली मूल्य'),
                                  _rupees(numOf(summary, ['collectionValuePaisa']))),
                            ].expand((w) => [Expanded(child: w), const SizedBox(width: 6)]).toList()
                              ..removeLast(),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _stat(trLang(widget.lang, 'Active clients', 'सक्रिय ग्राहक', 'सक्रिय ग्राहक'),
                                  '$activeClients'),
                              _stat(trLang(widget.lang, 'Open bills', 'खुले बिल', 'खुली बिले'),
                                  '${openBills.length}'),
                              _stat(trLang(widget.lang, 'Outstanding', 'बाकी', 'थकबाकी'),
                                  _rupees(outstandingPaisa)),
                              _stat(trLang(widget.lang, 'Billed this month', 'इस माह बिल्ड', 'या महिन्यात बिल'),
                                  _rupees(monthBilledPaisa)),
                            ].expand((w) => [Expanded(child: w), const SizedBox(width: 6)]).toList()
                              ..removeLast(),
                          ),
                          const SizedBox(height: 12),
                          farmerCard(
                            borderColor: _accent.withValues(alpha: 0.25),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      trLang(widget.lang, 'Due today', 'आज देय', 'आज देय'),
                                      style: GoogleFonts.inter(
                                          fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                    ),
                                    const Spacer(),
                                    TextButton(
                                      onPressed: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => TodaysSchedulePage(lang: widget.lang)),
                                      ).then((_) => _load()),
                                      child: Text(
                                        trLang(widget.lang, 'Open Todays Schedule →', 'आज की सूची खोलें →', 'आजची यादी उघडा →'),
                                        style: GoogleFonts.inter(
                                            fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_today.isEmpty)
                                  Text(
                                    trLang(widget.lang, "Today's schedule could not be loaded.",
                                        'आज की सूची लोड नहीं हो सकी।', 'आजची यादी लोड झाली नाही.'),
                                    style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                                  )
                                else if (pending.isEmpty)
                                  Text(
                                    rows.isEmpty
                                        ? trLang(widget.lang, 'No clients scheduled for today’s default shift yet.',
                                            'आज की डिफ़ॉल्ट शिफ्ट के लिए अभी कोई ग्राहक निर्धारित नहीं।',
                                            'आजच्या डिफॉल्ट शिफ्टसाठी अजून कोणतेही ग्राहक नियोजित नाही.')
                                        : trLang(widget.lang, 'All scheduled deliveries for today are marked.',
                                            'आज की सभी डिलीवरी चिह्नित हैं।', 'आजच्या सर्व डिलिव्हरी चिन्हांकित आहेत.'),
                                    style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
                                  )
                                else
                                  for (final r in pending.take(5))
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 3),
                                      child: Row(
                                        children: [
                                          Icon(Icons.water_drop_outlined, size: 14, color: _accent),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(strOf(r, ['name', 'clientName'], '—'),
                                                style: GoogleFonts.inter(
                                                    fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF334155)),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis),
                                          ),
                                          Text(
                                            _ml(numOf(r, ['quantityMilliLitres', 'defaultQuantityMilliLitres'])),
                                            style: GoogleFonts.inter(
                                                fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF64748B)),
                                          ),
                                        ],
                                      ),
                                    ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(Icons.navigation_rounded, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'Go to', 'जाएं', 'येथे जा'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _goTo(Icons.event_note_rounded, trLang(widget.lang, 'Todays Schedule', 'आज की सूची', 'आजची यादी'),
                              () => _open(TodaysSchedulePage(lang: widget.lang))),
                          _goTo(Icons.people_alt_rounded, trLang(widget.lang, 'Clients', 'ग्राहक', 'ग्राहक'),
                              () => _open(MilkClientsPage(lang: widget.lang))),
                          _goTo(Icons.receipt_long_rounded, trLang(widget.lang, 'Bills & Payments', 'बिल और भुगतान', 'बिल व देयके'),
                              () => _open(MilkBillsPage(lang: widget.lang))),
                          _goTo(Icons.price_change_rounded, trLang(widget.lang, 'Milk and Rates', 'दूध और भाव', 'दूध व भाव'),
                              () => _open(MilkAndRatesPage(lang: widget.lang))),
                          _goTo(Icons.edit_note_rounded, trLang(widget.lang, 'Punch Sheet', 'पंच शीट', 'पंच शीट'),
                              () => _open(MilkPunchSheetPage(lang: widget.lang))),
                          _goTo(Icons.insights_rounded, trLang(widget.lang, 'Delivery Analytics', 'डिलीवरी एनालिटिक्स', 'डिलिव्हरी ॲनालिटिक्स'),
                              () => _open(MilkAnalyticsPage(lang: widget.lang))),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page)).then((_) => _load());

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
                child: const Icon(Icons.water_drop_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Dashboard', 'डैशबोर्ड', 'डॅशबोर्ड'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Your day and your money at a glance', 'आपका दिन और पैसा एक नज़र में', 'तुमचा दिवस आणि पैसे एका दृष्टिक्षेपात'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(label,
              style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _goTo(IconData icon, String title, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: farmerCard(
        borderColor: _accent.withValues(alpha: 0.25),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: _accent, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title,
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ),
    );
  }
}
