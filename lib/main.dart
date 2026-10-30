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
import 'screens/profile/payment_transactions_screen.dart';
import 'screens/profile/ratings_reviews_screen.dart';
import 'screens/profile/saved_following_screen.dart';
import 'screens/profile/refer_earn_screen.dart';
import 'screens/profile/document_vault_screen.dart';
import 'screens/menu_screen.dart';
import 'screens/profile_switcher_screen.dart';
import 'screens/live_data_screen.dart';
import 'widgets/farmer_all_services_modals.dart';
import 'services/api_service.dart';
import 'services/storage_service.dart';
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

  // Initialize and ensure active session with live backend (65.20.92.22:8000)
  UserModel? existingUser = await StorageService.getUser();
  try {
    await ApiService.ensureAuth();
    existingUser = await StorageService.getUser();
  } catch (_) {}

  existingUser ??= UserModel(
    id: 'user_9876501234',
    name: 'Rajesh Kumar',
    vernacularName: 'राजेश कुमार',
    phone: '9876501234',
    email: 'rajesh.farmer@agrovercity.in',
    state: 'Maharashtra',
    district: 'Nashik',
    village: 'Dindori',
    landAreaAcres: 5.0,
    soilType: 'Black Cotton Soil',
    irrigationType: 'Drip Irrigation',
    activeCrops: ['Roma Tomato', 'Nashik Red Onion', 'Soybean'],
    activeProfile: 'farmer',
    agriCoins: 100,
  );

  runApp(AgrovercityApp(initialUser: existingUser));
}

class AgrovercityApp extends StatelessWidget {
  final UserModel? initialUser;

  const AgrovercityApp({super.key, this.initialUser});

  UserModel get _defaultUser =>
      initialUser ??
      UserModel(
        id: 'user_9876501234',
        name: 'Rajesh Kumar',
        vernacularName: 'राजेश कुमार',
        phone: '9876501234',
        email: 'rajesh.farmer@agrovercity.in',
        state: 'Maharashtra',
        district: 'Nashik',
        village: 'Dindori',
        landAreaAcres: 5.0,
        soilType: 'Black Cotton Soil',
        irrigationType: 'Drip Irrigation',
        activeCrops: ['Roma Tomato', 'Nashik Red Onion', 'Soybean'],
        activeProfile: 'farmer',
        agriCoins: 100,
      );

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
      case '/payment-transactions':
        return const PaymentTransactionsScreen();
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
        return const Scaffold(backgroundColor: Color(0xFFF1F5F9), body: SafeArea(child: FarmerCockpitSheet(lang: 'mr')));
      case '/crops':
      case '/my-crops':
        return const Scaffold(backgroundColor: Color(0xFFF1F5F9), body: SafeArea(child: MyCropsSheet(lang: 'mr')));
      case '/crop-plan':
      case '/ai-crop-plan':
        return const Scaffold(backgroundColor: Color(0xFFF1F5F9), body: SafeArea(child: AiCropPlanSheet(lang: 'mr')));
      case '/crop-doctor':
      case '/ai-crop-doctor':
        return const Scaffold(backgroundColor: Color(0xFFF1F5F9), body: SafeArea(child: AiCropDoctorSheet(lang: 'mr')));
      case '/mandi-prices':
      case '/live-mandi-prices':
        return const Scaffold(backgroundColor: Color(0xFFF1F5F9), body: SafeArea(child: LiveMandiPricesSheet(lang: 'mr')));
      case '/sell-lots':
      case '/sell-produce-lots':
        return const Scaffold(backgroundColor: Color(0xFFF1F5F9), body: SafeArea(child: SellProduceLotsSheet(lang: 'mr')));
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
