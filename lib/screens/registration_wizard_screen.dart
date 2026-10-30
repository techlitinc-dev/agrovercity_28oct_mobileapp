import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/kyc_model.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/kyc_verification_card.dart';
import 'home_screen.dart';

class RegistrationWizardScreen extends StatefulWidget {
  final VoidCallback onSwitchToLogin;
  final bool? enableKyc;

  const RegistrationWizardScreen({
    super.key,
    required this.onSwitchToLogin,
    this.enableKyc,
  });

  @override
  State<RegistrationWizardScreen> createState() => _RegistrationWizardScreenState();
}

class _RegistrationWizardScreenState extends State<RegistrationWizardScreen> {
  // Configurable Wizard Pipeline
  late bool _enableKyc;
  WizardStepType _currentStepType = WizardStepType.mobileOtp;
  KycVerificationResult? _kycResult;

  // Step 1 Controllers & States
  final TextEditingController _nameController = TextEditingController(text: 'Ram Singh');
  final TextEditingController _phoneController = TextEditingController(text: '9823456789');
  final TextEditingController _otpController = TextEditingController();
  String _selectedState = 'Maharashtra';
  List<String> _states = ['Maharashtra', 'Madhya Pradesh', 'Gujarat', 'Punjab', 'Uttar Pradesh'];
  bool _otpSent = false;
  String? _otpSessionId;
  String? _devOtp;
  int _resendCountdown = 30;
  Timer? _countdownTimer;

  // Step 2 Controllers & States
  final TextEditingController _mpinController = TextEditingController(text: '1234');
  final TextEditingController _confirmMpinController = TextEditingController(text: '1234');
  bool _obscureMpin = true;
  bool _obscureConfirmMpin = true;

  // Step 3 Controllers & States
  final TextEditingController _villageController = TextEditingController(text: 'Pimpalgaon');
  final TextEditingController _tehsilController = TextEditingController(text: 'Niphad');
  final TextEditingController _districtController = TextEditingController(text: 'Nashik');
  double _landAreaAcres = 3.5;

  String _selectedSoilType = 'काली मिट्टी (Black Cotton)';
  final List<String> _soilTypes = [
    'काली मिट्टी (Black Cotton)',
    'लाल मिट्टी (Red Loamy)',
    'रेतीली मिट्टी (Sandy Loam)',
    'जलोढ़ मिट्टी (Alluvial)',
  ];

  String _selectedIrrigation = 'ड्रिप सिंचाई (Drip)';
  final List<String> _irrigationTypes = [
    'ड्रिप सिंचाई (Drip)',
    'स्प्रिंकलर (Sprinkler)',
    'नहर (Canal)',
    'बोरवेल (Borewell)',
    'वर्षा आधारित (Rainfed)',
  ];

  final Set<String> _selectedCrops = {'Tomato (टमाटर)', 'Wheat (गेहूं)', 'Onion (प्याज)'};
  final List<String> _crops = [
    'Tomato (टमाटर)',
    'Wheat (गेहूं)',
    'Onion (प्याज)',
    'Grapes (अंगूर)',
    'Cotton (कपास)',
    'Soybean (सोयाबीन)',
    'Sugarcane (गन्ना)',
    'Pomegranate (अनार)',
    'Maize (मक्का)',
  ];

  // General States
  bool _isLoading = false;
  String? _errorMessage;
  String? _createdAccessToken;

  @override
  void initState() {
    super.initState();
    _enableKyc = widget.enableKyc ?? AppFeatureConfig.enableKyc;
    _loadStates();
  }

  /// Configurable wizard pipeline: dynamically adapts based on _enableKyc feature flag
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

