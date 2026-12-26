import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/kyc_model.dart';
import '../models/persona_option.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/firebase_otp_service.dart';
import '../services/storage_service.dart';
import '../l10n/auth_strings.dart';
import '../theme/app_colors.dart';
import '../utils/land_units.dart';
import '../widgets/kyc_verification_card.dart';
import 'login_screen.dart';

class RegistrationWizardScreen extends StatefulWidget {
  final VoidCallback onSwitchToLogin;

  /// UI language for every wizard string (en/hi/mr) — driven by the login
  /// page's language selector. Also sent to the server as the account's
  /// preferred language.
  final String currentLanguage;

  const RegistrationWizardScreen({
    super.key,
    required this.onSwitchToLogin,
    this.currentLanguage = 'en',
  });

  @override
  State<RegistrationWizardScreen> createState() => _RegistrationWizardScreenState();
}

class _RegistrationWizardScreenState extends State<RegistrationWizardScreen> {
  // Wizard Pipeline (KYC is a fixed step — mainfeatures.md §2.1)
  WizardStepType _currentStepType = WizardStepType.mobileOtp;
  KycVerificationResult? _kycResult;

  /// Localized strings for the currently selected UI language.
  AuthStrings get s => AuthStrings.of(widget.currentLanguage);

  // Step 1 Controllers & States
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  String _selectedState = 'Maharashtra';
  List<String> _states = ['Maharashtra', 'Madhya Pradesh', 'Gujarat', 'Punjab', 'Uttar Pradesh'];
  bool _otpSent = false;
  // Demo-path session state (only used when kUseFirebaseOtp == false).
  String? _otpSessionId;
  String? _devOtp;
  // Firebase Phone Auth transport (otp-android.md Step 3).
  final FirebaseOtpService _otpService = FirebaseOtpService();
  int _resendCountdown = 30;
  Timer? _countdownTimer;

  // Step 2 Controllers & States
  final TextEditingController _mpinController = TextEditingController();
  final TextEditingController _confirmMpinController = TextEditingController();
  bool _obscureMpin = true;
  bool _obscureConfirmMpin = true;

  // Multi-persona selection at registration (mainfeatures.md §2.1).
  // No pre-selected default: the FIRST persona the user taps becomes the
  // primary (web parity — RegisterPage starts with an empty selection and
  // validates "Please select at least one persona" on submit).
  final Set<String> _selectedPersonas = <String>{};

  // Step 3 Controllers & States
  final TextEditingController _villageController = TextEditingController();
  final TextEditingController _tehsilController = TextEditingController();
  final TextEditingController _districtController = TextEditingController();
  final TextEditingController _landAreaController = TextEditingController();
  LandUnit _landUnit = LandUnit.acre;

  /// Land area converted to acres for the API — null when the field is
  /// left empty (farmSizeAcres is optional server-side).
  double? get _landAreaAcres {
    final v = double.tryParse(_landAreaController.text.trim());
    if (v == null || v <= 0) return null;
    return _landUnit.toAcres(v);
  }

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
  bool _registrationProfileSubmitted = false;
  String? _registrationStatus;

  @override
  void initState() {
    super.initState();
    _loadStates();
    _loadLandUnit();
    // Android auto-retrieval: Firebase signs in without the user typing the
    // code — exchange the ID token straight away and skip the OTP screen.
    _otpService.onAutoVerified = _handleAutoVerified;
  }

