import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/persona_menu.dart';
import '../models/persona_option.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/persona_avatar.dart';
import '../widgets/profile_switcher_sheet.dart';
import '../widgets/profile_completion_badge.dart';
import 'farmer_landing_screen.dart';
import 'agri_market_seller/ams_landing_screen.dart';
import 'agri_market_seller/ams_router.dart';
import 'landlord/landlord_landing_screen.dart';
import 'landlord/landlord_router.dart';
import 'transporter/transporter_landing_screen.dart';
import 'transporter/transporter_router.dart';
import 'vyapari/vyapari_landing_screen.dart';
import 'equipment/equipment_owner_landing_screen.dart';
import 'milk_vendor/milk_vendor_landing_screen.dart';
import 'instructor/instructor_landing_screen.dart';
import 'vyapari/vyapari_router.dart';
import 'equipment/equipment_router.dart';
import 'milk_vendor/milk_vendor_router.dart';
import 'instructor/instructor_router.dart';
import 'woman_hub/woman_hub_landing_screen.dart';
import 'woman_hub/woman_hub_router.dart';

/// Generic stub landing screen for non-farmer personas.
/// Lists the persona's finalized menu (from `finalized_app_features.xlsx`)
/// as placeholder tiles — functionality is not implemented yet.
/// Header metrics come from the live per-persona dashboard payload
/// (GET /v1/users/me/dashboard/{profile_type}).
class PersonaLandingScreen extends StatefulWidget {
  final UserModel user;

  const PersonaLandingScreen({super.key, required this.user});

  @override
  State<PersonaLandingScreen> createState() => _PersonaLandingScreenState();
}

class _PersonaLandingScreenState extends State<PersonaLandingScreen> {
  late UserModel _currentUser;
  List<dynamic> _metricPills = const [];
  List<dynamic> _quickActions = const [];

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    final persona = PersonaOption.findByKey(_currentUser.activeProfile);
    try {
      final data = await ApiService.getPersonaDashboard(persona.key);
      if (mounted) {
        setState(() {
          _metricPills = data['metricPills'] as List<dynamic>? ?? const [];
          _quickActions = data['quickActions'] as List<dynamic>? ?? const [];
        });
      }
    } catch (_) {}
  }

  void _onSwitchPersona() {
    showProfileSwitcherSheet(
      context,
      currentUser: _currentUser,
      onProfileSwitched: (newUser) {
        final persona = PersonaOption.findByKey(newUser.activeProfile);
        if (persona.key == 'farmer') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => FarmerLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'womenShg') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => WomanHubLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'agriMarketSeller') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => AmsLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'landlord') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => LandlordLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'transporter') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => TransporterLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'seller') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => VyapariLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'equipmentOwner') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => EquipmentOwnerLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'milkVendor') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => MilkVendorLandingScreen(user: newUser)),
          );
        } else if (persona.key == 'instructor') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => InstructorLandingScreen(user: newUser)),
          );
        } else {
          setState(() => _currentUser = newUser);
          _loadDashboard();
        }
      },
    );
  }

  void _showComingSoonSheet(PersonaMenuItem item, PersonaOption persona) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: persona.iconBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(item.icon, size: 28, color: persona.iconColor),
            ),
            const SizedBox(height: 14),
            Text(
              item.title,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${persona.title} • Coming Soon',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: persona.iconColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'This feature is part of the finalized ${persona.title} menu and will be available soon.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
            ),
            if (item.endpoint.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                item.endpoint,
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final persona = PersonaOption.findByKey(_currentUser.activeProfile);
    final items = PersonaMenu.forKey(persona.key);

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  PersonaAvatar(
                    persona: persona,
                    size: 52,
                    ringWidth: 1.6,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          persona.title,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _currentUser.name,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _onSwitchPersona,
                    icon: Icon(Icons.swap_horiz_rounded, size: 18, color: persona.iconColor),
                    label: Text(
                      'Switch',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: persona.iconColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Complete-your-profile note (the badge self-hides at 100%,
            // including the e-KYC item).
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: ProfileCompletionBadge(
                user: _currentUser,
                onUpdated: (updated) =>
                    setState(() => _currentUser = updated),
              ),
            ),

            // Live per-persona dashboard metrics
            // (GET /v1/users/me/dashboard/{profile_type})
            if (_metricPills.isNotEmpty)
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: _metricPills.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final pill = _metricPills[index];
                    final label = pill is Map ? pill['label']?.toString() ?? '' : '';
                    final value = pill is Map ? pill['value']?.toString() ?? '' : '';
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: persona.iconBgColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: persona.iconColor.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        '$label: $value',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: persona.iconColor,
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (_metricPills.isNotEmpty) const SizedBox(height: 10),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${persona.title} Menu',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF475569),
                      ),
                    ),
                  ),
                  if (_quickActions.isNotEmpty)
                    Text(
                      '${_quickActions.length} quick actions',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: persona.iconColor,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Menu grid
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.88,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return InkWell(
                    onTap: () {
                      // Woman Hub tiles open their dedicated web-parity pages
                      // (docs/03); other personas keep the stub sheet.
                      if (persona.key == 'womenShg' &&
                          openWomanHubFeature(context, item.title)) {
                        return;
                      }
                      if (persona.key == 'agriMarketSeller' &&
                          openAmsFeature(context, item.title)) {
                        return;
                      }
                      if (persona.key == 'landlord' &&
                          openLandlordFeature(context, item.title)) {
                        return;
                      }
                      if (persona.key == 'transporter' &&
                          openTransporterFeature(context, item.title)) {
                        return;
                      }
                      if (persona.key == 'seller' &&
                          openVyapariFeature(context, item.title)) {
                        return;
                      }
                      if (persona.key == 'equipmentOwner' &&
                          openEquipmentOwnerFeature(context, item.title)) {
                        return;
                      }
                      if (persona.key == 'milkVendor' &&
                          openMilkVendorFeature(context, item.title)) {
                        return;
                      }
                      if (persona.key == 'instructor' &&
                          openInstructorFeature(context, item.title)) {
                        return;
                      }
                      _showComingSoonSheet(item, persona);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: persona.iconBgColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(item.icon, size: 22, color: persona.iconColor),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1E293B),
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
