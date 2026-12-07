import 'package:flutter/material.dart';

class PersonaOption {
  final String key;
  final String title;
  final String marathiTitle;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final String endpoint;

  const PersonaOption({
    required this.key,
    required this.title,
    required this.marathiTitle,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.endpoint,
  });

  /// All 9 Persona options matching the finalized persona list
  static const List<PersonaOption> allPersonas = [
    PersonaOption(
      key: 'farmer',
      title: 'Farmer',
      marathiTitle: 'शेतकरी (Farmer)',
      subtitle: 'पीक आरोग्य, थेट बाजार भाव, हवामान व शासकीय योजना',
      icon: Icons.person_rounded,
      iconColor: Color(0xFF2E7D32),
      iconBgColor: Color(0xFFEAF7EE),
      endpoint: '/v1/users/me/profiles/farmer/activate',
    ),
    PersonaOption(
      key: 'transporter',
      title: 'Transpoter',
      marathiTitle: 'वाहतूकदार (Transpoter)',
      subtitle: 'कृषी मालवाहतूक, ट्रिप व्यवस्थापन व वाहन नोंदणी',
      icon: Icons.local_shipping_rounded,
      iconColor: Color(0xFF0288D1),
      iconBgColor: Color(0xFFE1F5FE),
      endpoint: '/v1/users/me/profiles/transporter/activate',
    ),
    PersonaOption(
      key: 'womenShg',
      title: 'Women Hub',
      marathiTitle: 'महिला मंच (Women Hub)',
      subtitle: 'महिला बचत गट, गृहउद्योग, कृषी कर्ज व उत्पादन विक्री',
      icon: Icons.face_3_rounded,
      iconColor: Color(0xFFD81B60),
      iconBgColor: Color(0xFFFCE4EC),
      endpoint: '/v1/users/me/profiles/womenShg/activate',
    ),
    PersonaOption(
      key: 'seller',
      title: 'Vyapari',
      marathiTitle: 'व्यापारी (Vyapari)',
      subtitle: 'मंडी खरेदीदार, डिजिटल लिलाव, थेट खरेदी व शेतमाल संकलन',
      icon: Icons.storefront_rounded,
      iconColor: Color(0xFFF57C00),
      iconBgColor: Color(0xFFFFF3E0),
      endpoint: '/v1/users/me/profiles/seller/activate',
    ),
    PersonaOption(
      key: 'equipmentOwner',
      title: 'Equipment owner',
      marathiTitle: 'अवजारे मालक (Equipment owner)',
      subtitle: 'ट्रॅक्टर, रोटाव्हेटर, हार्वेस्टर व कृषी अवजारे भाडेतत्वावर',
      icon: Icons.agriculture_rounded,
      iconColor: Color(0xFF7B1FA2),
      iconBgColor: Color(0xFFF3E5F5),
      endpoint: '/v1/users/me/profiles/equipmentOwner/activate',
    ),
    PersonaOption(
      key: 'instructor',
      title: 'Teacher',
      marathiTitle: 'प्रशिक्षक (Teacher)',
      subtitle: 'कृषी अभ्यासक्रम, आधुनिक तंत्रज्ञान मार्गदर्शन व कार्यशाळा',
      icon: Icons.co_present_rounded,
      iconColor: Color(0xFF0097A7),
      iconBgColor: Color(0xFFE0F7FA),
      endpoint: '/v1/users/me/profiles/instructor/activate',
    ),
    PersonaOption(
      key: 'landlord',
      title: 'Farm Landlord',
      marathiTitle: 'Farm Landlord',
      subtitle: 'Post land on rent, verify land records & manage lease requests',
      icon: Icons.landscape_rounded,
      iconColor: Color(0xFF00695C),
      iconBgColor: Color(0xFFE0F2F1),
      endpoint: '/v1/users/me/profiles/landlord/activate',
    ),
    PersonaOption(
      key: 'milkVendor',
      title: 'Milk Vendor',
      marathiTitle: 'Milk Vendor',
      subtitle: 'Daily delivery rounds, clients, punch sheet & monthly billing',
      icon: Icons.local_drink_rounded,
      iconColor: Color(0xFF1565C0),
      iconBgColor: Color(0xFFE3F2FD),
      endpoint: '/v1/users/me/profiles/milkVendor/activate',
    ),
    PersonaOption(
      key: 'vyapari',
      title: 'Agri Vyapari',
      marathiTitle: 'Agri Vyapari',
      subtitle: 'Find produce lots, post buying requirements & track mandi rates',
      icon: Icons.handshake_rounded,
      iconColor: Color(0xFFEF6C00),
      iconBgColor: Color(0xFFFFF3E0),
      endpoint: '/v1/users/me/profiles/vyapari/activate',
    ),
    PersonaOption(
      key: 'agriMarketSeller',
      title: 'Agri Market Seller',
      marathiTitle: 'ॲग्री मार्केट विक्रेता (Agri Market Seller)',
      subtitle: 'ई-मार्केट दुकान, प्रोडक्ट व स्टॉक, ऑर्डर, कोटेशन व कूपन्स',
      icon: Icons.shopping_bag_rounded,
      iconColor: Color(0xFFF57C00),
      iconBgColor: Color(0xFFFFF3E0),
      endpoint: '/v1/users/me/profiles/agriMarketSeller/activate',
    ),
  ];

  static PersonaOption findByKey(String? key) {
    if (key == null || key.isEmpty) return allPersonas.first;
    var lower = key.toLowerCase();
    // Normalize server-side profile types to app persona keys
    // (activation/dashboard responses return broker, dairyManager,
    // farmLandlord, womenHub for vyapari, milkVendor, landlord, womenShg)
    if (lower == 'broker') lower = 'vyapari';
    if (lower == 'dairymanager') lower = 'milkvendor';
    if (lower == 'farmlandlord') lower = 'landlord';
    if (lower == 'womenhub') lower = 'womenshg';
    // Exact key match takes priority (e.g. 'vyapari' vs the 'seller' persona titled 'Vyapari')
    for (final p in allPersonas) {
      if (p.key.toLowerCase() == lower) return p;
    }
    for (final p in allPersonas) {
      if (p.title.toLowerCase() == lower) return p;
    }
    return allPersonas.firstWhere(
      (p) =>
          (lower.contains('transport') && p.key == 'transporter') ||
          (lower.contains('women') && p.key == 'womenShg') ||
          (lower.contains('agri') && lower.contains('vyapari') && p.key == 'vyapari') ||
          ((lower.contains('vyapari') || lower.contains('seller') || lower.contains('trader')) && p.key == 'seller') ||
          (lower.contains('equipment') && p.key == 'equipmentOwner') ||
          (lower.contains('teach') && p.key == 'instructor') ||
          (lower.contains('landlord') && p.key == 'landlord') ||
          (lower.contains('milk') && p.key == 'milkVendor'),
      orElse: () => allPersonas.first,
    );
  }
}
