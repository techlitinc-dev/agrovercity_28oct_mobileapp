import 'package:flutter/material.dart';

class PersonaMenuItem {
  final String title;
  final IconData icon;
  final String endpoint;

  const PersonaMenuItem({
    required this.title,
    required this.icon,
    this.endpoint = '',
  });
}

/// Persona-specific menus from `finalized_app_features.xlsx`.
/// Keys match [PersonaOption.key]. Farmer is excluded — it has its own
/// landing screen. Stub level: tiles are placeholders, no functionality yet.
class PersonaMenu {
  static const Map<String, List<PersonaMenuItem>> menus = {
    // Woman Hub Menu — canonical web sidebar (docs/13 §8, mainfeatures §3.7).
    // Out-of-scope stubs (demand board, orders, store, chat…) removed per
    // docs/03 — they are not active on the web frontend.
    'womenShg': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'My Business & Management', icon: Icons.business_center_rounded, endpoint: '/v1/women/businesses'),
      PersonaMenuItem(title: 'Kitchen Garden Planner', icon: Icons.yard_rounded),
      PersonaMenuItem(title: 'Home Enterprise Income', icon: Icons.savings_rounded),
    ],

    // Agri Market Seller Menu
    // Agri Market Seller Menu — canonical web sidebar (docs/13 §9,
    // mainfeatures §3.8): 8 sidebar items + 4 routed extras.
    'agriMarketSeller': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'Shop Profile', icon: Icons.storefront_rounded, endpoint: '/v1/agri-market-seller/shop'),
      PersonaMenuItem(title: 'My Products', icon: Icons.inventory_2_rounded, endpoint: '/v1/agri-market-seller/products'),
      PersonaMenuItem(title: 'Stock Management', icon: Icons.warehouse_rounded, endpoint: '/v1/agri-market-seller/stock'),
      PersonaMenuItem(title: 'Orders Received', icon: Icons.receipt_long_rounded, endpoint: '/v1/agri-market-seller/orders'),
      PersonaMenuItem(title: 'Enquiry Management', icon: Icons.help_outline_rounded, endpoint: '/v1/agri-market-seller/enquiries'),
      PersonaMenuItem(title: 'Quotation Management', icon: Icons.request_quote_rounded, endpoint: '/v1/agri-market-seller/quotations'),
      PersonaMenuItem(title: 'Offers & Discounts', icon: Icons.local_offer_rounded, endpoint: '/v1/agri-market-seller/coupons'),
      PersonaMenuItem(title: 'Earnings', icon: Icons.payments_rounded, endpoint: '/v1/agri-market-seller/earnings'),
      PersonaMenuItem(title: 'Reviews', icon: Icons.star_outline_rounded, endpoint: '/v1/agri-market-seller/reviews'),
      PersonaMenuItem(title: 'Reports', icon: Icons.bar_chart_rounded, endpoint: '/v1/agri-market-seller/reports/sales'),
      PersonaMenuItem(title: 'Insights', icon: Icons.insights_rounded, endpoint: '/v1/agri-market-seller/insights'),
    ],


    // Farm Landlord Menu
    'landlord': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded, endpoint: '/v1/land/summary'),
      PersonaMenuItem(title: 'Post Land Request', icon: Icons.post_add_rounded, endpoint: '/v1/land/listings'),
      PersonaMenuItem(title: 'Land Verification', icon: Icons.verified_rounded, endpoint: '/v1/land/listings/{listing_id}/verify-documents'),
      PersonaMenuItem(title: 'Requirement Requests', icon: Icons.inbox_rounded, endpoint: '/v1/land/requirements/browse'),
      PersonaMenuItem(title: 'My Connections', icon: Icons.people_alt_rounded, endpoint: '/v1/land/leads'),
    ],

    // Transporter Menu
    'transporter': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'Vehicles and Drivers', icon: Icons.local_shipping_rounded, endpoint: '/v1/transport/vehicles/my'),
      PersonaMenuItem(title: 'Booking Requests', icon: Icons.assignment_rounded, endpoint: '/v1/transport/bookings'),
      PersonaMenuItem(title: 'My Connections', icon: Icons.people_alt_rounded, endpoint: '/v1/chat/rooms'),
    ],

    // Agri Vyapari Menu (canonical persona key `seller` — docs/07; the
    // roster's `vyapari` key is the removed-v2 broker persona, gapmodule0 §2)
    'seller': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'Find Produce', icon: Icons.search_rounded, endpoint: '/v1/market/lots/browse'),
      PersonaMenuItem(title: 'Post Requirement', icon: Icons.post_add_rounded, endpoint: '/v1/broker/buyer-requirements'),
      PersonaMenuItem(title: 'My Connections', icon: Icons.people_alt_rounded, endpoint: '/v1/broker/leads'),
      PersonaMenuItem(title: 'Mandi Prices', icon: Icons.storefront_rounded, endpoint: '/v1/mandi/vyapari-rates'),
      PersonaMenuItem(title: 'Profile & Verification', icon: Icons.verified_user_rounded, endpoint: '/v1/seller/profile'),
    ],

    // Equipment Owner Menu
    'equipmentOwner': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'My Equipment', icon: Icons.agriculture_rounded, endpoint: '/v1/equipment/owner/fleet'),
      PersonaMenuItem(title: 'Equipment Schedule', icon: Icons.calendar_month_rounded, endpoint: '/v1/equipment/{equipment_id}/slots'),
      PersonaMenuItem(title: 'Booking Request', icon: Icons.assignment_rounded, endpoint: '/v1/equipment/my-bookings'),
      PersonaMenuItem(title: 'Progress Status', icon: Icons.pending_actions_rounded),
    ],

    // Milk Vendor Menu (docs/09 canonical docs/13 §7 labels)
    'milkVendor': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'Todays Schedule', icon: Icons.event_note_rounded, endpoint: '/v1/milk-vendor/today'),
      PersonaMenuItem(title: 'Clients', icon: Icons.people_alt_rounded, endpoint: '/v1/milk-vendor/clients'),
      PersonaMenuItem(title: 'Bills & Payments', icon: Icons.receipt_long_rounded, endpoint: '/v1/milk-vendor/bills'),
      PersonaMenuItem(title: 'Milk and Rates', icon: Icons.price_change_rounded, endpoint: '/v1/milk-vendor/rates'),
      PersonaMenuItem(title: 'Punch Sheet', icon: Icons.edit_note_rounded, endpoint: '/v1/milk-vendor/deliveries'),
      PersonaMenuItem(title: 'Customer Passbook', icon: Icons.menu_book_rounded, endpoint: '/v1/milk-vendor/clients'),
      PersonaMenuItem(title: 'Monthly Billing and Pay', icon: Icons.calculate_rounded, endpoint: '/v1/milk-vendor/bills'),
      PersonaMenuItem(title: 'Delivery Analytics', icon: Icons.insights_rounded, endpoint: '/v1/milk-seller/analytics'),
    ],

    // Gurukul Instructor Menu
    // Gurukul Instructor Menu (docs/10 canonical docs/13 §10 labels)
    'instructor': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'Academic Studio', icon: Icons.auto_awesome_motion_rounded),
      PersonaMenuItem(title: 'Course Builder', icon: Icons.construction_rounded),
      PersonaMenuItem(title: 'Batches & Questions', icon: Icons.quiz_rounded),
      PersonaMenuItem(title: 'Enrollment Requests', icon: Icons.how_to_reg_rounded),
      PersonaMenuItem(title: 'Students Roster', icon: Icons.groups_rounded),
      PersonaMenuItem(title: 'Teacher Chat', icon: Icons.forum_rounded),
      PersonaMenuItem(title: 'Batches', icon: Icons.groups_outlined),
      PersonaMenuItem(title: 'Assignments', icon: Icons.assignment_rounded),
      PersonaMenuItem(title: 'Certificates', icon: Icons.workspace_premium_rounded),
    ],
  };

  static List<PersonaMenuItem> forKey(String key) => menus[key] ?? const [];
}
