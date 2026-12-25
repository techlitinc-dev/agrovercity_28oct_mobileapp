// ==========================================================================
// TRANSPORTER LANDING (docs/06) — the persona home. Uses the Farmer persona
// home page layout end-to-end (farmer_landing_screen.dart) as-is — emerald
// brand header, banner carousel, "All Services" grid, context card, and the
// sculpted bottom nav (Switch Persona · AI Bot · All Tools) — populated
// with the 4 canonical Transporter surfaces (mainfeatures.md §3.3,
// docs/13 §4: Dashboard · Vehicles and Drivers · Booking Requests ·
// My Connections) and the live /v1/transport/profile context card.
// Blue #0288D1 accents per the Transporter persona tile.
// Phase 1 (2026-12-08): Dashboard + Vehicles and Drivers live; Booking
// Requests + My Connections open the phase-2 sheet.
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/persona_option.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/agrovercity_menu_sheet.dart';
import '../../widgets/live_data_popup.dart';
import '../../widgets/profile_completion_badge.dart';
import '../../widgets/profile_switcher_sheet.dart';
import '../../widgets/user_avatar.dart';
import '../agri_market_seller/ams_landing_screen.dart';
import '../farmer_landing_screen.dart';
import '../landlord/landlord_landing_screen.dart';
import '../persona_landing_screen.dart';
import '../user_profile_screen.dart';
import '../vyapari/vyapari_landing_screen.dart';
import '../equipment/equipment_owner_landing_screen.dart';
import '../milk_vendor/milk_vendor_landing_screen.dart';
import '../instructor/instructor_landing_screen.dart';
import '../woman_hub/woman_hub_landing_screen.dart';
import 'transporter_dashboard_page.dart';
import 'booking_requests_page.dart';
import 'my_connections_page.dart';
import 'vehicles_drivers_page.dart';

class TransporterLandingScreen extends StatefulWidget {
  final UserModel user;

  const TransporterLandingScreen({super.key, required this.user});

  @override
  State<TransporterLandingScreen> createState() => _TransporterLandingScreenState();
}

class _TransporterLandingScreenState extends State<TransporterLandingScreen> {
  static const Color _accent = Color(0xFF0288D1);

  late UserModel _currentUser;
  String _currentLanguage = 'en';
  final TextEditingController _searchController = TextEditingController();
  final PageController _bannerController = PageController();
  int _activeBannerIndex = 0;
  Timer? _bannerTimer;

  /// Live context for the profile card — GET /v1/transport/profile
  /// ({profile{businessName, vehicleType, operatingRoutes[], ...},
  /// stats{totalVehicles, totalTrips, activeTrips, rating, onTimeRate, verified}}).
  Map<String, dynamic> _profile = {};
  Map<String, dynamic> _profileStats = {};

