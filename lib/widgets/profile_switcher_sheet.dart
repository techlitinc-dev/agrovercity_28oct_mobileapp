import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/persona_option.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import 'persona_avatar.dart';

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
  Set<String> _linkedProfiles = {'farmer'};
  bool _profilesLoading = true;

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
        if (user.linkedProfiles.isNotEmpty) {
          _linkedProfiles = user.linkedProfiles.toSet();
        }
      });
    }
    try {
      final profiles = await ApiService.getMyProfiles();
      final linked = (profiles['linkedProfiles'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toSet();
      if (linked != null && linked.isNotEmpty && mounted) {
        setState(() => _linkedProfiles = linked);
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _profilesLoading = false);
    }
  }

  Future<void> _onSelectPersona(PersonaOption persona) async {
    if (_activePersonaKey == persona.key && !_isSwitching) return;

    setState(() {
      _isSwitching = true;
      _switchingTargetKey = persona.key;
    });

    try {
      // Link the profile first when it is not yet linked to the account —
      // POST /v1/users/me/profiles (server maps vyapari→broker,
      // milkVendor→dairyManager).
      if (!_linkedProfiles.contains(persona.key) &&
          !_linkedProfiles.contains(ApiService.serverProfileType(persona.key))) {
        await ApiService.linkProfile(persona.key);
        _linkedProfiles = {..._linkedProfiles, persona.key};
      }

      final updatedUser = await ApiService.switchPersona(persona.key);
      if (mounted) {
        setState(() {
          _activePersonaKey = persona.key;
          _isSwitching = false;
          _switchingTargetKey = null;
        });

        // Success toast on the messenger FIRST (it survives the route pop),
        // then CLOSE this sheet and only then let the landing navigate —
        // pushReplacement from underneath an open modal left the switcher
        // on top (users saw no switch happen) and produced transient 1px
        // layout frames (RenderFlex overflow spam on the new landing).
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
                    'Active persona switched to ${persona.title}',
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 2),
          ),
        );
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
        widget.onProfileSwitched?.call(updatedUser);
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

  /// Re-fetches the server's linked profile set (after an add).
  Future<void> _refreshLinkedProfiles() async {
    try {
      final profiles = await ApiService.getMyProfiles();
      final linked = (profiles['linkedProfiles'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toSet();
      if (linked != null && linked.isNotEmpty && mounted) {
        setState(() => _linkedProfiles = linked);
      }
    } catch (_) {}
  }

  bool _isLinked(PersonaOption persona) =>
      _linkedProfiles.contains(persona.key) ||
      _linkedProfiles.contains(ApiService.serverProfileType(persona.key));

  // --- ADD PERSONA (web "Enable in Profile") ---

  Widget _buildAddPersonaTile() {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isSwitching ? null : _showAddPersonaSheet,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF6FCF8),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF86C79A),
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF7EE),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFA5D6A7)),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: Color(0xFF2E7D32),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Add Persona',
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF14532D),
                        ),
                      ),
                      Text(
                        'Link a new role to your account',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF2E7D32),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddPersonaSheet() async {
    final added = await showModalBottomSheet<PersonaOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AddPersonaSheet(
        linkedProfiles: _linkedProfiles,
        excludeKey: _activePersonaKey,
      ),
    );
    if (added != null) {
      await _refreshLinkedProfiles();
      if (mounted) {
        setState(() => _linkedProfiles = {..._linkedProfiles, added.key});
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
                    'Persona added: ${added.title} — tap it to activate',
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 2),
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

    // Only LINKED personas appear in the switch list — new personas are
    // added via "+ Add Persona" and then show up here.
    final otherPersonas = PersonaOption.allPersonas
        .where((p) => p.key != currentPersona.key && _isLinked(p))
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

                      // --- B. Linked personas only (add via + Add Persona) ---
                      if (_profilesLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ),
                        )
                      else if (otherPersonas.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 14),
                          child: Text(
                            'No other personas yet. Tap "+ Add Persona" below to link one.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        )
                      else
                        ...otherPersonas.map((persona) {
                          final isThisSwitching =
                              _isSwitching && _switchingTargetKey == persona.key;
                          return _buildPersonaItemTile(persona, isThisSwitching);
                        }),

                      const SizedBox(height: 4),

                      // --- C. Add Persona (web "Enable in Profile") ---
                      _buildAddPersonaTile(),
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
          // Left Persona Face (reference portrait with white ring)
          PersonaAvatar(
            persona: persona,
            size: 52,
            ringColor: Colors.white,
            ringWidth: 2,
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
                    Flexible(
                      child: Text(
                        persona.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF14532D),
                          letterSpacing: -0.3,
                        ),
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
                // Left Persona Face (reference portrait, accent ring)
                PersonaAvatar(
                  persona: persona,
                  size: 44,
                  ringWidth: 1.6,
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

                // Radio Button Indicator or Spinner (every listed persona
                // is linked — activation happens on tap)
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

/// "Add Persona" picker — lists personas not yet linked to the account
/// (web `/profiles` "Enable in Profile"). Linking via
/// POST /v1/users/me/profiles; adding does NOT switch the active persona.
class _AddPersonaSheet extends StatefulWidget {
  final Set<String> linkedProfiles;
  final String excludeKey;

  const _AddPersonaSheet({
    required this.linkedProfiles,
    required this.excludeKey,
  });

  @override
  State<_AddPersonaSheet> createState() => _AddPersonaSheetState();
}

class _AddPersonaSheetState extends State<_AddPersonaSheet> {
  late Set<String> _linked;
  String? _addingKey;
  String? _error;

  @override
  void initState() {
    super.initState();
    _linked = {...widget.linkedProfiles};
  }

  bool _isLinked(PersonaOption persona) =>
      _linked.contains(persona.key) ||
      _linked.contains(ApiService.serverProfileType(persona.key));

  Future<void> _enable(PersonaOption persona) async {
    if (_addingKey != null) return;
    setState(() {
      _addingKey = persona.key;
      _error = null;
    });
    try {
      await ApiService.linkProfile(persona.key);
      if (mounted) {
        setState(() => _linked = {..._linked, persona.key});
        Navigator.of(context).pop(persona);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _addingKey = null;
          _error = 'Failed to add persona: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = PersonaOption.allPersonas
        .where((p) => p.key != widget.excludeKey && !_isLinked(p))
        .toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 12, 10),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF7EE),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.person_add_alt_1_rounded,
                        color: Color(0xFF1E7B44), size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Add Persona',
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF14532D),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: Color(0xFF0F172A), size: 24),
                    splashRadius: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Error banner
            if (_error != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: AppColors.errorRed, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_error!,
                            style: GoogleFonts.inter(
                                fontSize: 12, color: AppColors.errorRed)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],

            Flexible(
              child: available.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        'All personas are already linked to your account.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: available.length,
                      itemBuilder: (context, index) {
                        final persona = available[index];
                        final isAdding = _addingKey == persona.key;
                        return Container(
                          margin: const EdgeInsets.only(top: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            child: ListTile(
                            onTap: isAdding ? null : () => _enable(persona),
                            leading: PersonaAvatar(persona: persona, size: 42),
                            title: Text(
                              persona.title,
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            subtitle: Text(
                              persona.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            trailing: isAdding
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: AppColors.primaryGreen),
                                  )
                                : Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEAF7EE),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                          color: const Color(0xFFA5D6A7)),
                                    ),
                                    child: Text(
                                      'Enable in Profile',
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF2E7D32),
                                      ),
                                    ),
                                  ),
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
