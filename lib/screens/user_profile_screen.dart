import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../widgets/user_avatar.dart';
import 'login_screen.dart';
import 'profile/user_details_screen.dart';
import 'profile/edit_profile_screen.dart';
import 'settings/permissions_settings_page.dart';
import 'ecosystem/ratings_center_page.dart';
import 'ecosystem/saved_following_page.dart';
import 'ecosystem/invite_earn_page.dart';
import 'profile/document_vault_screen.dart';

/// Agrovercity Main User Profile Screen
/// Pixel-perfect implementation referencing:
/// - `images_reference/userprofile/user_profile.png`
/// - `images_reference/app_themeimg.jpg`
class UserProfileScreen extends StatefulWidget {
  final UserModel? user;

  const UserProfileScreen({super.key, this.user});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late UserModel _currentUser;
  bool _isLoading = true;
  bool _isUploadingAvatar = false;
  final ImagePicker _picker = ImagePicker();

  // 2026-12-25: public ratings badge (average + count + trust tier from
  // GET /v1/ratings/mine) — shown above the Ratings & Reviews entry.
  num? _ratingAvg;
  int _ratingCount = 0;
  String _trustTier = '';

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user ??
        // Blank skeleton until the real profile loads — no fabricated data.
        UserModel(id: '', name: '', phone: '', activeProfile: 'farmer');

