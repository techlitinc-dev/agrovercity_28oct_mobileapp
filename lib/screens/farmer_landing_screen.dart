import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/user_model.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../widgets/agrovercity_menu_sheet.dart';
import '../widgets/profile_switcher_sheet.dart';
import '../widgets/live_data_popup.dart';
import '../widgets/farmer_all_services_modals.dart';
import 'user_profile_screen.dart';

/// High-Fidelity Farmer Persona Landing Page for Agrovercity.
/// Faithfully replicates:
/// - `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png`
/// - `images_reference/logo_theme/app_themeimg.jpg`
/// - `images_reference/logo_theme/logo_cropped.png`
class FarmerLandingScreen extends StatefulWidget {
  final UserModel? user;

  const FarmerLandingScreen({super.key, this.user});

  @override
  State<FarmerLandingScreen> createState() => _FarmerLandingScreenState();
}

class _FarmerLandingScreenState extends State<FarmerLandingScreen> {
  late UserModel _currentUser;
  String _currentLanguage = 'en'; // Default matches reference 'en', toggleable to 'hi'/'mr'
  final TextEditingController _searchController = TextEditingController();
  final PageController _bannerController = PageController();
  int _activeBannerIndex = 0;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user ??
        UserModel(
          id: 'farmer_default_01',
          name: 'रमेश पाटील (Ramesh Patil)',
          phone: '9876543210',
          state: 'Maharashtra',
          district: 'Nashik',
          village: 'Dindori',
          landAreaAcres: 4.5,
          agriCoins: 150,
          activeProfile: 'FARMER',
          linkedProfiles: ['FARMER', 'TRADER'],
        );

