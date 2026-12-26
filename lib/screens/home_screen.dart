import 'package:flutter/material.dart';
import '../models/persona_option.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../screens/kyc_pending_screen.dart';
import 'farmer_landing_screen.dart';
import 'persona_landing_screen.dart';
import 'woman_hub/woman_hub_landing_screen.dart';
import 'agri_market_seller/ams_landing_screen.dart';
import 'landlord/landlord_landing_screen.dart';
import 'transporter/transporter_landing_screen.dart';
import 'vyapari/vyapari_landing_screen.dart';
import 'equipment/equipment_owner_landing_screen.dart';
import 'milk_vendor/milk_vendor_landing_screen.dart';
import 'instructor/instructor_landing_screen.dart';

/// Main Entry Dashboard Screen.
/// Routes to the Farmer landing page or the generic persona stub
/// landing depending on the user's active persona.
///
/// Post-login KYC gate (per product flow): when the user has JUST logged in
/// and their KYC is still pending (DigiLocker/details skipped during
/// registration), the pending-KYC page is shown first; completing it or
/// skipping continues to the persona dashboard.
class HomeScreen extends StatefulWidget {
  final UserModel user;

  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Gate state: null = checking, true = pending KYC page, false = dashboard.
  bool? _kycPending;

  @override
  void initState() {
    super.initState();
    _checkPostLoginKyc();
  }

  Future<void> _checkPostLoginKyc() async {
    try {
      final freshLogin = await StorageService.consumeFreshLoginFlag();
      // 2026-12-26: also check scoped sessions that are NOT fresh logins — a
      // pendingKyc account whose app restarts on a stored onboarding token
      // used to land on the dashboard and get INVALID_TOKEN on every action.
      final scoped = await ApiService.hasOnboardingSession();
      if ((!freshLogin && !scoped) || !mounted) {
        setState(() => _kycPending = false);
        return;
      }
      final kyc = await ApiService.getKycMe();
      final status = kyc['kycStatus']?.toString() ?? '';
      // Safety net: profile edits made while pendingKyc were queued locally;
      // if the account has since been completed (KYC done elsewhere), sync
      // them now. Fire-and-forget — never blocks the dashboard.
      if (kyc['registrationStatus']?.toString() == 'completed') {
        ApiService.flushPendingProfileUpdate();
        ApiService.flushPendingAvatar();
      }
      if (!mounted) return;
      setState(() => _kycPending = status != 'verified');
    } catch (_) {
      // Offline / server unreachable — never block the dashboard on failure.
      if (mounted) setState(() => _kycPending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_kycPending == null) {
      // Brief check — keep the splash-like white background while deciding.
      return const Scaffold(backgroundColor: Colors.white);
    }
    if (_kycPending!) {
      return KycPendingScreen(
        user: widget.user,
        onDone: () => setState(() => _kycPending = false),
      );
    }
    final persona = PersonaOption.findByKey(widget.user.activeProfile);
    if (persona.key == 'farmer') {
      return FarmerLandingScreen(user: widget.user);
    }
    if (persona.key == 'womenShg') {
      // Woman Hub home = the farmer landing layout with WH features (docs/03).
      return WomanHubLandingScreen(user: widget.user);
    }
    if (persona.key == 'agriMarketSeller') {
      // Agri Market Seller home = the farmer landing layout with the 12 AMS
      // surfaces (docs/04).
      return AmsLandingScreen(user: widget.user);
    }
    if (persona.key == 'landlord') {
      // Farm Landlord home = the farmer landing layout with the 5 landlord
      // surfaces (docs/05).
      return LandlordLandingScreen(user: widget.user);
    }
    if (persona.key == 'transporter') {
      // Transporter home = the farmer landing layout with the 4 transporter
      // surfaces (docs/06).
      return TransporterLandingScreen(user: widget.user);
    }
    if (persona.key == 'seller') {
      // Agri Vyapari home = the farmer landing layout with the 6 vyapari
      // surfaces (docs/07).
      return VyapariLandingScreen(user: widget.user);
    }
    if (persona.key == 'equipmentOwner') {
      // Equipment Owner home = the farmer landing layout with the 5
      // equipment surfaces (docs/08).
      return EquipmentOwnerLandingScreen(user: widget.user);
    }
    if (persona.key == 'milkVendor') {
      // Milk Vendor home = the farmer landing layout with the 9 milk
      // surfaces (docs/09).
      return MilkVendorLandingScreen(user: widget.user);
    }
    if (persona.key == 'instructor') {
      // Gurukul Instructor home = the farmer landing layout with the 10
      // instructor surfaces (docs/10).
      return InstructorLandingScreen(user: widget.user);
    }
    return PersonaLandingScreen(user: widget.user);
  }
}