    _syncWithBackend();
    _loadRatingsSummary();
  }

  Future<void> _loadRatingsSummary() async {
    final mine = await ApiService.getRatingsMineRaw();
    if (!mounted) return;
    setState(() {
      _ratingAvg = mine['average'] is num ? mine['average'] as num : null;
      _ratingCount = mine['count'] is num ? (mine['count'] as num).toInt() : 0;
      _trustTier = mine['trustTier']?.toString() ?? '';
    });
  }

  Future<void> _syncWithBackend() async {
    setState(() => _isLoading = true);
    try {
      final user = await ApiService.getUserProfile();
      if (mounted) {
        setState(() {
          _currentUser = user;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Pick a photo from camera/gallery, upload it (POST /v1/uploads) and
  /// persist the URL via PUT /v1/users/me. Bytes are read through the
  /// picker's [XFile.readAsBytes], so `content://` URIs work too. For
  /// pendingKyc accounts the photo is kept on device and auto-syncs after
  /// KYC completion.
  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    Navigator.of(context).pop(); // close the picker sheet
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      setState(() => _isUploadingAvatar = true);
      try {
        final bytes = await picked.readAsBytes();
        final updated = await ApiService.updateProfilePhoto(
          bytes: bytes,
          filename: picked.name.isEmpty ? 'avatar.jpg' : picked.name,
        );
        final queued = await StorageService.getPendingAvatarPath() != null;
        if (mounted) {
          setState(() => _currentUser = updated);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.primaryGreen,
              content: Text(
                queued
                    ? 'Profile photo saved on this device — it will sync once your KYC is complete'
                    : 'Profile photo updated!',
              ),
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _isUploadingAvatar = false);
      }
    } catch (e) {
      debugPrint('Avatar upload failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.errorRed,
            content: Text('Could not update photo. Please try again.'),
          ),
        );
      }
    }
  }

  void _showAvatarPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Change Profile Picture',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildAvatarAction(
                  icon: Icons.camera_alt_rounded,
                  label: 'Camera',
                  color: const Color(0xFF1E7B44),
                  onTap: () => _pickAndUploadAvatar(ImageSource.camera),
                ),
                _buildAvatarAction(
                  icon: Icons.photo_library_rounded,
                  label: 'Gallery',
                  color: const Color(0xFF0288D1),
                  onTap: () => _pickAndUploadAvatar(ImageSource.gallery),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarAction({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E293B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMyFarmSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.agriculture_rounded,
                      color: AppColors.primaryGreen, size: 24),
                ),
                const SizedBox(width: 12),
                Text(
                  'My Farm Summary',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: Color(0xFFF1F5F9)),
            _buildFarmDetailItem(
                'Land Area', '${_currentUser.landAreaAcres.toStringAsFixed(1)} Acres'),
            _buildFarmDetailItem(
                'Soil Type', _currentUser.soilType ?? 'Black Cotton Soil'),
            _buildFarmDetailItem(
                'Irrigation', _currentUser.irrigationType ?? 'Drip Irrigation'),
            _buildFarmDetailItem(
                'Location', '${_currentUser.village ?? "Dindori"}, ${_currentUser.district ?? "Nashik"}'),
            const SizedBox(height: 10),
            Text(
              'Active Harvest Crops:',
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: (_currentUser.activeCrops.isNotEmpty
                      ? _currentUser.activeCrops
                      : ['Roma Tomato', 'Nashik Red Onion', 'Soybean'])
                  .map((crop) => Chip(
                        label: Text(crop),
                        backgroundColor: const Color(0xFFE8F5E9),
                        labelStyle: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1E7B44)),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) => EditProfileScreen(user: _currentUser),
                  ),
                );
              },
              child: const Text('Edit Farm Details'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFarmDetailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF64748B))),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF1E293B),
            ),
          ),
        ],
      ),
    );
  }

  void _showLanguageSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Select Preferred Language',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 18),
            _buildLanguageOption('en', 'English (English)', 'Selected for interface'),
            _buildLanguageOption('hi', 'हिंदी (Hindi)', 'कृषि सलाह और मंडी भाव'),
            _buildLanguageOption('mr', 'मराठी (Marathi)', 'शेतकरी सल्ला आणि बाजारभाव'),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption(String code, String title, String subtitle) {
    final isSelected = (_currentUser.preferredLanguage ?? 'en') == code;
    return InkWell(
      onTap: () async {
        Navigator.pop(context);
        await StorageService.saveLanguage(code);
        try {
          final updated = await ApiService.updateUserProfile({'language': code, 'preferredLanguage': code});
          if (mounted) setState(() => _currentUser = updated);
        } catch (_) {}
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Language updated to $title'),
              backgroundColor: AppColors.primaryGreen,
            ),
          );
        }
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8F5E9) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? const Color(0xFF1E7B44) : const Color(0xFFE2E8F0),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              color: isSelected ? const Color(0xFF1E7B44) : const Color(0xFF94A3B8),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showHelpSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.help_center_rounded,
                      color: AppColors.primaryGreen, size: 24),
                ),
                const SizedBox(width: 12),
                Text(
                  'Support & Help',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: Color(0xFFF1F5F9)),
            ListTile(
              leading: const Icon(Icons.call_rounded, color: Color(0xFF1E7B44)),
              title: Text('Kisan Helpline (Toll Free)',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text('1800-180-1551 (Mon-Sat, 6 AM - 10 PM)'),
              onTap: () => Navigator.pop(ctx),
            ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF0288D1)),
              title: Text('Agrovercity AI Agronomist',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text('Instant answers for pest & crop queries'),
              onTap: () => Navigator.pop(ctx),
            ),
            ListTile(
              leading: const Icon(Icons.email_outlined, color: Color(0xFFE65100)),
              title: Text('Support Email',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text('support@agrovercity.in'),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  /// Session info (login time / last logout) — mirrors the web profile
  /// menu session block (mainfeatures.md §2.2).
  void _showSessionInfoSheet() async {
    final loginTime = await StorageService.getLoginTime();
    final lastLogout = await StorageService.getLastLogoutTime();
    if (!mounted) return;

    String fmt(DateTime? dt) {
      if (dt == null) return '—';
      final local = dt.toLocal();
      final h = local.hour.toString().padLeft(2, '0');
      final m = local.minute.toString().padLeft(2, '0');
      final d = local.day.toString().padLeft(2, '0');
      final mo = local.month.toString().padLeft(2, '0');
      return '$d/$mo/${local.year} • $h:$m';
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.history_toggle_off_rounded,
                      color: AppColors.primaryGreen, size: 24),
                ),
                const SizedBox(width: 12),
                Text(
                  'Session Info',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: Color(0xFFF1F5F9)),
            ListTile(
              leading: const Icon(Icons.login_rounded, color: Color(0xFF1E7B44)),
              title: Text('Logged in',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: Text(fmt(loginTime)),
            ),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Color(0xFFE65100)),
              title: Text('Last logout',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: Text(fmt(lastLogout)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Log Out',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Text(
          'Are you sure you want to log out of Agrovercity?',
          style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF64748B)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorRed,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              // POST /v1/auth/logout (best-effort) + local session clear
              await ApiService.logout();
              if (mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDF5EC), // Pale mint green from reference image
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1E5833), size: 28),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x18000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/images/app_logo_emblem.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.eco,
                  color: Color(0xFF1E5833),
                  size: 24,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Agrovercity',
              style: GoogleFonts.inter(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF1E5833), // Deep forest green
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Color(0xFF1E5833), size: 26),
            tooltip: 'Log Out',
            onPressed: _confirmLogout,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
          : RefreshIndicator(
              color: AppColors.primaryGreen,
              onRefresh: _syncWithBackend,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                children: [
                  // ==========================================
                  // PROFILE HEADER (Avatar with Orange Ring & Name)
                  // Faithfully replicating user_profile.png
                  // ==========================================
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Avatar with Orange Ring and Camera & Gallery Badges
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 104,
                              height: 104,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFE8832A), // Warm vibrant orange border
                                  width: 3.5,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x1F000000),
                                    blurRadius: 10,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: _isUploadingAvatar
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                          color: AppColors.primaryGreen,
                                        ),
                                      )
                                    : UserAvatar(
                                        user: _currentUser,
                                        size: 108,
                                        fallbackAsset:
                                            'assets/images/user_avatar_rajesh.png',
                                      ),
                              ),
                            ),

                            // Camera & Gallery floating interactive buttons docked at bottom right
                            Positioned(
                              bottom: -4,
                              right: -4,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    onTap: _showAvatarPickerSheet,
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2E6B3E), // Forest green circle
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 1.5),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x28000000),
                                            blurRadius: 4,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt_rounded,
                                        color: Colors.white,
                                        size: 15,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  GestureDetector(
                                    onTap: _showAvatarPickerSheet,
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2E6B3E), // Forest green circle
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 1.5),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x28000000),
                                            blurRadius: 4,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.photo_library_rounded,
                                        color: Colors.white,
                                        size: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(width: 18),

                        // Name & Selected Persona Chip
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _currentUser.name,
                                style: GoogleFonts.inter(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF1E293B),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDDF2DF), // Soft mint pill from reference
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  'Selected Persona: ${_currentUser.activeProfile?.toUpperCase() == "FARMER" ? "Farmer" : (_currentUser.activeProfile ?? "Farmer")}',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1E6B35), // Deep leaf green
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ==========================================
                  // 1. PERSONAL DETAIL (User Details)
                  // ==========================================
                  _buildMenuCard(
                    title: 'Personal Detail',
                    icon: Icons.person_pin_rounded,
                    iconBgColor: const Color(0xFFE8F5E9),
                    iconColor: const Color(0xFF2E7D32),
                    onTap: () async {
                      final updated = await Navigator.push<UserModel>(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => UserDetailsScreen(initialUser: _currentUser),
                        ),
                      );
                      if (updated != null && mounted) {
                        setState(() => _currentUser = updated);
                      }
                    },
                  ),

                  // ==========================================
                  // 2. EDIT PROFILE
                  // ==========================================
                  _buildMenuCard(
                    title: 'Edit Profile',
                    icon: Icons.edit_note_rounded,
                    iconBgColor: const Color(0xFFFFF3E0),
                    iconColor: const Color(0xFFE65100),
                    onTap: () async {
                      final updated = await Navigator.push<UserModel>(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => EditProfileScreen(user: _currentUser),
                        ),
                      );
                      if (updated != null && mounted) {
                        setState(() => _currentUser = updated);
                      }
                    },
                  ),

                  // ==========================================
                  // 3. DOCUMENT VAULT
                  // ==========================================
                  _buildMenuCard(
                    title: 'Document Vault',
                    icon: Icons.folder_shared_rounded,
                    iconBgColor: const Color(0xFFFFF8E1),
                    iconColor: const Color(0xFFF57F17),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => const DocumentVaultScreen(),
                        ),
                      );
                    },
                  ),

                  // ==========================================
                  // 3b. PERMISSIONS & PRIVACY (app/site permissions)
                  // ==========================================
                  _buildMenuCard(
                    title: 'Permissions & Privacy',
                    icon: Icons.privacy_tip_outlined,
                    iconBgColor: const Color(0xFFE8F5E9),
                    iconColor: const Color(0xFF2E7D32),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => const PermissionsSettingsPage(),
                        ),
                      );
                    },
                  ),

                  // ==========================================
                  // 4. RATINGS & REVIEWS
                  // ==========================================
                  // Public reputation badge (2026-12-25) — average, count and
                  // trust tier from GET /v1/ratings/mine; taps open the
                  // Ratings & Reviews center.
                  if (_ratingCount > 0 || _trustTier.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (ctx) => const RatingsCenterPage(lang: 'en'),
                          ),
                        ).then((_) => _loadRatingsSummary());
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFDE7),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFBC02D)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.star_rounded, color: Color(0xFFFBC02D), size: 26),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _ratingAvg != null
                                      ? '${_ratingAvg!.toStringAsFixed(1)} ★ · $_ratingCount'
                                      : '$_ratingCount',
                                  style: GoogleFonts.inter(
                                      fontSize: 15, fontWeight: FontWeight.w900, color: const Color(0xFF1E293B)),
                                ),
                                if (_trustTier.isNotEmpty)
                                  Text(
                                    _trustTier,
                                    style: GoogleFonts.inter(
                                        fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xFF047857)),
                                  ),
                              ],
                            ),
                            const Spacer(),
                            Text(
                              'Ratings & Reviews ›',
                              style: GoogleFonts.inter(
                                  fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFFB45309)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  _buildMenuCard(
                    title: 'Ratings & Reviews',
                    icon: Icons.star_rounded,
                    iconBgColor: const Color(0xFFFFFDE7),
                    iconColor: const Color(0xFFFBC02D),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => const RatingsCenterPage(lang: 'en'),
                        ),
                      ).then((_) => _loadRatingsSummary());
                    },
                  ),

                  // ==========================================
                  // 5. SAVED & FOLLOWING
                  // ==========================================
                  _buildMenuCard(
                    title: 'Saved & Following',
                    icon: Icons.bookmark_added_rounded,
                    iconBgColor: const Color(0xFFFCE4EC),
                    iconColor: const Color(0xFFD81B60),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => const SavedFollowingPage(lang: 'en'),
                        ),
                      );
                    },
                  ),

                  // ==========================================
                  // 6. REFER & EARN
                  // ==========================================
                  _buildMenuCard(
                    title: 'Invite & Earn',
                    icon: Icons.card_giftcard_rounded,
                    iconBgColor: const Color(0xFFE1F5FE),
                    iconColor: const Color(0xFF0288D1),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => const InviteEarnPage(lang: 'en'),
                        ),
                      );
                    },
                  ),

                  // ==========================================
                  // 7. MY FARM
                  // ==========================================
                  _buildMenuCard(
                    title: 'My Farm',
                    icon: Icons.agriculture_rounded,
                    iconBgColor: const Color(0xFFE8F5E9),
                    iconColor: const Color(0xFF388E3C),
                    onTap: _showMyFarmSheet,
                  ),

                  // ==========================================
                  // 9. LANGUAGE
                  // ==========================================
                  _buildMenuCard(
                    title: 'Language',
                    icon: Icons.translate_rounded,
                    iconBgColor: const Color(0xFFE0F2F1),
                    iconColor: const Color(0xFF00897B),
                    onTap: _showLanguageSheet,
                  ),

                  // ==========================================
                  // 10. SUPPORT & HELP
                  // ==========================================
                  _buildMenuCard(
                    title: 'Support & Help',
                    icon: Icons.help_outline_rounded,
                    iconBgColor: const Color(0xFFEDF7ED),
                    iconColor: const Color(0xFF2E7D32),
                    onTap: _showHelpSheet,
                  ),

                  // ==========================================
                  // 11. SESSION INFO (login time / last logout)
                  // ==========================================
                  _buildMenuCard(
                    title: 'Session Info',
                    icon: Icons.history_toggle_off_rounded,
                    iconBgColor: const Color(0xFFECEFF1),
                    iconColor: const Color(0xFF546E7A),
                    onTap: _showSessionInfoSheet,
                  ),

                  const SizedBox(height: 24),

                  // Brand Footer with Official App Logo
                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x12000000),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            'assets/images/app_logo_emblem.png',
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'AGROVERCITY',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            color: const Color(0xFF1E5833),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'LEARN • GROW • FEED THE WORLD',
                          style: GoogleFonts.inter(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.0,
                            color: const Color(0xFF388E3C),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'App Version 1.0.4 • Powered by AgriNest',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 36),
                ],
              ),
            ),
    );
  }

  /// Reusable Card matching the pill cards in user_profile.png
  Widget _buildMenuCard({
    required String title,
    required IconData icon,
    required Color iconBgColor,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20), // Clean rounded curve
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000), // Subtle light shadow
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Icon in soft tinted rounded square
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                // Title
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                ),
                // Sleek Chevron
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF94A3B8),
                  size: 26,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
