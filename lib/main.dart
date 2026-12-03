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
import 'screens/profile/ratings_reviews_screen.dart';
import 'screens/profile/saved_following_screen.dart';
import 'screens/profile/refer_earn_screen.dart';
import 'screens/profile/document_vault_screen.dart';
import 'screens/menu_screen.dart';
import 'screens/profile_switcher_screen.dart';
import 'screens/live_data_screen.dart';
import 'widgets/farmer_all_services_modals.dart';
import 'screens/farmer/farmer_cockpit_page.dart';
import 'screens/farmer/my_crops_page.dart';
import 'screens/farmer/ai_crop_plan_page.dart';
import 'screens/farmer/ai_crop_doctor_page.dart';
import 'screens/farmer/mandi_prices_page.dart';
import 'screens/farmer/my_produce_page.dart';
import 'screens/farmer/rent_machinery_page.dart';
import 'screens/farmer/vyapari_requirements_page.dart';
import 'screens/farmer/rent_land_page.dart';
import 'screens/farmer/my_connections_page.dart';
import 'screens/farmer/book_vehicle_page.dart';
import 'screens/farmer/agri_export_page.dart';
import 'screens/farmer/post_to_buyers_page.dart';
import 'screens/farmer/coins_page.dart';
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
        return const RatingsReviewsScreen();
      case '/saved-following':
        return const SavedFollowingScreen();
      case '/refer-earn':
        return const ReferEarnScreen();
      case '/document-vault':
        return const DocumentVaultScreen();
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
        return const MandiPricesPage(lang: 'mr');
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
      case '/agri-export':
      case '/farmer/export':
        return const AgriExportPage(lang: 'mr');
      case '/post-to-buyers':
        return const PostToBuyersPage(lang: 'mr');
      case '/coins':
      case '/farmer/coins':
        return const CoinsPage(lang: 'mr');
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