    _loadSavedLanguage();
    _startBannerAutoScroll();
  }

  Future<void> _loadSavedLanguage() async {
    final lang = await StorageService.getLanguage();
    if (mounted && (lang == 'hi' || lang == 'mr' || lang == 'en')) {
      setState(() => _currentLanguage = lang);
    }
  }

  void _startBannerAutoScroll() {
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final nextIndex = (_activeBannerIndex + 1) % 3;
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

  // Localized string helper
  String _loc({required String en, required String hi, required String mr}) {
    switch (_currentLanguage) {
      case 'hi':
        return hi;
      case 'mr':
        return mr;
      case 'en':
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
            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Lush Green Top Header Section
                    _buildHeaderSection(),

                    const SizedBox(height: 16),

                    // 2. Promotional Banner Carousel
                    _buildBannerCarousel(),

                    const SizedBox(height: 10),

                    // Carousel Dot Indicators
                    _buildCarouselDots(),

                    const SizedBox(height: 20),

                    // 3. "All Services" Section Header
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _loc(
                              en: 'All Services',
                              hi: 'सभी सेवाएं (All Services)',
                              mr: 'सर्व सेवा (All Services)',
                            ),
                            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1B5E20),
                              letterSpacing: -0.2,
                            ),
                          ),
                          TextButton(
                            onPressed: () => _showAllServicesSheet(),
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

                    // 4. 3x2 Grid of 6 Distinct Service Cards
                    _buildServicesGrid(),

                    const SizedBox(height: 18),

                    // 5. Farmer Quick Farm Summary Card
                    _buildFarmContextCard(),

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
  // HEADER SECTION (Matches Reference Image)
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
              // Header Row: Brand + Status Pill + Farmer Avatar + Bell
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // App Brand Logo Emblem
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

                  // Brand Name & "Live Data" Pill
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
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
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

                  // Language Switcher Mini Chip
                  GestureDetector(
                    onTap: _showLanguageDialog,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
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
                          const Icon(Icons.language,
                              color: Colors.white, size: 14),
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

                  // Farmer Persona Avatar (Indian Turbaned Farmer from reference)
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
                      child: Image.asset(
                        'assets/images/farmer_avatar_round.png',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => const CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Icon(Icons.person, color: AppColors.primaryGreen),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Notification Bell with Unread Badge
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
                            en: 'Search farming services, crops, pests...',
                            hi: 'कृषि सेवाएं, फसलें, कीट खोजें...',
                            mr: 'शेती सेवा, पिके, कीड शोधा...',
                          ),
                          hintStyle: GoogleFonts.inter(
                            fontSize: 13,
                            color: const Color(0xFF90A4AE),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 12),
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
  // BANNER CAROUSEL (Crop Advisory & Offers)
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
          // Slide 1: Crop Advisory (Direct reference image asset)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                'assets/images/banner_crop_advisory.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    _buildFallbackBanner1(),
              ),
            ),
          ),

          // Slide 2: E-Market 50% Off (From app_themeimg.jpg reference)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: _buildBanner2(),
          ),

          // Slide 3: Live Mandi Rates
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: _buildBanner3(),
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

  Widget _buildBanner2() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFB74D), Color(0xFFFFD54F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD32F2F),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Hot Offer',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _loc(
                    en: '50% OFF on Hybrid Seeds',
                    hi: 'हाइब्रिड बीजों पर 50% छूट',
                    mr: 'हायब्रिड बियाणांवर 50% सूट',
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF263238),
                  ),
                ),
                const SizedBox(height: 6),
                ElevatedButton(
                  onPressed: () => _showAdvisoryDialog('Seeds'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFFE65100),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    _loc(en: 'Get Discount', hi: 'छूट प्राप्त करें', mr: 'सूट मिळवा'),
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.shopping_basket_rounded,
              color: Color(0xFFE65100),
              size: 44,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBanner3() {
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
                      _loc(
                        en: 'APMC Live Mandi',
                        hi: 'लाइव मंडी भाव',
                        mr: 'थेट बाजार भाव',
                      ),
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
                  _loc(
                    en: 'Cotton: ₹7,450/qtl  •  Soybean: ₹4,820',
                    hi: 'कपास: ₹7,450/क्विं • सोयाबीन: ₹4,820',
                    mr: 'कापूस: ₹7,450/क्विं • सोयाबीन: ₹4,820',
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _loc(
                    en: 'Tap to view all 500+ Mandis →',
                    hi: 'सभी 500+ मंडियां देखें →',
                    mr: 'सर्व 500+ बाजार समित्या पहा →',
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.currency_rupee_rounded,
              color: Colors.amber, size: 48),
        ],
      ),
    );
  }

  Widget _buildCarouselDots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (index) {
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
  // "ALL SERVICES" 3x2 GRID
  // 6 Services: Farmer Cockpit, My Crops, AI Crop Plan,
  // AI Crop Doctor, Live Mandi Prices, Sell Produce Lots
  // Integrated with 65.20.92.22:8000
  // ==========================================
  Widget _buildServicesGrid() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        children: [
          // Row 1: Farmer Cockpit, My Crops, AI Crop Plan
          Row(
            children: [
              Expanded(
                child: _buildServiceCard(
                  iconData: Icons.speed_rounded,
                  iconColor: const Color(0xFF1E7B44),
                  bgColor: AppColors.cardCropHealth,
                  badgeText: 'Live Hub',
                  titleEn: 'Farmer\nCockpit',
                  titleHi: 'किसान\nकॉकपिट',
                  titleMr: 'शेतकरी\nकॉकपिट',
                  onTap: () => _openServiceModal('farmer_cockpit'),
                ),
              ),
              const SizedBox(width: 10),
              // Position 2: My Crops
              Expanded(
                child: _buildServiceCard(
                  iconData: Icons.grass_rounded,
                  iconColor: const Color(0xFFB45309),
                  bgColor: AppColors.cardMarketPrices,
                  badgeText: 'Standing',
                  titleEn: 'My\nCrops',
                  titleHi: 'मेरी\nफसलें',
                  titleMr: 'माझी\nपिके',
                  onTap: () => _openServiceModal('my_crops'),
                ),
              ),
              const SizedBox(width: 10),
              // Position 3: AI Crop Plan
              Expanded(
                child: _buildServiceCard(
                  iconData: Icons.psychology_rounded,
                  iconColor: const Color(0xFF1D4ED8),
                  bgColor: AppColors.cardWeatherAdvisory,
                  badgeText: '90-Day AI',
                  titleEn: 'AI Crop\nPlan',
                  titleHi: 'AI फसल\nयोजना',
                  titleMr: 'AI पीक\nनियोजन',
                  onTap: () => _openServiceModal('ai_crop_plan'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Row 2: AI Crop Doctor, Live Mandi Prices, Sell Produce Lots
          Row(
            children: [
              // Position 4: AI Crop Doctor
              Expanded(
                child: _buildServiceCard(
                  iconData: Icons.health_and_safety_rounded,
                  iconColor: const Color(0xFFBE123C),
                  bgColor: AppColors.cardGovtSchemes,
                  badgeText: 'Leaf Scan',
                  titleEn: 'AI Crop\nDoctor',
                  titleHi: 'AI फसल\nडॉक्टर',
                  titleMr: 'AI पीक\nडॉक्टर',
                  onTap: () => _openServiceModal('ai_crop_doctor'),
                ),
              ),
              const SizedBox(width: 10),
              // Position 5: Live Mandi Prices
              Expanded(
                child: _buildServiceCard(
                  iconData: Icons.storefront_rounded,
                  iconColor: const Color(0xFFA16207),
                  bgColor: AppColors.cardAgriLoans,
                  badgeText: 'APMC Live',
                  titleEn: 'Live Mandi\nPrices',
                  titleHi: 'लाइव मंडी\nभाव',
                  titleMr: 'थेट बाजार\nभाव',
                  onTap: () => _openServiceModal('live_mandi_prices'),
                ),
              ),
              const SizedBox(width: 10),
              // Position 6: Sell Produce Lots
              Expanded(
                child: _buildServiceCard(
                  iconData: Icons.sell_rounded,
                  iconColor: const Color(0xFFC2410C),
                  bgColor: AppColors.cardSoilTesting,
                  badgeText: 'Vyapari',
                  titleEn: 'Sell Produce\nLots',
                  titleHi: 'फसल लॉट\nबेचें',
                  titleMr: 'शेतमाल विक्री\nलॉट',
                  onTap: () => _openServiceModal('sell_produce_lots'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildServiceCard({
    String? iconAsset,
    IconData? iconData,
    Color? iconColor,
    String? badgeText,
    required Color bgColor,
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
            color: (iconColor ?? const Color(0xFF1E293B)).withValues(alpha: 0.15),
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
                    color: (iconColor ?? AppColors.primaryGreen).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badgeText,
                    style: GoogleFonts.inter(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      color: iconColor ?? AppColors.primaryGreen,
                    ),
                  ),
                ),
              ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (iconData != null)
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (iconColor ?? AppColors.primaryGreen).withValues(alpha: 0.18),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        iconData,
                        size: 26,
                        color: iconColor ?? AppColors.primaryGreen,
                      ),
                    )
                  else
                    SizedBox(
                      height: 48,
                      child: Image.asset(
                        iconAsset ?? 'assets/images/icon_crop_health.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(Icons.agriculture_rounded, size: 36),
                      ),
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
  // FARMER CONTEXT CARD (Profile Summary)
  // ==========================================
  Widget _buildFarmContextCard() {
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
                  color: AppColors.primaryLightGreen,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.eco,
                    color: AppColors.primaryGreen, size: 18),
              ),
              const SizedBox(width: 8),
              Text(
                _loc(
                  en: 'Active Farm Profile',
                  hi: 'सक्रिय किसान प्रोफाइल',
                  mr: 'सक्रिय शेतकरी प्रोफाइल',
                ),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E293B),
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFFE082)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.stars_rounded,
                        color: Colors.amber, size: 14),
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
                label: _loc(en: 'Land Area', hi: 'भूमि', mr: 'जमीन'),
                value: '${_currentUser.landAreaAcres} Acres',
                icon: Icons.landscape_outlined,
              ),
              _buildMetricItem(
                label: _loc(en: 'Location', hi: 'स्थान', mr: 'ठिकाण'),
                value: _currentUser.district ?? 'Nashik, MH',
                icon: Icons.location_on_outlined,
              ),
              _buildMetricItem(
                label: _loc(en: 'Status', hi: 'स्थिति', mr: 'स्थिती'),
                value: 'Verified',
                icon: Icons.verified_outlined,
                color: AppColors.primaryGreen,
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
              Icon(icon, size: 13, color: const Color(0xFF64748B)),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: color ?? const Color(0xFF0F172A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CUSTOM SCULPTED BOTTOM NAVIGATION BAR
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
              // Bottom Nav Row: Left (Switch Persona) & Right (Common)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Tab 1: Switch Persona
                    InkWell(
                      onTap: _showSwitchPersonaSheet,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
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
                              _loc(
                                en: 'Switch Persona',
                                hi: 'प्रोफाइल बदलें',
                                mr: 'प्रोफाइल बदला',
                              ),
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

                    // Spacer for center button
                    const SizedBox(width: 80),

                    // Tab 3: All Tools / Menu
                    InkWell(
                      onTap: _showCommonUtilitiesSheet,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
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
                              _loc(
                                en: 'All Tools',
                                hi: 'सभी टूल्स',
                                mr: 'सर्व टूल्स',
                              ),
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

              // Center Floating Action: AI Bot Button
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

  void _onSearchSubmit(String query) {
    if (query.trim().isEmpty) return;
    _showAdvisoryDialog('Search results for "$query"');
  }

  void _openServiceModal(String serviceType) {
    switch (serviceType) {
      case 'farmer_cockpit':
        showFarmerCockpitSheet(context, lang: _currentLanguage);
        break;
      case 'my_crops':
        showMyCropsSheet(context, lang: _currentLanguage);
        break;
      case 'ai_crop_plan':
        showAiCropPlanSheet(context, lang: _currentLanguage);
        break;
      case 'ai_crop_doctor':
        showAiCropDoctorSheet(context, lang: _currentLanguage);
        break;
      case 'crop_health':
        _showCropHealthSheet();
        break;
      case 'live_mandi_prices':
        showLiveMandiPricesSheet(context, lang: _currentLanguage);
        break;
      case 'market_prices':
        _showMarketPricesSheet();
        break;
      case 'sell_produce_lots':
        showSellProduceLotsSheet(context, lang: _currentLanguage);
        break;
      case 'weather':
        _showWeatherAdvisorySheet();
        break;
      case 'soil_testing':
        _showSoilTestingSheet();
        break;
      case 'agri_loans':
        _showAgriLoansSheet();
        break;
      case 'govt_schemes':
        _showGovtSchemesSheet();
        break;
    }
  }

  // 1. Crop Health Diagnostic Sheet
  void _showCropHealthSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSheetContainer(
        title: _loc(
          en: 'Crop Health Diagnostic',
          hi: 'फसल स्वास्थ्य निदान (Crop Health)',
          mr: 'पीक आरोग्य निदान (Crop Health)',
        ),
        icon: Icons.health_and_safety_rounded,
        iconColor: const Color(0xFF2E7D32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardCropHealth,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFA5D6A7)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.camera_alt_rounded,
                      color: AppColors.emeraldGreen, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _loc(
                            en: 'Scan Crop Photo',
                            hi: 'फसल की फोटो खींचकर स्कैन करें',
                            mr: 'पिकाचा फोटो काढून स्कॅन करा',
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _loc(
                            en: 'Detect pests, fungal blight & nutrient deficiencies in 3 seconds.',
                            hi: 'कीट, फफूंद रोग व पोषक तत्वों की कमी 3 सेकंड में पहचानें।',
                            mr: 'कीड, बुरशीजन्य रोग आणि पोषण कमतरता 3 सेकंदात ओळखा.',
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF556052),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _loc(
                en: 'Common Diseases Reported Nearby',
                hi: 'आपके क्षेत्र में सक्रिय कीट व रोग',
                mr: 'आपल्या परिसरातील सक्रिय कीड व रोग',
              ),
              style: GoogleFonts.inter(
                  fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _buildDiseaseTile('Pink Bollworm (गुलाबी सुंडी)', 'Cotton', 'Alert: High Risk in Nashik'),
            _buildDiseaseTile('Yellow Rust (पीला रतुआ)', 'Wheat', 'Preventive spraying recommended'),
            _buildDiseaseTile('Early Blight (अगेती झुलसा)', 'Tomato', 'Apply Mancozeb 75% WP'),
          ],
        ),
      ),
    );
  }

  Widget _buildDiseaseTile(String disease, String crop, String advice) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: Colors.orange, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$disease • $crop',
                  style: GoogleFonts.inter(
                      fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                Text(
                  advice,
                  style: GoogleFonts.inter(
                      fontSize: 11, color: const Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 2. Market Prices Sheet
  void _showMarketPricesSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSheetContainer(
        title: _loc(
          en: 'Live APMC Mandi Prices',
          hi: 'लाइव एपीएमसी मंडी भाव',
          mr: 'थेट बाजार भाव (APMC Mandi)',
        ),
        icon: Icons.trending_up_rounded,
        iconColor: const Color(0xFFE65100),
        child: Column(
          children: [
            _buildMandiRow('Cotton (कापूस / कपास)', 'Nashik APMC', '₹7,450 / Qtl', '+₹120'),
            _buildMandiRow('Soybean (सोयाबीन)', 'Lasalgaon APMC', '₹4,820 / Qtl', '-₹40'),
            _buildMandiRow('Onion Red (लाल कांदा)', 'Pimpalgaon APMC', '₹2,100 / Qtl', '+₹180'),
            _buildMandiRow('Wheat (गहू / गेहूं)', 'Pune APMC', '₹2,450 / Qtl', '+₹30'),
            _buildMandiRow('Tomato (टोमॅटो)', 'Narayangaon APMC', '₹1,400 / Crate', '+₹90'),
          ],
        ),
      ),
    );
  }

  Widget _buildMandiRow(String crop, String mandi, String price, String change) {
    final isUp = change.startsWith('+');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardMarketPrices,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(crop,
                  style: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.bold)),
              Text(mandi,
                  style: GoogleFonts.inter(
                      fontSize: 11, color: const Color(0xFF64748B))),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(price,
                  style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1E293B))),
              Text(
                change,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isUp ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 3. Weather Advisory Sheet
  void _showWeatherAdvisorySheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSheetContainer(
        title: _loc(
          en: '7-Day Weather Advisory',
          hi: '7-दिवसीय मौसम पूर्वानुमान',
          mr: '७-दिवसीय हवामान अंदाज',
        ),
        icon: Icons.wb_sunny_rounded,
        iconColor: const Color(0xFF0288D1),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardWeatherAdvisory,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.cloud_queue_rounded,
                      color: Color(0xFF0288D1), size: 40),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('28°C • Partly Cloudy',
                          style: GoogleFonts.inter(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      Text('Nashik District • Humidity: 72%',
                          style: GoogleFonts.inter(
                              fontSize: 12, color: const Color(0xFF455A64))),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _loc(
                en: 'Spraying Window Alert: Safe to spray pesticides tomorrow between 7:00 AM - 11:00 AM. Rain expected Saturday.',
                hi: 'कीटनाशक छिड़काव अलर्ट: कल सुबह 7:00 से 11:00 बजे तक छिड़काव उपयुक्त रहेगा। शनिवार को वर्षा की संभावना।',
                mr: 'फवारणी अलर्ट: उद्या सकाळी ७:०० ते ११:०० दरम्यान औषध फवारणीसाठी योग्य वेळ. शनिवारी पावसाची शक्यता.',
              ),
              style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF374151)),
            ),
          ],
        ),
      ),
    );
  }

  // 4. Soil Testing Sheet
  void _showSoilTestingSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSheetContainer(
        title: _loc(
          en: 'Soil Health & NPK Testing',
          hi: 'मृदा परीक्षण व स्वास्थ्य कार्ड',
          mr: 'माती परीक्षण व आरोग्य पत्रिका',
        ),
        icon: Icons.science_rounded,
        iconColor: const Color(0xFF8D6E63),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardSoilTesting,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Last Soil Test: Dindori Farm Block A',
                      style: GoogleFonts.inter(
                          fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('• Nitrogen (N): Medium (240 kg/ha)\n• Phosphorus (P): High (38 kg/ha)\n• Potassium (K): Adequate (280 kg/ha)\n• Soil pH: 7.2 (Ideal neutral)',
                      style: GoogleFonts.inter(fontSize: 12, height: 1.4)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(_loc(
                      en: 'Sample collection request booked for tomorrow!',
                      hi: 'मिट्टी नमूना संग्रहण का अनुरोध कल के लिए बुक कर लिया गया!',
                      mr: 'उद्यासाठी माती नमुना संकलन विनंती नोंदवली गेली!',
                    )),
                  ),
                );
              },
              icon: const Icon(Icons.add_task_rounded, size: 18),
              label: Text(_loc(
                en: 'Book Doorstep Soil Sample Collection',
                hi: 'घर बैठे मिट्टी जांच हेतु नमूना बुक करें',
                mr: 'घरी बसून माती नमुना संकलन बुक करा',
              )),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 5. Agri Loans Sheet
  void _showAgriLoansSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSheetContainer(
        title: _loc(
          en: 'Agri Loans & Kisan Credit Card (KCC)',
          hi: 'कृषि ऋण व किसान क्रेडिट कार्ड',
          mr: 'कृषी कर्ज व किसान क्रेडिट कार्ड (KCC)',
        ),
        icon: Icons.account_balance_rounded,
        iconColor: const Color(0xFFF57F17),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardAgriLoans,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('KCC Loan Eligibility: Up to ₹3,00,000',
                      style: GoogleFonts.inter(
                          fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('Subsidized interest rate at 4% p.a. with prompt repayment incentive.',
                      style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF5D4037))),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildSchemeTile('Crop Production Loan', 'Bank of Maharashtra • 4% Int.'),
            _buildSchemeTile('Tractor & Farm Mechanization', 'NABARD Subsidized Loan'),
            _buildSchemeTile('Solar Pump Loan (KUSUM)', '90% Central/State Subsidy'),
          ],
        ),
      ),
    );
  }

  // 6. Government Schemes Sheet
  void _showGovtSchemesSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSheetContainer(
        title: _loc(
          en: 'Government Schemes & Subsidies',
          hi: 'सरकारी योजनाएं एवं अनुदान',
          mr: 'शासकीय योजना व सबसिडी',
        ),
        icon: Icons.verified_user_rounded,
        iconColor: const Color(0xFFC2185B),
        child: Column(
          children: [
            _buildSchemeTile('PM-Kisan Samman Nidhi', '₹6,000/year in 3 direct installments • Status: Active'),
            _buildSchemeTile('PM Fasal Bima Yojana (PMFBY)', 'Crop insurance against drought, pest & unseasonal rain'),
            _buildSchemeTile('Drip Irrigation Subsidy (MahaDBT)', 'Up to 80% direct subsidy for small & marginal farmers'),
            _buildSchemeTile('Namo Shetkari Mahasanman Nidhi', 'Additional ₹6,000/year benefit for Maharashtra farmers'),
          ],
        ),
      ),
    );
  }

  Widget _buildSchemeTile(String title, String subtitle) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardGovtSchemes,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline_rounded,
              color: Color(0xFF2E7D32), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: GoogleFonts.inter(
                        fontSize: 12.5, fontWeight: FontWeight.bold)),
                Text(subtitle,
                    style: GoogleFonts.inter(
                        fontSize: 11, color: const Color(0xFF64748B))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // AI Bot Interactive Dialog / Sheet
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
              // Top Drag Handle & Title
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
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                    ),
                    child: Image.asset(
                      'assets/images/ai_bot_round.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _loc(
                          en: 'Agrovercity AI Agronomist',
                          hi: 'एग्रोवर्सिटी एआई कृषि सलाहकार',
                          mr: 'ॲग्रोव्हर्सिटी AI कृषी तज्ज्ञ',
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

              // Chat Message Stream Demo
              Expanded(
                child: ListView(
                  children: [
                    _buildAiBubble(
                      _loc(
                        en: 'Namaste Farmer Ji! I am your Agrovercity AI Companion. How can I help with your crops, weather, or mandi rates today?',
                        hi: 'नमस्ते किसान जी! मैं आपका एग्रोवर्सिटी एआई सहायक हूँ। आज आपकी फसल, मौसम या मंडी भाव में क्या सहायता करूँ?',
                        mr: 'नमस्ते शेतकरी बंधूंनो! मी आपला ॲग्रोव्हर्सिटी AI सहाय्यक आहे. आज आपल्या पिकाबद्दल, हवामानाबद्दल काय माहिती हवी?',
                      ),
                      isAi: true,
                    ),
                    _buildAiBubble(
                      _loc(
                        en: 'How to control sucking pests in cotton crops?',
                        hi: 'कपास में रस चूसक कीटों का नियंत्रण कैसे करें?',
                        mr: 'कापूस पिकातील रस शोषणाऱ्या किडींचा बंदोबस्त कसा करावा?',
                      ),
                      isAi: false,
                    ),
                    _buildAiBubble(
                      _loc(
                        en: 'For sucking pests (Aphids, Jassids, Thrips), spray Neem Oil 1500 ppm @ 5 ml/liter or Acetamiprid 20% SP @ 0.4 g/liter water. Avoid spraying during midday heat.',
                        hi: 'रस चूसक कीटों (एफिड्स, जैसिड्स, थ्रिप्स) के लिए नीम तेल 1500 ppm @ 5 मिली/लीटर या एसिटामिप्रिड 20% SP @ 0.4 ग्राम/लीटर पानी का छिड़काव करें।',
                        mr: 'रस शोषणाऱ्या किडींसाठी निंबोळी तेल १५०० पीपीएम ५ मिली/लिटर किंवा ॲसिटामिप्रीड २०% एसपी ०.४ ग्रॅम/लिटर पाण्यात मिसळून फवारावे.',
                      ),
                      isAi: true,
                    ),
                  ],
                ),
              ),

              // Chat Input Bar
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
                            en: 'Ask a crop question...',
                            hi: 'फसल से जुड़ा सवाल पूछें...',
                            mr: 'पिकाविषयी प्रश्न विचारा...',
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: AppColors.primaryGreen,
                    radius: 20,
                    child: IconButton(
                      icon: const Icon(Icons.send_rounded,
                          color: Colors.white, size: 18),
                      onPressed: () {
                        if (chatInputController.text.trim().isNotEmpty) {
                          chatInputController.clear();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('AI Agronomist is analyzing your request...'),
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

  // Switch Persona Modal (Faithfully replicates images_reference/profile_switch/profile_switch.png)
  void _showSwitchPersonaSheet() {
    showProfileSwitcherSheet(
      context,
      currentUser: _currentUser,
      onProfileSwitched: (newUser) {
        setState(() {
          _currentUser = newUser;
        });
      },
    );
  }

  // Common Utilities / Menu Sheet (Matches images_reference/menu/menu.png)
  void _showCommonUtilitiesSheet() {
    showAgrovercityMenuSheet(context);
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

  // Notifications Sheet
  void _showNotificationsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSheetContainer(
        title: _loc(
          en: 'Farmer Alerts & Notifications',
          hi: 'किसान सूचनाएं व अलर्ट',
          mr: 'शेतकरी सूचना व अलर्ट',
        ),
        icon: Icons.notifications_active_rounded,
        iconColor: Colors.orange,
        child: Column(
          children: [
            _buildNotificationItem('Mandi Rate Spike', 'Onion rates in Lasalgaon jumped +₹180/qtl today. Good time to harvest & sell.', '2 hours ago', true),
            _buildNotificationItem('Rainfall Alert', 'Scattered light showers expected in Nashik district tomorrow afternoon.', '5 hours ago', false),
            _buildNotificationItem('PM-Kisan Update', '16th Installment of ₹2,000 credited to linked Aadhaar bank account.', '1 day ago', false),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationItem(String title, String desc, String time, bool isUnread) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isUnread ? const Color(0xFFFFFDE7) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isUnread ? const Color(0xFFFFE082) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title,
                  style: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.bold)),
              Text(time,
                  style: GoogleFonts.inter(
                      fontSize: 10.5, color: const Color(0xFF94A3B8))),
            ],
          ),
          const SizedBox(height: 4),
          Text(desc,
              style: GoogleFonts.inter(
                  fontSize: 11.5, color: const Color(0xFF475569))),
        ],
      ),
    );
  }

  // Language Dialog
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

  void _showAllServicesSheet() {
    showAllServicesHubSheet(
      context,
      lang: _currentLanguage,
      onSelectService: (serviceType) => _openServiceModal(serviceType),
    );
  }

  void _showAdvisoryDialog(String title) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
        content: Text(
          _loc(
            en: 'Detailed guidance and certified inputs will be coordinated directly with your local Krishi Vigyan Kendra (KVK).',
            hi: 'विस्तृत मार्गदर्शन व प्रमाणित कृषि इनपुट आपके निकटतम कृषि विज्ञान केंद्र द्वारा उपलब्ध कराए जाएंगे।',
            mr: 'सविस्तर मार्गदर्शन व प्रमाणित कृषी इनपुट आपल्या जवळच्या कृषी विज्ञान केंद्राद्वारे दिले जातील.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // Shared Bottom Sheet Shell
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
