import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/land_units.dart';
import '../../widgets/user_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  final UserModel user;

  const EditProfileScreen({super.key, required this.user});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _vernacularNameController;
  late TextEditingController _emailController;
  late TextEditingController _stateController;
  late TextEditingController _districtController;
  late TextEditingController _villageController;
  late TextEditingController _tehsilController;
  late TextEditingController _landAreaController;

  String? _selectedSoilType;
  String? _selectedIrrigation;
  String _selectedLanguage = 'en';
  LandUnit _landUnit = LandUnit.acre;
  List<String> _selectedCrops = [];

  final List<String> _availableSoilTypes = [
    'Black Cotton Soil',
    'Alluvial Soil',
    'Red & Yellow Soil',
    'Laterite Soil',
    'Sandy Loam',
    'Clayey Loam',
  ];

  final List<String> _availableIrrigation = [
    'Drip Irrigation',
    'Sprinkler Irrigation',
    'Canal Flow',
    'Tube Well / Borewell',
    'Rainfed',
  ];

  final List<String> _cropOptions = [
    'Roma Tomato',
    'Nashik Red Onion',
    'Soybean',
    'Wheat',
    'Cotton',
    'Sugarcane',
    'Pomegranate',
    'Grapes',
    'Maize',
  ];

  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  String? _updatedPhotoUrl;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    // No fabricated fallbacks: skipped KYC / empty fields stay empty and the
    // user fills them explicitly (placeholders guide input).
    _nameController = TextEditingController(text: u.name);
    _vernacularNameController = TextEditingController(text: u.vernacularName ?? '');
    _emailController = TextEditingController(text: u.email ?? '');
    _stateController = TextEditingController(text: u.state ?? '');
    _districtController = TextEditingController(text: u.district ?? '');
    _villageController = TextEditingController(text: u.village ?? '');
    _tehsilController = TextEditingController(text: u.tehsil ?? '');
    _landAreaController = TextEditingController();
    _initLandUnit(u);

    if (u.soilType != null && _availableSoilTypes.contains(u.soilType)) {
      _selectedSoilType = u.soilType;
    }
    if (u.irrigationType != null && _availableIrrigation.contains(u.irrigationType)) {
      _selectedIrrigation = u.irrigationType;
    }
    _selectedLanguage = u.preferredLanguage ?? 'en';
    _selectedCrops = List.from(u.activeCrops);
    _updatedPhotoUrl = u.photoUrl;
  }

  /// Change profile photo: pick → read bytes → upload (POST /v1/uploads) →
  /// persist via PUT /v1/users/me. Bytes go through [XFile.readAsBytes] so
  /// `content://` picker URIs work too. pendingKyc accounts keep the photo
  /// on device and auto-sync after KYC completion.
  Future<void> _changePhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      setState(() => _isUploadingPhoto = true);
      try {
        final bytes = await picked.readAsBytes();
        final updated = await ApiService.updateProfilePhoto(
          bytes: bytes,
          filename: picked.name.isEmpty ? 'avatar.jpg' : picked.name,
        );
        final queued = await StorageService.getPendingAvatarPath() != null;
        if (mounted) {
          setState(() => _updatedPhotoUrl = updated.photoUrl);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.primaryGreen,
              content: Text(
                queued
                    ? 'Photo saved on this device — it will sync once your KYC is complete'
                    : 'Profile photo updated!',
              ),
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _isUploadingPhoto = false);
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

  void _showPhotoSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded,
                  color: AppColors.primaryGreen),
              title: Text('Camera',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _changePhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded,
                  color: Color(0xFF0288D1)),
              title: Text('Gallery',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _changePhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _vernacularNameController.dispose();
    _emailController.dispose();
    _stateController.dispose();
    _districtController.dispose();
    _villageController.dispose();
    _tehsilController.dispose();
    _landAreaController.dispose();
    super.dispose();
  }

  /// Loads the stored unit and pre-fills the land field with the stored
  /// acres converted into it.
  Future<void> _initLandUnit(UserModel u) async {
    final unit = landUnitFromKey(await StorageService.getLandUnitKey());
    if (!mounted) return;
    setState(() {
      _landUnit = unit;
      if (u.landAreaAcres > 0) {
        _landAreaController.text =
            formatLandValue(unit.fromAcres(u.landAreaAcres));
      }
    });
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      // Convert the entered value from the user's unit to acres — the
      // server has no unit field (Swagger: landAreaAcres only).
      final entered = double.tryParse(_landAreaController.text.trim());
      final double? acres =
          (entered != null && entered > 0) ? _landUnit.toAcres(entered) : null;
      await StorageService.saveLandUnit(_landUnit.key);

      final payload = <String, dynamic>{
        'name': _nameController.text.trim(),
        'vernacularName': _vernacularNameController.text.trim(),
        'email': _emailController.text.trim().isNotEmpty ? _emailController.text.trim() : null,
        'state': _stateController.text.trim(),
        'district': _districtController.text.trim(),
        'village': _villageController.text.trim(),
        'tehsil': _tehsilController.text.trim(),
        'soilType': _selectedSoilType,
        'irrigationType': _selectedIrrigation,
        'activeCrops': _selectedCrops,
        'language': _selectedLanguage,
        'preferredLanguage': _selectedLanguage,
        'photoUrl': _updatedPhotoUrl,
      };
      if (acres != null) {
        payload['landAreaAcres'] = acres;
      }

      final updatedUser = await ApiService.updateUserProfile(payload);
      // Distinguish a server sync from a queued (pendingKyc) save.
      final queued = await StorageService.getPendingProfileUpdate() != null;
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            queued
                ? 'Profile saved on this device — it will sync to the server once your KYC is complete'
                : 'Profile updated successfully on 65.20.92.22:8000!',
          ),
          backgroundColor: AppColors.primaryGreen,
        ),
      );
      Navigator.pop(context, updatedUser);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Update failed: $e'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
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
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Edit Profile',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF1E5833),
          ),
        ),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          children: [
            // Center Avatar with Orange Ring and Camera Badge
            Center(
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFE8832A), width: 3.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1F000000),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: UserAvatar(
                        user: widget.user.copyWith(photoUrl: _updatedPhotoUrl),
                        size: 100,
                        fallbackAsset: 'assets/images/user_avatar_rajesh.png',
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _isUploadingPhoto ? null : _showPhotoSourceSheet,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E7B44),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: _isUploadingPhoto
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.camera_alt_rounded,
                              color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Card 1: Personal Details
            _buildFormCard(
              title: 'Personal Information',
              icon: Icons.person_rounded,
              iconColor: const Color(0xFF2E7D32),
              children: [
                _buildTextField(
                  label: 'Full Name (English)',
                  hint: 'Enter your name',
                  controller: _nameController,
                  validator: (v) => v == null || v.isEmpty ? 'Please enter your name' : null,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'Vernacular Name (Hindi / Marathi)',
                  hint: 'Enter name in Hindi or Marathi (optional)',
                  controller: _vernacularNameController,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'Email Address',
                  hint: 'Enter your email address',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 14),
                _buildLanguageDropdown(),
              ],
            ),

            const SizedBox(height: 16),

            // Card 2: Land & Cultivation
            _buildFormCard(
              title: 'Land & Farming Details',
              icon: Icons.agriculture_rounded,
              iconColor: const Color(0xFFE65100),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: _buildTextField(
                        label: 'Total Land Area',
                        hint: 'e.g. 2.5',
                        controller: _landAreaController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: _buildLandUnitDropdown(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildDropdownField(
                  label: 'Soil Type',
                  value: _selectedSoilType,
                  items: _availableSoilTypes,
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedSoilType = val);
                  },
                ),
                const SizedBox(height: 14),
                _buildDropdownField(
                  label: 'Irrigation Facility',
                  value: _selectedIrrigation,
                  items: _availableIrrigation,
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedIrrigation = val);
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  'Select Active Crops',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _cropOptions.map((crop) {
                    final isSelected = _selectedCrops.contains(crop);
                    return FilterChip(
                      label: Text(crop),
                      selected: isSelected,
                      selectedColor: const Color(0xFFE8F5E9),
                      checkmarkColor: AppColors.primaryGreen,
                      labelStyle: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? const Color(0xFF1E7B44) : const Color(0xFF475569),
                      ),
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: isSelected ? const Color(0xFF1E7B44) : const Color(0xFFE2E8F0),
                        width: 1.2,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _selectedCrops.add(crop);
                          } else {
                            _selectedCrops.remove(crop);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Card 3: Address & Location
            _buildFormCard(
              title: 'Location & Address',
              icon: Icons.location_on_rounded,
              iconColor: const Color(0xFF0288D1),
              children: [
                _buildTextField(
                  label: 'Village',
                  hint: 'Enter your village',
                  controller: _villageController,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'Tehsil / Taluka',
                  hint: 'Enter your tehsil / taluka',
                  controller: _tehsilController,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'District',
                  hint: 'Enter your district',
                  controller: _districtController,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'State',
                  hint: 'Enter your state',
                  controller: _stateController,
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Save Changes Button
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 2,
              ),
              onPressed: _isSaving ? null : _handleSave,
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    )
                  : Text(
                      'Save Changes',
                      style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildFormCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required List<Widget> children,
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
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    String? hint,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      inputFormatters: inputFormatters,
      style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1E293B), fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF94A3B8)),
        labelStyle: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF64748B)),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: items.contains(value) ? value : null,
      hint: Text('Select $label', style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF94A3B8))),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF64748B)),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      items: items.map((e) {
        return DropdownMenuItem<String>(
          value: e,
          child: Text(e, style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1E293B))),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildLandUnitDropdown() {
    return DropdownButtonFormField<LandUnit>(
      initialValue: _landUnit,
      decoration: InputDecoration(
        labelText: 'Unit',
        labelStyle: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF64748B)),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      items: LandUnit.values
          .map((u) => DropdownMenuItem<LandUnit>(
                value: u,
                child: Text(u.labelFor(widget.user.preferredLanguage ?? 'en'),
                    style: GoogleFonts.inter(
                        fontSize: 13, color: const Color(0xFF1E293B))),
              ))
          .toList(),
      onChanged: (u) => setState(() => _landUnit = u ?? LandUnit.acre),
    );
  }

  Widget _buildLanguageDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedLanguage,
      decoration: InputDecoration(
        labelText: 'Preferred App Language',
        labelStyle: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF64748B)),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      items: const [
        DropdownMenuItem(value: 'en', child: Text('English (EN)')),
        DropdownMenuItem(value: 'hi', child: Text('हिंदी (Hindi)')),
        DropdownMenuItem(value: 'mr', child: Text('मराठी (Marathi)')),
      ],
      onChanged: (val) {
        if (val != null) setState(() => _selectedLanguage = val);
      },
    );
  }
}
