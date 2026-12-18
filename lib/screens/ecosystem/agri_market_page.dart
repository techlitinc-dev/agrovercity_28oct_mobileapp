// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Agri Market (Krishi Mall)
// Web parity: /mall (KrishiMallCatalogView.tsx) — the catalog is not
// launched on the web either: a single "Coming Soon" placeholder.
// 2026-12-18 (user decision): the page shows ONLY the Coming Soon state —
// the "Already available" card with My Orders / My Wishlist entries and
// the MallOrdersPage / MallWishlistPage surfaces were removed entirely
// (pages, dev routes /mall-orders + /mall-wishlist included).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../farmer/farmer_page_common.dart';

class AgriMarketPage extends StatelessWidget {
  final String lang;
  const AgriMarketPage({super.key, this.lang = 'en'});

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      lang: lang,
      title: trLang(lang, 'Agri Market', 'एग्री मार्केट', 'ॲग्री मार्केट'),
      subtitle: trLang(
        lang,
        'Krishi Mall — product catalog',
        'कृषि मॉल — प्रोडक्ट कैटलॉग',
        'कृषी मॉल — प्रोडक्ट कॅटलॉग',
      ),
      icon: Icons.shopping_bag_rounded,
      iconColor: const Color(0xFF1E7B44),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Column(
          children: [
            const Icon(Icons.shopping_bag_rounded,
                size: 34, color: Color(0xFF059669)),
            const SizedBox(height: 10),
            Text(
              trLang(lang, 'Coming Soon', 'जल्द आ रहा है', 'लवकरच येत आहे'),
              style: GoogleFonts.inter(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A)),
            ),
          ],
        ),
      ),
    );
  }
}
