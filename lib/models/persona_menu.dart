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
    // Woman Hub Menu
    'womenShg': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'My Business & Management', icon: Icons.business_center_rounded, endpoint: '/v1/women/businesses'),
      PersonaMenuItem(title: 'Kitchen Garden Planner', icon: Icons.yard_rounded),
      PersonaMenuItem(title: 'Home Enterprise Income', icon: Icons.savings_rounded),
      PersonaMenuItem(title: 'Requirements / Demand Board', icon: Icons.campaign_rounded, endpoint: '/v1/women-hub/businesses'),
      PersonaMenuItem(title: 'My Orders & Track', icon: Icons.receipt_long_rounded, endpoint: '/v1/women/businesses/orders'),
      PersonaMenuItem(title: 'My Seller Store', icon: Icons.storefront_rounded),
      PersonaMenuItem(title: 'Discover Woman Hub Businesses', icon: Icons.travel_explore_rounded, endpoint: '/v1/women-hub/businesses'),
      PersonaMenuItem(title: 'Business Profile / Store', icon: Icons.badge_rounded),
      PersonaMenuItem(title: 'Post Buy Demand', icon: Icons.add_shopping_cart_rounded),
      PersonaMenuItem(title: 'Post Requirement', icon: Icons.post_add_rounded),
      PersonaMenuItem(title: 'Chat', icon: Icons.chat_rounded),
    ],

    // Agri Market Seller Menu
    'seller': [
      PersonaMenuItem(title: 'Seller Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'Seller Profile & Shop KYC', icon: Icons.verified_user_rounded, endpoint: '/v1/seller/profile'),
      PersonaMenuItem(title: 'My Products / Inventory', icon: Icons.inventory_2_rounded, endpoint: '/v1/seller/procurement'),
      PersonaMenuItem(title: 'Stock Management', icon: Icons.warehouse_rounded),
      PersonaMenuItem(title: 'Orders Received', icon: Icons.receipt_long_rounded, endpoint: '/v1/seller/sales'),
      PersonaMenuItem(title: 'Offers & Discounts', icon: Icons.local_offer_rounded),
      PersonaMenuItem(title: 'Enquiry Management', icon: Icons.mark_chat_unread_rounded),
      PersonaMenuItem(title: 'Quotation Management', icon: Icons.request_quote_rounded),
      PersonaMenuItem(title: 'Bulk Pricing & Product Variants', icon: Icons.price_change_rounded, endpoint: '/v1/seller/rates'),
      PersonaMenuItem(title: 'Sales Reports', icon: Icons.bar_chart_rounded, endpoint: '/v1/seller/settlements'),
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
    ],

    // Agri Vyapari Menu
    'vyapari': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'Find Produce', icon: Icons.search_rounded, endpoint: '/v1/market/lots/browse'),
      PersonaMenuItem(title: 'Post Requirement', icon: Icons.post_add_rounded, endpoint: '/v1/broker/buyer-requirements'),
      PersonaMenuItem(title: 'My Connections', icon: Icons.people_alt_rounded),
      PersonaMenuItem(title: 'Mandi Prices', icon: Icons.storefront_rounded, endpoint: '/v1/mandi/vyapari-rates'),
    ],

    // Equipment Owner Menu
    'equipmentOwner': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: 'My Equipment', icon: Icons.agriculture_rounded, endpoint: '/v1/equipment/owner/fleet'),
      PersonaMenuItem(title: 'Equipment Schedule', icon: Icons.calendar_month_rounded, endpoint: '/v1/equipment/{equipment_id}/slots'),
      PersonaMenuItem(title: 'Booking Request', icon: Icons.assignment_rounded, endpoint: '/v1/equipment/my-bookings'),
      PersonaMenuItem(title: 'Progress Status', icon: Icons.pending_actions_rounded),
    ],

    // Milk Vendor Menu
    'milkVendor': [
      PersonaMenuItem(title: 'Dashboard', icon: Icons.dashboard_rounded),
      PersonaMenuItem(title: "Today's Schedule", icon: Icons.today_rounded, endpoint: '/v1/milk-vendor/today'),
      PersonaMenuItem(title: 'Clients', icon: Icons.groups_rounded, endpoint: '/v1/milk-vendor/clients'),
      PersonaMenuItem(title: 'Bills & Payments', icon: Icons.payments_rounded, endpoint: '/v1/milk-vendor/bills'),
      PersonaMenuItem(title: 'Milk and Rates', icon: Icons.local_drink_rounded, endpoint: '/v1/milk-vendor/rates'),
      PersonaMenuItem(title: 'Punch Sheet', icon: Icons.fact_check_rounded, endpoint: '/v1/milk-vendor/deliveries'),
      PersonaMenuItem(title: 'Customer Passbook', icon: Icons.menu_book_rounded),
      PersonaMenuItem(title: 'Monthly Billing and Pay', icon: Icons.calendar_month_rounded, endpoint: '/v1/milk-vendor/bills'),
      PersonaMenuItem(title: 'Delivery Analytics', icon: Icons.bar_chart_rounded, endpoint: '/v1/milk-vendor/analytics'),
    ],

    // Gurukul Instructor Menu
    'instructor': [
      PersonaMenuItem(title: 'Academic Studio', icon: Icons.school_rounded, endpoint: '/v1/courses/mine'),
      PersonaMenuItem(title: 'Course Builder', icon: Icons.build_rounded, endpoint: '/v1/courses'),
      PersonaMenuItem(title: 'Batches & Questions', icon: Icons.quiz_rounded, endpoint: '/v1/courses/my-questions'),
    ],
  };

  static List<PersonaMenuItem> forKey(String key) => menus[key] ?? const [];
}
