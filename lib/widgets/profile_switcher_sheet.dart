import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/persona_option.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';

/// Shows the Profile Switcher bottom sheet modal faithfully replicating `images_reference/profile_switch/profile_switch.png`
/// with the app theme in `images_reference/app_themeimg.jpg` and connected to `65.20.92.22:8000`.
Future<UserModel?> showProfileSwitcherSheet(
  BuildContext context, {
  UserModel? currentUser,
  Function(UserModel)? onProfileSwitched,
}) {
  return showModalBottomSheet<UserModel>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ProfileSwitcherSheet(
      currentUser: currentUser,
      onProfileSwitched: onProfileSwitched,
      onClose: () => Navigator.pop(ctx),
    ),
  );
}

class ProfileSwitcherSheet extends StatefulWidget {
  final UserModel? currentUser;
  final Function(UserModel)? onProfileSwitched;
  final VoidCallback? onClose;

  const ProfileSwitcherSheet({
    super.key,
    this.currentUser,
    this.onProfileSwitched,
    this.onClose,
  });

  @override
  State<ProfileSwitcherSheet> createState() => _ProfileSwitcherSheetState();
}

class _ProfileSwitcherSheetState extends State<ProfileSwitcherSheet> {
  late String _activePersonaKey;
  bool _isSwitching = false;
  String? _switchingTargetKey;

  @override
  void initState() {
    super.initState();
    _activePersonaKey = widget.currentUser?.activeProfile ?? 'farmer';
    _fetchActivePersona();
  }

  Future<void> _fetchActivePersona() async {
    final user = await StorageService.getUser();
    if (user != null && mounted) {
      setState(() {
        _activePersonaKey = user.activeProfile ?? 'farmer';
      });
    }
  }

  Future<void> _onSelectPersona(PersonaOption persona) async {
    if (_activePersonaKey == persona.key && !_isSwitching) return;

    setState(() {
      _isSwitching = true;
      _switchingTargetKey = persona.key;
    });

    try {
      final updatedUser = await ApiService.switchPersona(persona.key);
      if (mounted) {
        setState(() {
          _activePersonaKey = persona.key;
          _isSwitching = false;
          _switchingTargetKey = null;
        });

        widget.onProfileSwitched?.call(updatedUser);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1B5E20),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'सक्रिय प्रोफाइल यशस्वीरित्या बदलले: ${persona.title} (Active Persona: ${persona.title})',
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSwitching = false;
          _switchingTargetKey = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to switch persona: $e'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final maxHeight = mediaQuery.size.height * 0.90;
    final currentPersona = PersonaOption.findByKey(_activePersonaKey);

    // List of selectable personas (excluding the active one or showing all with radio buttons)
    final otherPersonas = PersonaOption.allPersonas
        .where((p) => p.key != currentPersona.key)
        .toList();

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Drag Handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 48,
                height: 4.5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

            // 2. Header Row: [Person Icon] Profile Switcher [X]
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 12, 10),
              child: Row(
                children: [
                  // Green Person Icon
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF7EE),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Color(0xFF1E7B44),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Title: Profile Switcher
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          'Profile Switcher',
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF14532D),
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(0xFFA7F3D0),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            '65.20.92.22:8000',
                            style: GoogleFonts.inter(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF047857),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Close 'X' Button
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF0F172A),
                      size: 24,
                    ),
                    splashRadius: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    onPressed: widget.onClose ?? () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // 3. Main Persona Container with subtle green border matching reference
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFC8E6C9),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // --- A. Current Persona Card ---
                      _buildCurrentPersonaBanner(currentPersona),

                      const SizedBox(height: 12),

                      // --- B. List of Persona Options to Switch to ---
                      ...otherPersonas.map((persona) {
                        final isThisSwitching =
                            _isSwitching && _switchingTargetKey == persona.key;
                        return _buildPersonaItemTile(persona, isThisSwitching);
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Banner at the top of the container showing the Active / Current Persona
  Widget _buildCurrentPersonaBanner(PersonaOption persona) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF7EE),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFA5D6A7),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          // Left Persona Avatar / Icon
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFC8E6C9),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryGreen.withValues(alpha: 0.15),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                persona.icon,
                color: const Color(0xFF14532D),
                size: 30,
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Text Column: "Current Persona" + Leaf icon + Name
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Current Persona',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF2E7D32),
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(
                      Icons.eco_rounded,
                      color: Color(0xFF2E7D32),
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      persona.title,
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF14532D),
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  persona.subtitle,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: const Color(0xFF4B5563),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Active Status Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'ACTIVE',
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Individual Selectable Persona Tile
  Widget _buildPersonaItemTile(PersonaOption persona, bool isSwitchingThis) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isSwitching ? null : () => _onSelectPersona(persona),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSwitchingThis
                    ? AppColors.primaryGreen
                    : const Color(0xFFE2E8F0),
                width: isSwitchingThis ? 1.5 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                // Left Pastel Icon Square
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: persona.iconBgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      persona.icon,
                      color: persona.iconColor,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Persona Name & Vernacular Subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        persona.title,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        persona.marathiTitle,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: const Color(0xFF64748B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                // Radio Button Indicator or Spinner
                if (isSwitchingThis)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.primaryGreen,
                    ),
                  )
                else
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFCBD5E1),
                        width: 1.8,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
