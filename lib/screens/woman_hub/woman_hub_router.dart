// ==========================================================================
// WOMAN HUB ROUTER (docs/03) — maps the persona-menu tiles to the dedicated
// web-parity pages. Returns true when handled; the caller falls back to the
// legacy "Coming Soon" sheet.
// ==========================================================================

import 'package:flutter/material.dart';
import 'enterprise_income_page.dart';
import 'garden_planner_page.dart';
import 'my_businesses_page.dart';
import 'woman_hub_dashboard_page.dart';

bool openWomanHubFeature(BuildContext context, String tileTitle, {String lang = 'mr'}) {
  final page = switch (tileTitle) {
    'Dashboard' => WomanHubDashboardPage(lang: lang),
    'My Business & Management' => MyBusinessesPage(lang: lang),
    'Kitchen Garden Planner' => GardenPlannerPage(lang: lang),
    'Home Enterprise Income' => EnterpriseIncomePage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
