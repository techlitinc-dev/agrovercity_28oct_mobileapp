import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/kyc_model.dart';
import '../models/persona_option.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../widgets/kyc_verification_card.dart';
import 'login_screen.dart';

class RegistrationWizardScreen extends StatefulWidget {
  final VoidCallback onSwitchToLogin;

  const RegistrationWizardScreen({
    super.key,
    required this.onSwitchToLogin,
  });

  @override
  State<RegistrationWizardScreen> createState() => _RegistrationWizardScreenState();
}

class _RegistrationWizardScreenState extends State<RegistrationWizardScreen> {
  // Wizard Pipeline (KYC is a fixed step — mainfeatures.md §2.1)
  WizardStepType _currentStepType = WizardStepType.mobileOtp;
  KycVerificationResult? _kycResult;

  // Step 1 Controllers & States
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  String _selectedState = 'Maharashtra';
  List<String> _states = ['Maharashtra', 'Madhya Pradesh', 'Gujarat', 'Punjab', 'Uttar Pradesh'];
  bool _otpSent = false;
  String? _otpSessionId;
  String? _devOtp;
  int _resendCountdown = 30;
  Timer? _countdownTimer;

  // Step 2 Controllers & States
  final TextEditingController _mpinController = TextEditingController();
  final TextEditingController _confirmMpinController = TextEditingController();
  bool _obscureMpin = true;
  bool _obscureConfirmMpin = true;

  // Multi-persona selection at registration (mainfeatures.md §2.1).
  // One account, multiple personas — farmer is the default primary.
  final Set<String> _selectedPersonas = {'farmer'};

  // Step 3 Controllers & States
  final TextEditingController _villageController = TextEditingController();
  final TextEditingController _tehsilController = TextEditingController();
  final TextEditingController _districtController = TextEditingController();
  double _landAreaAcres = 3.5;

  String _selectedSoilType = 'Black Cotton';
  final List<String> _soilTypes = [
    'Black Cotton',
    'Red Loamy',
    'Sandy Loam',
    'Alluvial',
  ];

  String _selectedIrrigation = 'Drip';
  final List<String> _irrigationTypes = [
    'Drip',
    'Sprinkler',
    'Canal',
    'Borewell',
    'Rainfed',
  ];

  final Set<String> _selectedCrops = {'Tomato', 'Wheat', 'Onion'};
  final List<String> _crops = [
    'Tomato',
    'Wheat',
    'Onion',
    'Grapes',
    'Cotton',
    'Soybean',
    'Sugarcane',
    'Pomegranate',
    'Maize',
  ];

  // General States
  bool _isLoading = false;
  String? _errorMessage;
  String? _createdAccessToken;
  bool _registrationProfileSubmitted = false;
  String? _registrationStatus;

  @override
  void initState() {
    super.initState();
    _loadStates();
  }

  /// Wizard pipeline: Mobile → MPIN → KYC → Farm Details
  /// (KYC is a fixed step — mainfeatures.md §2.1)
  List<WizardStepDefinition> get _activeSteps {
    int counter = 1;
    final list = <WizardStepDefinition>[];

    list.add(WizardStepDefinition(
      type: WizardStepType.mobileOtp,
      id: 'step_mobile',
      titleHi: '$counter. मोबाइल व OTP',
      titleEn: '$counter. Mobile & OTP',
      titleMr: '$counter. मोबाईल व OTP',
    ));
    counter++;

    list.add(WizardStepDefinition(
      type: WizardStepType.mpin,
      id: 'step_mpin',
      titleHi: '$counter. MPIN सुरक्षा',
      titleEn: '$counter. MPIN Setup',
      titleMr: '$counter. MPIN सुरक्षा',
    ));
    counter++;

    list.add(const WizardStepDefinition(
      type: WizardStepType.kyc,
      id: 'step_kyc',
      titleHi: 'ई-केवाईसी (e-KYC)',
      titleEn: 'e-KYC',
      titleMr: 'ई-केवायसी',
      isOptional: true,
    ));

    list.add(WizardStepDefinition(
      type: WizardStepType.farmDetails,
      id: 'step_farm',
      titleHi: '$counter. खेत व फसल',
      titleEn: '$counter. Farm & Crops',
      titleMr: '$counter. शेत व पिके',
    ));

    return list;
  }

