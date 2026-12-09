// ==========================================================================
// AGRI MARKET SELLER LANDING (docs/04) — the persona home. Uses the Farmer
// persona home page layout end-to-end (farmer_landing_screen.dart) as-is —
// emerald brand header, banner carousel, "All Services" grid, context card,
// and the sculpted bottom nav (Switch Persona · AI Bot · All Tools) —
// populated with the 12 canonical AMS surfaces (mainfeatures.md §3.8,
// docs/13 §9) and live /v1/agri-market-seller/dashboard context. Amber
// #F57C00 accents per docs/04 theme.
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
import '../farmer_landing_screen.dart';
import '../persona_landing_screen.dart';
import '../user_profile_screen.dart';
import '../woman_hub/woman_hub_landing_screen.dart';
import '../landlord/landlord_landing_screen.dart';
import '../transporter/transporter_landing_screen.dart';
import '../vyapari/vyapari_landing_screen.dart';
import '../equipment/equipment_owner_landing_screen.dart';
import '../milk_vendor/milk_vendor_landing_screen.dart';
import '../instructor/instructor_landing_screen.dart';
import 'ams_coupons_page.dart';
import 'ams_dashboard_page.dart';
import 'ams_earnings_page.dart';
import 'ams_enquiries_page.dart';
import 'ams_insights_page.dart';
import 'ams_orders_page.dart';
import 'ams_products_page.dart';
import 'ams_quotations_page.dart';
import 'ams_reports_page.dart';
import 'ams_reviews_page.dart';
import 'ams_shop_profile_page.dart';
import 'ams_stock_page.dart';

class AmsLandingScreen extends StatefulWidget {
  final UserModel user;

  const AmsLandingScreen({super.key, required this.user});

  @override
  State<AmsLandingScreen> createState() => _AmsLandingScreenState();
}

class _AmsLandingScreenState extends State<AmsLandingScreen> {
  static const Color _accent = Color(0xFFF57C00);

  late UserModel _currentUser;
  String _currentLanguage = 'en';
  final TextEditingController _searchController = TextEditingController();
  final PageController _bannerController = PageController();
  int _activeBannerIndex = 0;
  Timer? _bannerTimer;

  /// Live context for the profile card — GET /v1/agri-market-seller/dashboard
  /// (role-gated; uses the dedicated ensureAmsAuth session).
  Map<String, dynamic> _dashboard = {};

