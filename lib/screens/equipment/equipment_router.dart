// ==========================================================================
// EQUIPMENT OWNER ROUTER (docs/08) — maps the persona-menu tiles to the
// dedicated web-parity pages. Returns true when handled.
// ==========================================================================

import 'package:flutter/material.dart';
import 'booking_requests_page.dart';
import 'equipment_chat_page.dart';
import 'equipment_dashboard_page.dart';
import 'equipment_schedule_page.dart';
import 'my_equipment_page.dart';
import 'progress_status_page.dart';

bool openEquipmentOwnerFeature(BuildContext context, String tileTitle, {String lang = 'en'}) {
  final page = switch (tileTitle) {
    'Dashboard' => EquipmentDashboardPage(lang: lang),
    'My Equipment' => MyEquipmentPage(lang: lang),
    'Equipment Schedule' => EquipmentSchedulePage(lang: lang),
    'Booking Request' => EquipmentBookingRequestsPage(lang: lang),
    'Progress Status' => EquipmentProgressStatusPage(lang: lang),
    'My Chat' || 'Chat' => EquipmentChatPage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
