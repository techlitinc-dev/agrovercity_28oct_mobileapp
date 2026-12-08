// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Profile & Verification
// Web parity: /vyapari/profile — seller profile (GET|PUT /v1/seller/profile)
// + the trust-tier verification case card (GET /v1/broker/trust-tier).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class ProfileVerificationPage extends StatefulWidget {
  final String lang;
  const ProfileVerificationPage({super.key, this.lang = 'en'});

  @override
  State<ProfileVerificationPage> createState() => _ProfileVerificationPageState();
}

class _ProfileVerificationPageState extends State<ProfileVerificationPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  Map<String, dynamic> _profile = {};
  Map<String, dynamic> _trust = {};

  late final TextEditingController _businessCtrl = TextEditingController();
  late final TextEditingController _licenseCtrl = TextEditingController();
  late final TextEditingController _phoneCtrl = TextEditingController();
  late final TextEditingController _gstCtrl = TextEditingController();
  late final TextEditingController _routesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getSellerProfile(),
      ApiService.getVyapariTrustTier(),
    ]);
    if (!mounted) return;
    setState(() {
      _profile = results[0];
      _trust = results[1];
      _businessCtrl.text = strOf(_profile, ['businessName', 'shopName']);
      _licenseCtrl.text = strOf(_profile, ['apmcLicense', 'licenseNumber', 'mandiLicense']);
      _phoneCtrl.text = strOf(_profile, ['contactPhone', 'phone']);
      _gstCtrl.text = strOf(_profile, ['gstNumber', 'gstin']);
      _routesCtrl.text = _profile['operatingMandis'] is List
          ? (_profile['operatingMandis'] as List).join(', ')
          : _profile['operatingRoutes'] is List
              ? (_profile['operatingRoutes'] as List).join(', ')
              : '';
      _loading = false;
    });
  }

  Future<void> _save() async {
    try {
      await ApiService.saveSellerProfile({
        'businessName': _businessCtrl.text.trim(),
        'contactPhone': _phoneCtrl.text.trim(),
        if (_licenseCtrl.text.trim().isNotEmpty) 'apmcLicense': _licenseCtrl.text.trim(),
        if (_gstCtrl.text.trim().isNotEmpty) 'gstNumber': _gstCtrl.text.trim(),
        'operatingMandis': _routesCtrl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
      });
      if (mounted) {
        farmerToast(context, trLang(widget.lang, 'Profile saved.', 'प्रोफाइल सहेजा गया।', 'प्रोफाइल जतन झाला.'), _accent);
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    }
  }

  @override
  Widget build(BuildContext context) {
    final proven = _trust['proven'] == true;
    final caseStatus = strOf(_trust, ['caseStatus'], 'missing');

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        farmerCard(
                          borderColor: proven ? const Color(0xFFA5D6A7) : const Color(0xFFFFE082),
                          child: Row(
                            children: [
                              Icon(
                                proven ? Icons.verified_rounded : Icons.gpp_maybe_rounded,
                                color: proven ? const Color(0xFF2E7D32) : const Color(0xFFB45309),
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      trLang(widget.lang, 'Verification', 'सत्यापन', 'सत्यापन'),
                                      style: GoogleFonts.inter(
                                          fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                    ),
                                    Text(
                                      '${trLang(widget.lang, 'Case', 'केस', 'केस')}: $caseStatus'
                                      '${numOf(_trust, ['slaHours']) != null ? ' · SLA ${numOf(_trust, ['slaHours'])!.round()}h' : ''}',
                                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                              farmerStatusChip(
                                proven
                                    ? trLang(widget.lang, 'Proven', 'सिद्ध', 'सिद्ध')
                                    : trLang(widget.lang, 'Pending', 'लंबित', 'प्रलंबित'),
                                proven ? const Color(0xFF047857) : const Color(0xFFB45309),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          trLang(widget.lang, 'Seller profile', 'विक्रेता प्रोफाइल', 'विक्रेता प्रोफाइल'),
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                        ),
                        const SizedBox(height: 8),
                        farmerCard(
                          borderColor: _accent.withValues(alpha: 0.25),
                          child: Column(
                            children: [
                              TextField(
                                controller: _businessCtrl,
                                decoration: farmerInputDeco(
                                  trLang(widget.lang, 'Business name', 'व्यवसाय का नाम', 'व्यवसायाचे नाव'),
                                  icon: Icons.storefront_outlined,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: farmerInputDeco(
                                  trLang(widget.lang, 'Contact phone', 'संपर्क फ़ोन', 'संपर्क फोन'),
                                  icon: Icons.phone_outlined,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _licenseCtrl,
                                decoration: farmerInputDeco(
                                  trLang(widget.lang, 'APMC / mandi license', 'APMC / मंडी लाइसेंस', 'APMC / बाजार परवाना'),
                                  icon: Icons.badge_outlined,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _gstCtrl,
                                decoration: farmerInputDeco(
                                  trLang(widget.lang, 'GST number (optional)', 'GST संख्या (वैकल्पिक)', 'GST क्रमांक (ऐच्छिक)'),
                                  icon: Icons.receipt_long_outlined,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _routesCtrl,
                                decoration: farmerInputDeco(
                                  trLang(widget.lang, 'Operating mandis (comma separated)',
                                      'संचालित मंडियाँ (अल्पविराम से)', 'चालू बाजार (स्वल्पविरामाने)'),
                                  hint: trLang(widget.lang, 'Nashik APMC, Vashi Mumbai', 'नासिक APMC, वाशी मुंबई', 'नाशिक APMC, वाशी मुंबई'),
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _accent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 13),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: _save,
                                  child: Text(
                                    trLang(widget.lang, 'Save profile', 'प्रोफाइल सहेजें', 'प्रोफाइल जतन करा'),
                                    style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ],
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

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEF6C00), Color(0xFFF57C00), Color(0xFFFB8C00)],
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
                child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Profile & Verification', 'प्रोफाइल व सत्यापन', 'प्रोफाइल व सत्यापन'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Seller identity & trust', 'विक्रेता पहचान व विश्वास', 'विक्रेता ओळख व विश्वास'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