    if (_enableKyc) {
      list.add(const WizardStepDefinition(
        type: WizardStepType.kyc,
        id: 'step_kyc',
        titleHi: 'ई-केवाईसी (e-KYC)',
        titleEn: 'e-KYC',
        titleMr: 'ई-केवायसी',
        isOptional: true,
      ));
    }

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
      setState(() => _errorMessage = 'कृपया किसान का पूरा नाम दर्ज करें (Enter full name)');
      return;
    }
    if (phone.length < 10) {
      setState(() => _errorMessage = 'कृपया वैध 10-अंकीय मोबाइल नंबर दर्ज करें (Enter 10-digit number)');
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
      setState(() => _errorMessage = 'कृपया 4-अंकीय OTP दर्ज करें (Enter 4-digit OTP)');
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
        if (_mpinController.text.isEmpty) _mpinController.text = '1234';
        if (_confirmMpinController.text.isEmpty) _confirmMpinController.text = '1234';
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  // Action: Step 2 Save MPIN & Route to KYC (if enabled) or directly to Farm Details
  void _handleSaveMpin() {
    final mpin = _mpinController.text.trim();
    final confirm = _confirmMpinController.text.trim();

    if (mpin.length != 4) {
      setState(() => _errorMessage = 'कृपया 4-अंकीय MPIN बनाएं (MPIN must be 4 digits)');
      return;
    }

    if (mpin != confirm) {
      setState(() => _errorMessage = 'दोनों MPIN मेल नहीं खाते हैं (MPINs do not match)');
      return;
    }

    setState(() {
      // Architectural Isolation: route to KYC if enabled, else directly to farm details
      if (_enableKyc) {
        _currentStepType = WizardStepType.kyc;
      } else {
        _currentStepType = WizardStepType.farmDetails;
      }
      _errorMessage = null;
    });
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
                  'पहचान सत्यापन पूर्ण: ${result.maskedAadhaar}',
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
      setState(() => _errorMessage = 'कृपया गाँव का नाम दर्ज करें (Enter village name)');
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
        language: 'hi',
      );

      _createdAccessToken = auth.accessToken;

      // 2. Update farm details (Soil, Irrigation, Crops, Tehsil)
      UserModel updatedUser = auth.user;
      if (_createdAccessToken != null) {
        try {
          updatedUser = await ApiService.updateProfile(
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

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.primaryGreen,
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 10),
                Text(
                  'पंजीकरण सफलतापूर्वक पूर्ण हुआ! (Registration Complete)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        );

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => HomeScreen(user: updatedUser),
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
          'अन्य फसल जोड़ें (Add Crop)',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'e.g. Mustard (सरसों), Cotton',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('रद्द करें (Cancel)'),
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
            child: const Text('जोड़ें (Add)', style: TextStyle(color: Colors.white)),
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

        const SizedBox(height: 14),

        // Interactive Feature Flag Switcher (Proves Decoupled Architecture)
        _buildFeatureFlagToggle(),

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

  // --- FEATURE FLAG TOGGLE PILL ---
  Widget _buildFeatureFlagToggle() {
    return Center(
      child: InkWell(
        onTap: () {
          setState(() {
            _enableKyc = !_enableKyc;
            AppFeatureConfig.enableKyc = _enableKyc;
            // If currently on KYC and disabled, safely advance to farm details
            if (!_enableKyc && _currentStepType == WizardStepType.kyc) {
              _currentStepType = WizardStepType.farmDetails;
            }
          });
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: _enableKyc ? AppColors.emeraldLight : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _enableKyc ? AppColors.emeraldBorder : AppColors.borderLight,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _enableKyc ? Icons.toggle_on_rounded : Icons.toggle_off_rounded,
                size: 20,
                color: _enableKyc ? AppColors.emeraldGreen : AppColors.textPlaceholder,
              ),
              const SizedBox(width: 6),
              Text(
                _enableKyc
                    ? 'ENABLE_KYC = true (KYC चरण सक्रिय)'
                    : 'ENABLE_KYC = false (बायपास - शून्य निर्भरता)',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _enableKyc ? AppColors.emeraldDark : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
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
        ? 'ई-केवाईसी (वैकल्पिक)'
        : (stepDef.titleHi.length > 15
            ? '${stepDef.titleHi.substring(0, 13)}...'
            : stepDef.titleHi);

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
      currentLanguage: 'hi',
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
                  'मोबाइल नंबर सत्यापन (OTP)',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  'कृपया अपना नाम और मोबाइल नंबर दर्ज करें',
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
          'किसान का पूरा नाम (Full Name) *',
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
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Ram Singh',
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
          'राज्य (State) *',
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
          'मोबाइल नंबर (Mobile Number) *',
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
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: '9823456789',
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
                      '4-अंकीय OTP दर्ज करें:',
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      _resendCountdown > 0
                          ? 'पुन: भेजें ($_resendCountdown s)'
                          : 'पुन: OTP भेजें',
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
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: '1 2 3 4',
                            hintStyle: TextStyle(letterSpacing: 6, color: AppColors.textPlaceholder),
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
                            ? '✓ OTP सत्यापित करें और आगे बढ़ें →'
                            : 'OTP भेजें (Send OTP) →',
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
              'पहले से खाता है? सीधा लॉगिन करें →',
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
                  'सुरक्षित 4-अंकीय MPIN सेट करें',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  'लॉगिन के लिए अपना 4-अंकीय गुप्त पिन बनाएं',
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
          '4-अंकीय नया MPIN बनाएं (Create MPIN) *',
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
                    hintText: '4-अंकीय MPIN दर्ज करें (e.g. 1234)',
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
          'MPIN दोबारा दर्ज करें (Confirm MPIN) *',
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
                    hintText: 'वही MPIN दोबारा दर्ज करें',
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
                  '🔒 MPIN सहेजें और आगे बढ़ें →',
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
              'पहले से खाता है? सीधा लॉगिन करें →',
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
                  'खेत व फसल का विवरण',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  'भूमि का आकार और उगाई जाने वाली फसलें चुनें',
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
                    'पहचान सत्यापित: ${_kycResult!.maskedAadhaar} (e-KYC Verified)',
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
                    'गाँव (Village) *',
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
                            decoration: const InputDecoration(border: InputBorder.none, isDense: true),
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
                    'तहसील (Tehsil)',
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
                            decoration: const InputDecoration(border: InputBorder.none, isDense: true),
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
              'खेत का क्षेत्रफल (Land Area):',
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
                '${_landAreaAcres.toStringAsFixed(1)} एकड़ (Acres)',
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
          'मिट्टी का प्रकार (Soil Type):',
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
          'सिंचाई का प्रकार (Irrigation):',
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
              'फसलें (Crops):',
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
                      'अन्य फसल जोड़ें +',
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
                        '✓ पंजीकरण पूर्ण करें (Complete) →',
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
