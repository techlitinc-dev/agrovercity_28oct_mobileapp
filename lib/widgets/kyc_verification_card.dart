import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/kyc_model.dart';
import '../theme/app_colors.dart';
import 'aadhaar_number_formatter.dart';

/// Modular, plug-and-play KYC Verification Card widget.
/// Completely decoupled from registration state with zero hard dependencies.
class KycVerificationCard extends StatefulWidget {
  final ValueChanged<KycVerificationResult> onVerified;
  final VoidCallback onSkip;
  final String? initialAadhaar;
  final String currentLanguage;

  const KycVerificationCard({
    super.key,
    required this.onVerified,
    required this.onSkip,
    this.initialAadhaar,
    this.currentLanguage = 'hi',
  });

  @override
  State<KycVerificationCard> createState() => _KycVerificationCardState();
}

class _KycVerificationCardState extends State<KycVerificationCard>
    with SingleTickerProviderStateMixin {
  // Aadhaar input controller
  late final TextEditingController _aadhaarController;

  // 6-digit OTP Controllers & FocusNodes
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());

  // State flags
  bool _otpSent = false;
  bool _isSendingOtp = false;
  bool _isVerifying = false;
  bool _consentGiven = true;
  String? _errorMessage;
  String? _successMessage;

  // Resend Countdown
  int _resendCountdown = 30;
  Timer? _countdownTimer;

  // Mock dev OTP for seamless testing
  final String _mockDevOtp = '123456';

  @override
  void initState() {
    super.initState();
    _aadhaarController =
        TextEditingController(text: widget.initialAadhaar ?? '');
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _aadhaarController.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startCountdown([int seconds = 30]) {
    _countdownTimer?.cancel();
    setState(() => _resendCountdown = seconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCountdown > 0) {
        setState(() => _resendCountdown--);
      } else {
        timer.cancel();
      }
    });
  }

  String get _enteredAadhaarDigits =>
      _aadhaarController.text.replaceAll(RegExp(r'\D'), '');

  bool get _isAadhaarValid => _enteredAadhaarDigits.length == 12;

  String get _enteredOtp =>
      _otpControllers.map((c) => c.text.trim()).join();

  bool get _isOtpComplete => _enteredOtp.length == 6;

  bool get _canVerify =>
      _otpSent && _isOtpComplete && _consentGiven && !_isVerifying;

  // --- Actions ---

  Future<void> _handleSendOtp() async {
    FocusScope.of(context).unfocus();
    final digits = _enteredAadhaarDigits;

    if (digits.length != 12) {
      setState(() {
        _errorMessage = 'कृपया 12-अंकीय मान्य आधार संख्या दर्ज करें (Enter valid 12-digit ID)';
      });
      return;
    }

    setState(() {
      _isSendingOtp = true;
      _errorMessage = null;
      _successMessage = null;
    });

    // Simulate network delay for UIDAI OTP service
    await Future.delayed(const Duration(milliseconds: 650));

    if (!mounted) return;

    setState(() {
      _isSendingOtp = false;
      _otpSent = true;
      _successMessage = 'OTP आपके आधार पंजीकृत मोबाइल पर भेजा गया है (OTP sent)';
    });

    _startCountdown(30);

    // Auto-focus first OTP box
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _otpFocusNodes.isNotEmpty) {
        _otpFocusNodes[0].requestFocus();
      }
    });
  }

  void _fillDevCredentials() {
    setState(() {
      _aadhaarController.text = '5432 9876 1234';
      _errorMessage = null;
    });
    _handleSendOtp();
  }

  void _fillDevOtp() {
    for (int i = 0; i < 6; i++) {
      _otpControllers[i].text = _mockDevOtp[i];
    }
    setState(() {
      _errorMessage = null;
    });
    FocusScope.of(context).unfocus();
  }

  Future<void> _handleVerifyAndProceed() async {
    FocusScope.of(context).unfocus();

    if (!_consentGiven) {
      setState(() {
        _errorMessage = 'कृपया UIDAI प्रमाणीकरण सहमति स्वीकार करें (Consent required)';
      });
      return;
    }

    if (_enteredOtp.length != 6) {
      setState(() {
        _errorMessage = 'कृपया 6-अंकीय OTP दर्ज करें (Enter 6-digit OTP)';
      });
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    // Simulate UIDAI verification network call
    await Future.delayed(const Duration(milliseconds: 750));

    if (!mounted) return;

    final masked = AadhaarNumberFormatter.maskAadhaar(_aadhaarController.text);
    final result = KycVerificationResult(
      aadhaarNumber: _enteredAadhaarDigits,
      maskedAadhaar: masked,
      isVerified: true,
      transactionId: 'UIDAI-${DateTime.now().millisecondsSinceEpoch}',
      verifiedAt: DateTime.now(),
    );

    setState(() {
      _isVerifying = false;
    });

    // Notify caller with isolated result
    widget.onVerified(result);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // --- 1. CARD CONTAINER & HEADING ---
        _buildHeadingSection(),

        const SizedBox(height: 20),

        // Error Banner
        if (_errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: AppColors.errorRed, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: GoogleFonts.notoSansDevanagari(
                      color: AppColors.errorRed,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Success Banner
        if (_successMessage != null && _otpSent) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.emeraldLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.emeraldBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    color: AppColors.emeraldGreen, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _successMessage!,
                    style: GoogleFonts.notoSansDevanagari(
                      color: AppColors.emeraldDark,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // --- 2. INPUT FIELDS: 12-DIGIT AADHAAR ID FIELD ---
        _buildIdInputField(),

        // Dev Quick-Fill helper (subtle, convenient for evaluation)
        if (!_otpSent) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: _fillDevCredentials,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.flash_on_rounded,
                        size: 14, color: AppColors.emeraldGreen),
                    const SizedBox(width: 4),
                    Text(
                      'टेस्ट आधार भरें (5432 9876 1234)',
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 11.5,
                        color: AppColors.emeraldGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],

        // --- 3. CONDITIONAL OTP VERIFICATION BOX ---
        if (_otpSent) ...[
          const SizedBox(height: 20),
          _buildOtpVerificationBox(),
        ],

        const SizedBox(height: 22),

        // --- 4. CONSENT & PRIVACY NOTE ---
        _buildConsentSection(),

        const SizedBox(height: 24),

        // --- 5. ACTIONS (FOOTER) ---
        _buildFooterActions(),
      ],
    );
  }

  // --- SUB-WIDGET: HEADING & BADGE ---
  Widget _buildHeadingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Shield with Checkmark Icon Container
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.emeraldLight,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.emeraldBorder,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.emeraldGreen.withValues(alpha: 0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                color: AppColors.emeraldGreen,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title: e-KYC Verification
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'पहचान सत्यापन (e-KYC Verification)',
                          style: GoogleFonts.notoSansDevanagari(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  // Subtitle
                  Text(
                    'सरकारी योजनाओं और मंडी सुविधाओं के लिए पहचान सत्यापित करें (Verify identity for direct mandi access & benefits)',
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Security Trust Badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_rounded, size: 12, color: AppColors.emeraldGreen),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '100% सुरक्षित • UIDAI प्रमाणीकरण (UIDAI Compliant)',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.emeraldDark,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- SUB-WIDGET: 12-DIGIT ID INPUT FIELD WITH INLINE GET OTP ---
  Widget _buildIdInputField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'आधार संख्या / 12-अंकीय ID *',
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            Text(
              '12 Digits',
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppColors.textPlaceholder,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        // Light Pill-Style Input with Inline OTP Trigger
        Container(
          height: 54,
          decoration: BoxDecoration(
            color: const Color(0xFFFBFDFB),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isAadhaarValid
                  ? AppColors.emeraldGreen
                  : const Color(0xFFD6E2DB),
              width: _isAadhaarValid ? 1.5 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              // Security Badge Icon Container
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.emeraldLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.badge_outlined,
                  size: 20,
                  color: AppColors.emeraldGreen,
                ),
              ),
              const SizedBox(width: 10),

              // Aadhaar Number Input
              Expanded(
                child: TextField(
                  controller: _aadhaarController,
                  keyboardType: TextInputType.number,
                  maxLength: 14, // 12 digits + 2 spaces
                  buildCounter: (context,
                          {required currentLength,
                          required isFocused,
                          maxLength}) =>
                      null,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    AadhaarNumberFormatter(),
                  ],
                  onChanged: (_) => setState(() {}),
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    letterSpacing: 1.5,
                    color: AppColors.textDark,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: 'XXXX XXXX XXXX',
                    hintStyle: TextStyle(
                      letterSpacing: 1.5,
                      fontSize: 14,
                      color: AppColors.textPlaceholder,
                      fontWeight: FontWeight.w500,
                    ),
                    isDense: true,
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Inline "OTP भेजें (Get OTP)" Trigger Button
              _buildInlineOtpTriggerButton(),
            ],
          ),
        ),
      ],
    );
  }

  // --- SUB-WIDGET: INLINE GET OTP BUTTON ---
  Widget _buildInlineOtpTriggerButton() {
    if (_isSendingOtp) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.emeraldGreen,
          ),
        ),
      );
    }

    if (_otpSent) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.emeraldLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.emeraldBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, size: 14, color: AppColors.emeraldGreen),
            const SizedBox(width: 4),
            Text(
              'भेजा गया',
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: AppColors.emeraldGreen,
              ),
            ),
          ],
        ),
      );
    }

    final bool isReady = _isAadhaarValid;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isReady ? _handleSendOtp : null,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isReady ? AppColors.emeraldGreen : const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(12),
            boxShadow: isReady
                ? [
                    BoxShadow(
                      color: AppColors.emeraldGreen.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.send_rounded,
                size: 13,
                color: isReady ? Colors.white : AppColors.textPlaceholder,
              ),
              const SizedBox(width: 5),
              Text(
                'OTP भेजें',
                style: GoogleFonts.notoSansDevanagari(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isReady ? Colors.white : AppColors.textPlaceholder,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- SUB-WIDGET: 6-DIGIT OTP VERIFICATION BOX ---
  Widget _buildOtpVerificationBox() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.emeraldSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.emeraldBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header inside OTP Box
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.mark_email_read_outlined,
                      size: 17,
                      color: AppColors.emeraldGreen,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '6-अंकीय OTP सत्यापन (Enter OTP)',
                        style: GoogleFonts.notoSansDevanagari(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.emeraldDark,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // Quick fill button for testing
              InkWell(
                onTap: _fillDevOtp,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    'Fill (123456)',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.emeraldGreen,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 6-digit individual input boxes (Responsive row)
          Row(
            children: List.generate(6, (index) => _buildOtpDigitBox(index)),
          ),

          const SizedBox(height: 14),

          // Countdown Timer & Resend Trigger
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'OTP नहीं मिला? (Didn\'t receive?)',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              if (_resendCountdown > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_outlined,
                          size: 12, color: AppColors.emeraldGreen),
                      const SizedBox(width: 4),
                      Text(
                        'पुनः भेजें ${_resendCountdown}s',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.emeraldGreen,
                        ),
                      ),
                    ],
                  ),
                )
              else
                TextButton(
                  onPressed: _handleSendOtp,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(50, 24),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'पुनः भेजें (Resend OTP)',
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.emeraldGreen,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // Individual OTP Digit Box
  Widget _buildOtpDigitBox(int index) {
    return Expanded(
      child: Container(
        height: 52,
        margin: EdgeInsets.only(right: index < 5 ? 5.0 : 0.0),
        child: TextField(
          controller: _otpControllers[index],
          focusNode: _otpFocusNodes[index],
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 1,
          buildCounter: (context,
                  {required currentLength,
                  required isFocused,
                  maxLength}) =>
              null,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.emeraldDark,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFD6E2DB)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: _otpControllers[index].text.isNotEmpty
                    ? AppColors.emeraldGreen
                    : const Color(0xFFD6E2DB),
                width: _otpControllers[index].text.isNotEmpty ? 1.5 : 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.emeraldGreen,
                width: 2.0,
              ),
            ),
          ),
          onChanged: (value) {
            if (value.isNotEmpty) {
              if (index < 5) {
                _otpFocusNodes[index + 1].requestFocus();
              } else {
                _otpFocusNodes[index].unfocus();
              }
            } else {
              if (index > 0) {
                _otpFocusNodes[index - 1].requestFocus();
              }
            }
            setState(() {});
          },
        ),
      ),
    );
  }

  // --- SUB-WIDGET: CONSENT & PRIVACY NOTE ---
  Widget _buildConsentSection() {
    return InkWell(
      onTap: () => setState(() => _consentGiven = !_consentGiven),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: _consentGiven ? const Color(0xFFF9FCFA) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _consentGiven ? const Color(0xFFE2EFE5) : Colors.transparent,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: Checkbox(
                value: _consentGiven,
                onChanged: (val) => setState(() => _consentGiven = val ?? false),
                activeColor: AppColors.emeraldGreen,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'मैं UIDAI प्रमाणीकरण के माध्यम से विवरण साझा करने की सहमति देता हूँ (I consent to authentication per UIDAI guidelines)',
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'सुरक्षित डेटा प्रबंधन नीति के तहत आपकी जानकारी सुरक्षित है।',
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 11,
                      color: AppColors.textPlaceholder,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- SUB-WIDGET: ACTIONS (FOOTER) ---
  Widget _buildFooterActions() {
    final bool isButtonActive = _canVerify;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Primary Button: सत्यापित करें और आगे बढ़ें (Verify & Proceed)
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: isButtonActive
                ? AppColors.emeraldButtonGradient
                : const LinearGradient(
                    colors: [Color(0xFFCBD5E1), Color(0xFF94A3B8)],
                  ),
            boxShadow: isButtonActive
                ? [
                    BoxShadow(
                      color: AppColors.emeraldGreen.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: ElevatedButton(
            onPressed: isButtonActive ? _handleVerifyAndProceed : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              disabledForegroundColor: Colors.white.withValues(alpha: 0.7),
              disabledBackgroundColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _isVerifying
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.2,
                    ),
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_outline_rounded,
                            color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'सत्यापित करें और आगे बढ़ें (Verify & Proceed) →',
                          style: GoogleFonts.notoSansDevanagari(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),

        const SizedBox(height: 14),

        // Secondary Text Link: अभी छोड़ें, बाद में करें (Skip for now)
        Center(
          child: InkWell(
            onTap: widget.onSkip,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'अभी छोड़ें, बाद में करें (Skip for now) →',
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