  /// Real APMC rates for the banner (empty until loaded — no static data).
  List<Map<String, dynamic>> _liveMandiList = [];

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadSavedLanguage();
    _loadLiveMandi();
    _loadDashboard();
    _startBannerAutoScroll();
  }

  Future<void> _loadDashboard() async {
    final d = await ApiService.getAmsDashboard();
    if (mounted && d.isNotEmpty) setState(() => _dashboard = d);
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

  String _rupees(dynamic paisa) => '₹${((paisa is num ? paisa : 0) / 100).round()}';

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
                    //    header stays unchanged — docs/04 theme)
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

                    // 4. Grid of the 12 canonical AMS feature cards
                    _buildServicesGrid(),

                    const SizedBox(height: 18),

                    // 5. Seller context card (live /v1/agri-market-seller/dashboard)
                    _buildSellerContextCard(),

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
                            en: 'Search products, orders, offers...',
                            hi: 'प्रोडक्ट, ऑर्डर, ऑफ़र खोजें...',
                            mr: 'प्रोडक्ट, ऑर्डर, ऑफर शोधा...',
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
          colors: [Color(0xFFFFA726), Color(0xFF8BC34A)],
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
            'GET Personalized Crop Advisory!',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Up to 50% Off on Seeds',
            style: GoogleFonts.inter(fontSize: 13, color: Colors.black87),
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
  // "ALL SERVICES" GRID — the 12 canonical
  // AMS surfaces (mainfeatures §3.8, docs/13 §9)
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
      required Widget page,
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
            onTap: () => _openAmsPage(page),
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
                iconColor: const Color(0xFF1E7B44),
                bgColor: AppColors.cardCropHealth,
                badgeText: 'Live Hub',
                titleEn: 'Dashboard',
                titleHi: 'डैशबोर्ड',
                titleMr: 'डॅशबोर्ड',
                page: AmsDashboardPage(lang: _currentLanguage),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.storefront_rounded,
                iconColor: _accent,
                bgColor: AppColors.cardMarketPrices,
                badgeText: 'KYC',
                titleEn: 'Shop\nProfile',
                titleHi: 'दुकान\nप्रोफ़ाइल',
                titleMr: 'दुकान\nप्रोफाइल',
                page: AmsShopProfilePage(lang: _currentLanguage),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.inventory_2_rounded,
                iconColor: const Color(0xFF1D4ED8),
                bgColor: AppColors.cardWeatherAdvisory,
                badgeText: 'Catalog',
                titleEn: 'My\nProducts',
                titleHi: 'मेरे\nप्रोडक्ट',
                titleMr: 'माझी\nप्रोडक्ट',
                page: AmsProductsPage(lang: _currentLanguage),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              card(
                iconData: Icons.warehouse_rounded,
                iconColor: const Color(0xFF0F766E),
                bgColor: AppColors.cardWeatherAdvisory,
                badgeText: 'Inventory',
                titleEn: 'Stock\nManagement',
                titleHi: 'स्टॉक\nप्रबंधन',
                titleMr: 'स्टॉक\nव्यवस्थापन',
                page: AmsStockPage(lang: _currentLanguage),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.receipt_long_rounded,
                iconColor: const Color(0xFFBE123C),
                bgColor: AppColors.cardGovtSchemes,
                badgeText: 'Dispatch',
                titleEn: 'Orders\nReceived',
                titleHi: 'प्राप्त\nऑर्डर',
                titleMr: 'प्राप्त\nऑर्डर',
                page: AmsOrdersPage(lang: _currentLanguage),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.mail_outline_rounded,
                iconColor: const Color(0xFF6D28D9),
                bgColor: AppColors.cardCropHealth,
                badgeText: 'Inbox',
                titleEn: 'Enquiry\nManagement',
                titleHi: 'पूछताछ\nप्रबंधन',
                titleMr: 'चौकशी\nव्यवस्थापन',
                page: AmsEnquiriesPage(lang: _currentLanguage),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              card(
                iconData: Icons.request_quote_rounded,
                iconColor: const Color(0xFF0F766E),
                bgColor: AppColors.cardMarketPrices,
                badgeText: 'Quotes',
                titleEn: 'Quotation\nManagement',
                titleHi: 'कोटेशन\nप्रबंधन',
                titleMr: 'कोटेशन\nव्यवस्थापन',
                page: AmsQuotationsPage(lang: _currentLanguage),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.local_offer_rounded,
                iconColor: const Color(0xFFA16207),
                bgColor: AppColors.cardAgriLoans,
                badgeText: 'Coupons',
                titleEn: 'Offers &\nDiscounts',
                titleHi: 'ऑफ़र और\nछूट',
                titleMr: 'ऑफर व\nसूट',
                page: AmsCouponsPage(lang: _currentLanguage),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.payments_rounded,
                iconColor: const Color(0xFF047857),
                bgColor: AppColors.cardCropHealth,
                badgeText: 'Payout',
                titleEn: 'Earnings',
                titleHi: 'कमाई',
                titleMr: 'कमाई',
                page: AmsEarningsPage(lang: _currentLanguage),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              card(
                iconData: Icons.star_outline_rounded,
                iconColor: const Color(0xFFB45309),
                bgColor: AppColors.cardGovtSchemes,
                badgeText: 'Ratings',
                titleEn: 'Reviews',
                titleHi: 'समीक्षाएं',
                titleMr: 'आढावे',
                page: AmsReviewsPage(lang: _currentLanguage),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.bar_chart_rounded,
                iconColor: const Color(0xFF4338CA),
                bgColor: AppColors.cardWeatherAdvisory,
                badgeText: 'Sales',
                titleEn: 'Reports',
                titleHi: 'रिपोर्ट',
                titleMr: 'अहवाल',
                page: AmsReportsPage(lang: _currentLanguage),
              ),
              const SizedBox(width: 10),
              card(
                iconData: Icons.tips_and_updates_outlined,
                iconColor: const Color(0xFFBE123C),
                bgColor: AppColors.cardSoilTesting,
                badgeText: 'AI',
                titleEn: 'Insights',
                titleHi: 'इनसाइट्स',
                titleMr: 'इनसाइट्स',
                page: AmsInsightsPage(lang: _currentLanguage),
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
  // SELLER CONTEXT CARD (live dashboard)
  // ==========================================
  Widget _buildSellerContextCard() {
    final productStats = _dashboard['productStats'] is Map
        ? Map<String, dynamic>.from(_dashboard['productStats'] as Map)
        : <String, dynamic>{};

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
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.storefront_rounded, color: _accent, size: 18),
              ),
              const SizedBox(width: 8),
              Text(
                _loc(
                  en: 'My Seller Profile',
                  hi: 'मेरा विक्रेता प्रोफाइल',
                  mr: 'माझी विक्रेता प्रोफाइल',
                ),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E293B),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFFE082)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.stars_rounded, color: Colors.amber, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      '${_currentUser.agriCoins} Coins',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF8D6E63),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 18, color: Color(0xFFF1F5F9)),
          Row(
            children: [
              _buildMetricItem(
                label: _loc(en: 'Revenue', hi: 'आय', mr: 'महसूल'),
                value: _rupees(_dashboard['revenuePaisa']),
                icon: Icons.currency_rupee_rounded,
                color: const Color(0xFF047857),
              ),
              _buildMetricItem(
                label: _loc(en: 'Orders', hi: 'ऑर्डर', mr: 'ऑर्डर'),
                value: '${_dashboard['ordersReceived'] ?? 0}',
                icon: Icons.receipt_long_outlined,
                color: _accent,
              ),
              _buildMetricItem(
                label: _loc(en: 'Products', hi: 'प्रोडक्ट', mr: 'प्रोडक्ट'),
                value: '${productStats['count'] ?? 0}',
                icon: Icons.inventory_2_outlined,
                color: const Color(0xFF1D4ED8),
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
              Text(
                label,
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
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

  void _openAmsPage(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page))
        .then((_) => _loadDashboard());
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
        } else if (persona.key == 'landlord') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => LandlordLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'transporter') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => TransporterLandingScreen(user: newUser)),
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
} else if (persona.key != 'agriMarketSeller') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => PersonaLandingScreen(user: newUser)),
          );
        } else {
          setState(() => _currentUser = newUser);
          _loadDashboard();
        }
      },
    );
  }

  // All Tools / ecosystem menu (same sheet as the farmer home)
  void _showCommonUtilitiesSheet() {
    showAgrovercityMenuSheet(context, lang: _currentLanguage);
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
          en: 'Seller Alerts & Notifications',
          hi: 'विक्रेता सूचनाएं व अलर्ट',
          mr: 'विक्रेता सूचना व अलर्ट',
        ),
        icon: Icons.notifications_active_rounded,
        iconColor: Colors.orange,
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

  // See all → the 12 AMS services (farmer all-services sheet pattern)
  void _showAllServicesSheet() {
    final services = <(IconData, Color, String, String, Widget)>[
      (Icons.speed_rounded, const Color(0xFF1E7B44), _loc(en: 'Dashboard', hi: 'डैशबोर्ड', mr: 'डॅशबोर्ड'),
          _loc(en: 'Revenue, orders, alerts & ad performance', hi: 'आय, ऑर्डर, अलर्ट व विज्ञापन', mr: 'महसूल, ऑर्डर, अलर्ट व जाहिरात'),
          AmsDashboardPage(lang: _currentLanguage)),
      (Icons.storefront_rounded, _accent, _loc(en: 'Shop Profile', hi: 'दुकान प्रोफ़ाइल', mr: 'दुकान प्रोफाइल'),
          _loc(en: 'Seller & shop KYC with bank details', hi: 'बैंक विवरण सह विक्रेता व दुकान KYC', mr: 'बँक तपशीलांसह विक्रेता व दुकान KYC'),
          AmsShopProfilePage(lang: _currentLanguage)),
      (Icons.inventory_2_rounded, const Color(0xFF1D4ED8), _loc(en: 'My Products', hi: 'मेरे प्रोडक्ट', mr: 'माझी प्रोडक्ट'),
          _loc(en: 'Catalog with MRP / selling price & stock', hi: 'MRP / विक्री मूल्य व स्टॉक के साथ कैटलॉग', mr: 'MRP / विक्री किंमत व स्टॉकसह कॅटलॉग'),
          AmsProductsPage(lang: _currentLanguage)),
      (Icons.warehouse_rounded, const Color(0xFF0F766E), _loc(en: 'Stock Management', hi: 'स्टॉक प्रबंधन', mr: 'स्टॉक व्यवस्थापन'),
          _loc(en: 'Stock in / out entries & movements', hi: 'स्टॉक इन / आउट एंट्री व मूवमेंट', mr: 'स्टॉक इन / आउट नोंदी व मूव्हमेंट'),
          AmsStockPage(lang: _currentLanguage)),
      (Icons.receipt_long_rounded, const Color(0xFFBE123C), _loc(en: 'Orders Received', hi: 'प्राप्त ऑर्डर', mr: 'प्राप्त ऑर्डर'),
          _loc(en: 'Accept, pack, ship & dispatch orders', hi: 'ऑर्डर स्वीकारें, पैक करें, भेजें व डिस्पैच', mr: 'ऑर्डर स्वीकारा, पॅक करा, पाठवा व डिस्पॅच'),
          AmsOrdersPage(lang: _currentLanguage)),
      (Icons.mail_outline_rounded, const Color(0xFF6D28D9), _loc(en: 'Enquiry Management', hi: 'पूछताछ प्रबंधन', mr: 'चौकशी व्यवस्थापन'),
          _loc(en: 'Respond to farmers & convert to orders', hi: 'किसानों को जवाब दें व ऑर्डर बनाएं', mr: 'शेतकऱ्यांना उत्तर द्या व ऑर्डर बनवा'),
          AmsEnquiriesPage(lang: _currentLanguage)),
      (Icons.request_quote_rounded, const Color(0xFF0F766E), _loc(en: 'Quotation Management', hi: 'कोटेशन प्रबंधन', mr: 'कोटेशन व्यवस्थापन'),
          _loc(en: 'Quotes with discount & tax math', hi: 'छूट व कर गणना के साथ कोटेशन', mr: 'सूट व कर गणनेसह कोटेशन'),
          AmsQuotationsPage(lang: _currentLanguage)),
      (Icons.local_offer_rounded, const Color(0xFFA16207), _loc(en: 'Offers & Discounts', hi: 'ऑफ़र और छूट', mr: 'ऑफर व सूट'),
          _loc(en: 'Coupons & per-product offers', hi: 'कूपन व प्रति-प्रोडक्ट ऑफ़र', mr: 'कूपन व प्रति-प्रोडक्ट ऑफर'),
          AmsCouponsPage(lang: _currentLanguage)),
      (Icons.payments_rounded, const Color(0xFF047857), _loc(en: 'Earnings', hi: 'कमाई', mr: 'कमाई'),
          _loc(en: 'Commission & payout history', hi: 'कमीशन व पेआउट इतिहास', mr: 'कमिशन व पेआउट इतिहास'),
          AmsEarningsPage(lang: _currentLanguage)),
      (Icons.star_outline_rounded, const Color(0xFFB45309), _loc(en: 'Reviews', hi: 'समीक्षाएं', mr: 'आढावे'),
          _loc(en: 'Verified-purchase reviews & responses', hi: 'सत्यापित-खरीद समीक्षा व जवाब', mr: 'सत्यापित-खरेदी आढावे व उत्तरे'),
          AmsReviewsPage(lang: _currentLanguage)),
      (Icons.bar_chart_rounded, const Color(0xFF4338CA), _loc(en: 'Reports', hi: 'रिपोर्ट', mr: 'अहवाल'),
          _loc(en: 'Sales report & order breakdown', hi: 'बिक्री रिपोर्ट व ऑर्डर विश्लेषण', mr: 'विक्री अहवाल व ऑर्डर विश्लेषण'),
          AmsReportsPage(lang: _currentLanguage)),
      (Icons.tips_and_updates_outlined, const Color(0xFFBE123C), _loc(en: 'Insights', hi: 'इनसाइट्स', mr: 'इनसाइट्स'),
          _loc(en: 'Demand forecast & pricing suggestions', hi: 'डिमांड पूर्वानुमान व प्राइसिंग सुझाव', mr: 'डिमांड अंदाज व प्राइसिंग सूचना'),
          AmsInsightsPage(lang: _currentLanguage)),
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
              for (final (icon, color, title, subtitle, page) in services)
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
                    _openAmsPage(page);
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
                        en: 'Namaste! I am your Agrovercity AI Companion. How can I help with your shop, products, orders, or offers today?',
                        hi: 'नमस्ते! मैं आपकी एग्रोवर्सिटी एआई सहायक हूँ। आज आपके दुकान, प्रोडक्ट, ऑर्डर या ऑफ़र में क्या सहायता करूँ?',
                        mr: 'नमस्कार! मी आपला ॲग्रोव्हर्सिटी AI सहाय्यक आहे. आज तुमच्या दुकान, प्रोडक्ट, ऑर्डर किंवा ऑफरमध्ये काय मदत करू?',
                      ),
                      isAi: true,
                    ),
                    _buildAiBubble(
                      _loc(
                        en: 'What commission does the marketplace charge on my sales?',
                        hi: 'मेरी बिक्री पर मार्केटप्लेस कितना कमीशन लेता है?',
                        mr: 'माझ्या विक्रीवर मार्केटप्लेस किती कमिशन घेते?',
                      ),
                      isAi: false,
                    ),
                    _buildAiBubble(
                      _loc(
                        en: 'Agrovercity charges a flat 2% commission on delivered orders. Your Earnings page shows the exact net payout with the full payout history.',
                        hi: 'एग्रोवर्सिटी डिलीवर्ड ऑर्डर पर सिर्फ 2% कमीशन लेता है। आपका कमाई पेज पूरी पेआउट हिस्ट्री के साथ सटीक नेट पेआउट दिखाता है।',
                        mr: 'ॲग्रोव्हर्सिटी डिलिव्हर झालेल्या ऑर्डरवर फक्त २% कमिशन घेते. तुमचा कमाई पेज संपूर्ण पेआउट इतिहासासह अचूक नेट पेआउट दाखवतो.',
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
                            en: 'Ask about products, orders, pricing...',
                            hi: 'प्रोडक्ट, ऑर्डर, प्राइसिंग के बारे में पूछें...',
                            mr: 'प्रोडक्ट, ऑर्डर, प्राइसिंगबद्दल विचारा...',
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
