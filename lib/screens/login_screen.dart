import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../widgets/app_header.dart';
import '../widgets/forgot_mpin_sheet.dart';
import 'farmer_landing_screen.dart';
import 'home_screen.dart';
import 'kyc_verification_screen.dart';
import 'splash_screen.dart';
import 'registration_wizard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Tab: 0 = Login, 1 = Registration
  int _selectedTab = 0;

  // Language: 'mr', 'hi', 'en'
  String _selectedLanguage = 'mr';

  // Controllers
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _mpinController = TextEditingController();

  // States
  bool _obscureMpin = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSavedLanguage();
  }

  Future<void> _loadSavedLanguage() async {
    final lang = await StorageService.getLanguage();
    if (mounted) {
      setState(() => _selectedLanguage = lang);
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _mpinController.dispose();
    super.dispose();
  }

  void _onLanguageChanged(String newLang) {
    setState(() => _selectedLanguage = newLang);
    StorageService.saveLanguage(newLang);
  }

  // Quick helper to fill test credentials for fast testing
  void _fillTestCredentials() {
    setState(() {
      _phoneController.text = '9975721517';
      _mpinController.text = '1234';
      _errorMessage = null;
    });
  }

  Future<void> _handleLogin() async {
    final phone = _phoneController.text.trim();
    final mpin = _mpinController.text.trim();

    if (phone.isEmpty || phone.length < 10) {
      setState(() => _errorMessage = _getLocalizedText(
            mr: 'कृपया वैध १० अंकी व्हॉट्सॲप नंबर टाका',
            hi: 'कृपया वैध १० अंकों का व्हाट्सएप नंबर दर्ज करें',
            en: 'Please enter a valid 10-digit WhatsApp number',
          ));
      return;
    }

    if (mpin.isEmpty || mpin.length != 4) {
      setState(() => _errorMessage = _getLocalizedText(
            mr: 'कृपया ४ अंकी MPIN टाका',
            hi: 'कृपया ४ अंकों का MPIN दर्ज करें',
            en: 'Please enter your 4-digit MPIN',
          ));
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final AuthResponse auth = await ApiService.loginWithPhoneMpin(phone, mpin);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.primaryGreen,
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Text(
                  _getLocalizedText(
                    mr: 'लॉगिन यशस्वी झाले!',
                    hi: 'लॉगिन सफल रहा!',
                    en: 'Login successful!',
                  ),
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            duration: const Duration(seconds: 2),
          ),
        );

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => HomeScreen(user: auth.user),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  void _openForgotMpin() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ForgotMpinSheet(
        initialPhone: _phoneController.text.trim(),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _mpinController.text = result;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primaryGreen,
          content: Text(
            _getLocalizedText(
              mr: 'नवीन MPIN सेट झाला. आता लॉगिन करा.',
              hi: 'नया MPIN सेट हो गया है। कृपया लॉगिन करें।',
              en: 'New MPIN set successfully. You can now login.',
            ),
          ),
        ),
      );
    }
  }

  String _getLocalizedText({
    required String mr,
    required String hi,
    required String en,
  }) {
    switch (_selectedLanguage) {
      case 'hi':
        return hi;
      case 'en':
        return en;
      case 'mr':
      default:
        return mr;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Bar / Header
              AppHeader(
                selectedLanguage: _selectedLanguage,
                onLanguageChanged: _onLanguageChanged,
              ),

              const SizedBox(height: 10),

              // Main Elevated Card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                    border: Border.all(color: const Color(0xFFEBF1ED), width: 1),
                  ),
                  padding: const EdgeInsets.all(22.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Card Top: App Logo + "Agrovercity"
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              'assets/images/app_logo_emblem.png',
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Container(
                                color: AppColors.iconBgGreen,
                                child: const Icon(
                                  Icons.eco,
                                  color: AppColors.primaryGreen,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Agrovercity',
                                style: GoogleFonts.inter(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryDarkGreen,
                                ),
                              ),
                              Text(
                                'LEARN • GROW • FEED THE WORLD',
                                style: GoogleFonts.inter(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.8,
                                  color: const Color(0xFF1E7B44),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),
                      const Divider(color: Color(0xFFEFEFEF), thickness: 1, height: 1),
                      const SizedBox(height: 20),

                      // Tab Switcher (Login / Registration)
                      Row(
                        children: [
                          // Login Tab
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(() {
                                _selectedTab = 0;
                                _errorMessage = null;
                              }),
                              borderRadius: BorderRadius.circular(12),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                                decoration: BoxDecoration(
                                  color: _selectedTab == 0
                                      ? (_selectedTab == 0 && _selectedLanguage == 'en' ? const Color(0xFFF2FAF4) : AppColors.primaryGreen)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _selectedTab == 0
                                        ? AppColors.primaryGreen
                                        : AppColors.borderLight,
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.person,
                                      size: 19,
                                      color: _selectedTab == 0 ? Colors.white : AppColors.textMuted,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'लॉगिन (Login)',
                                      style: GoogleFonts.notoSansDevanagari(
                                        fontSize: 13,
                                        fontWeight: _selectedTab == 0
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                        color: _selectedTab == 0
                                            ? Colors.white
                                            : AppColors.textDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 10),

                          // Registration Tab
                          Expanded(
                            child: Semantics(
                              button: true,
                              label: 'RegistrationTab',
                              child: InkWell(
                                onTap: () => setState(() {
                                  _selectedTab = 1;
                                  _errorMessage = null;
                                }),
                                borderRadius: BorderRadius.circular(12),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                                decoration: BoxDecoration(
                                  color: _selectedTab == 1
                                      ? AppColors.primaryGreen
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _selectedTab == 1
                                        ? AppColors.primaryGreen
                                        : AppColors.borderLight,
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.person_add_alt_1_rounded,
                                      size: 18,
                                      color: _selectedTab == 1 ? Colors.white : AppColors.textMuted,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        '+ नया पंजीकरण (Register)',
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.notoSansDevanagari(
                                          fontSize: 12,
                                          fontWeight: _selectedTab == 1
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                          color: _selectedTab == 1
                                              ? Colors.white
                                              : AppColors.textDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Error Banner if present
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline,
                                  color: AppColors.errorRed, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: GoogleFonts.inter(
                                    color: AppColors.errorRed,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Form Body (Login or Registration)
                      if (_selectedTab == 0) ...[
                        _buildLoginForm(),
                      ] else ...[
                        RegistrationWizardScreen(
                          onSwitchToLogin: () => setState(() => _selectedTab = 0),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Test Credentials Quick-Fill Button & Previews
              if (_selectedTab == 0) ...[
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FarmerLandingScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.agriculture_rounded, size: 18, color: AppColors.primaryGreen),
                    label: Text(
                      'Preview Farmer Landing Page (किसान होम स्क्रीन)',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ),
                ),
                Center(
                  child: TextButton.icon(
                    onPressed: _fillTestCredentials,
                    icon: const Icon(Icons.flash_on, size: 16, color: AppColors.primaryGreen),
                    label: Text(
                      'Use Test Credentials (9975721517 / 1234)',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ),
                ),
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const KycVerificationScreen(
                            isStandalone: true,
                            showHeader: true,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.verified_user_outlined, size: 16, color: AppColors.emeraldGreen),
                    label: Text(
                      'Preview Standalone KYC Screen (ई-केवाईसी स्क्रीन)',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.emeraldGreen,
                      ),
                    ),
                  ),
                ),
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SplashScreen(forceLoginDestination: true),
                        ),
                      );
                    },
                    icon: const Icon(Icons.play_circle_outline_rounded, size: 16, color: AppColors.primaryGreen),
                    label: Text(
                      'Replay Logo Splash Video (स्प्लैश स्क्रीन वीडियो)',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoginForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Label: WhatsApp Number
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.iconBgGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.phone_in_talk_rounded,
                color: Color(0xFF25D366),
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Whatsapp Number',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // WhatsApp Number Input Container with +91 Prefix
        Container(
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFFFBFDFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
          ),
          child: Row(
            children: [
              const SizedBox(width: 16),
              Text(
                '+91',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(width: 12),
              Container(
                height: 24,
                width: 1,
                color: const Color(0xFFCBD5E1),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: AppColors.textDark,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: '_ _ _ _ _ _ _ _ _ _',
                    hintStyle: GoogleFonts.inter(
                      color: const Color(0xFF94A3B8),
                      letterSpacing: 2.0,
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        // Label: MPIN
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.iconBgGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_outline_rounded,
                color: AppColors.primaryGreen,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'MPIN',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // MPIN Input Container
        Container(
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFFFBFDFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _mpinController,
                  keyboardType: TextInputType.number,
                  obscureText: _obscureMpin,
                  maxLength: 4,
                  buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: _obscureMpin ? 6.0 : 2.0,
                    color: AppColors.textDark,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Enter 4-digit MPIN',
                    hintStyle: GoogleFonts.inter(
                      color: const Color(0xFF94A3B8),
                      letterSpacing: 0,
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  _obscureMpin
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: const Color(0xFF64748B),
                  size: 22,
                ),
                onPressed: () => setState(() => _obscureMpin = !_obscureMpin),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Forgot MPIN Link
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            onTap: _openForgotMpin,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'MPIN Forget? ',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: AppColors.primaryGreen,
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 24),

        // Primary Button: Secure Login
        Container(
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: AppColors.buttonGradient,
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryGreen.withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleLogin,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.4,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.login_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Secure Login',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
