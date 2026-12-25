import 'package:flutter/material.dart';

/// One tile of the Agrovercity "All Tools" menu (docs/01, docs/13).
///
/// Labels are kept per language (en/hi/mr) and mirror the canonical titles
/// of the ecosystem pages the tiles open (each page declares the same
/// trLang triple), so the menu never disagrees with its destination.
/// `titleFor(lang)` renders only the user's selected language — the old
/// fixed two-line Marathi+English cards are gone (2026-12-18, user
/// decision: "only in user selected language").
class MenuToolItem {
  final String id;
  final String titleEn;
  final String titleHi;
  final String titleMr;
  final IconData icon;
  final Color iconBgColor;
  final Color iconColor;
  final String endpoint;
  final String description;

  const MenuToolItem({
    required this.id,
    required this.titleEn,
    required this.titleHi,
    required this.titleMr,
    required this.icon,
    required this.iconBgColor,
    required this.iconColor,
    required this.endpoint,
    required this.description,
  });

  /// The tile label in the user's selected language (fallback: English).
  String titleFor(String lang) {
    if (lang == 'hi') return titleHi;
    if (lang == 'mr') return titleMr;
    return titleEn;
  }

  /// User-mandated tile order (2026-12-18): AI analysis → AI crop scanner →
  /// My diary → Profit & Loss → Government Schemes → My Land Records →
  /// Agriculture News & audio → Ads & promotions → Invite & earn →
  /// Coins & Rewards → Courses → Agri market → Climate & water.
  /// (Tree Plantation was removed from the app entirely on 2026-12-18 —
  /// user decision; 13 tiles remain.)
  static const List<MenuToolItem> allTools = [
    // Row 1
    MenuToolItem(
      id: 'ai_analytics',
      titleEn: 'AI Analysis',
      titleHi: 'AI विश्लेषण',
      titleMr: 'AI विश्लेषण',
      icon: Icons.auto_graph_rounded,
      iconBgColor: Color(0xFFE0F7FA),
      iconColor: Color(0xFF0097A7),
      endpoint: '/v1/advisory/pest-radar, /v1/ai-power',
      description: 'कृत्रिम बुद्धिमत्ता आधारित अचूक फवारणी वेळ, हवामान व कीड अंदाज रडार',
    ),
    MenuToolItem(
      id: 'ai_scanner',
      titleEn: 'AI Crop Scanner',
      titleHi: 'AI फसल स्कैनर',
      titleMr: 'AI पीक स्कॅनर',
      icon: Icons.document_scanner_rounded,
      iconBgColor: Color(0xFFE8EAF6),
      iconColor: Color(0xFF3F51B5),
      endpoint: '/v1/advisory/disease-scans',
      description: 'पिकाच्या पानाचा फोटो काढून ३ सेकंदात रोग व कीड निदान आणि सेंद्रिय उपाय',
    ),
    MenuToolItem(
      id: 'diary',
      titleEn: 'My Diary',
      titleHi: 'मेरी डायरी',
      titleMr: 'माझी डायरी',
      icon: Icons.edit_note_rounded,
      iconBgColor: Color(0xFFE1F5FE),
      iconColor: Color(0xFF0288D1),
      endpoint: '/v1/diary/entries',
      description: 'दैनंदिन शेती कामे, खत-औषध फवारणी व दूध संकलन पावत्यांची डिजिटल नोंद',
    ),
    MenuToolItem(
      id: 'profit_loss',
      titleEn: 'Profit & Loss',
      titleHi: 'नफा और हानि',
      titleMr: 'नफा व तोटा',
      icon: Icons.trending_up_rounded,
      iconBgColor: Color(0xFFFFF3E0),
      iconColor: Color(0xFFFB8C00),
      endpoint: '/v1/pnl/dashboard',
      description: 'पीकनिहाय खर्च, उत्पन्न व निव्वळ नफ्याचा अचूक हिशोब डॅशबोर्ड',
    ),

    // Row 2
    MenuToolItem(
      id: 'govt_schemes',
      titleEn: 'Government Schemes',
      titleHi: 'सरकारी योजनाएं',
      titleMr: 'शासकीय योजना',
      icon: Icons.account_balance_rounded,
      iconBgColor: Color(0xFFE0F7FA),
      iconColor: Color(0xFF0277BD),
      endpoint: '/v1/schemes',
      description: 'पीएम किसान, महाडीबीटी ठिबक सिंचन अनुदान व ई-नाम थेट अर्ज सुविधा',
    ),
    MenuToolItem(
      id: 'satbara_land',
      titleEn: 'My Land Records (7/12)',
      titleHi: 'मेरे भूमि रिकॉर्ड (7/12)',
      titleMr: 'माझे जमीन अभिलेख (7/12)',
      icon: Icons.description_rounded,
      iconBgColor: Color(0xFFE0F2F1),
      iconColor: Color(0xFF00897B),
      endpoint: '/v1/land-records/search',
      description: 'अधिकृत ७/१२ व ८-अ डिजिटल उतारा पाहणी व गट नंबरानुसार जमीन पडताळणी',
    ),
    MenuToolItem(
      id: 'news_audio',
      titleEn: 'Agriculture News & Audio',
      titleHi: 'कृषि समाचार और ऑडियो',
      titleMr: 'कृषी बातम्या व ऑडिओ',
      icon: Icons.headset_mic_rounded,
      iconBgColor: Color(0xFFFCE4EC),
      iconColor: Color(0xFFC2185B),
      endpoint: '/v1/news',
      description: 'ताजी कृषी वार्ता, बाजारभाव विश्लेषण व पॉडकास्ट ऑडियो बुलेटिन',
    ),
    MenuToolItem(
      id: 'advertisement',
      titleEn: 'Ads & Promotions',
      titleHi: 'विज्ञापन और प्रचार',
      titleMr: 'जाहिराती व प्रचार',
      icon: Icons.campaign_rounded,
      iconBgColor: Color(0xFFEDE7F6),
      iconColor: Color(0xFF7E57C2),
      endpoint: '/v1/ads/active',
      description: 'ट्रॅक्टर, अवजारे, रोपवाटिका व कृषी उत्पादनांची जाहिरात व प्रसिद्धी',
    ),

    // Row 3
    MenuToolItem(
      id: 'refer_earn',
      titleEn: 'Invite & Earn',
      titleHi: 'आमंत्रित करें और कमाएं',
      titleMr: 'आमंत्रित करा व कमवा',
      icon: Icons.group_add_rounded,
      iconBgColor: Color(0xFFEDE7F6),
      iconColor: Color(0xFF673AB7),
      endpoint: '/v1/referrals/summary',
      description: 'शेतकरी मित्रांना अ‍ॅग्रोव्हर्सिटीवर जोडा व मिळवा प्रत्येकी १०० किसान कॉइन्स',
    ),
    MenuToolItem(
      id: 'kisan_coins',
      titleEn: 'Coins & Rewards',
      titleHi: 'कॉइन्स और रिवॉर्ड',
      titleMr: 'कॉइन्स व रिवॉर्ड',
      icon: Icons.currency_rupee_rounded,
      iconBgColor: Color(0xFFFFF8E1),
      iconColor: Color(0xFFFFA000),
      endpoint: '/v1/gamification/status',
      description: 'कृषि रत्न रिवॉर्ड्स, दैनंदिन स्ट्रीक बोनस व सवलत कूपन्स रिडीम करा',
    ),
    MenuToolItem(
      id: 'courses',
      titleEn: 'Courses',
      titleHi: 'कोर्स',
      titleMr: 'कोर्स',
      icon: Icons.school_rounded,
      iconBgColor: Color(0xFFFFF3E0),
      iconColor: Color(0xFFF57C00),
      endpoint: '/v1/courses',
      description: 'आधुनिक सेंद्रिय शेती, ठिबक तंत्रज्ञान व निर्यात दर्जाचे ऑनलाइन अभ्यासक्रम',
    ),

    // Row 4 (2 tiles)
    MenuToolItem(
      id: 'shopping_mall',
      titleEn: 'Agri Market',
      titleHi: 'एग्री मार्केट',
      titleMr: 'ॲग्री मार्केट',
      icon: Icons.shopping_cart_rounded,
      iconBgColor: Color(0xFFE0F2E9),
      iconColor: Color(0xFF1E7B44),
      endpoint: '/v1/dairy-products, /v1/market/lots/browse',
      description: 'सेंद्रिय उत्पादने, गीर गायीचे तूप, बियाणे व खते थेट शेतकरी खरेदी केंद्र',
    ),
    MenuToolItem(
      id: 'climate_water',
      titleEn: 'Climate & Water',
      titleHi: 'जलवायु और जल',
      titleMr: 'हवामान व पाणी',
      icon: Icons.water_drop_rounded,
      iconBgColor: Color(0xFFE1F5FE),
      iconColor: Color(0xFF0288D1),
      endpoint: '/v1/weather',
      description: 'Live weather radar, rainfall forecast, water budget & irrigation advisory for your farm',
    ),
  ];

  /// Ratings & Reviews — appended to the All Tools grid for the six
  /// transactional personas only (2026-12-25 user request: farmer, farm
  /// landlord, transporter, agri vyapari, gurukul instructor, equipment
  /// owner). Milk vendor, woman hub and agri market seller keep the 13-tile
  /// grid; everyone still reaches the center from User Profile.
  static const MenuToolItem ratingsReviews = MenuToolItem(
    id: 'ratings_reviews',
    titleEn: 'Ratings & Reviews',
    titleHi: 'रेटिंग और समीक्षाएं',
    titleMr: 'रेटिंग व आढावे',
    icon: Icons.star_rounded,
    iconBgColor: Color(0xFFFFFDE7),
    iconColor: Color(0xFFFBC02D),
    endpoint: '/v1/ratings/pending, /v1/ratings/mine, /v1/ratings/given',
    description: 'Pending / Received / Given-by-me ratings — rate completed deals and reply to your reviews',
  );

  /// Personas that get the Ratings & Reviews tile in their All Tools grid.
  static const Set<String> ratingsPersonas = {
    'farmer',
    'landlord',
    'transporter',
    'seller',
    'instructor',
    'equipmentOwner',
  };
}
