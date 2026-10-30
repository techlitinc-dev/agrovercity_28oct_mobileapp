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

  /// All 8 Persona options matching `images_reference/profile_switch/profile_switch.png`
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
      key: 'customer',
      title: 'Customer',
      marathiTitle: 'ग्राहक (Customer)',
      subtitle: 'थेट शेतातून सेंद्रिय भाजीपाला, धान्य व दुग्ध उत्पादने खरेदी',
      icon: Icons.groups_rounded,
      iconColor: Color(0xFF5E35B1),
      iconBgColor: Color(0xFFEDE7F6),
      endpoint: '/v1/users/me/profiles/customer/activate',
    ),
    PersonaOption(
      key: 'nursery',
      title: 'Nursery',
      marathiTitle: 'रोपवाटिका (Nursery)',
      subtitle: 'प्रमाणित कलमे, फळझाडे, वनझाडे व भाजीपाला रोपे विक्री',
      icon: Icons.yard_rounded,
      iconColor: Color(0xFF2E7D32),
      iconBgColor: Color(0xFFE8F5E9),
      endpoint: '/v1/nursery/profile',
    ),
  ];

  static PersonaOption findByKey(String? key) {
    if (key == null || key.isEmpty) return allPersonas.first;
    final lower = key.toLowerCase();
    return allPersonas.firstWhere(
      (p) =>
          p.key.toLowerCase() == lower ||
          p.title.toLowerCase() == lower ||
          (lower.contains('transport') && p.key == 'transporter') ||
          (lower.contains('women') && p.key == 'womenShg') ||
          (lower.contains('vyapari') && p.key == 'seller') ||
          (lower.contains('equipment') && p.key == 'equipmentOwner') ||
          (lower.contains('teach') && p.key == 'instructor') ||
          (lower.contains('custom') && p.key == 'customer') ||
          (lower.contains('nurse') && p.key == 'nursery'),
      orElse: () => allPersonas.first,
    );
  }
}
