// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Enquiry Management
// 2026-12-23 (user decision): the whole backend-powered Enquiries console
// (list / respond / convert) is REMOVED and the page is a Coming Soon
// placeholder — the route, the All Services tile and the persona-menu entry
// stay, only the name shows with a highlighted "Coming Soon" (same pattern
// as the Agri Market catalog page). NOTE: buyer-side enquiry creation has
// no surface anywhere yet (gapmodule0 #57), so the list could only ever be
// empty; the page returns when the marketplace launches.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../farmer/farmer_page_common.dart';

class AmsEnquiriesPage extends StatelessWidget {
  final String lang;
  const AmsEnquiriesPage({super.key, this.lang = 'en'});

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      lang: lang,
      title: trLang(lang, 'Enquiry Management', 'पूछताछ प्रबंधन', 'चौकशी व्यवस्थापन'),
      subtitle: trLang(lang, 'Buyer enquiries on your products', 'आपके प्रोडक्ट पर खरीदार पूछताछ', 'तुमच्या प्रोडक्टवरील खरेदीदार चौकशी'),
      icon: Icons.help_outline_rounded,
      iconColor: const Color(0xFFF57C00),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Column(
          children: [
            const Icon(Icons.help_outline_rounded, size: 34, color: Color(0xFFF57C00)),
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
                  'Enquiry Management will appear here once the marketplace launches.',
                  'मार्केटप्लेस शुरू होते ही पूछताछ प्रबंधन यहां दिखेगा।',
                  'मार्केटप्लेस सुरू होताच चौकशी व्यवस्थापन येथे दिसेल.',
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