  Future<void> _handleAutoVerified(String idToken) async {
    if (!mounted || _currentStepType != WizardStepType.mobileOtp) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final auth = await ApiService.firebaseVerify(idToken);
      await _proceedAfterOtp(auth);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  /// Reuse the unit chosen earlier (edit profile / previous attempt) so
  /// land entry stays consistent across the app.
  Future<void> _loadLandUnit() async {
    final unit = landUnitFromKey(await StorageService.getLandUnitKey());
    if (mounted) setState(() => _landUnit = unit);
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
    _landAreaController.dispose();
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
      setState(() => _errorMessage = s.errFullName);
      return;
    }
    if (phone.length < 10) {
      setState(() => _errorMessage = s.errMobileNumber);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (kUseFirebaseOtp) {
        await _otpService.sendOtp('+91$phone');
        setState(() {
          _otpSent = true;
          _errorMessage = null;
          _isLoading = false;
        });
        _startCountdown(30); // Firebase gives no resendAfterSec
      } else {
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
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = firebaseOtpErrorMessage(e);
      });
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

    if (kUseFirebaseOtp) {
      if (otp.length < 4) {
        setState(() => _errorMessage = s.errOtp);
        return;
      }
    } else if (otp.length < 4 || _otpSessionId == null) {
      setState(() => _errorMessage = s.errOtp);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final AuthResponse auth;
      if (kUseFirebaseOtp) {
        // Firebase Phone Auth: confirm the SMS code, then exchange the
        // Firebase ID token for the app token pair.
        final idToken = await _otpService.confirmOtp(otp);
        auth = await ApiService.firebaseVerify(idToken);
      } else {
        auth = await ApiService.verifyOtp(
          rawPhone: phone,
          otp: otp,
          otpSessionId: _otpSessionId!,
        );
      }
      await _proceedAfterOtp(auth);
    } on FirebaseAuthException catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = firebaseOtpErrorMessage(e);
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  /// Shared downstream of every OTP transport (typed code, auto-retrieval).
  /// The number already COMPLETED registration earlier — the wizard
  /// cannot re-register it (swagger: /v1/auth/onboard serves genuinely
  /// NEW numbers only and 409s existing ones). Route to Login instead
  /// of walking the whole wizard into that conflict. Mid-registration
  /// numbers (pendingProfile/pendingKyc — isNewUser=false too) RESUME
  /// the wizard below: registration/profile is idempotent and (re)sets
  /// the MPIN, which such accounts may not have yet (MPIN_NOT_SET).
  Future<void> _proceedAfterOtp(AuthResponse auth) async {
    final registrationStatus = auth.user.registrationStatus ?? 'completed';
    if (!auth.isNewUser && registrationStatus == 'completed') {
      await StorageService.clearAll();
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = s.errAlreadyRegistered;
      });
      // Navigate first, then snackbar post-frame — a SnackBar shown just
      // before pushReplacement dies with the replaced route's Scaffold.
      final messenger = ScaffoldMessenger.of(context);
      final msg = s.errAlreadyRegistered;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: AppColors.primaryGreen,
            content: Text(
              msg,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        );
      });
      return;
    }

    setState(() {
      _currentStepType = WizardStepType.mpin;
      _isLoading = false;
      _errorMessage = null;
    });
  }

  // Action: Step 2 Save MPIN & Route to KYC (if enabled) or directly to Farm Details
  Future<void> _handleSaveMpin() async {
    final mpin = _mpinController.text.trim();
    final confirm = _confirmMpinController.text.trim();

    if (mpin.length != 4) {
      setState(() => _errorMessage = s.errMpinLength);
      return;
    }

    if (mpin != confirm) {
      setState(() => _errorMessage = s.errMpinMismatch);
      return;
    }

    // Web parity (RegisterPage): at least one persona must be selected —
    // there is no pre-selected default persona.
    if (_selectedPersonas.isEmpty) {
      setState(() => _errorMessage = s.errSelectPersona);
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
        // First-selected persona is the primary (web parity:
        // RegisterPage primaryRole = selectedRoles[0]).
        persona: _selectedPersonas.first,
        personas: _selectedPersonas.toList(),
        state: _selectedState,
        district: _districtController.text.trim().isNotEmpty
            ? _districtController.text.trim()
            : 'Nashik',
        village: _villageController.text.trim(),
        language: s.lang,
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
                  s.identityVerified(result.maskedAadhaar),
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

  // Action: Step 3 Complete Registration
  // (OTP-verified flow: /v1/auth/registration/profile → /v1/auth/registration/complete.
  // Path A /v1/auth/onboard — "genuinely NEW phone number only" per swagger,
  // 409 ACCOUNT_EXISTS otherwise — remains only as the no-token fallback.)
  Future<void> _handleCompleteRegistration() async {
    final village = _villageController.text.trim();
    if (village.isEmpty) {
      setState(() => _errorMessage = s.errVillage);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Step 1's OTP verify already ran find-or-create on the server, so
      // this number EXISTS — calling Path A onboard here is what produced
      // the false "already registered" 409. Resume via the OTP-verified
      // flow instead: re-submit the registration profile when the MPIN-step
      // submit didn't land (idempotent per swagger — also un-sticks numbers
      // left mid-registration by an earlier abandoned attempt).
      if (!_registrationProfileSubmitted) {
        try {
          _registrationStatus = await ApiService.submitRegistrationProfile(
            name: _nameController.text.trim(),
            persona: _selectedPersonas.first,
            personas: _selectedPersonas.toList(),
            state: _selectedState,
            district: _districtController.text.trim().isNotEmpty
                ? _districtController.text.trim()
                : 'Nashik',
            village: village,
            language: s.lang,
            farmSizeAcres: _landAreaAcres,
            mpin: _mpinController.text.trim(),
          );
          _registrationProfileSubmitted = true;
        } on ApiException catch (e) {
          // No usable onboarding token (expired/resumed session): Path A is
          // still correct for a genuinely new number; its 409 (number taken)
          // is mapped to login guidance in the outer catch below.
          if (e.statusCode != 401 && e.statusCode != 404) rethrow;
          // Tokens are persisted by onboardUser via saveAuthData.
          await ApiService.onboardUser(
            rawPhone: _phoneController.text.trim(),
            name: _nameController.text.trim(),
            mpin: _mpinController.text.trim(),
            persona: _selectedPersonas.first,
            state: _selectedState,
            district: _districtController.text.trim().isNotEmpty
                ? _districtController.text.trim()
                : 'Nashik',
            village: village,
            farmSizeAcres: _landAreaAcres,
            language: s.lang,
          );
        }
      }

      // 2. KYC verified in the wizard → complete registration FIRST —
      // POST /v1/auth/registration/complete upgrades the scoped onboarding
      // token to a full session (persisted by completeRegistration), which
      // the /v1/users/me/* calls below require.
      if (_registrationProfileSubmitted &&
          _registrationStatus == 'pendingKyc') {
        final kycSessionId = _kycResult?.transactionId;
        if (kycSessionId != null && kycSessionId.startsWith('kycs_')) {
          await ApiService.completeRegistration(sessionId: kycSessionId);
        }
      }

      // 3. Farm details (Tehsil, Soil, Irrigation, Crops). While the account
      // is still pendingKyc (KYC skipped) the server scopes /v1/users/me/*
      // out — updateUserProfile then queues the payload locally and it syncs
      // via flushPendingProfileUpdate once KYC completes.
      try {
        await ApiService.updateUserProfile({
          'tehsil': _tehsilController.text.trim(),
          'village': village,
          'district': _districtController.text.trim(),
          'state': _selectedState,
          if (_landAreaAcres != null) 'landAreaAcres': _landAreaAcres,
          'soilType': _selectedSoilType,
          'irrigationType': _selectedIrrigation,
          'activeCrops': _selectedCrops.toList(),
        });
      } catch (_) {
        // Farm details stay editable later from the profile screens.
      }

      // 4. Persona setup — PUT /v1/users/me/persona-setup. The first-selected
      // persona becomes the primary/active one (web parity). Scoped out while
      // pendingKyc; the persona list itself already went up with
      // registration/profile, and KycPendingScreen retries the farmer unlink
      // after KYC completion.
      try {
        await ApiService.personaSetup(
          profiles: _selectedPersonas.toList(),
          primaryProfile: _selectedPersonas.first,
          village: village,
          tehsil: _tehsilController.text.trim(),
          district: _districtController.text.trim(),
          landAreaAcres: _landAreaAcres,
          soilType: _selectedSoilType,
          irrigationType: _selectedIrrigation,
        );
      } catch (_) {}

      // 5. Record the personas the user actually chose — this drives the
      // switcher's hiding of the farmer persona the server auto-links to
      // every new account.
      await StorageService.saveChosenPersonas(_selectedPersonas.toList());
      if (!_selectedPersonas.contains('farmer')) {
        // Best-effort: while the account is still `pendingKyc` its token is
        // scoped out of /v1/users/me/* (unlink returns false); the unlink is
        // retried after KYC completion in KycPendingScreen.
        await ApiService.unlinkProfile('farmer');
      }

      // 6. Web-flow parity (http://65.20.92.22:5173/): after registration the
      // fresh user is logged out and lands on the Login tab — they sign in
      // with the phone + MPIN they just created. Clear the auto-created
      // session so the next cold start also routes to Login (not dashboard).
      await StorageService.clearAll();

      if (mounted) {
        // Navigate first, then snackbar post-frame — a SnackBar shown just
        // before pushReplacement dies with the replaced route's Scaffold.
        final messenger = ScaffoldMessenger.of(context);
        final msg = s.registrationSuccess;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const LoginScreen(),
          ),
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          messenger.showSnackBar(
            SnackBar(
              backgroundColor: AppColors.primaryGreen,
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      msg,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        });
      }
    } on ApiException catch (e) {
      // 409 ACCOUNT_EXISTS (Path A fallback hit an existing number) — guide
      // to Login instead of surfacing the raw server conflict.
      if (e.statusCode == 409 || e.code == 'ACCOUNT_EXISTS') {
        await StorageService.clearAll();
        if (!mounted) return;
        setState(() => _isLoading = false);
        // Navigate first, then snackbar post-frame (survives the route swap).
        final messenger = ScaffoldMessenger.of(context);
        final msg = s.errAlreadyRegistered;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          messenger.showSnackBar(
            SnackBar(
              backgroundColor: AppColors.primaryGreen,
              content: Text(
                msg,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          );
        });
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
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
          s.addCropDialogTitle,
          style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: s.addCropDialogHint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancelButton),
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

    // Modular step pill: e-KYC marked Optional/वैकल्पिक in the active language
    final localizedTitle =
        s.lang == 'hi' ? stepDef.titleHi : s.lang == 'mr' ? stepDef.titleMr : stepDef.titleEn;
    final String label = stepDef.isOptional
        ? (s.lang == 'hi'
            ? '$localizedTitle (वैकल्पिक)'
            : s.lang == 'mr'
                ? '$localizedTitle (पर्यायी)'
                : '$localizedTitle (Optional)')
        : (localizedTitle.length > 15
            ? '${localizedTitle.substring(0, 13)}...'
            : localizedTitle);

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
      currentLanguage: s.lang,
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.mobileVerificationTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  Text(
                    s.enterNameAndMobile,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Full Name
        Text(
          s.fullNameLabel,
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
                    hintText: s.enterFullNameHint,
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
          s.stateLabel,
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
          s.mobileNumberLabel,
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
                    hintText: s.enterMobileHint,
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
                      s.enterOtpLabel,
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      _resendCountdown > 0
                          ? s.resendOtp(_resendCountdown)
                          : s.resendOtp(0),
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
                            hintText: s.otpHint,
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
                    if (!kUseFirebaseOtp && _devOtp != null) ...[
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
                            ? s.verifyOtpButton
                            : s.sendOtpButton,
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
              s.alreadyHaveAccountLogin,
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
                  s.setMpinTitle,
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  s.createSecretPinSubtitle,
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
          s.createMpinLabel,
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
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: s.createMpinHint,
                    hintStyle: const TextStyle(letterSpacing: 0, fontSize: 13, color: AppColors.textPlaceholder),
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
          s.confirmMpinLabel,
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
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: s.reenterMpinHint,
                    hintStyle: const TextStyle(letterSpacing: 0, fontSize: 13, color: AppColors.textPlaceholder),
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
        // multiple personas. The FIRST selected persona is the primary
        // (web parity — RegisterPage: primaryRole = selectedRoles[0]).
        Text(
          s.selectPersonasLabel,
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          s.selectPersonasSubtitle,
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
            final primaryKey = _selectedPersonas.isEmpty
                ? null
                : _selectedPersonas.first;
            final isPrimary = persona.key == primaryKey;
            return InkWell(
              onTap: () {
                setState(() {
                  if (selected) {
                    // Keep at least one persona selected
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
                  s.saveMpinButton,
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
              s.alreadyHaveAccountLogin,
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
                  s.farmDetailsTitle,
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  s.farmDetailsSubtitle,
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
                    s.ekycVerified(_kycResult!.maskedAadhaar),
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
                    s.villageLabel,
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
                              hintText: s.enterVillageHint,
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
                    s.tehsilLabel,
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
                              hintText: s.enterTehsilHint,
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

        // Land Area — free numeric entry with a unit selector
        // (Acres / Guntha / Bigha). Converted to acres for the API, which
        // has no unit field.
        Text(
          s.landAreaLabel,
          style: GoogleFonts.notoSansDevanagari(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFFFBFDFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    const Icon(Icons.square_foot_outlined, color: AppColors.primaryGreen, size: 19),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _landAreaController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                        ],
                        style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: s.landAreaHint,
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
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFFFBFDFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD6E2DB), width: 1.2),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<LandUnit>(
                    value: _landUnit,
                    isExpanded: true,
                    icon: const Icon(Icons.unfold_more_rounded,
                        color: AppColors.primaryGreen, size: 19),
                    style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark),
                    items: LandUnit.values
                        .map((u) => DropdownMenuItem(value: u, child: Text(u.labelFor(s.lang))))
                        .toList(),
                    onChanged: (u) {
                      if (u == null) return;
                      setState(() => _landUnit = u);
                      StorageService.saveLandUnit(u.key);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Soil Type Section
        Text(
          s.soilTypeLabel,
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
          s.irrigationLabel,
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
              s.cropsLabel,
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
                      s.addCropButton,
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
                        s.completeRegistrationButton,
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
