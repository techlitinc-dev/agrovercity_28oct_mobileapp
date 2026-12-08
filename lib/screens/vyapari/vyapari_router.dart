// ==========================================================================
// AGRI VYAPARI ROUTER (docs/07) — maps the persona-menu tiles to the
// dedicated web-parity pages. Returns true when handled.
// ==========================================================================

import 'package:flutter/material.dart';
import 'find_produce_page.dart';
import 'mandi_prices_page.dart';
import 'my_connections_page.dart';
import 'post_requirement_page.dart';
import 'profile_verification_page.dart';
import 'vyapari_dashboard_page.dart';

bool openVyapariFeature(BuildContext context, String tileTitle, {String lang = 'en'}) {
  final page = switch (tileTitle) {
    'Dashboard' => VyapariDashboardPage(lang: lang),
    'Find Produce' => FindProducePage(lang: lang),
    'Post Requirement' => PostRequirementPage(lang: lang),
    'My Connections' => VyapariConnectionsPage(lang: lang),
    'Mandi Prices' => VyapariMandiPricesPage(lang: lang),
    'Profile & Verification' => ProfileVerificationPage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
