// ==========================================================================
// FARM LANDLORD ROUTER (docs/05) — maps the persona-menu tiles to the
// dedicated web-parity pages. Returns true when handled.
// ==========================================================================

import 'package:flutter/material.dart';
import 'land_verification_page.dart';
import 'landlord_dashboard_page.dart';
import 'my_connections_page.dart';
import 'post_land_request_page.dart';
import 'requirement_requests_page.dart';

bool openLandlordFeature(BuildContext context, String tileTitle, {String lang = 'mr'}) {
  final page = switch (tileTitle) {
    'Dashboard' => LandlordDashboardPage(lang: lang),
    'Post Land Request' => PostLandRequestPage(lang: lang),
    'Land Verification' => LandVerificationPage(lang: lang),
    'Requirement Requests' => RequirementRequestsPage(lang: lang),
    'My Connections' => LandlordConnectionsPage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
