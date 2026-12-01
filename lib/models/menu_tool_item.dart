import 'package:flutter/material.dart';

class MenuToolItem {
  final String id;
  final String marathiTitle;
  final String englishTitle;
  final IconData icon;
  final Color iconBgColor;
  final Color iconColor;
  final String endpoint;
  final String description;

  const MenuToolItem({
    required this.id,
    required this.marathiTitle,
    required this.englishTitle,
    required this.icon,
    required this.iconBgColor,
    required this.iconColor,
    required this.endpoint,
    required this.description,
  });

  static const List<MenuToolItem> allTools = [
    // Row 1
    MenuToolItem(
      id: 'shopping_mall',
      marathiTitle: 'शॉपिंग मॉल',
      englishTitle: 'Shopping Mall',
      icon: Icons.shopping_cart_rounded,
      iconBgColor: Color(0xFFE0F2E9),
      iconColor: Color(0xFF1E7B44),
      endpoint: '/v1/dairy-products, /v1/market/lots/browse',
      description: 'सेंद्रिय उत्पादने, गीर गायीचे तूप, बियाणे व खते थेट शेतकरी खरेदी केंद्र',
    ),
    MenuToolItem(
      id: 'courses',
      marathiTitle: 'कोर्सेस',
      englishTitle: 'Courses',
      icon: Icons.school_rounded,
      iconBgColor: Color(0xFFFFF3E0),
      iconColor: Color(0xFFF57C00),
      endpoint: '/v1/courses',
      description: 'आधुनिक सेंद्रिय शेती, ठिबक तंत्रज्ञान व निर्यात दर्जाचे ऑनलाइन अभ्यासक्रम',
    ),
    MenuToolItem(
      id: 'news_audio',
      marathiTitle: 'न्यूज & ऑडिओ',
      englishTitle: 'News & audio',
      icon: Icons.headset_mic_rounded,
      iconBgColor: Color(0xFFFCE4EC),
      iconColor: Color(0xFFC2185B),
      endpoint: '/v1/news',
      description: 'ताजी कृषी वार्ता, बाजारभाव विश्लेषण व पॉडकास्ट ऑडिओ बुलेटिन',
    ),

    // Row 2
    MenuToolItem(
      id: 'tree_plantation',
      marathiTitle: 'वृक्षारोपण हब',
      englishTitle: 'Tree Plantation Hub',
      icon: Icons.park_rounded,
      iconBgColor: Color(0xFFE8F5E9),
      iconColor: Color(0xFF2E7D32),
      endpoint: '/v1/tree/biofuel, /v1/tree/schemes',
      description: 'बायोफ्युएल वृक्षलागवड, कार्बन क्रेडिट्स व शासकीय ५०% अनुदान सवलत',
    ),
    MenuToolItem(
      id: 'kisan_coins',
      marathiTitle: 'किसान कॉइन्स',
      englishTitle: 'Kisan Coins',
      icon: Icons.currency_rupee_rounded,
      iconBgColor: Color(0xFFFFF8E1),
      iconColor: Color(0xFFFFA000),
      endpoint: '/v1/gamification/status',
      description: 'कृषि रत्न रिवॉर्ड्स, दैनंदिन स्ट्रीक बोनस व सवलत कूपन्स रिडीम करा',
    ),
    MenuToolItem(
      id: 'refer_earn',
      marathiTitle: 'रेफर & अर्न',
      englishTitle: 'Refer & Earn',
      icon: Icons.group_add_rounded,
      iconBgColor: Color(0xFFEDE7F6),
      iconColor: Color(0xFF673AB7),
      endpoint: '/v1/referrals/summary',
      description: 'शेतकरी मित्रांना अ‍ॅग्रोव्हर्सिटीवर जोडा व मिळवा प्रत्येकी १०० किसान कॉइन्स',
    ),
    MenuToolItem(
      id: 'govt_schemes',
      marathiTitle: 'शासकीय योजना',
      englishTitle: 'Govt Schemes',
      icon: Icons.account_balance_rounded,
      iconBgColor: Color(0xFFE0F7FA),
      iconColor: Color(0xFF0277BD),
      endpoint: '/v1/schemes',
      description: 'पीएम किसान, महाडीबीटी ठिबक सिंचन अनुदान व ई-नाम थेट अर्ज सुविधा',
    ),

    // Row 3
    MenuToolItem(
      id: 'satbara_land',
      marathiTitle: '7/12 जमीन अभिलेख',
      englishTitle: '7/12 Land Records',
      icon: Icons.description_rounded,
      iconBgColor: Color(0xFFE0F2F1),
      iconColor: Color(0xFF00897B),
      endpoint: '/v1/land-records/search',
      description: 'अधिकृत ७/१२ व ८-अ डिजिटल उतारा पाहणी व गट नंबरानुसार जमीन पडताळणी',
    ),
    MenuToolItem(
      id: 'profit_loss',
      marathiTitle: 'नफा व तोटा',
      englishTitle: 'Profit & Loss',
      icon: Icons.trending_up_rounded,
      iconBgColor: Color(0xFFFFF3E0),
      iconColor: Color(0xFFFB8C00),
      endpoint: '/v1/pnl/dashboard',
      description: 'पीकनिहाय खर्च, उत्पन्न व निव्वळ नफ्याचा अचूक हिशोब डॅशबोर्ड',
    ),
    MenuToolItem(
      id: 'diary',
      marathiTitle: 'डायरी',
      englishTitle: 'Diary',
      icon: Icons.edit_note_rounded,
      iconBgColor: Color(0xFFE1F5FE),
      iconColor: Color(0xFF0288D1),
      endpoint: '/v1/diary/entries',
      description: 'दैनंदिन शेती कामे, खत-औषध फवारणी व दूध संकलन पावत्यांची डिजिटल नोंद',
    ),

    // Row 4
    MenuToolItem(
      id: 'advertisement',
      marathiTitle: 'जाहिरात',
      englishTitle: 'Advertiesment',
      icon: Icons.campaign_rounded,
      iconBgColor: Color(0xFFEDE7F6),
      iconColor: Color(0xFF7E57C2),
      endpoint: '/v1/ads/active',
      description: 'ट्रॅक्टर, अवजारे, रोपवाटिका व कृषी उत्पादनांची जाहिरात व प्रसिद्धी',
    ),
    MenuToolItem(
      id: 'ai_analytics',
      marathiTitle: 'AI ॲनालिटिक्स',
      englishTitle: 'AI Analytics',
      icon: Icons.auto_graph_rounded,
      iconBgColor: Color(0xFFE0F7FA),
      iconColor: Color(0xFF0097A7),
      endpoint: '/v1/advisory/pest-radar, /v1/ai-power',
      description: 'कृत्रिम बुद्धिमत्ता आधारित अचूक फवारणी वेळ, हवामान व कीड अंदाज रडार',
    ),
    MenuToolItem(
      id: 'ai_scanner',
      marathiTitle: 'AI स्कॅनर',
      englishTitle: 'AI scanner',
      icon: Icons.document_scanner_rounded,
      iconBgColor: Color(0xFFE8EAF6),
      iconColor: Color(0xFF3F51B5),
      endpoint: '/v1/advisory/disease-scans',
      description: 'पिकाच्या पानाचा फोटो काढून ३ सेकंदात रोग व कीड निदान आणि सेंद्रिय उपाय',
    ),

    // Row 5
    MenuToolItem(
      id: 'climate_water',
      marathiTitle: 'Climate & Water',
      englishTitle: 'Climate & Water',
      icon: Icons.water_drop_rounded,
      iconBgColor: Color(0xFFE1F5FE),
      iconColor: Color(0xFF0288D1),
      endpoint: '/v1/weather',
      description: 'Live weather radar, rainfall forecast, water budget & irrigation advisory for your farm',
    ),
    MenuToolItem(
      id: 'women_hub',
      marathiTitle: 'Women Hub',
      englishTitle: 'Women Hub',
      icon: Icons.diversity_3_rounded,
      iconBgColor: Color(0xFFFCE4EC),
      iconColor: Color(0xFFD81B60),
      endpoint: '/v1/women-hub/businesses',
      description: 'Women-led rural businesses, self-help groups, home enterprises & marketplace',
    ),
  ];
}
