// ==========================================================================
// TRANSPORTER ROUTER (docs/06) — maps the persona-menu tiles to the
// dedicated web-parity pages. Returns true when handled.
// Phase 1 (2026-12-08): Dashboard + Vehicles and Drivers.
// Phase 2 (2026-12-08): Booking Requests + My Connections.
// ==========================================================================

import 'package:flutter/material.dart';
import 'booking_requests_page.dart';
import 'my_connections_page.dart';
import 'transporter_dashboard_page.dart';
import 'vehicles_drivers_page.dart';

bool openTransporterFeature(BuildContext context, String tileTitle, {String lang = 'en'}) {
  final page = switch (tileTitle) {
    'Dashboard' => TransporterDashboardPage(lang: lang),
    'Vehicles and Drivers' => TransporterVehiclesPage(lang: lang),
    'Booking Requests' => TransporterBookingRequestsPage(lang: lang),
    'My Connections' => TransporterConnectionsPage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
