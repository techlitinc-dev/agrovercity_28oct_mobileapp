// ==========================================================================
// WOMAN HUB PAGE (docs/03) — Dashboard
// Web parity: /womenHub (womenhub/DashboardView.tsx) — Indian calendar,
// kitchen-garden stage chips, business/enterprise cards, Customer khata,
// water/fertilizer reminders.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'enterprise_income_page.dart';
import 'garden_planner_page.dart';
import 'indian_calendar_page.dart';
import 'my_businesses_page.dart';

class WomanHubDashboardPage extends StatefulWidget {
  final String lang;
  const WomanHubDashboardPage({super.key, this.lang = 'en'});

  @override
  State<WomanHubDashboardPage> createState() => _WomanHubDashboardPageState();
}

class _WomanHubDashboardPageState extends State<WomanHubDashboardPage> {
  static const Color _accent = Color(0xFFD81B60);

  static const _stageOrder = ['sowing', 'sprout', 'vegetative', 'flowering', 'harvest'];
  static const _stageLabel = {
    'sowing': 'Sowing',
    'sprout': 'Sprout',
    'vegetative': 'Vegetative',
    'flowering': 'Flowering',
    'harvest': 'Harvest',
  };

  bool _loading = true;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = await ApiService.getWomenDashboard();
    if (!mounted) return;
    setState(() {
      _data = d;
      _loading = false;
    });
  }

  Map<String, dynamic> _map(String key) =>
      _data[key] is Map ? Map<String, dynamic>.from(_data[key] as Map) : {};

  String _rupees(dynamic paisa) => '₹${((paisa is num ? paisa : 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final garden = _map('garden');
    final byStage = garden['byStage'] is Map ? Map<String, dynamic>.from(garden['byStage'] as Map) : {};
    final recent = garden['recent'] is List
        ? List<Map<String, dynamic>>.from((garden['recent'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final businesses = _map('businesses');
    final enterprise = _map('enterprise');
    final khata = _map('customers');
    final calendar = _map('calendar');
    final reminders = _data['reminders'] is List
        ? List<Map<String, dynamic>>.from((_data['reminders'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Woman Hub', 'महिला मंच', 'महिला मंच'),
      subtitle: trLang(
        widget.lang,
        'Your businesses, kitchen garden & home enterprise at a glance',
        'आपके व्यवसाय, किचन गार्डन और घरेलू उद्यम एक नज़र में',
        'तुमचे व्यवसाय, किचन गार्डन व घरेलू उद्यम एका नजरेत',
      ),
      icon: Icons.diversity_3_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading dashboard…', 'डैशबोर्ड लोड हो रहा है…', 'डॅशबोर्ड लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Indian calendar header — 2026-12-19 (user decision): tappable,
                // opens the full-details + full-year calendar page.
                farmerCard(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => IndianCalendarPage(calendar: calendar, lang: widget.lang),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.calendar_month_rounded, color: Color(0xFFB45309), size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(trLang(widget.lang, 'INDIAN CALENDAR', 'भारतीय कैलेंडर', 'भारतीय कॅलेंडर'),
                                  style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
                              Text(strOf(calendar, ['label'], '—'),
                                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 18, color: Colors.grey.shade400),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Kitchen garden growth stages
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.eco_rounded, size: 15, color: Color(0xFF059669)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(trLang(widget.lang, 'Kitchen garden growth stages', 'किचन गार्डन ग्रोथ स्टेज', 'किचन गार्डन ग्रोथ स्टेज'),
                                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => GardenPlannerPage(lang: widget.lang))),
                            child: Text(trLang(widget.lang, 'Open garden planner', 'गार्डन प्लानर खोलें', 'गार्डन प्लॅनर उघडा'),
                                style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF047857))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _stageOrder
                            .map((s) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    border: Border.all(color: const Color(0xFFD1FAE5)),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text('${_stageLabel[s]} · ${byStage[s] ?? 0}',
                                      style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF065F46))),
                                ))
                            .toList(),
                      ),
                      const SizedBox(height: 8),
                      if (recent.isEmpty)
                        Text(trLang(widget.lang, 'No crops yet — start with the garden planner.',
                                'अभी कोई फसल नहीं — गार्डन प्लानर से शुरू करें।', 'अजून पिके नाहीत — गार्डन प्लॅनरने सुरुवात करा.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        ...recent.map((c) => Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text.rich(TextSpan(children: [
                                TextSpan(
                                    text: strOf(c, ['name']),
                                    style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                TextSpan(
                                    text:
                                        '${strOf(c, ['season']).isNotEmpty ? ' (${strOf(c, ['season'])})' : ''} — ${_stageLabel[strOf(c, ['stage'])] ?? strOf(c, ['stage'])}',
                                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569))),
                              ])),
                            )),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _linkCard(
                        trLang(widget.lang, 'TOTAL BUSINESS', 'कुल व्यवसाय', 'एकूण व्यवसाय'),
                        '${businesses['count'] ?? 0}',
                        '${businesses['activeCount'] ?? 0} ${trLang(widget.lang, 'active', 'सक्रिय', 'सक्रिय')} · ${trLang(widget.lang, 'Manage', 'प्रबंधित करें', 'व्यवस्थापित करा')}',
                        Icons.storefront_rounded,
                        const Color(0xFF7C3AED),
                        () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => MyBusinessesPage(lang: widget.lang))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _linkCard(
                        trLang(widget.lang, 'ENTERPRISE PROFIT TOTAL', 'उद्यम लाभ कुल', 'उद्यम नफा एकूण'),
                        _rupees(enterprise['totalMonthlyProfitPaisa']),
                        '${trLang(widget.lang, 'across', 'कुल', 'एकूण')} ${enterprise['lineCount'] ?? 0} ${trLang(widget.lang, 'product lines', 'प्रोडक्ट लाइन', 'प्रोडक्ट लाइन')} · ${trLang(widget.lang, 'Open ledger', 'लेज़र खोलें', 'लेजर उघडा')}',
                        Icons.account_balance_rounded,
                        const Color(0xFF059669),
                        () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => EnterpriseIncomePage(lang: widget.lang))),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Customer khata
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.groups_rounded, size: 15, color: _accent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${trLang(widget.lang, 'Customer khata', 'ग्राहक खाता', 'ग्राहक खतावणी')}${khata.isNotEmpty ? ' (${khata['count'] ?? 0} ${trLang(widget.lang, 'customers', 'ग्राहक', 'ग्राहक')})' : ''}',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => MyBusinessesPage(lang: widget.lang))),
                            child: Text(trLang(widget.lang, 'Manage customers', 'ग्राहक प्रबंधित करें', 'ग्राहक व्यवस्थापित करा'),
                                style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF047857))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _khataTile(trLang(widget.lang, 'Total revenue', 'कुल आय', 'एकूण महसूल'),
                              _rupees(khata['totalSalesPaisa']), trLang(widget.lang, 'all customer sales', 'सभी ग्राहक बिक्री', 'सर्व ग्राहक विक्री'), const Color(0xFF0F172A)),
                          _khataTile(trLang(widget.lang, 'Total profit', 'कुल लाभ', 'एकूण नफा'),
                              _rupees(khata['totalProfitPaisa']), trLang(widget.lang, 'sales − cost', 'बिक्री − लागत', 'विक्री − खर्च'),
                              (khata['totalProfitPaisa'] is num && (khata['totalProfitPaisa'] as num) >= 0) ? const Color(0xFF047857) : const Color(0xFFE11D48)),
                          _khataTile(trLang(widget.lang, 'Cash received', 'नकद प्राप्त', 'रोख जमा'),
                              _rupees(khata['totalCashReceivedPaisa']), trLang(widget.lang, 'cash payments collected', 'नकद भुगतान एकत्रित', 'रोख पेमेंट गोळा'), const Color(0xFF047857)),
                          _khataTile(trLang(widget.lang, 'Remaining payment', 'बाकी भुगतान', 'शिल्लक पेमेंट'),
                              _rupees(khata['totalRemainingPaisa']), trLang(widget.lang, 'pending from customers', 'ग्राहकों से बाकी', 'ग्राहकांकडे बाकी'),
                              (khata['totalRemainingPaisa'] is num && (khata['totalRemainingPaisa'] as num) > 0) ? const Color(0xFFB45309) : const Color(0xFF0F172A)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Reminders
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Reminders (water / fertilizer)', 'रिमाइंडर (पानी / खाद)', 'स्मरणपत्रे (पाणी / खत)'),
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
                      const SizedBox(height: 8),
                      if (reminders.isEmpty)
                        Text(trLang(widget.lang, 'No reminders due in the next 7 days.',
                                'अगले 7 दिनों में कोई रिमाइंडर नहीं।', 'पुढील 7 दिवसांत कोणतेही स्मरणपत्र नाही.'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)))
                      else
                        ...reminders.map((r) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text.rich(TextSpan(children: [
                                      TextSpan(
                                          text: strOf(r, ['cropName']),
                                          style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                      TextSpan(
                                          text: ' — ${strOf(r, ['type'])} ${trLang(widget.lang, 'due', 'देय', 'देय')} ${strOf(r, ['dueDate'])}',
                                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569))),
                                    ])),
                                  ),
                                  Text('${r['daysLeft'] ?? 0}d ${trLang(widget.lang, 'left', 'बाकी', 'शिल्लक')}',
                                      style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFFB45309))),
                                ],
                              ),
                            )),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _linkCard(String label, String value, String subtitle, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(label,
                    style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ]),
            const SizedBox(height: 4),
            Text(value, style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
            Text(subtitle, style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF64748B))),
          ],
        ),
      ),
    );
  }

  Widget _khataTile(String label, String value, String subtitle, Color valueColor) {
    return Container(
      width: 160,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
          Text(value, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w900, color: valueColor)),
          Text(subtitle, style: GoogleFonts.inter(fontSize: 8.5, color: const Color(0xFF94A3B8))),
        ],
      ),
    );
  }
}
