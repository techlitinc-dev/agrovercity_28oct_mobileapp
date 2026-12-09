import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'models/user_model.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/farmer_landing_screen.dart';
import 'screens/user_profile_screen.dart';
import 'screens/profile/user_details_screen.dart';
import 'screens/profile/edit_profile_screen.dart';
import 'screens/settings/permissions_settings_page.dart';
import 'screens/ecosystem/ads_promotions_page.dart';
import 'screens/ecosystem/agri_market_page.dart';
import 'screens/ecosystem/agri_news_page.dart';
import 'screens/ecosystem/ai_analysis_page.dart';
import 'screens/ecosystem/ai_crop_scanner_page.dart';
import 'screens/ecosystem/climate_page.dart';
import 'screens/ecosystem/courses_page.dart';
import 'screens/ecosystem/coins_rewards_page.dart';
import 'screens/ecosystem/government_schemes_page.dart';
import 'screens/ecosystem/invite_earn_page.dart';
import 'screens/ecosystem/land_records_page.dart';
import 'screens/ecosystem/mall_orders_page.dart';
import 'screens/ecosystem/mall_wishlist_page.dart';
import 'screens/ecosystem/profit_loss_page.dart';
import 'screens/ecosystem/ratings_center_page.dart';
import 'screens/ecosystem/saved_following_page.dart';
import 'screens/ecosystem/tree_plantation_page.dart';
import 'screens/agri_market_seller/ams_coupons_page.dart';
import 'screens/agri_market_seller/ams_dashboard_page.dart';
import 'screens/agri_market_seller/ams_earnings_page.dart';
import 'screens/agri_market_seller/ams_enquiries_page.dart';
import 'screens/agri_market_seller/ams_insights_page.dart';
import 'screens/landlord/land_verification_page.dart';
import 'screens/landlord/landlord_dashboard_page.dart';
import 'screens/landlord/my_connections_page.dart';
import 'screens/landlord/post_land_request_page.dart';
import 'screens/landlord/requirement_requests_page.dart';
import 'screens/transporter/booking_requests_page.dart';
import 'screens/transporter/my_connections_page.dart';
import 'screens/transporter/transporter_dashboard_page.dart';
import 'screens/transporter/vehicles_drivers_page.dart';
import 'screens/vyapari/find_produce_page.dart';
import 'screens/vyapari/mandi_prices_page.dart';
import 'screens/vyapari/my_connections_page.dart';
import 'screens/vyapari/post_requirement_page.dart';
import 'screens/vyapari/profile_verification_page.dart';
import 'screens/vyapari/vyapari_dashboard_page.dart';
import 'screens/equipment/booking_requests_page.dart';
import 'screens/equipment/equipment_dashboard_page.dart';
import 'screens/equipment/equipment_schedule_page.dart';
import 'screens/equipment/my_equipment_page.dart';
import 'screens/equipment/progress_status_page.dart';
import 'screens/milk_vendor/customer_passbook_page.dart';
import 'screens/milk_vendor/milk_analytics_page.dart';
import 'screens/milk_vendor/milk_and_rates_page.dart';
import 'screens/milk_vendor/milk_bills_page.dart';
import 'screens/milk_vendor/milk_clients_page.dart';
import 'screens/milk_vendor/milk_dashboard_page.dart';
import 'screens/milk_vendor/monthly_billing_page.dart';
import 'screens/milk_vendor/punch_sheet_page.dart';
import 'screens/milk_vendor/todays_schedule_page.dart';
import 'screens/instructor/academic_studio_page.dart';
import 'screens/instructor/batches_questions_page.dart';
import 'screens/instructor/course_builder_page.dart';
import 'screens/instructor/enrollment_requests_page.dart';
import 'screens/instructor/instructor_dashboard_page.dart';
import 'screens/instructor/instructor_tools_pages.dart';
import 'screens/instructor/students_roster_page.dart';
import 'screens/instructor/teacher_chat_rooms_page.dart';
import 'screens/agri_market_seller/ams_orders_page.dart';
import 'screens/agri_market_seller/ams_products_page.dart';
import 'screens/agri_market_seller/ams_quotations_page.dart';
import 'screens/agri_market_seller/ams_reports_page.dart';
import 'screens/agri_market_seller/ams_reviews_page.dart';
import 'screens/agri_market_seller/ams_shop_profile_page.dart';
import 'screens/agri_market_seller/ams_stock_page.dart';
import 'screens/woman_hub/enterprise_income_page.dart';
import 'screens/woman_hub/garden_planner_page.dart';
import 'screens/woman_hub/my_businesses_page.dart';
import 'screens/woman_hub/woman_hub_dashboard_page.dart';
import 'screens/profile/document_vault_screen.dart';
import 'screens/menu_screen.dart';
import 'screens/profile_switcher_screen.dart';
import 'screens/live_data_screen.dart';
import 'widgets/farmer_all_services_modals.dart';
import 'screens/farmer/farmer_cockpit_page.dart';
import 'screens/farmer/my_crops_page.dart';
import 'screens/farmer/ai_crop_plan_page.dart';
import 'screens/farmer/ai_crop_doctor_page.dart';
import 'screens/farmer/mandi_prices_page.dart' as farmer_mandi;
import 'screens/farmer/my_produce_page.dart';
import 'screens/farmer/rent_machinery_page.dart';
import 'screens/farmer/vyapari_requirements_page.dart';
import 'screens/farmer/rent_land_page.dart';
import 'screens/farmer/my_connections_page.dart';
import 'screens/farmer/book_vehicle_page.dart';
import 'screens/farmer/farm_diary_page.dart';
import 'theme/app_colors.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // NOTE: no auth warm-up here. Creating/ensuring a session before the splash
  // would persist a login on fresh installs and break first-launch routing
  // (splash -> register). Sessions are created only by login/registration;
  // the splash routes purely from what is already stored.
  runApp(const AgrovercityApp());
}

