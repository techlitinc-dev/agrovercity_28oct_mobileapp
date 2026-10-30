import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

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

  String _selectedSoilType = 'Black Cotton Soil';
  String _selectedIrrigation = 'Drip Irrigation';
  String _selectedLanguage = 'en';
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

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    _nameController = TextEditingController(text: u.name);
    _vernacularNameController = TextEditingController(text: u.vernacularName ?? 'राजेश कुमार');
    _emailController = TextEditingController(text: u.email ?? 'rajesh.farmer@agrovercity.in');
    _stateController = TextEditingController(text: u.state ?? 'Maharashtra');
    _districtController = TextEditingController(text: u.district ?? 'Nashik');
    _villageController = TextEditingController(text: u.village ?? 'Dindori');
    _tehsilController = TextEditingController(text: u.tehsil ?? 'Dindori');
    _landAreaController = TextEditingController(
      text: u.landAreaAcres > 0 ? u.landAreaAcres.toString() : '5.0',
    );

    if (u.soilType != null && _availableSoilTypes.contains(u.soilType)) {
      _selectedSoilType = u.soilType!;
    }
    if (u.irrigationType != null && _availableIrrigation.contains(u.irrigationType)) {
      _selectedIrrigation = u.irrigationType!;
    }
    _selectedLanguage = u.preferredLanguage ?? 'en';
    _selectedCrops = u.activeCrops.isNotEmpty
        ? List.from(u.activeCrops)
        : ['Roma Tomato', 'Nashik Red Onion', 'Soybean'];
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

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final double? acres = double.tryParse(_landAreaController.text.trim());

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
      };
      if (acres != null) {
        payload['landAreaAcres'] = acres;
      }

      final updatedUser = await ApiService.updateUserProfile(payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully on 65.20.92.22:8000!'),
            backgroundColor: AppColors.primaryGreen,
          ),
        );
        Navigator.pop(context, updatedUser);
      }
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
                      child: Image.asset(
                        'assets/images/user_avatar_rajesh.png',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(Icons.person, size: 50, color: AppColors.primaryGreen),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E7B44),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18),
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
                  controller: _nameController,
                  validator: (v) => v == null || v.isEmpty ? 'Please enter your name' : null,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'Vernacular Name (Hindi / Marathi)',
                  controller: _vernacularNameController,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'Email Address',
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
                _buildTextField(
                  label: 'Total Land Area (Acres)',
                  controller: _landAreaController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                  controller: _villageController,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'Tehsil / Taluka',
                  controller: _tehsilController,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'District',
                  controller: _districtController,
                ),
                const SizedBox(height: 14),
                _buildTextField(
                  label: 'State',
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
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1E293B), fontWeight: FontWeight.w500),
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
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: items.contains(value) ? value : items.first,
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
