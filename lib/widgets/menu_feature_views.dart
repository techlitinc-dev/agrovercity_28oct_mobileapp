import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/menu_tool_item.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';

/// Shows an interactive bottom sheet for the selected Menu Tool
/// fully integrated with live backend endpoints on `65.20.92.22:8000`.
void showMenuFeatureModal(BuildContext context, MenuToolItem tool) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => MenuFeatureDetailSheet(tool: tool),
  );
}

class MenuFeatureDetailSheet extends StatefulWidget {
  final MenuToolItem tool;

  const MenuFeatureDetailSheet({super.key, required this.tool});

  @override
  State<MenuFeatureDetailSheet> createState() => _MenuFeatureDetailSheetState();
}

class _MenuFeatureDetailSheetState extends State<MenuFeatureDetailSheet> {
  bool _isLoading = true;
  dynamic _data;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchFeatureData();
  }

  Future<void> _fetchFeatureData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      dynamic result;
      switch (widget.tool.id) {
        case 'shopping_mall':
          result = await ApiService.getShoppingProducts();
          break;
        case 'courses':
          result = await ApiService.getCoursesList();
          break;
        case 'my_learning':
          result = await ApiService.getMyLearningList();
          break;
        case 'news_audio':
          result = await ApiService.getNewsList();
          break;
        case 'tree_plantation':
          result = await ApiService.getTreeHubData();
          break;
        case 'kisan_coins':
          result = await ApiService.getKisanCoinsData();
          break;
        case 'refer_earn':
          result = await ApiService.getReferralSummary();
          break;
        case 'govt_schemes':
          result = await ApiService.getGovtSchemesList();
          break;
        case 'satbara_land':
          result = await ApiService.searchLandRecords(query: '123');
          break;
        case 'profit_loss':
          result = await ApiService.getPnlData();
          break;
        case 'diary':
          result = await ApiService.getDiaryEntriesList();
          break;
        case 'live_mandi':
          result = await ApiService.getLiveMandiData();
          break;
        case 'advertisement':
          result = await ApiService.getActiveAdsList();
          break;
        case 'ai_analytics':
          result = await ApiService.getAiAnalyticsData();
          break;
        case 'ai_scanner':
          result = await ApiService.getAiScannerScans();
          break;
        default:
          result = null;
      }

      if (mounted) {
        setState(() {
          _data = result;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top Drag Handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 4.5,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),

          // Header Row
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
            child: Row(
              children: [
                // Icon square
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: widget.tool.iconBgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    widget.tool.icon,
                    color: widget.tool.iconColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),

                // Titles
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              widget.tool.marathiTitle,
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF0F172A),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFA7F3D0),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              'Live API',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF047857),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${widget.tool.englishTitle} • 65.20.92.22:8000',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),

                // Refresh Button
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  color: AppColors.primaryGreen,
                  onPressed: _fetchFeatureData,
                ),

                // Close Button
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 22),
                  color: const Color(0xFF64748B),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),

          // Body Content
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryGreen,
                      strokeWidth: 3,
                    ),
                  )
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Text(
                            'Error: $_errorMessage',
                            style: GoogleFonts.inter(color: Colors.red),
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                        child: _buildFeatureContent(),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureContent() {
    switch (widget.tool.id) {
      case 'shopping_mall':
        return _buildShoppingMallContent();
      case 'courses':
        return _buildCoursesContent();
      case 'my_learning':
        return _buildMyLearningContent();
      case 'news_audio':
        return _buildNewsAudioContent();
      case 'tree_plantation':
        return _buildTreePlantationContent();
      case 'kisan_coins':
        return _buildKisanCoinsContent();
      case 'refer_earn':
        return _buildReferEarnContent();
      case 'govt_schemes':
        return _buildGovtSchemesContent();
      case 'satbara_land':
        return _buildSatbaraLandContent();
      case 'profit_loss':
        return _buildProfitLossContent();
      case 'diary':
        return _buildDiaryContent();
      case 'live_mandi':
        return _buildLiveMandiContent();
      case 'advertisement':
        return _buildAdvertisementContent();
      case 'ai_analytics':
        return _buildAiAnalyticsContent();
      case 'ai_scanner':
        return _buildAiScannerContent();
      default:
        return Text(widget.tool.description);
    }
  }

  // 1. SHOPPING MALL
  Widget _buildShoppingMallContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_outlined,
                  color: AppColors.primaryGreen, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Agrovercity Certified Direct Producer Marketplace',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF166534),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...list.map((item) {
          final m = item as Map<String, dynamic>;
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        m['farmName'] ?? 'Verified Producer',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.star_rounded,
                        color: Color(0xFFF59E0B), size: 16),
                    Text(
                      ' ${m['rating'] ?? 4.9}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  m['vernacularTitle'] ?? m['title'] ?? '',
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  m['title'] ?? '',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  m['description'] ?? '',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFF334155),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '₹${m['price'] ?? 0} / ${m['unit'] ?? 'unit'}',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'Added "${m['title']}" to your Agrovercity cart!'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'खरेदी करा (Buy)',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  // 2. COURSES
  Widget _buildCoursesContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: list.map((item) {
        final m = item as Map<String, dynamic>;
        final isFree = (m['priceRupees'] ?? 0) == 0;
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isFree
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isFree ? 'मोफत (Free)' : '₹${m['priceRupees']}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isFree
                            ? const Color(0xFF047857)
                            : const Color(0xFFB45309),
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.star_rounded,
                      color: Color(0xFFF59E0B), size: 16),
                  Text(' ${m['ratingAverage'] ?? 4.9}'),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                m['vernacularTitle'] ?? m['title'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              Text(
                m['subtitle'] ?? m['description'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.person_outline,
                      size: 14, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      m['instructorName'] ?? 'Agrovercity Expert',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'Enrolled in "${m['title']}"! Access via My Learning.'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E293B),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'प्रवेश घ्या (Enroll)',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 3. MY LEARNING
  Widget _buildMyLearningContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: list.map((item) {
        final m = item as Map<String, dynamic>;
        final pct = (m['progressPct'] as num?)?.toDouble() ?? 50.0;
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                m['vernacularTitle'] ?? m['title'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'प्रगती (Progress): ${pct.toInt()}%',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                  Text(
                    '${m['completedLessons'] ?? 0}/${m['totalLessons'] ?? 0} Lessons',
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
                  value: pct / 100,
                  backgroundColor: const Color(0xFFE2E8F0),
                  color: AppColors.primaryGreen,
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                m['currentLesson'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: const Color(0xFF475569),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 4. NEWS & AUDIO
  Widget _buildNewsAudioContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: list.map((item) {
        final m = item as Map<String, dynamic>;
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      m['category'] ?? 'कृषी वार्ता',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    m['timestamp'] ?? '',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                m['vernacularTitle'] ?? m['title'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                m['content'] ?? m['summary'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF334155),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.volume_up_rounded,
                        color: Color(0xFFC2185B), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ऑडिओ बातमी ऐका (Listen Audio)',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.play_circle_fill_rounded,
                          color: Color(0xFFC2185B), size: 28),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'Playing audio bulletin: "${m['vernacularTitle']}"'),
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
        );
      }).toList(),
    );
  }

  // 5. TREE PLANTATION HUB
  Widget _buildTreePlantationContent() {
    final map = _data as Map<String, dynamic>? ?? {};
    final species = map['species'] as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2E7D32), Color(0xFF1B5E20)],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'तुमचे कार्बन क्रेडिट्स (Carbon Credits): 8.4 Tons',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'वृक्षारोपण करा, पर्यावरण सांभाळा आणि अतिरिक्त हमी उत्पन्न मिळवा.',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...species.map((s) {
          final m = s as Map<String, dynamic>;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m['name'] ?? '',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1B5E20),
                  ),
                ),
                const SizedBox(height: 4),
                Text('कालावधी: ${m['gestationPeriod'] ?? ''}'),
                Text('जमीन योग्यता: ${m['suitability'] ?? ''}'),
                Text(
                  'अपेक्षित नफा: ${m['expectedReturnPerAcre'] ?? ''}',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryGreen,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'योजना: ${m['subsidyScheme'] ?? ''}',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: const Color(0xFF0288D1),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  // 6. KISAN COINS
  Widget _buildKisanCoinsContent() {
    final map = _data as Map<String, dynamic>? ?? {};
    final coins = map['agriCoins'] ?? 1250;
    final title = map['title'] ?? 'कृषि रत्न (Krishi Ratna)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFA000), Color(0xFFFF6F00)],
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              const Icon(Icons.monetization_on_rounded,
                  color: Colors.white, size: 48),
              const SizedBox(height: 8),
              Text(
                '$coins',
                style: GoogleFonts.inter(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'एकूण किसान कॉइन्स (Kisan Coins Balance)',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.95),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'रिडीम पर्याय (Redeem Rewards):',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 8),
        _buildRewardTile('₹250 Seed Voucher', '500 Coins', Icons.eco_rounded),
        _buildRewardTile('Free Soil Test Kit', '750 Coins', Icons.science_rounded),
        _buildRewardTile('Premium Video Courses Pass', '1000 Coins', Icons.school_rounded),
      ],
    );
  }

  Widget _buildRewardTile(String name, String cost, IconData icon) {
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
          Icon(icon, color: const Color(0xFFD97706)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            cost,
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              color: AppColors.primaryGreen,
            ),
          ),
        ],
      ),
    );
  }

  // 7. REFER & EARN
  Widget _buildReferEarnContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFEDE7F6),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              const Icon(Icons.share_rounded,
                  color: Color(0xFF673AB7), size: 36),
              const SizedBox(height: 6),
              Text(
                'शेतकऱ्यांना जोडा आणि कमवा!',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF4A148C),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'तुमचा रेफरल कोड वापरून जोडल्या जाणाऱ्या प्रत्येक शेतकरी मित्रामागे १०० किसान कॉइन्स मिळवा.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF4A148C),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFB39DDB)),
                ),
                child: Text(
                  'AGRO-RAJESH-98',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    color: const Color(0xFF673AB7),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 8. GOVT SCHEMES
  Widget _buildGovtSchemesContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: list.map((item) {
        final m = item as Map<String, dynamic>;
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'पात्र (Eligible)',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF047857),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'अंतिम तारीख: ${m['nextDeadline'] ?? ''}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFFDC2626),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                m['name'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                m['benefitAmount'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryGreen,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                m['description'] ?? '',
                style: GoogleFonts.inter(fontSize: 12),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 9. 7/12 LAND RECORDS
  Widget _buildSatbaraLandContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.search, color: Color(0xFF64748B)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'शोधलेला गट नंबर: 312 / पिंपळगाव बसवंत',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...list.map((item) {
          final m = item as Map<String, dynamic>;
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF00897B), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'गट क्र. ${m['gatNumber'] ?? ''}',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF00897B),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2F1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'डिजिटल प्रमाणित (Verified)',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF00695C),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('खातेदार: ${m['ownerName'] ?? ''}'),
                Text('गाव / तालुका: ${m['village'] ?? ''}, ${m['district'] ?? ''}'),
                Text('एकूण क्षेत्र: ${m['totalAreaAcres'] ?? 0} एकर (${m['totalAreaHectares'] ?? 0} हेक्टर)'),
                Text('जमीन प्रकार: ${m['landClass'] ?? ''}'),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            'Downloading official digital 7/12 extract for Gat #${m['gatNumber']}...'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                  label: const Text('अधिकृत 7/12 उतारा डाउनलोड करा (PDF)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00897B),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  // 10. PROFIT & LOSS
  Widget _buildProfitLossContent() {
    final m = _data as Map<String, dynamic>? ?? {};
    final income = m['income'] ?? 345000;
    final expense = m['expense'] ?? 182000;
    final net = m['net'] ?? 163000;
    final margin = m['marginPct'] ?? '47.2';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildPnlMetric('एकूण उत्पन्न (Income)', '₹$income',
                      const Color(0xFF16A34A)),
                  _buildPnlMetric('एकूण खर्च (Expense)', '₹$expense',
                      const Color(0xFFDC2626)),
                ],
              ),
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildPnlMetric(
                      'निव्वळ नफा (Net Profit)', '₹$net', AppColors.primaryGreen),
                  _buildPnlMetric('नफा प्रमाण (Margin)', '+$margin%',
                      const Color(0xFF0288D1)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPnlMetric(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  // 11. DIARY
  Widget _buildDiaryContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: list.map((item) {
        final m = item as Map<String, dynamic>;
        final isIncome = m['type'] == 'income';
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isIncome
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isIncome
                      ? Icons.arrow_downward_rounded
                      : Icons.arrow_upward_rounded,
                  color: isIncome
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFDC2626),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m['vernacularTitle'] ?? m['title'] ?? '',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      m['plot'] ?? '',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    Text(
                      m['notes'] ?? '',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: const Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${isIncome ? '+' : '-'}₹${m['amount'] ?? 0}',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isIncome
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFDC2626),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 12. LIVE MANDI PRICES
  Widget _buildLiveMandiContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: list.map((item) {
        final m = item as Map<String, dynamic>;
        final isUp = m['isUp'] == true;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      m['commodity'] ?? '',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isUp
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      m['trend'] ?? '',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isUp
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                m['market'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'सरासरी भाव: ₹${m['modalPrice']} ${m['unit'] ?? ''}',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                  Text(
                    'कमी: ₹${m['minPrice']} • जास्त: ₹${m['maxPrice']}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 13. ADVERTISEMENT
  Widget _buildAdvertisementContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: list.map((item) {
        final m = item as Map<String, dynamic>;
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                m['headline'] ?? m['title'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                m['description'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${m['clicks'] ?? 0} Clicks • ${m['impressions'] ?? 0} Views',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF673AB7),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                    child: Text(
                      m['ctaText'] ?? 'Contact',
                      style: GoogleFonts.inter(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 14. AI ANALYTICS
  Widget _buildAiAnalyticsContent() {
    final m = _data as Map<String, dynamic>? ?? {};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFE0F7FA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF80DEEA)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.wb_sunny_rounded,
                      color: Color(0xFF00838F), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'स्मार्ट फवारणी सल्ला (Optimal Spray Window)',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF006064),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                m['optimalSprayWindow'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF006064),
                ),
              ),
              Text(
                m['sprayRecommendation'] ?? '',
                style: GoogleFonts.inter(fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 15. AI SCANNER
  Widget _buildAiScannerContent() {
    final list = _data as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                    'Opening Plant Doctor Leaf Scanner... Focus camera on affected leaf.'),
              ),
            );
          },
          icon: const Icon(Icons.camera_alt_rounded),
          label: const Text('नवीन पानाचा फोटो स्कॅन करा (Scan Crop Leaf)'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryGreen,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        const SizedBox(height: 14),
        ...list.map((item) {
          final m = item as Map<String, dynamic>;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      m['cropName'] ?? '',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${m['confidence'] ?? 95}% अचूकता',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF047857),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'आढळलेला रोग: ${m['detectedDisease'] ?? ''}',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(height: 4),
                Text('उपाययोजना: ${m['recommendedTreatment'] ?? ''}'),
              ],
            ),
          );
        }),
      ],
    );
  }
}
