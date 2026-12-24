// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Orders Received
// 2026-12-23 (user decision): the whole backend-powered Orders console is
// REMOVED and the page is a Coming Soon placeholder — the route, the All
// Services tile and the persona-menu entry stay, only the name shows with a
// highlighted "Coming Soon" (same pattern as the Agri Market catalog page).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../farmer/farmer_page_common.dart';

class AmsOrdersPage extends StatelessWidget {
  final String lang;
  const AmsOrdersPage({super.key, this.lang = 'en'});

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      lang: lang,
      title: trLang(lang, 'Orders Received', 'प्राप्त ऑर्डर', 'मिळालेली ऑर्डर्स'),
      subtitle: trLang(lang, 'Buyer orders for your shop', 'आपकी दुकान के खरीदार ऑर्डर', 'तुमच्या दुकानाच्या खरेदीदार ऑर्डर्स'),
      icon: Icons.receipt_long_rounded,
      iconColor: const Color(0xFFF57C00),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Column(
          children: [
            const Icon(Icons.receipt_long_rounded, size: 34, color: Color(0xFFF57C00)),
            const SizedBox(height: 10),
            Text(
              trLang(lang, 'Coming Soon', 'जल्द आ रहा है', 'लवकरच येत आहे'),
              style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                trLang(
                  lang,
                  'Orders Received will appear here once the marketplace launches.',
                  'मार्केटप्लेस शुरू होते ही प्राप्त ऑर्डर यहां दिखेंगे।',
                  'मार्केटप्लेस सुरू होताच मिळालेली ऑर्डर्स येथे दिसतील.',
                ),
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
