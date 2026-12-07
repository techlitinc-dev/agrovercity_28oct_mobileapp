// ==========================================================================
// AGRI MARKET SELLER ROUTER (docs/04) — maps the persona-menu tiles to the
// dedicated web-parity pages. Returns true when handled.
// ==========================================================================

import 'package:flutter/material.dart';
import 'ams_coupons_page.dart';
import 'ams_dashboard_page.dart';
import 'ams_earnings_page.dart';
import 'ams_enquiries_page.dart';
import 'ams_insights_page.dart';
import 'ams_orders_page.dart';
import 'ams_products_page.dart';
import 'ams_quotations_page.dart';
import 'ams_reports_page.dart';
import 'ams_reviews_page.dart';
import 'ams_shop_profile_page.dart';
import 'ams_stock_page.dart';

bool openAmsFeature(BuildContext context, String tileTitle, {String lang = 'mr'}) {
  final page = switch (tileTitle) {
    'Dashboard' => AmsDashboardPage(lang: lang),
    'Shop Profile' => AmsShopProfilePage(lang: lang),
    'My Products' => AmsProductsPage(lang: lang),
    'Stock Management' => AmsStockPage(lang: lang),
    'Orders Received' => AmsOrdersPage(lang: lang),
    'Enquiry Management' => AmsEnquiriesPage(lang: lang),
    'Quotation Management' => AmsQuotationsPage(lang: lang),
    'Offers & Discounts' => AmsCouponsPage(lang: lang),
    'Earnings' => AmsEarningsPage(lang: lang),
    'Reviews' => AmsReviewsPage(lang: lang),
    'Reports' => AmsReportsPage(lang: lang),
    'Insights' => AmsInsightsPage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
