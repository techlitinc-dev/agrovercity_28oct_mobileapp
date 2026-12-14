// ==========================================================================
// FARM LANDLORD ROUTER (docs/05) — maps the persona-menu tiles to the
// dedicated web-parity pages. Returns true when handled.
// (Land Verification removed 2026-12-14 — a routed extra on the web, not a
// sidebar menu item; the app now mirrors the 4-item web menu.)
// ==========================================================================

import 'package:flutter/material.dart';
import 'landlord_dashboard_page.dart';
import 'my_connections_page.dart';
import 'post_land_request_page.dart';
import 'requirement_requests_page.dart';

bool openLandlordFeature(BuildContext context, String tileTitle, {String lang = 'mr'}) {
  final page = switch (tileTitle) {
    'Dashboard' => LandlordDashboardPage(lang: lang),
    'Post Land Request' => PostLandRequestPage(lang: lang),
    'Requirement Requests' => RequirementRequestsPage(lang: lang),
    'My Connections' => LandlordConnectionsPage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