  /// Real APMC rates for the banner (empty until loaded — no static data).
  List<Map<String, dynamic>> _liveMandiList = [];

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadSavedLanguage();
    _loadLiveMandi();
    _loadProfile();
    _startBannerAutoScroll();
  }

  Future<void> _loadProfile() async {
    const key = 'landing.transporter.profile';
    void applyData(Map<String, dynamic> d) {
      _profile = d['profile'] is Map
          ? Map<String, dynamic>.from(d['profile'] as Map)
          : {};
      _profileStats = d['stats'] is Map
          ? Map<String, dynamic>.from(d['stats'] as Map)
          : {};
    }

    final snap = ApiService.cachedSnapshot<Map<String, dynamic>>(key);
    if (snap != null && mounted) setState(() => applyData(snap));
    final d = await ApiService.cachedFetch(
        key, ApiService.landingCacheTtl, ApiService.getTransporterProfile);
    if (mounted && d.isNotEmpty) setState(() => applyData(d));
  }

  Future<void> _loadLiveMandi() async {
    try {
      final rates = await ApiService.getLiveMandiData();
      if (mounted) setState(() => _liveMandiList = rates);
    } catch (_) {}
  }

  Future<void> _loadSavedLanguage() async {
    final lang = await StorageService.getLanguage();
    if (mounted && (lang == 'hi' || lang == 'mr' || lang == 'en')) {
      setState(() => _currentLanguage = lang);
    }
  }

  void _startBannerAutoScroll() {
    _bannerTimer = Timer.periodic(const Duration(seconds: 8), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final nextIndex = (_activeBannerIndex + 1) % 2;
      _bannerController.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onLanguageToggle(String lang) {
    setState(() => _currentLanguage = lang);
    StorageService.saveLanguage(lang);
  }

  String _loc({required String en, required String hi, required String mr}) {
    switch (_currentLanguage) {
      case 'hi':
        return hi;
      case 'mr':
        return mr;
      default:
        return en;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBFDF9),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Lush Green Top Header Section (shared emerald brand
                    //    header stays unchanged — docs/06 theme)
                    _buildHeaderSection(),

                    const SizedBox(height: 16),

                    // 2. Promotional Banner Carousel
                    _buildBannerCarousel(),

                    const SizedBox(height: 10),

                    _buildCarouselDots(),

                    const SizedBox(height: 20),

                    // 3. "All Services" Section Header
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _loc(en: 'All Services', hi: 'सभी सेवाएं (All Services)', mr: 'सर्व सेवा (All Services)'),
                            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1B5E20),
                              letterSpacing: -0.2,
                            ),
                          ),
                          TextButton(
                            onPressed: _showAllServicesSheet,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              _loc(en: 'See all', hi: 'सभी देखें', mr: 'सर्व पहा'),
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 4. Grid of the 4 canonical Transporter services
                    _buildServicesGrid(),

                    const SizedBox(height: 18),

                    // 5. Transporter context card (live /v1/transport/profile)
                    _buildTransporterContextCard(),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // 6. Custom Sculpted Bottom Navigation Bar
            _buildCustomBottomNavBar(),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // HEADER SECTION (same as the farmer home)
  // ==========================================
  Widget _buildHeaderSection() {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.farmerHeaderGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x261B5E20),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      'assets/images/app_logo_emblem.png',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.eco_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Agrovercity',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.1,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      GestureDetector(
                        onTap: () => showLiveDataPopup(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 0.9,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF00E676),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(0x9900E676),
                                      blurRadius: 4,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Live Data ⚡',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _showLanguageDialog,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.language, color: Colors.white, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            _currentLanguage.toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _navigateToUserProfile,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: UserAvatar(
                        user: _currentUser,
                        size: 44,
                        fallbackAsset: 'assets/images/farmer_avatar.png',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: _showNotificationsSheet,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.notifications_none_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        Positioned(
                          right: 1,
                          top: -1,
                          child: Container(
                            width: 15,
                            height: 15,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE53935),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 1.5),
                            ),
                            child: const Center(
                              child: Text(
                                '1',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),
              ProfileCompletionBadge(
                user: _currentUser,
                onUpdated: (updated) => setState(() => _currentUser = updated),
              ),

              const SizedBox(height: 14),

              // Search Bar (Pill with voice search icon)
              Container(
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A000000),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14.0),
                      child: Icon(
                        Icons.search_rounded,
                        color: Color(0xFF78909C),
                        size: 22,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          color: const Color(0xFF263238),
                        ),
                        decoration: InputDecoration(
                          hintText: _loc(
                            en: 'Search loads, trips, vehicles...',
                            hi: 'लोड, ट्रिप, वाहन खोजें...',
                            mr: 'लोड, ट्रिप, वाहन शोधा...',
                          ),
                          hintStyle: GoogleFonts.inter(
                            fontSize: 13,
                            color: const Color(0xFF90A4AE),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onSubmitted: (q) => _onSearchSubmit(q),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.mic_none_rounded,
                        color: AppColors.primaryGreen,
                        size: 20,
                      ),
                      tooltip: 'Voice Search',
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(_loc(
                              en: 'Listening... Speak in Hindi, Marathi, or English',
                              hi: 'सुन रहे हैं... हिंदी, मराठी या अंग्रेजी में बोलें',
                              mr: 'ऐकत आहे... मराठी, हिंदी किंवा इंग्रजीत बोला',
                            )),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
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

  // ==========================================
  // BANNER CAROUSEL (shared promo banners)
  // ==========================================
  Widget _buildBannerCarousel() {
    return SizedBox(
      height: 136,
      child: PageView(
        controller: _bannerController,
        onPageChanged: (index) {
          setState(() => _activeBannerIndex = index);
        },
        physics: const BouncingScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                'assets/images/banner_crop_advisory.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => _buildFallbackBanner1(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: _buildMandiBanner(),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackBanner1() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF4FC3F7), Color(0xFF0288D1)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _loc(
              en: 'Keep your fleet moving!',
              hi: 'अपनी फ़्लीट चलती रखें!',
              mr: 'तुमची फ्लीट चालू ठेवा!',
            ),
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _loc(
              en: 'Bid on loads heading your way',
              hi: 'अपने रास्ते आ रहे लोड पर बोली लगाएं',
              mr: 'तुमच्या वाटेवर येणाऱ्या लोडवर बोली टाका',
            ),
            style: GoogleFonts.inter(fontSize: 13, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildMandiBanner() {
    final first = _liveMandiList.isNotEmpty ? _liveMandiList[0] : null;
    final second = _liveMandiList.length > 1 ? _liveMandiList[1] : null;
    String rateLine;
    if (first != null) {
      String fmt(Map<String, dynamic> r) =>
          '${r['commodity'] ?? r['rawCommodity'] ?? ''}: ₹${r['modalPrice'] ?? r['modal'] ?? '—'}/qtl';
      rateLine = second != null ? '${fmt(first)}  •  ${fmt(second)}' : fmt(first);
    } else {
      rateLine = _loc(
        en: 'Live rates will appear here',
        hi: 'लाइव भाव यहां दिखेंगे',
        mr: 'थेट भाव येथे दिसतील',
      );
    }
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2E7D32), Color(0xFF1B5E20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    const Icon(Icons.trending_up, color: Colors.amber, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      _loc(en: 'APMC Live Mandi', hi: 'लाइव मंडी भाव', mr: 'थेट बाजार भाव'),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.amber,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  rateLine,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _loc(
                    en: 'Tap to view live mandi rates →',
                    hi: 'लाइव मंडी भाव देखें →',
                    mr: 'थेट बाजारभाव पहा →',
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.currency_rupee_rounded, color: Colors.amber, size: 48),
        ],
      ),
    );
  }

  Widget _buildCarouselDots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(2, (index) {
        final isActive = index == _activeBannerIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isActive ? 20 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive ? AppColors.primaryGreen : const Color(0xFFCFD8DC),
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }

  // ==========================================
  // "ALL SERVICES" GRID — the 4 canonical
  // Transporter surfaces (mainfeatures §3.3, docs/13 §4)
  // ==========================================
  Widget _buildServicesGrid() {
    Widget card({
      required IconData iconData,
      required Color iconColor,
      required Color bgColor,
      required String badgeText,
      required String titleEn,
      required String titleHi,
      required String titleMr,
      required VoidCallback onTap,
    }) =>
        Expanded(
          child: _buildServiceCard(
            iconData: iconData,
            iconColor: iconColor,
            bgColor: bgColor,
            badgeText: badgeText,
            titleEn: titleEn,
            titleHi: titleHi,
            titleMr: titleMr,
            onTap: onTap,
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        children: [
          Row(
            children: [
              card(
                iconData: Icons.speed_rounded,
                iconColor: _accent,
                bgColor: const Color(0xFFE1F5FE),
                badgeText: 'Cockpit',
                titleEn: 'Dashboard',
                titleHi: 'डैशबोर्ड',
                titleMr: 'डॅशबोर्ड',
                onTap: () => _openPage(TransporterDashboardPage(lang: _currentLanguage)),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.local_shipping_rounded,
                iconColor: const Color(0xFF01579B),
                bgColor: const Color(0xFFE1F5FE),
                badgeText: 'Fleet',
                titleEn: 'Vehicles\nand Drivers',
                titleHi: 'वाहन और\nड्राइवर',
                titleMr: 'वाहने व\nचालक',
                onTap: () => _openPage(TransporterVehiclesPage(lang: _currentLanguage)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              card(
                iconData: Icons.assignment_rounded,
                iconColor: const Color(0xFF0288D1),
                bgColor: const Color(0xFFE1F5FE),
                badgeText: 'Inbox',
                titleEn: 'Booking\nRequests',
                titleHi: 'बुकिंग\nअनुरोध',
                titleMr: 'बुकिंग\nविनंत्या',
                onTap: () => _openPage(TransporterBookingRequestsPage(lang: _currentLanguage)),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.people_alt_rounded,
                iconColor: const Color(0xFF0288D1),
                bgColor: const Color(0xFFE1F5FE),
                badgeText: 'Network',
                titleEn: 'My\nConnections',
                titleHi: 'मेरे\nकनेक्शन',
                titleMr: 'माझी\nकनेक्शन्स',
                onTap: () => _openPage(TransporterConnectionsPage(lang: _currentLanguage)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildServiceCard({
    required IconData iconData,
    required Color iconColor,
    required Color bgColor,
    String? badgeText,
    required String titleEn,
    required String titleHi,
    required String titleMr,
    required VoidCallback onTap,
  }) {
    final title = _loc(en: titleEn, hi: titleHi, mr: titleMr);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 136,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: iconColor.withValues(alpha: 0.15),
            width: 1.2,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Stack(
          children: [
            if (badgeText != null)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badgeText,
                    style: GoogleFonts.inter(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      color: iconColor,
                    ),
                  ),
                ),
              ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: iconColor.withValues(alpha: 0.18),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(iconData, size: 26, color: iconColor),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E293B),
                      height: 1.15,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TRANSPORTER CONTEXT CARD (live profile)
  // ==========================================
  Widget _buildTransporterContextCard() {
    final businessName = _profile['businessName']?.toString() ?? '';
    final vehicleType = _profile['vehicleType']?.toString() ?? '';
    final verified = _profileStats['verified'] == true;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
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
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F5FE),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.local_shipping_rounded, color: _accent, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _loc(
                    en: 'My Transporter Profile',
                    hi: 'मेरा ट्रांसपोर्टर प्रोफाइल',
                    mr: 'माझे ट्रांसपोर्टर प्रोफाइल',
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (businessName.isNotEmpty || vehicleType.isNotEmpty)
                GestureDetector(
                  onTap: _showProfileEditSheet,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      _loc(en: 'Edit', hi: 'संपादित', mr: 'सुधारा'),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _accent,
                      ),
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: verified ? const Color(0xFFE8F5E9) : const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: verified ? const Color(0xFFA5D6A7) : const Color(0xFFFFE082)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      verified ? Icons.verified_rounded : Icons.gpp_maybe_rounded,
                      color: verified ? const Color(0xFF2E7D32) : const Color(0xFFB45309),
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      verified
                          ? _loc(en: 'Verified', hi: 'सत्यापित', mr: 'सत्यापित')
                          : _loc(en: 'Unverified', hi: 'असत्यापित', mr: 'असत्यापित'),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: verified ? const Color(0xFF2E7D32) : const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (businessName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '$businessName${vehicleType.isNotEmpty ? ' · $vehicleType' : ''}',
              style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const Divider(height: 18, color: Color(0xFFF1F5F9)),
          Row(
            children: [
              _buildMetricItem(
                label: _loc(en: 'Vehicles', hi: 'वाहन', mr: 'वाहने'),
                value: '${_profileStats['totalVehicles'] ?? 0}',
                icon: Icons.local_shipping_outlined,
                color: _accent,
              ),
              _buildMetricItem(
                label: _loc(en: 'Trips', hi: 'ट्रिप', mr: 'ट्रिप'),
                value: '${_profileStats['totalTrips'] ?? 0}',
                icon: Icons.alt_route_rounded,
                color: const Color(0xFF1D4ED8),
              ),
              _buildMetricItem(
                label: _loc(en: 'Rating', hi: 'रेटिंग', mr: 'रेटिंग'),
                value: '${_profileStats['rating'] ?? '—'} ★',
                icon: Icons.star_outline_rounded,
                color: const Color(0xFFB45309),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricItem({
    required String label,
    required String value,
    required IconData icon,
    Color? color,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color ?? const Color(0xFF64748B)),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color ?? const Color(0xFF1E293B),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ==========================================
  // BOTTOM NAV (same as the farmer home):
  // Switch Persona · AI Bot · All Tools
  // ==========================================
  Widget _buildCustomBottomNavBar() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.navBarBackground,
        border: Border(
          top: BorderSide(color: AppColors.navBarBorder, width: 1.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 10,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    InkWell(
                      onTap: _showSwitchPersonaSheet,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.switch_account_outlined,
                              color: Color(0xFF556052),
                              size: 26,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _loc(en: 'Switch Persona', hi: 'प्रोफाइल बदलें', mr: 'प्रोफाइल बदला'),
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF374151),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 80),
                    InkWell(
                      onTap: _showCommonUtilitiesSheet,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.apps_rounded,
                              color: Color(0xFF2E7D32),
                              size: 26,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _loc(en: 'All Tools', hi: 'सभी टूल्स', mr: 'सर्व टूल्स'),
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF2E7D32),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -18,
                child: GestureDetector(
                  onTap: _openAiBotChat,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primaryGreen.withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/images/ai_bot_round.png',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) => Container(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.emeraldButtonGradient,
                            ),
                            child: const Icon(Icons.smart_toy_rounded,
                                color: Colors.white, size: 30),
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'AI Bot',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF2E7D32),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // INTERACTIVE SHEETS & DIALOGS
  // ==========================================

  void _openPage(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page))
        .then((_) => _loadProfile());
  }

  void _onSearchSubmit(String query) {
    if (query.trim().isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          _loc(en: 'Search', hi: 'खोजें', mr: 'शोधा'),
          style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: Text(
          _loc(
            en: 'Search results for "$query" — use All Services above to open a feature.',
            hi: '"$query" के परिणाम — किसी सुविधा को खोलने के लिए ऊपर All Services का उपयोग करें।',
            mr: '"$query" चे निकाल — वैशिष्ट्य उघडण्यासाठी वरील All Services वापरा.',
          ),
          style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_loc(en: 'OK', hi: 'ठीक है', mr: 'ठीक आहे')),
          ),
        ],
      ),
    );
  }

  // Switch Persona (same sheet as the farmer home)
  void _showSwitchPersonaSheet() {
    showProfileSwitcherSheet(
      context,
      currentUser: _currentUser,
      onProfileSwitched: (newUser) {
        final persona = PersonaOption.findByKey(newUser.activeProfile);
        if (persona.key == 'farmer') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => FarmerLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'womenShg') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => WomanHubLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'agriMarketSeller') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => AmsLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'landlord') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => LandlordLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'seller') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => VyapariLandingScreen(user: newUser)),
          );
                } else if (persona.key == 'equipmentOwner') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => EquipmentOwnerLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'milkVendor') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => MilkVendorLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'instructor') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => InstructorLandingScreen(user: newUser)),
          );
} else if (persona.key != 'transporter') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => PersonaLandingScreen(user: newUser)),
          );
        } else {
          setState(() => _currentUser = newUser);
          _loadProfile();
        }
      },
    );
  }

  // All Tools / ecosystem menu (same sheet as the farmer home)
  void _showCommonUtilitiesSheet() {
    showAgrovercityMenuSheet(context, lang: _currentLanguage, persona: 'transporter');
  }

  void _navigateToUserProfile() async {
    final updated = await Navigator.push<UserModel>(
      context,
      MaterialPageRoute(
        builder: (ctx) => UserProfileScreen(user: _currentUser),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _currentUser = updated);
    }
  }

  void _showNotificationsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSheetContainer(
        title: _loc(
          en: 'Transporter Alerts & Notifications',
          hi: 'ट्रांसपोर्टर सूचनाएं व अलर्ट',
          mr: 'ट्रांसपोर्टर सूचना व अलर्ट',
        ),
        icon: Icons.notifications_active_rounded,
        iconColor: _accent,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                _loc(
                  en: 'No new notifications',
                  hi: 'कोई नई सूचना नहीं',
                  mr: 'नवीन सूचना नाही',
                ),
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          _loc(en: 'Select Language', hi: 'भाषा चुनें', mr: 'भाषा निवडा'),
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLanguageOption('en', 'English'),
            _buildLanguageOption('hi', 'हिंदी (Hindi)'),
            _buildLanguageOption('mr', 'मराठी (Marathi)'),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption(String code, String label) {
    final isSelected = _currentLanguage == code;
    return ListTile(
      title: Text(label,
          style: GoogleFonts.inter(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
      trailing: isSelected
          ? const Icon(Icons.check, color: AppColors.primaryGreen)
          : null,
      onTap: () {
        _onLanguageToggle(code);
        Navigator.pop(context);
      },
    );
  }

  // Transporter profile edit (PUT /v1/transport/profile) — the web
  // "Profile" deep-link surface, kept on the context card per the
  // module exception (not a menu tile).
  void _showProfileEditSheet() {
    final businessCtrl = TextEditingController(text: _profile['businessName']?.toString() ?? '');
    final vehicleCtrl = TextEditingController(text: _profile['vehicleType']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: _profile['contactPhone']?.toString() ?? '');
    final routesCtrl = TextEditingController(
        text: _profile['operatingRoutes'] is List ? (_profile['operatingRoutes'] as List).join(', ') : '');
    final specCtrl = TextEditingController(
        text: _profile['specializations'] is List ? (_profile['specializations'] as List).join(', ') : '');
    var busy = false;
    String? error;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE1F5FE),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.local_shipping_rounded, color: _accent, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _loc(
                            en: 'Edit Transporter Profile',
                            hi: 'ट्रांसपोर्टर प्रोफाइल संपादित करें',
                            mr: 'ट्रांसपोर्टर प्रोफाइल सुधारा',
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  TextField(
                    controller: businessCtrl,
                    decoration: InputDecoration(
                      labelText: _loc(en: 'Business name', hi: 'व्यवसाय का नाम', mr: 'व्यवसायाचे नाव'),
                      labelStyle: GoogleFonts.inter(fontSize: 12.5),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: vehicleCtrl,
                    decoration: InputDecoration(
                      labelText: _loc(en: 'Primary vehicle type', hi: 'मुख्य वाहन प्रकार', mr: 'मुख्य वाहन प्रकार'),
                      labelStyle: GoogleFonts.inter(fontSize: 12.5),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: _loc(en: 'Contact phone', hi: 'संपर्क फ़ोन', mr: 'संपर्क फोन'),
                      labelStyle: GoogleFonts.inter(fontSize: 12.5),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: routesCtrl,
                    decoration: InputDecoration(
                      labelText: _loc(
                          en: 'Operating routes (comma separated)',
                          hi: 'संचालन मार्ग (अल्पविराम से अलग)',
                          mr: 'चालन मार्ग (स्वल्पविरामाने वेगळे)'),
                      hintText: _loc(en: 'Pimpalgaon → Nashik APMC', hi: 'पिंपलगांव → नासिक APMC', mr: 'पिंपलगाव → नाशिक APMC'),
                      labelStyle: GoogleFonts.inter(fontSize: 12.5),
                      hintStyle: GoogleFonts.inter(fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: specCtrl,
                    decoration: InputDecoration(
                      labelText: _loc(
                          en: 'Specializations (comma separated)',
                          hi: 'विशेषज्ञता (अल्पविराम से अलग)',
                          mr: 'विशेषता (स्वल्पविरामाने वेगळ्या)'),
                      hintText: _loc(en: 'Perishables, Grains, Fruits & Onion', hi: 'पेरिशेबल, अनाज, फल व प्याज', mr: 'पेरिशेबल, धान्य, फळे व कांदा'),
                      labelStyle: GoogleFonts.inter(fontSize: 12.5),
                      hintStyle: GoogleFonts.inter(fontSize: 11.5),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: busy
                        ? null
                        : () async {
                            setDlg(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              await ApiService.saveTransporterProfile({
                                'businessName': businessCtrl.text.trim(),
                                'vehicleType': vehicleCtrl.text.trim(),
                                'contactPhone': phoneCtrl.text.trim(),
                                'operatingRoutes': routesCtrl.text
                                    .split(',')
                                    .map((e) => e.trim())
                                    .where((e) => e.isNotEmpty)
                                    .toList(),
                                'specializations': specCtrl.text
                                    .split(',')
                                    .map((e) => e.trim())
                                    .where((e) => e.isNotEmpty)
                                    .toList(),
                              });
                              if (ctx.mounted) Navigator.pop(ctx);
                              await _loadProfile();
                            } on ApiException catch (e) {
                              setDlg(() {
                                busy = false;
                                error = e.message;
                              });
                            }
                          },
                    child: Text(
                      _loc(en: 'Save profile', hi: 'प्रोफाइल सहेजें', mr: 'प्रोफाइल जतन करा'),
                      style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // See all → the 4 Transporter services (farmer all-services sheet pattern)
  void _showAllServicesSheet() {
    final services = <(IconData, Color, String, String, void Function())>[
      (
        Icons.speed_rounded,
        _accent,
        _loc(en: 'Dashboard', hi: 'डैशबोर्ड', mr: 'डॅशबोर्ड'),
        _loc(
          en: 'Load Board · Live Trips · Bilty · Trip P&L',
          hi: 'लोड बोर्ड · लाइव ट्रिप्स · बिल्टी · ट्रिप P&L',
          mr: 'लोड बोर्ड · लाइव ट्रिप्स · बिल्टी · ट्रिप P&L',
        ),
        () => _openPage(TransporterDashboardPage(lang: _currentLanguage)),
      ),
      (
        Icons.local_shipping_rounded,
        const Color(0xFF01579B),
        _loc(en: 'Vehicles and Drivers', hi: 'वाहन और ड्राइवर', mr: 'वाहने व चालक'),
        _loc(
          en: 'Fleet management — trucks, availability & crew',
          hi: 'फ़्लीट प्रबंधन — ट्रक, उपलब्धता व क्रू',
          mr: 'फ्लीट व्यवस्थापन — ट्रक, उपलब्धता व क्रू',
        ),
        () => _openPage(TransporterVehiclesPage(lang: _currentLanguage)),
      ),
      (
        Icons.assignment_rounded,
        _accent,
        _loc(en: 'Booking Requests', hi: 'बुकिंग अनुरोध', mr: 'बुकिंग विनंत्या'),
        _loc(
          en: 'Job inbox — accept, assign driver & confirm POD',
          hi: 'जॉब इनबॉक्स — स्वीकारें, ड्राइवर नियुक्त करें व POD पक्का करें',
          mr: 'जॉब इनबॉक्स — स्वीकारा, चालक नेमून द्या व POD निश्चित करा',
        ),
        () => _openPage(TransporterBookingRequestsPage(lang: _currentLanguage)),
      ),
      (
        Icons.people_alt_rounded,
        _accent,
        _loc(en: 'My Connections', hi: 'मेरे कनेक्शन', mr: 'माझी कनेक्शन्स'),
        _loc(
          en: 'Farmers & shippers you work with — chat in one tap',
          hi: 'आपके किसान व शिपर — एक टैप में चैट',
          mr: 'तुमचे शेतकरी व शिपर — एका टॅपमध्ये चॅट',
        ),
        () => _openPage(TransporterConnectionsPage(lang: _currentLanguage)),
      ),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSheetContainer(
        title: _loc(en: 'All Services', hi: 'सभी सेवाएं', mr: 'सर्व सेवा'),
        icon: Icons.grid_view_rounded,
        iconColor: _accent,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (final (icon, color, title, subtitle, open) in services)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  title: Text(title,
                      style: GoogleFonts.inter(
                          fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
                  subtitle: Text(subtitle,
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                  onTap: () {
                    Navigator.pop(ctx);
                    open();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // AI Bot Interactive Dialog / Sheet (same assistant as the farmer home)
  void _openAiBotChat() {
    final chatInputController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setChatState) => Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            top: 16,
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(shape: BoxShape.circle),
                    child: Image.asset(
                      'assets/images/ai_bot_round.png',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                          Icons.smart_toy_rounded,
                          color: AppColors.primaryGreen),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _loc(
                          en: 'Agrovercity AI Companion',
                          hi: 'एग्रोवर्सिटी एआई सहायक',
                          mr: 'ॲग्रोव्हर्सिटी AI सहाय्यक',
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1B5E20),
                        ),
                      ),
                      Text(
                        _loc(
                          en: 'Online • Ask in Hindi, Marathi, or English',
                          hi: 'ऑनलाइन • हिंदी, मराठी या अंग्रेजी में पूछें',
                          mr: 'ऑनलाइन • मराठी, हिंदी किंवा इंग्रजीत विचारा',
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Divider(height: 20),
              Expanded(
                child: ListView(
                  children: [
                    _buildAiBubble(
                      _loc(
                        en: 'Namaste! I am your Agrovercity AI Companion. How can I help with loads, trips, your fleet, or bilty today?',
                        hi: 'नमस्ते! मैं आपकी एग्रोवर्सिटी एआई सहायक हूँ। आज लोड, ट्रिप, आपके वाहन या बिल्टी में क्या सहायता करूँ?',
                        mr: 'नमस्कार! मी आपला ॲग्रोव्हर्सिटी AI सहाय्यक आहे. आज लोड, ट्रिप, तुमची वाहने किंवा बिल्टीमध्ये काय मदत करू?',
                      ),
                      isAi: true,
                    ),
                    _buildAiBubble(
                      _loc(
                        en: 'What happens after I accept a booking request?',
                        hi: 'बुकिंग अनुरोध स्वीकारने के बाद क्या होता है?',
                        mr: 'बुकिंग विनंती स्वीकारल्यावर काय होते?',
                      ),
                      isAi: false,
                    ),
                    _buildAiBubble(
                      _loc(
                        en: 'The booking moves to Live Trips. Assign a driver, share the POD OTP with the receiver at drop, and confirm delivery — the Trip P&L tab then shows your fare minus diesel, toll and loading expenses.',
                        hi: 'बुकिंग लाइव ट्रिप्स में चली जाती है। ड्राइवर नियुक्त करें, ड्रॉप पर POD OTP ग्राहक को दें और डिलीवरी पक्की करें — ट्रिप P&L टैब फिर आपका किराया माइनस डीजल, टोल व लोडिंग खर्च दिखाता है।',
                        mr: 'बुकिंग लाइव ट्रिप्समध्ये जाते. चालक नेमून द्या, ड्रॉपवर POD OTP ग्राहकाला द्या आणि डिलिव्हरी निश्चित करा — ट्रिप P&L टॅब नंतर तुमचे भाडे वजा डिझेल, टोल व लोडिंग खर्च दाखवतो.',
                      ),
                      isAi: true,
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: chatInputController,
                        decoration: InputDecoration(
                          hintText: _loc(
                            en: 'Ask about loads, trips, fleet...',
                            hi: 'लोड, ट्रिप, वाहन के बारे में पूछें...',
                            mr: 'लोड, ट्रिप, वाहनबद्दल विचारा...',
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: AppColors.primaryGreen,
                    radius: 20,
                    child: IconButton(
                      icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                      onPressed: () {
                        if (chatInputController.text.trim().isNotEmpty) {
                          chatInputController.clear();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('AI Companion is analyzing your request...'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAiBubble(String message, {required bool isAi}) {
    return Align(
      alignment: isAi ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 290),
        decoration: BoxDecoration(
          color: isAi ? const Color(0xFFE8F5E9) : const Color(0xFF1E7B44),
          borderRadius: BorderRadius.circular(16).copyWith(
            bottomLeft: isAi ? Radius.zero : const Radius.circular(16),
            bottomRight: !isAi ? Radius.zero : const Radius.circular(16),
          ),
        ),
        child: Text(
          message,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            color: isAi ? const Color(0xFF1B5E20) : Colors.white,
            height: 1.35,
          ),
        ),
      ),
    );
  }

  Widget _buildSheetContainer({
    required String title,
    required IconData icon,
    required Color iconColor,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(icon, color: iconColor, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          child,
        ],
      ),
    );
  }
}
