import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/land_units.dart';
import '../../widgets/user_avatar.dart';
import 'edit_profile_screen.dart';

class UserDetailsScreen extends StatefulWidget {
  final UserModel? initialUser;

  const UserDetailsScreen({super.key, this.initialUser});

  @override
  State<UserDetailsScreen> createState() => _UserDetailsScreenState();
}

class _UserDetailsScreenState extends State<UserDetailsScreen> {
  late UserModel _user;
  bool _isLoading = true;
  LandUnit _landUnit = LandUnit.acre;

  @override
  void initState() {
    super.initState();
    // Blank skeleton until the real profile loads — no fabricated fallback.
    _user = widget.initialUser ??
        UserModel(id: '', name: '', phone: '', activeProfile: 'farmer');
    _loadProfile();
    _loadLandUnit();
  }

  /// Land area is stored server-side in acres only; present it in the
  /// unit the user chose at entry.
  Future<void> _loadLandUnit() async {
    final unit = landUnitFromKey(await StorageService.getLandUnitKey());
    if (mounted) setState(() => _landUnit = unit);
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final user = await ApiService.getUserProfile();
      if (mounted) {
        setState(() {
          _user = user;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F6F0),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1E5833), size: 26),
          onPressed: () => Navigator.pop(context, _user),
        ),
        title: Text(
          'Personal Details',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF1E5833),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded, color: Color(0xFF1E5833)),
            tooltip: 'Edit Profile',
            onPressed: () async {
              final updated = await Navigator.push<UserModel>(
                context,
                MaterialPageRoute(
                  builder: (ctx) => EditProfileScreen(user: _user),
                ),
              );
              if (updated != null && mounted) {
                setState(() => _user = updated);
              }
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryGreen),
            )
          : RefreshIndicator(
              color: AppColors.primaryGreen,
              onRefresh: _loadProfile,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                children: [
                  // Profile Overview Header Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0C000000),
                          blurRadius: 14,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Avatar with Orange Ring — live photo when set
                        Container(
                          width: 74,
                          height: 74,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFE8832A), width: 3),
                          ),
                          child: ClipOval(
                            child: UserAvatar(
                              user: _user,
                              size: 74,
                              fallbackAsset:
                                  'assets/images/user_avatar_rajesh.png',
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _user.name.isEmpty ? '—' : _user.name,
                                style: GoogleFonts.inter(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF1E293B),
                                ),
                              ),
                              if (_user.vernacularName != null && _user.vernacularName!.isNotEmpty)
                                Text(
                                  _user.vernacularName!,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F5E9),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'Selected Persona: ${_user.activeProfile?.toUpperCase() ?? "FARMER"}',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1E7B44),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Section 1: Basic & Contact Info
                  _buildSectionCard(
                    title: 'Contact & Account',
                    icon: Icons.account_circle_outlined,
                    iconColor: const Color(0xFF2E7D32),
                    items: [
                      _buildInfoRow(
                        'Phone Number',
                        _user.phone.isEmpty
                            ? null
                            : (_user.phone.startsWith('+91')
                                ? '+91 ${_user.phone.replaceFirst('+91', '').trim()}'
                                : '+91 ${_user.phone}'),
                        Icons.phone_android_rounded,
                      ),
                      _buildInfoRow('Email', _user.email, Icons.email_outlined),
                      _buildInfoRow('User ID', _user.id.isEmpty ? null : _user.id, Icons.fingerprint_rounded),
                      _buildInfoRow('Preferred Language', (_user.preferredLanguage ?? 'English').toUpperCase(), Icons.translate_rounded),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Section 2: Farm & Agriculture Details
                  _buildSectionCard(
                    title: 'Farm & Land Details',
                    icon: Icons.landscape_rounded,
                    iconColor: const Color(0xFFE65100),
                    items: [
                      _buildInfoRow(
                        'Land Area',
                        _user.landAreaAcres > 0
                            ? '${formatLandValue(_landUnit.fromAcres(_user.landAreaAcres))} ${_landUnit.labelFor(_user.preferredLanguage ?? 'en')}'
                            : null,
                        Icons.straighten_rounded,
                      ),
                      _buildInfoRow('Soil Type', _user.soilType?.isNotEmpty == true ? _user.soilType : null, Icons.terrain_rounded),
                      _buildInfoRow('Irrigation System', _user.irrigationType?.isNotEmpty == true ? _user.irrigationType : null, Icons.water_drop_outlined),
                      _user.activeCrops.isNotEmpty
                          ? _buildCropsRow(_user.activeCrops)
                          : _buildInfoRow('Active Crops', null, Icons.eco_rounded),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Section 3: Geographic Location
                  _buildSectionCard(
                    title: 'Geographic Location',
                    icon: Icons.location_on_outlined,
                    iconColor: const Color(0xFF0288D1),
                    items: [
                      _buildInfoRow('Village', _user.village?.isNotEmpty == true ? _user.village : null, Icons.home_work_outlined),
                      _buildInfoRow('Tehsil / Taluka', _user.tehsil?.isNotEmpty == true ? _user.tehsil : null, Icons.map_outlined),
                      _buildInfoRow('District', _user.district?.isNotEmpty == true ? _user.district : null, Icons.location_city_rounded),
                      _buildInfoRow('State', _user.state?.isNotEmpty == true ? _user.state : null, Icons.public_rounded),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Section 4: Krishi Ratna & Credit Scoring
                  _buildSectionCard(
                    title: 'Agro Rewards & Financials',
                    icon: Icons.military_tech_rounded,
                    iconColor: const Color(0xFFF57F17),
                    items: [
                      _buildInfoRow('Krishi Ratna Title', _user.krishiRatnaTitle?.isNotEmpty == true ? _user.krishiRatnaTitle : null, Icons.workspace_premium_rounded),
                      _buildInfoRow('AgriCoins Balance', '${_user.agriCoins} Coins', Icons.monetization_on_rounded),
                      _buildInfoRow('Bank Account', _user.bankName?.isNotEmpty == true ? _user.bankName : null, Icons.account_balance_rounded),
                      _buildInfoRow('KCC Limit Approved', _user.kccLimit > 0 ? '₹${_user.kccLimit}' : null, Icons.credit_card_rounded),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Edit Profile Call-To-Action Button
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 2,
                    ),
                    icon: const Icon(Icons.edit_note_rounded, size: 22),
                    label: Text(
                      'Edit Profile Information',
                      style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () async {
                      final updated = await Navigator.push<UserModel>(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => EditProfileScreen(user: _user),
                        ),
                      );
                      if (updated != null && mounted) {
                        setState(() => _user = updated);
                      }
                    },
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required List<Widget> items,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 10),
          ...items,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String? value, IconData icon) {
    final hasValue = value != null && value.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF94A3B8)),
          const SizedBox(width: 12),
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: const Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              hasValue ? value : 'Not added',
              textAlign: TextAlign.end,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: hasValue ? const Color(0xFF1E293B) : const Color(0xFFB45309),
                fontWeight: hasValue ? FontWeight.w600 : FontWeight.w500,
                fontStyle: hasValue ? FontStyle.normal : FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCropsRow(List<String> crops) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.eco_rounded, size: 18, color: Color(0xFF94A3B8)),
              const SizedBox(width: 12),
              Text(
                'Active Crops',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: crops.map((crop) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFA5D6A7)),
                ),
                child: Text(
                  crop,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1E7B44),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
