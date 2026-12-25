// ==========================================================================
// ECOSYSTEM HUB ROUTER (docs/01 §2.3)
// Maps All-Tools menu tile ids to their dedicated web-parity pages.
// Returns true when the tile is handled here; the caller falls back to the
// legacy feature sheet for tiles not yet rebuilt (Batch B/C/D).
// ==========================================================================

import 'package:flutter/material.dart';
import '../farmer/farm_diary_page.dart';
import 'ads_promotions_page.dart';
import 'agri_market_page.dart';
import 'agri_news_page.dart';
import 'ai_analysis_page.dart';
import 'ai_crop_scanner_page.dart';
import 'climate_page.dart';
import 'courses_page.dart';
import 'coins_rewards_page.dart';
import 'government_schemes_page.dart';
import 'invite_earn_page.dart';
import 'land_records_page.dart';
import 'profit_loss_page.dart';
import 'ratings_center_page.dart';
import 'saved_following_page.dart';

Widget? ecosystemPageFor(String toolId, {String lang = 'mr'}) => switch (toolId) {
      'shopping_mall' => AgriMarketPage(lang: lang),
      'courses' => CoursesPage(lang: lang),
      'climate_water' => ClimatePage(lang: lang),
      'govt_schemes' => GovernmentSchemesPage(lang: lang),
      'refer_earn' => InviteEarnPage(lang: lang),
      'satbara_land' => LandRecordsPage(lang: lang),
      'kisan_coins' => CoinsRewardsPage(lang: lang),
      'advertisement' => AdsPromotionsPage(lang: lang),
      'profit_loss' => ProfitLossPage(lang: lang),
      'news_audio' => AgriNewsPage(lang: lang),
      'ai_analytics' => AiAnalysisPage(lang: lang),
      // Ratings & Reviews (web /ratings parity) — All Tools tile for the six
      // transactional personas (2026-12-25); profile-menu entry stays too.
      'ratings_reviews' => RatingsCenterPage(lang: lang),
      // Ecosystem AI Crop Scanner (web /community/scan) — the farmer-menu AI
      // Doctor desk stays a separate page (web has both).
      'ai_scanner' => AiCropScannerPage(lang: lang),
      'diary' => FarmDiaryPage(lang: lang),
      _ => null,
    };

/// Pushes the dedicated ecosystem page for [toolId]. Returns false when the
/// tile has no dedicated page yet (caller shows the legacy sheet).
bool openEcosystemFeature(BuildContext context, String toolId, {String lang = 'mr'}) {
  final page = ecosystemPageFor(toolId, lang: lang);
  if (page == null) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  return true;
}

/// Direct entries for the profile-linked hubs (Ratings & Reviews,
/// Saved & Following) — they live in the profile menu, not the All-Tools grid.
void openRatingsCenter(BuildContext context, {String lang = 'mr'}) {
  Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => RatingsCenterPage(lang: lang)));
}

void openSavedFollowing(BuildContext context, {String lang = 'mr'}) {
  Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => SavedFollowingPage(lang: lang)));
}
