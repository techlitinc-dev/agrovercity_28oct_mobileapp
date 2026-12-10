// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Customer Passbook
// Web parity: /milkSeller/clients — the website renders the SAME
// MilkSellerDesk (Clients · Deliveries · Bills · Analytics) at all four
// desk routes, differing only in title and starting tab. This route's
// title is "Customer Passbook" and it opens on the Clients tab
// ("Delivery Clients (N)" + Add client). The old standalone ledger was
// retired with this parity move (per-client deliveries/payments remain
// visible via the desk's Deliveries tab and Bills tab).
// ==========================================================================

import 'package:flutter/material.dart';
import 'punch_sheet_page.dart';

class CustomerPassbookPage extends StatelessWidget {
  final String lang;
  const CustomerPassbookPage({super.key, this.lang = 'en'});

  @override
  Widget build(BuildContext context) {
    return MilkPunchSheetPage(
      lang: lang,
      titleEn: 'Customer Passbook',
      titleHi: 'ग्राहक पासबुक',
      titleMr: 'ग्राहक पासबुक',
      initialTab: 0,
    );
  }
}
