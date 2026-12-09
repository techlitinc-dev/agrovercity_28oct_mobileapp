// ==========================================================================
// MILK VENDOR ROUTER (docs/09) — maps the persona-menu tiles to the
// dedicated web-parity pages. Returns true when handled.
// ==========================================================================

import 'package:flutter/material.dart';
import 'customer_passbook_page.dart';
import 'milk_analytics_page.dart';
import 'milk_and_rates_page.dart';
import 'milk_bills_page.dart';
import 'milk_clients_page.dart';
import 'milk_dashboard_page.dart';
import 'monthly_billing_page.dart';
import 'punch_sheet_page.dart';
import 'todays_schedule_page.dart';

bool openMilkVendorFeature(BuildContext context, String tileTitle, {String lang = 'en'}) {
  final page = switch (tileTitle) {
    'Dashboard' => MilkDashboardPage(lang: lang),
    'Todays Schedule' => TodaysSchedulePage(lang: lang),
    'Clients' => MilkClientsPage(lang: lang),
    'Bills & Payments' => MilkBillsPage(lang: lang),
    'Milk and Rates' => MilkAndRatesPage(lang: lang),
    'Punch Sheet' => MilkPunchSheetPage(lang: lang),
    'Customer Passbook' => CustomerPassbookPage(lang: lang),
    'Monthly Billing and Pay' => MonthlyBillingPage(lang: lang),
    'Delivery Analytics' => MilkAnalyticsPage(lang: lang),
    _ => null,
  };
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}