class AgrovercityApp extends StatelessWidget {
  final UserModel? initialUser;

  const AgrovercityApp({super.key, this.initialUser});

  /// Blank skeleton for direct-access preview routes — never a fabricated
  /// profile; real data loads from the API once a session exists.
  UserModel get _defaultUser =>
      initialUser ??
      UserModel(id: '', name: '', phone: '', activeProfile: 'farmer');

  Widget _buildScreenForRoute(String routeName) {
    final uri = Uri.parse(routeName);
    final path = uri.path;

    switch (path) {
      case '/profile':
      case '/user-profile':
        return UserProfileScreen(user: _defaultUser);
      case '/user-details':
        return UserDetailsScreen(initialUser: _defaultUser);
      case '/edit-profile':
        return EditProfileScreen(user: _defaultUser);
      case '/ratings-reviews':
        return const RatingsCenterPage(lang: 'mr');
      case '/saved-following':
        return const SavedFollowingPage(lang: 'mr');
      case '/refer-earn':
      case '/invite-earn':
        return const InviteEarnPage(lang: 'mr');
      case '/climate':
        return const ClimatePage(lang: 'mr');
      case '/government-schemes':
      case '/schemes':
        return const GovernmentSchemesPage(lang: 'mr');
      case '/land-records':
      case '/my-land-records':
        return const LandRecordsPage(lang: 'mr');
      case '/coins':
      case '/coins-rewards':
        return const CoinsRewardsPage(lang: 'mr');
      case '/tree-plantation':
        return const TreePlantationPage(lang: 'mr');
      case '/ads':
      case '/ads-promotions':
        return const AdsPromotionsPage(lang: 'mr');
      case '/pnl':
      case '/profit-loss':
        return const ProfitLossPage(lang: 'mr');
      case '/news':
      case '/agri-news':
        return const AgriNewsPage(lang: 'mr');
      case '/ai-analysis':
        return const AiAnalysisPage(lang: 'mr');
      case '/ai-scanner':
      case '/crop-scanner':
        return const AiCropScannerPage(lang: 'mr');
      case '/agri-market':
      case '/mall':
        return const AgriMarketPage(lang: 'mr');
      case '/mall-orders':
        return const MallOrdersPage(lang: 'mr');
      case '/mall-wishlist':
        return const MallWishlistPage(lang: 'mr');
      case '/courses':
      case '/academy':
        return const CoursesPage(lang: 'mr');
      case '/woman-hub':
        return const WomanHubDashboardPage(lang: 'mr');
      case '/wh-businesses':
        return const MyBusinessesPage(lang: 'mr');
      case '/wh-garden':
        return const GardenPlannerPage(lang: 'mr');
      case '/wh-enterprise':
        return const EnterpriseIncomePage(lang: 'mr');
      case '/ams':
      case '/ams-dashboard':
        return const AmsDashboardPage(lang: 'mr');
      case '/ams-shop':
        return const AmsShopProfilePage(lang: 'mr');
      case '/ams-products':
        return const AmsProductsPage(lang: 'mr');
      case '/ams-stock':
        return const AmsStockPage(lang: 'mr');
      case '/ams-orders':
        return const AmsOrdersPage(lang: 'mr');
      case '/ams-enquiries':
        return const AmsEnquiriesPage(lang: 'mr');
      case '/ams-quotations':
        return const AmsQuotationsPage(lang: 'mr');
      case '/ams-coupons':
        return const AmsCouponsPage(lang: 'mr');
      case '/ams-earnings':
        return const AmsEarningsPage(lang: 'mr');
      case '/ams-reviews':
        return const AmsReviewsPage(lang: 'mr');
      case '/ams-reports':
        return const AmsReportsPage(lang: 'mr');
      case '/ams-insights':
        return const AmsInsightsPage(lang: 'mr');
      case '/landlord':
      case '/landlord-dashboard':
        return const LandlordDashboardPage(lang: 'mr');
      case '/landlord-listings':
      case '/landlord-listings-manage':
        return const PostLandRequestPage(lang: 'mr');
      case '/landlord-verification':
        return const LandVerificationPage(lang: 'mr');
      case '/landlord-requests':
        return const RequirementRequestsPage(lang: 'mr');
      case '/landlord-connections':
        return const LandlordConnectionsPage(lang: 'mr');
      case '/transporter':
      case '/transporter-dashboard':
        return const TransporterDashboardPage(lang: 'mr');
      case '/transporter-vehicles':
        return const TransporterVehiclesPage(lang: 'mr');
      case '/transporter-bookings':
        return const TransporterBookingRequestsPage(lang: 'mr');
      case '/transporter-connections':
        return const TransporterConnectionsPage(lang: 'mr');
      case '/vyapari':
      case '/vyapari-dashboard':
        return const VyapariDashboardPage(lang: 'mr');
      case '/vyapari-find-produce':
        return const FindProducePage(lang: 'mr');
      case '/vyapari-post-requirement':
        return const PostRequirementPage(lang: 'mr');
      case '/vyapari-connections':
        return const VyapariConnectionsPage(lang: 'mr');
      case '/vyapari-mandi':
        return const VyapariMandiPricesPage(lang: 'mr');
      case '/vyapari-profile':
        return const ProfileVerificationPage(lang: 'mr');
      case '/equipment':
      case '/equipment-dashboard':
        return const EquipmentDashboardPage(lang: 'mr');
      case '/equipment-machines':
        return const MyEquipmentPage(lang: 'mr');
      case '/equipment-schedule':
        return const EquipmentSchedulePage(lang: 'mr');
      case '/equipment-requests':
        return const EquipmentBookingRequestsPage(lang: 'mr');
      case '/equipment-jobs':
        return const EquipmentProgressStatusPage(lang: 'mr');
      case '/milk':
      case '/milk-dashboard':
        return const MilkDashboardPage(lang: 'mr');
      case '/milk-schedule':
        return const TodaysSchedulePage(lang: 'mr');
      case '/milk-clients':
        return const MilkClientsPage(lang: 'mr');
      case '/milk-bills':
        return const MilkBillsPage(lang: 'mr');
      case '/milk-rates':
        return const MilkAndRatesPage(lang: 'mr');
      case '/milk-punch':
        return const MilkPunchSheetPage(lang: 'mr');
      case '/milk-passbook':
        return const CustomerPassbookPage(lang: 'mr');
      case '/milk-monthly':
        return const MonthlyBillingPage(lang: 'mr');
      case '/milk-analytics':
        return const MilkAnalyticsPage(lang: 'mr');
      case '/instructor':
      case '/instructor-dashboard':
        return const InstructorDashboardPage(lang: 'mr');
      case '/instructor-studio':
        return const AcademicStudioPage(lang: 'mr');
      case '/instructor-courses':
        return const CourseBuilderPage(lang: 'mr');
      case '/instructor-questions':
        return const BatchesQuestionsPage(lang: 'mr');
      case '/instructor-enrollments':
        return const EnrollmentRequestsPage(lang: 'mr');
      case '/instructor-students':
        return const StudentsRosterPage(lang: 'mr');
      case '/instructor-chat':
        return const TeacherChatRoomsPage(lang: 'mr');
      case '/instructor-assignments':
        return const InstructorAssignmentsPage(lang: 'mr');
      case '/instructor-certificates':
        return const InstructorCertificatesPage(lang: 'mr');
      case '/document-vault':
        return const DocumentVaultScreen();
      case '/permissions':
        return const PermissionsSettingsPage(lang: 'mr');
      case '/menu':
      case '/all-tools':
        return MenuScreen(user: _defaultUser);
      case '/profile-switch':
      case '/switch-persona':
        return ProfileSwitcherScreen(user: _defaultUser);
      case '/live-data':
      case '/live':
        return const LiveDataScreen();
      case '/live-mandi':
      case '/live-mandi-bhav':
        return const LiveDataScreen(initialTab: 'mandi');
      case '/cockpit':
      case '/farmer-cockpit':
        return const FarmerCockpitPage(lang: 'mr');
      case '/crops':
      case '/my-crops':
        return const MyCropsPage(lang: 'mr');
      case '/crop-plan':
      case '/ai-crop-plan':
        return const AiCropPlanPage(lang: 'mr');
      case '/crop-doctor':
      case '/ai-crop-doctor':
        return const AiCropDoctorPage(lang: 'mr');
      case '/mandi-prices':
      case '/live-mandi-prices':
        return const farmer_mandi.MandiPricesPage(lang: 'mr');
      case '/sell-lots':
      case '/sell-produce-lots':
        return const MyProducePage(lang: 'mr');
      case '/rent-machinery':
      case '/farmer/equipment':
        return const RentMachineryPage(lang: 'mr');
      case '/vyapari-requirements':
      case '/farmer/demands':
        return const VyapariRequirementsPage(lang: 'mr');
      case '/rent-land':
      case '/farmer/land':
        return const RentLandPage(lang: 'mr');
      case '/my-connections':
      case '/farmer/connections':
        return const MyConnectionsPage(lang: 'mr');
      case '/book-vehicle':
      case '/farmer/transport':
        return const BookVehiclePage(lang: 'mr');
      case '/farm-diary':
      case '/diary':
      case '/farmer/diary':
        return const FarmDiaryPage(lang: 'mr');
      case '/all-services':
      case '/all-services-hub':
        return Scaffold(backgroundColor: const Color(0xFFF1F5F9), body: SafeArea(child: AllServicesHubSheet(lang: 'mr', onSelectService: (_) {})));
      case '/landing':
      case '/farmer':
        return FarmerLandingScreen(user: _defaultUser);
      case '/login':
        return LoginScreen();
      case '/splash':
        return const SplashScreen();
      case '/':
      default:
        return const SplashScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    String startRoute = '/';
    if (kIsWeb) {
      final pageParam = Uri.base.queryParameters['page'];
      if (pageParam != null && pageParam.isNotEmpty) {
        startRoute = pageParam.startsWith('/') ? pageParam : '/$pageParam';
      } else {
        final frag = Uri.base.fragment;
        if (frag.isNotEmpty) {
          startRoute = frag.startsWith('/') ? frag : '/$frag';
        }
      }
    }

    return MaterialApp(
      title: 'AGROVERCITY',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.screenBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primaryGreen,
          primary: AppColors.primaryGreen,
          surface: Colors.white,
        ),
        fontFamily: GoogleFonts.inter().fontFamily,
      ),
      initialRoute: startRoute,
      onGenerateInitialRoutes: (initialRoute) {
        return [
          MaterialPageRoute(
            builder: (_) => _buildScreenForRoute(startRoute),
            settings: RouteSettings(name: startRoute),
          ),
        ];
      },
      onGenerateRoute: (settings) {
        return MaterialPageRoute(
          builder: (_) => _buildScreenForRoute(settings.name ?? '/'),
          settings: settings,
        );
      },
    );
  }
}