  Future<void> _loadStates() async {
    final fetched = await ApiService.getStates();
    if (mounted && fetched.isNotEmpty) {
      setState(() {
        _states = fetched;
        if (!_states.contains(_selectedState)) {
          _selectedState = _states.first;
        }
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    _mpinController.dispose();
    _confirmMpinController.dispose();
    _villageController.dispose();
    _tehsilController.dispose();
    _districtController.dispose();
    super.dispose();
  }

  void _startCountdown([int seconds = 30]) {
    _countdownTimer?.cancel();
    setState(() => _resendCountdown = seconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown > 0) {
        setState(() => _resendCountdown--);
      } else {
        timer.cancel();
      }
    });
  }

  // Action: Step 1 Send OTP
  Future<void> _handleSendOtp() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty) {
      setState(() => _errorMessage = 'Please enter your full name');
      return;
    }
    if (phone.length < 10) {
      setState(() => _errorMessage = 'Please enter a valid 10-digit mobile number');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await ApiService.sendOtp(phone);
      setState(() {
        _otpSent = true;
        _otpSessionId = res['otpSessionId']?.toString();
        _devOtp = res['devOtp']?.toString();
        if (_devOtp != null) {
          _otpController.text = _devOtp!;
        }
        _isLoading = false;
      });
      _startCountdown(res['resendAfterSec'] as int? ?? 30);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  // Action: Step 1 Verify OTP & Proceed to Step 2
  Future<void> _handleVerifyOtp() async {
    final phone = _phoneController.text.trim();
    final otp = _otpController.text.trim();

    if (otp.length < 4 || _otpSessionId == null) {
      setState(() => _errorMessage = 'Please enter the 4-digit OTP');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await ApiService.verifyOtp(
        rawPhone: phone,
        otp: otp,
        otpSessionId: _otpSessionId!,
      );

      setState(() {
        _currentStepType = WizardStepType.mpin;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  // Action: Step 2 Save MPIN & Route to KYC (if enabled) or directly to Farm Details
  Future<void> _handleSaveMpin() async {
    final mpin = _mpinController.text.trim();
    final confirm = _confirmMpinController.text.trim();

    if (mpin.length != 4) {
      setState(() => _errorMessage = 'Please create a 4-digit MPIN');
      return;
    }

    if (mpin != confirm) {
      setState(() => _errorMessage = 'MPINs do not match');
      return;
    }

    setState(() {
      // KYC is a fixed wizard step (mainfeatures.md §2.1)
      _currentStepType = WizardStepType.kyc;
      _errorMessage = null;
    });

    // Best-effort: submit the registration profile with the MPIN right away
    // (POST /v1/auth/registration/profile) using the onboarding token from
    // the OTP step. Failure is non-blocking — Path A onboard at the final
    // step remains the fallback.
    try {
      final status = await ApiService.submitRegistrationProfile(
        name: _nameController.text.trim(),
        persona: 'farmer',
        personas: _selectedPersonas.toList(),
        state: _selectedState,
        district: _districtController.text.trim().isNotEmpty
            ? _districtController.text.trim()
            : 'Nashik',
        village: _villageController.text.trim(),
        language: 'en',
        farmSizeAcres: _landAreaAcres,
        mpin: mpin,
      );
      _registrationProfileSubmitted = true;
      _registrationStatus = status;
    } catch (_) {}
  }

  // Action: Modular KYC Step Verified Callback
  void _handleKycVerified(KycVerificationResult result) {
    setState(() {
      _kycResult = result;
      _currentStepType = WizardStepType.farmDetails;
      _errorMessage = null;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Row(
            children: [
              const Icon(Icons.verified_user_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Identity verified: ${result.maskedAadhaar}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  // Action: Modular KYC Step Skipped Callback (Zero Dependency)
  void _handleKycSkipped() {
    setState(() {
      _kycResult = null;
      _currentStepType = WizardStepType.farmDetails;
      _errorMessage = null;
    });
  }

  // Action: Step 3 Complete Registration (Path A: /v1/auth/onboard + /v1/users/me)
  Future<void> _handleCompleteRegistration() async {
    final village = _villageController.text.trim();
    if (village.isEmpty) {
      setState(() => _errorMessage = 'Please enter your village name');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Onboard User on server
      final AuthResponse auth = await ApiService.onboardUser(
        rawPhone: _phoneController.text.trim(),
        name: _nameController.text.trim(),
        mpin: _mpinController.text.trim(),
        state: _selectedState,
        district: _districtController.text.trim().isNotEmpty
            ? _districtController.text.trim()
            : 'Nashik',
        village: village,
        farmSizeAcres: _landAreaAcres,
        language: 'en',
      );

      _createdAccessToken = auth.accessToken;

      // 2. Update farm details (Soil, Irrigation, Crops, Tehsil)
      if (_createdAccessToken != null) {
        try {
          await ApiService.updateProfile(
            accessToken: _createdAccessToken!,
            tehsil: _tehsilController.text.trim(),
            village: village,
            district: _districtController.text.trim(),
            state: _selectedState,
            landAreaAcres: _landAreaAcres,
            soilType: _selectedSoilType,
            irrigationType: _selectedIrrigation,
            activeCrops: _selectedCrops.toList(),
          );
        } catch (_) {
          // If secondary profile update fails, primary onboarding succeeded
        }
      }

      // 3. Persona setup during onboarding — PUT /v1/users/me/persona-setup
      try {
        await ApiService.personaSetup(
          profiles: _selectedPersonas.toList(),
          primaryProfile: 'farmer',
          village: village,
          tehsil: _tehsilController.text.trim(),
          district: _districtController.text.trim(),
          landAreaAcres: _landAreaAcres,
          soilType: _selectedSoilType,
          irrigationType: _selectedIrrigation,
        );
      } catch (_) {}

      // 4. Complete the registration lifecycle when the profile was submitted
      // during the MPIN step — POST /v1/auth/registration/complete with the
      // live KYC session id (time-boxed; Path A onboard above is the fallback).
      if (_registrationProfileSubmitted &&
          _registrationStatus == 'pendingKyc') {
        final kycSessionId = _kycResult?.transactionId;
        if (kycSessionId != null && kycSessionId.startsWith('kycs_')) {
          await ApiService.completeRegistration(sessionId: kycSessionId);
        }
      }

      // 5. Web-flow parity (http://65.20.92.22:5173/): after registration the
      // fresh user is logged out and lands on the Login tab — they sign in
      // with the phone + MPIN they just created. Clear the auto-created
      // session so the next cold start also routes to Login (not dashboard).
      await StorageService.clearAll();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.primaryGreen,
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Registration successful! Please login with your MPIN.',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        );

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const LoginScreen(),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  // Add Custom Crop Dialog
  void _openAddCropDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Add Crop',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'e.g. Mustard, Cotton',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final newCrop = controller.text.trim();
              if (newCrop.isNotEmpty) {
                setState(() {
                  if (!_crops.contains(newCrop)) {
                    _crops.insert(0, newCrop);
                  }
                  _selectedCrops.add(newCrop);
                });
                Navigator.pop(ctx);
              }
            },
            child: const Text('Add', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Modular Decoupled Stepper Bar
        _buildStepperBar(),

        const SizedBox(height: 16),

        // Error message banner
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
                const Icon(Icons.error_outline, color: AppColors.errorRed, size: 20),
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

        // Step Content (Decoupled Modular Pipeline)
        if (_currentStepType == WizardStepType.mobileOtp)
          _buildStep1MobileOtp()
        else if (_currentStepType == WizardStepType.mpin)
          _buildStep2MpinSecurity()
        else if (_currentStepType == WizardStepType.kyc)
          _buildStepKyc()
        else
          _buildStep3FarmAndCrops(),
      ],
    );
  }

  // --- MODULAR STEPPER WIDGET ---
  Widget _buildStepperBar() {
    final activeSteps = _activeSteps;
    final currentIndex =
        activeSteps.indexWhere((s) => s.type == _currentStepType);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < activeSteps.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _buildStepChip(
              stepDef: activeSteps[i],
              stepIndex: i,
              isActive: activeSteps[i].type == _currentStepType,
              isCompleted: currentIndex > i,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepChip({
    required WizardStepDefinition stepDef,
    required int stepIndex,
    required bool isActive,
    required bool isCompleted,
  }) {
    Color borderColor = AppColors.borderLight;
    Color textColor = AppColors.textMuted;
    Widget leadingIcon = Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.borderLight, width: 1.5),
      ),
    );

    if (isCompleted) {
      borderColor = AppColors.emeraldGreen;
      textColor = AppColors.primaryDarkGreen;
      leadingIcon = Container(
        width: 16,
        height: 16,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.emeraldGreen,
        ),
        child: const Icon(Icons.check, size: 11, color: Colors.white),
      );
    } else if (isActive) {
      borderColor = AppColors.emeraldGreen;
      textColor = AppColors.primaryDarkGreen;
      leadingIcon = Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.emeraldGreen, width: 2),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.emeraldGreen,
          ),
        ),
      );
    }

    // Modular step pill: ई-केवाईसी (e-KYC) marked as वैकल्पिक / Optional
    final String label = stepDef.isOptional
        ? 'e-KYC (Optional)'
        : (stepDef.titleEn.length > 15
            ? '${stepDef.titleEn.substring(0, 13)}...'
            : stepDef.titleEn);

    return InkWell(
      onTap: () => setState(() {
        _currentStepType = stepDef.type;
        _errorMessage = null;
      }),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isActive || isCompleted ? const Color(0xFFF2FAF4) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: isActive ? 1.5 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            leadingIcon,
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 12,
                fontWeight:
                    isActive || isCompleted ? FontWeight.bold : FontWeight.w500,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- MODULAR KYC STEP VIEW ---
  Widget _buildStepKyc() {
    return KycVerificationCard(
      currentLanguage: 'en',
      onVerified: _handleKycVerified,
      onSkip: _handleKycSkipped,
    );
  }

  // --- STEP 1: MOBILE & OTP VIEW (1.jpg & 2.jpg) ---
  Widget _buildStep1MobileOtp() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Title Badge
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.iconBgGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.smartphone_rounded, color: AppColors.primaryGreen, size: 20),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mobile Number Verification (OTP)',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  'Please enter your name and mobile number',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Full Name
        Text(
          'Full Name *',
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFFFBFDFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              const Icon(Icons.person_outline_rounded, color: AppColors.primaryGreen, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _nameController,
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 15),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Enter your full name',
                    hintStyle: GoogleFonts.notoSansDevanagari(
                      fontSize: 13,
                      color: AppColors.textPlaceholder,
                    ),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // State Dropdown
        Text(
          'State *',
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFFFBFDFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _states.contains(_selectedState) ? _selectedState : _states.first,
              isExpanded: true,
              icon: const Icon(Icons.arrow_drop_down_rounded, color: AppColors.textMuted),
              items: _states.map((st) {
                return DropdownMenuItem(
                  value: st,
                  child: Text(
                    st,
                    style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedState = val);
              },
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Mobile Number with Flag
        Text(
          'Mobile Number *',
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFFFBFDFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
          ),
          child: Row(
            children: [
              const SizedBox(width: 14),
              const Text('🇮🇳', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Text(
                '+91',
                style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(width: 10),
              Container(height: 22, width: 1, color: const Color(0xFFCBD5E1)),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    letterSpacing: 1.2,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Enter 10-digit mobile number',
                    hintStyle: GoogleFonts.notoSansDevanagari(
                      fontSize: 13,
                      color: AppColors.textPlaceholder,
                      letterSpacing: 0,
                    ),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // OTP Section (Appears after "Send OTP" is tapped, matching 2.jpg)
        if (_otpSent) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF6FCF8),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBBE1C8), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Enter 4-digit OTP:',
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      _resendCountdown > 0
                          ? 'Resend (${_resendCountdown}s)'
                          : 'Resend OTP',
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _resendCountdown > 0
                            ? AppColors.textMuted
                            : AppColors.primaryGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.primaryGreen, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: TextField(
                          controller: _otpController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 8,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: 'OTP',
                            hintStyle: GoogleFonts.inter(
                              letterSpacing: 4,
                              color: AppColors.textPlaceholder,
                              fontSize: 15,
                            ),
                            isDense: true,
                          ),
                        ),
                      ),
                    ),
                    if (_devOtp != null) ...[
                      const SizedBox(width: 10),
                      InkWell(
                        onTap: () {
                          setState(() => _otpController.text = _devOtp!);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF86EFAC)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.bolt_rounded, size: 16, color: AppColors.primaryGreen),
                              Text(
                                _devOtp!,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AppColors.primaryDarkGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Action Button: Send OTP or Verify OTP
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
            onPressed: _isLoading
                ? null
                : (_otpSent ? _handleVerifyOtp : _handleSendOtp),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _otpSent ? Icons.check_circle_outline_rounded : Icons.chat_bubble_outline_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _otpSent
                            ? '✓ Verify OTP & Continue →'
                            : 'Send OTP →',
                        style: GoogleFonts.notoSansDevanagari(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
          ),
        ),

        const SizedBox(height: 16),

        // Already have an account link
        Center(
          child: TextButton(
            onPressed: widget.onSwitchToLogin,
            child: Text(
              'Already have an account? Login →',
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryGreen,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- STEP 2: MPIN SECURITY VIEW (3.jpg) ---
  Widget _buildStep2MpinSecurity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Title Badge
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.iconBgGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.password_rounded, color: AppColors.primaryGreen, size: 20),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Set a Secure 4-Digit MPIN',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  'Create your 4-digit secret PIN for login',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Field 1: Create MPIN
        Text(
          'Create New 4-Digit MPIN *',
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFFFBFDFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primaryLightGreen,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('123', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryGreen)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _mpinController,
                  keyboardType: TextInputType.number,
                  obscureText: _obscureMpin,
                  maxLength: 4,
                  buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: _obscureMpin ? 6.0 : 2.0,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Enter 4-digit MPIN (e.g. 1234)',
                    hintStyle: TextStyle(letterSpacing: 0, fontSize: 13, color: AppColors.textPlaceholder),
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(_obscureMpin ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20, color: AppColors.textMuted),
                onPressed: () => setState(() => _obscureMpin = !_obscureMpin),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Field 2: Confirm MPIN
        Text(
          'Confirm MPIN *',
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFFFBFDFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primaryLightGreen,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('123', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryGreen)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _confirmMpinController,
                  keyboardType: TextInputType.number,
                  obscureText: _obscureConfirmMpin,
                  maxLength: 4,
                  buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: _obscureConfirmMpin ? 6.0 : 2.0,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Re-enter the same MPIN',
                    hintStyle: TextStyle(letterSpacing: 0, fontSize: 13, color: AppColors.textPlaceholder),
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(_obscureConfirmMpin ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20, color: AppColors.textMuted),
                onPressed: () => setState(() => _obscureConfirmMpin = !_obscureConfirmMpin),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Multi-persona selection (mainfeatures.md §2.1): one account,
        // multiple personas. Farmer stays the primary persona.
        Text(
          'Select Your Personas *',
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'One account, multiple profiles — switch anytime from the Profile Switcher',
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 11,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: PersonaOption.allPersonas.map((persona) {
            final selected = _selectedPersonas.contains(persona.key);
            final isPrimary = persona.key == 'farmer';
            return InkWell(
              onTap: () {
                setState(() {
                  if (selected) {
                    // Keep at least one persona; farmer is the primary
                    if (_selectedPersonas.length > 1) {
                      _selectedPersonas.remove(persona.key);
                    }
                  } else {
                    _selectedPersonas.add(persona.key);
                  }
                });
              },
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? persona.iconBgColor : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected ? persona.iconColor : const Color(0xFFD6E2DB),
                    width: selected ? 1.5 : 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? Icons.check_circle_rounded : persona.icon,
                      size: 16,
                      color: selected ? persona.iconColor : AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isPrimary ? '${persona.title} ★' : persona.title,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? persona.iconColor : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),

        // Action Button: Save MPIN & Proceed to Step 3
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
            onPressed: _handleSaveMpin,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  '🔒 Save MPIN & Continue →',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        Center(
          child: TextButton(
            onPressed: widget.onSwitchToLogin,
            child: Text(
              'Already have an account? Login →',
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryGreen,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- STEP 3: FARM & CROPS VIEW (4.jpg & 5.jpg) ---
  Widget _buildStep3FarmAndCrops() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Title Badge
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.iconBgGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.landscape_rounded, color: AppColors.primaryGreen, size: 20),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Farm & Crop Details',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  'Select your land size and crops grown',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),

        // Optional verified KYC banner (shows only if user chose to verify)
        if (_kycResult != null && _kycResult!.isVerified) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.emeraldLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.emeraldBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_rounded,
                    size: 18, color: AppColors.emeraldGreen),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'e-KYC Verified: ${_kycResult!.maskedAadhaar}',
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.emeraldDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 20),

        // Village & Tehsil Two-Column Row
        Row(
          children: [
            // Village
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Village *',
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBFDFB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        const Icon(Icons.home_outlined, color: AppColors.primaryGreen, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _villageController,
                            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Enter village',
                              hintStyle: GoogleFonts.notoSansDevanagari(
                                fontSize: 12,
                                color: AppColors.textPlaceholder,
                              ),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            // Tehsil
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tehsil',
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBFDFB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        const Icon(Icons.location_city_outlined, color: AppColors.primaryGreen, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _tehsilController,
                            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Enter tehsil',
                              hintStyle: GoogleFonts.notoSansDevanagari(
                                fontSize: 12,
                                color: AppColors.textPlaceholder,
                              ),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Land Area Slider Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Land Area:',
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                '${_landAreaAcres.toStringAsFixed(1)} Acres',
                style: GoogleFonts.notoSansDevanagari(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryDarkGreen,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.primaryGreen,
            inactiveTrackColor: const Color(0xFFE2E8F0),
            thumbColor: AppColors.primaryGreen,
            overlayColor: AppColors.primaryGreen.withValues(alpha: 0.15),
            trackHeight: 5,
          ),
          child: Slider(
            value: _landAreaAcres,
            min: 0.5,
            max: 25.0,
            divisions: 49,
            onChanged: (val) => setState(() => _landAreaAcres = val),
          ),
        ),

        const SizedBox(height: 16),

        // Soil Type Section
        Text(
          'Soil Type:',
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _soilTypes.map((type) {
            final isSelected = _selectedSoilType == type;
            return InkWell(
              onTap: () => setState(() => _selectedSoilType = type),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primaryGreen : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? AppColors.primaryGreen : const Color(0xFFD6E2DB),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[
                      const Icon(Icons.check, size: 15, color: Colors.white),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      type,
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? Colors.white : AppColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),

        // Irrigation Type Section
        Text(
          'Irrigation:',
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _irrigationTypes.map((type) {
            final isSelected = _selectedIrrigation == type;
            return InkWell(
              onTap: () => setState(() => _selectedIrrigation = type),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primaryGreen : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? AppColors.primaryGreen : const Color(0xFFD6E2DB),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[
                      const Icon(Icons.check, size: 15, color: Colors.white),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      type,
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? Colors.white : AppColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),

        // Crops Section with "Add Other Crop"
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Crops:',
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            InkWell(
              onTap: _openAddCropDialog,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_circle_outline_rounded, size: 14, color: Color(0xFFB45309)),
                    const SizedBox(width: 4),
                    Text(
                      '+ Add Crop',
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _crops.map((crop) {
            final isSelected = _selectedCrops.contains(crop);
            return InkWell(
              onTap: () {
                setState(() {
                  if (isSelected) {
                    _selectedCrops.remove(crop);
                  } else {
                    _selectedCrops.add(crop);
                  }
                });
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primaryGreen : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? AppColors.primaryGreen : const Color(0xFFD6E2DB),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[
                      const Icon(Icons.check, size: 15, color: Colors.white),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      crop,
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? Colors.white : AppColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 28),

        // Action Button: Complete Registration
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
            onPressed: _isLoading ? null : _handleCompleteRegistration,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        '✓ Complete Registration →',
                        style: GoogleFonts.notoSansDevanagari(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
          ),
        ),

        const SizedBox(height: 16),
      ],
    );
  }
}
