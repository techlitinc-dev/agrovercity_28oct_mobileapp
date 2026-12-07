// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Agri Market (Krishi Mall)
// Web parity: /mall (KrishiMallCatalogView.tsx) — the catalog is not
// launched on the web either: a single "Coming Soon" placeholder. Cart /
// wishlist / orders stay reachable (web keeps those routes live), so the
// page links to the app's Orders and Wishlist pages.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../farmer/farmer_page_common.dart';
import 'mall_orders_page.dart';
import 'mall_wishlist_page.dart';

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
        'Krishi Mall — product catalog, cart & orders',
        'कृषि मॉल — प्रोडक्ट कैटलॉग, कार्ट और ऑर्डर',
        'कृषी मॉल — प्रोडक्ट कॅटलॉग, कार्ट व ऑर्डर',
      ),
      icon: Icons.shopping_bag_rounded,
      iconColor: const Color(0xFF1E7B44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Web KrishiMallCatalogView verbatim placeholder.
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                const Icon(Icons.shopping_bag_rounded, size: 34, color: Color(0xFF059669)),
                const SizedBox(height: 10),
                Text(
                  trLang(lang, 'Coming Soon', 'जल्द आ रहा है', 'लवकरच येत आहे'),
                  style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
              ],
            ),
          ),
          // Live sub-surfaces the web keeps reachable via direct links.
          farmerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  trLang(lang, 'Already available', 'पहले से उपलब्ध', 'आधीच उपलब्ध'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => MallOrdersPage(lang: lang))),
                  icon: const Icon(Icons.receipt_long_rounded, size: 15),
                  label: Text(trLang(lang, 'My Orders', 'मेरे ऑर्डर', 'माझ्या ऑर्डर')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1E7B44),
                    side: const BorderSide(color: Color(0xFFA7F3D0)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => MallWishlistPage(lang: lang))),
                  icon: const Icon(Icons.favorite_outline_rounded, size: 15),
                  label: Text(trLang(lang, 'My Wishlist', 'मेरी विशलिस्ट', 'माझी विशलिस्ट')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1E7B44),
                    side: const BorderSide(color: Color(0xFFA7F3D0)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
