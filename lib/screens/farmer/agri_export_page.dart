// ==========================================================================
// FARMER PAGE (docs/02 extras) — Agri Export desk
// Web parity: /farmer/export — tabs: Export Opportunities · My Applications ·
// My Connections · Readiness Profile
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

class AgriExportPage extends StatefulWidget {
  final String lang;
  const AgriExportPage({super.key, this.lang = 'en'});

  @override
  State<AgriExportPage> createState() => _AgriExportPageState();
}

class _AgriExportPageState extends State<AgriExportPage> {
  static const Color _accent = Color(0xFF0369A1);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _opportunities = [];
  List<Map<String, dynamic>> _applications = [];
  List<Map<String, dynamic>> _connections = [];
  Map<String, dynamic> _readiness = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final opportunities = ApiService.getExportOpportunities();
    final applications = ApiService.getMyExportApplications();
    final connections = ApiService.getMyExportConnections();
    final readiness = ApiService.getExportReadiness();
    final results = await Future.wait([opportunities, applications, connections]);
    final readinessResult = await readiness;
    if (!mounted) return;
    setState(() {
      _opportunities = results[0];
      _applications = results[1];
      _connections = results[2];
      _readiness = readinessResult;
      _loading = false;
    });
  }

  void _showApplySheet(Map<String, dynamic> rfq) {
    final id = strOf(rfq, ['id', '_id', 'rfqId']);
    final crop = strOf(rfq, ['crop', 'commodity', 'title'], 'Produce');
    final qtyCtrl = TextEditingController(text: '${rfq['quantity'] ?? rfq['minQuantity'] ?? ''}');
    final priceCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final qualityCtrl = TextEditingController();
    var sending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${trLang(widget.lang, 'Apply to Export RFQ', 'निर्यात आवेदन', 'निर्यात अर्ज')} — $crop',
                  style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Quantity (Qtl)', 'मात्रा (क्विंटल)', 'प्रमाण (क्विंटल)')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Price ₹/Qtl', 'भाव ₹/क्विंटल', 'भाव ₹/क्विंटल')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Supply Location', 'आपूर्ति स्थान', 'पुरवठा ठिकाण')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qualityCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Quality Details (grade, certifications)', 'गुणवत्ता विवरण', 'दर्जा / प्रमाणपत्रे')),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: sending
                      ? null
                      : () async {
                          final qty = double.tryParse(qtyCtrl.text) ?? 0;
                          final price = double.tryParse(priceCtrl.text) ?? 0;
                          if (qty <= 0 || price <= 0) return;
                          setSheet(() => sending = true);
                          try {
                            await ApiService.applyToExportRfq(
                              id,
                              quantityOffered: qty,
                              price: price,
                              availableDate: DateTime.now().add(const Duration(days: 7)).toIso8601String().substring(0, 10),
                              supplyLocation: locationCtrl.text.trim(),
                              qualityDetails: qualityCtrl.text.trim(),
                            );
                          } on ApiException catch (e) {
                            setSheet(() => sending = false);
                            if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                            return;
                          }
                          await _load();
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Export application sent!', 'निर्यात आवेदन भेजा गया!', 'निर्यात अर्ज पाठवला!'),
                              _accent,
                            );
                          }
                        },
                  icon: sending
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Send Application', 'आवेदन भेजें', 'अर्ज पाठवा')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    textStyle: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showReadinessEditor() {
    final cropsCtrl = TextEditingController(text: (_readiness['crops'] as List?)?.join(', ') ?? '');
    final locationCtrl = TextEditingController(text: strOf(_readiness, ['farmLocation']));
    final certsCtrl = TextEditingController(text: (_readiness['certifications'] as List?)?.join(', ') ?? '');
    final packagingCtrl = TextEditingController(text: strOf(_readiness, ['packagingCapability']));
    final experienceCtrl = TextEditingController(text: strOf(_readiness, ['previousExportExperience']));
    var saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  trLang(widget.lang, 'Export Readiness Profile', 'निर्यात तैयारी प्रोफाइल', 'निर्यात तयारी प्रोफाइल'),
                  style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 12),
                TextField(controller: cropsCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Crops (comma separated)', 'फसलें (कॉमा से अलग)', 'पिके (स्वल्पविरामाने)'))),
                const SizedBox(height: 10),
                TextField(controller: locationCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Farm Location', 'खेत का स्थान', 'शेताचे ठिकाण'))),
                const SizedBox(height: 10),
                TextField(controller: certsCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Certifications (e.g. GlobalGAP, APEDA)', 'प्रमाणपत्र', 'प्रमाणपत्रे'))),
                const SizedBox(height: 10),
                TextField(controller: packagingCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Packaging Capability', 'पैकेजिंग क्षमता', 'पॅकेजिंग क्षमता'))),
                const SizedBox(height: 10),
                TextField(controller: experienceCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Previous Export Experience', 'पिछला निर्यात अनुभव', 'मागील निर्यात अनुभव'))),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          setSheet(() => saving = true);
                          final ok = await ApiService.updateExportReadiness({
                            'crops': cropsCtrl.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
                            'farmLocation': locationCtrl.text.trim(),
                            'certifications': certsCtrl.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
                            'packagingCapability': packagingCtrl.text.trim(),
                            'previousExportExperience': experienceCtrl.text.trim(),
                          });
                          await _load();
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              ok
                                  ? trLang(widget.lang, 'Readiness profile saved!', 'प्रोफाइल सहेजी गई!', 'प्रोफाइल जतन झाली!')
                                  : trLang(widget.lang, 'Could not save profile', 'प्रोफाइल नहीं सहेजी गई', 'प्रोफाइल जतन झाली नाही'),
                              ok ? _accent : Colors.red.shade700,
                            );
                          }
                        },
                  icon: const Icon(Icons.save_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Save Profile', 'प्रोफाइल सहेजें', 'प्रोफाइल जतन करा')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    textStyle: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Agri Export Desk (निर्यात)', 'कृषि निर्यात डेस्क', 'कृषी निर्यात डेस्क'),
      subtitle: trLang(
        widget.lang,
        'Export opportunities, applications & readiness',
        'निर्यात अवसर, आवेदन और तैयारी',
        'निर्यात संधी, अर्ज व तयारी',
      ),
      icon: Icons.public_rounded,
      iconColor: _accent,
      scrollable: false,
      child: Column(
        children: [
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Opportunities', 'अवसर', 'संधी'),
              trLang(widget.lang, 'Applications', 'आवेदन', 'अर्ज'),
              trLang(widget.lang, 'Connections', 'संपर्क', 'संपर्क'),
              trLang(widget.lang, 'Readiness', 'तैयारी', 'तयारी'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : _tab == 0
                    ? _buildOpportunities()
                    : _tab == 1
                        ? _buildApplications()
                        : _tab == 2
                            ? _buildConnections()
                            : _buildReadiness(),
          ),
        ],
      ),
    );
  }

  Widget _buildOpportunities() {
    if (_opportunities.isEmpty) {
      return farmerEmptyState(
        Icons.public_rounded,
        trLang(widget.lang, 'No export opportunities right now', 'अभी कोई निर्यात अवसर नहीं', 'सध्या निर्यात संधी नाहीत'),
        trLang(
          widget.lang,
          'Export RFQs from verified exporters will appear here live.',
          'प्रमाणित निर्यातकों के आरएफक्यू यहां लाइव दिखेंगे।',
          'प्रमाणित निर्यातकर्त्यांचे आरएफक्यू येथे लाइव्ह दिसतील.',
        ),
        _accent,
      );
    }
    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: _opportunities.map((o) {
          return farmerCard(
            borderColor: const Color(0xFFBAE6FD),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F9FF),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.public_rounded, color: _accent, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strOf(o, ['crop', 'commodity', 'title'], 'Export RFQ'),
                            style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                          ),
                          Text(
                            strOf(o, ['exporterName', 'buyerName', 'company'], trLang(widget.lang, 'Verified Exporter', 'प्रमाणित निर्यातक', 'प्रमाणित निर्यातक')),
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    farmerStatusChip(strOf(o, ['status'], 'OPEN').toUpperCase(), const Color(0xFF15803D)),
                  ],
                ),
                const Divider(height: 16, color: Color(0xFFF1F5F9)),
                Text(
                  [
                    if (o['quantity'] != null || o['minQuantity'] != null)
                      '${o['quantity'] ?? '${o['minQuantity']}–${o['maxQuantity'] ?? ''}'} ${o['quantityUnit'] ?? 'Qtl'}',
                    if (o['targetPrice'] != null || o['price'] != null) '₹${o['targetPrice'] ?? o['price']}',
                    if (strOf(o, ['destination', 'country']).isNotEmpty) strOf(o, ['destination', 'country']),
                    if (strOf(o, ['requiredBy', 'deadline']).isNotEmpty)
                      '${trLang(widget.lang, 'By', 'तक', 'पर्यंत')} ${strOf(o, ['requiredBy', 'deadline'])}',
                  ].join(' • '),
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569)),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _showApplySheet(o),
                    icon: const Icon(Icons.send_rounded, size: 15),
                    label: Text(trLang(widget.lang, 'Apply to Export', 'निर्यात हेतु आवेदन', 'निर्यातसाठी अर्ज')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildApplications() {
    if (_applications.isEmpty) {
      return farmerEmptyState(
        Icons.assignment_rounded,
        trLang(widget.lang, 'No export applications', 'कोई निर्यात आवेदन नहीं', 'निर्यात अर्ज नाहीत'),
        trLang(
          widget.lang,
          'Apply to an export opportunity — applications appear here.',
          'निर्यात अवसर पर आवेदन करें — आवेदन यहां दिखेंगे।',
          'निर्यात संधीवर अर्ज करा — अर्ज येथे दिसतील.',
        ),
        _accent,
      );
    }
    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: _applications.map((a) {
          final status = strOf(a, ['status'], 'sent');
          return farmerCard(
            borderColor: const Color(0xFFBAE6FD),
            child: Row(
              children: [
                const Icon(Icons.assignment_turned_in_rounded, color: _accent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strOf(a, ['crop', 'commodity', 'rfqTitle', 'title'], trLang(widget.lang, 'Export Application', 'निर्यात आवेदन', 'निर्यात अर्ज')),
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                      ),
                      Text(
                        [
                          if (a['quantityOffered'] != null) '${a['quantityOffered']} ${a['quantityUnit'] ?? 'Qtl'}',
                          if (a['price'] != null) '₹${a['price']}',
                          if (strOf(a, ['supplyLocation']).isNotEmpty) strOf(a, ['supplyLocation']),
                        ].join(' • '),
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                farmerStatusChip(
                  status.toUpperCase(),
                  status.toLowerCase().contains('accept') || status.toLowerCase().contains('approv')
                      ? const Color(0xFF15803D)
                      : status.toLowerCase().contains('reject') || status.toLowerCase().contains('withdraw')
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFFB45309),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildConnections() {
    if (_connections.isEmpty) {
      return farmerEmptyState(
        Icons.handshake_rounded,
        trLang(widget.lang, 'No export connections yet', 'अभी कोई निर्यात संपर्क नहीं', 'अजून निर्यात संपर्क नाहीत'),
        trLang(
          widget.lang,
          'Exporters who accept your applications become connections.',
          'आवेदन स्वीकारने वाले निर्यातक संपर्क बनेंगे।',
          'अर्ज स्वीकारणारे निर्यातक संपर्क बनतील.',
        ),
        _accent,
      );
    }
    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: _connections.map((c) {
          final name = strOf(c, ['name', 'exporterName', 'company'], trLang(widget.lang, 'Exporter', 'निर्यातक', 'निर्यातक'));
          return farmerCard(
            borderColor: const Color(0xFFBAE6FD),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFFE0F2FE),
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'E',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: _accent),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                      ),
                      Text(
                        strOf(c, ['commodity', 'crop', 'status'], ''),
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                farmerStatusChip(trLang(widget.lang, 'Connected', 'जुड़े हुए', 'जोडलेले'), const Color(0xFF15803D)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildReadiness() {
    final crops = (_readiness['crops'] as List?)?.join(', ') ?? '';
    final certs = (_readiness['certifications'] as List?)?.join(', ') ?? '';
    final hasProfile = _readiness.isNotEmpty && crops.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        farmerCard(
          borderColor: const Color(0xFFBAE6FD),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    hasProfile ? Icons.verified_rounded : Icons.info_outline_rounded,
                    color: hasProfile ? const Color(0xFF15803D) : const Color(0xFFB45309),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasProfile
                          ? trLang(widget.lang, 'Your farm is export-ready', 'आपका खेत निर्यात के लिए तैयार है', 'तुमचे शेत निर्यातासाठी तयार आहे')
                          : trLang(widget.lang, 'Complete your readiness profile', 'अपनी तैयारी प्रोफाइल पूरी करें', 'तुमची तयारी प्रोफाइल पूर्ण करा'),
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                    ),
                  ),
                ],
              ),
              const Divider(height: 16, color: Color(0xFFF1F5F9)),
              _readinessRow(trLang(widget.lang, 'Crops', 'फसलें', 'पिके'), crops),
              _readinessRow(trLang(widget.lang, 'Farm Location', 'स्थान', 'ठिकाण'), strOf(_readiness, ['farmLocation'])),
              _readinessRow(trLang(widget.lang, 'Certifications', 'प्रमाणपत्र', 'प्रमाणपत्रे'), certs),
              _readinessRow(trLang(widget.lang, 'Packaging', 'पैकेजिंग', 'पॅकेजिंग'), strOf(_readiness, ['packagingCapability'])),
              _readinessRow(trLang(widget.lang, 'Experience', 'अनुभव', 'अनुभव'), strOf(_readiness, ['previousExportExperience'])),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _showReadinessEditor,
            icon: const Icon(Icons.edit_rounded, size: 15),
            label: Text(trLang(widget.lang, 'Edit Readiness Profile', 'प्रोफाइल संपादित करें', 'प्रोफाइल संपादित करा')),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _readinessRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B))),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : '—',
              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
            ),
          ),
        ],
      ),
    );
  }
}
