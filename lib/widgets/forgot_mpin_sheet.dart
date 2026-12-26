import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../services/firebase_otp_service.dart';
import '../theme/app_colors.dart';

class ForgotMpinSheet extends StatefulWidget {
  final String initialPhone;

  const ForgotMpinSheet({super.key, this.initialPhone = ''});

  @override
  State<ForgotMpinSheet> createState() => _ForgotMpinSheetState();
}

class _ForgotMpinSheetState extends State<ForgotMpinSheet> {
  late final TextEditingController _phoneController;
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _newMpinController = TextEditingController();

  int _step = 1; // 1: Send OTP, 2: Verify OTP, 3: Set New MPIN
  bool _isLoading = false;
  String? _errorMessage;
  // Demo-path session state (only used when kUseFirebaseOtp == false).
  String? _otpSessionId;
  String? _devOtp;
  // Firebase ID token from OTP confirmation — /v1/auth/mpin/reset verifies
  // it with firebase_admin, so the app accessToken never works here.
  String? _verifiedFirebaseIdToken;
  final FirebaseOtpService _otpService = FirebaseOtpService();

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: widget.initialPhone);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _newMpinController.dispose();
    super.dispose();
  }

  Future<void> _handleSendOtp() async {
    final phone = _phoneController.text.trim();
    if (phone.length < 10) {
      setState(() => _errorMessage = 'Please enter a valid 10-digit mobile number');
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
          _step = 2;
          _isLoading = false;
        });
      } else {
        final res = await ApiService.sendOtp(phone);
        setState(() {
          _otpSessionId = res['otpSessionId']?.toString();
          _devOtp = res['devOtp']?.toString();
          if (_devOtp != null) {
            _otpController.text = _devOtp!;
          }
          _step = 2;
          _isLoading = false;
        });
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

  Future<void> _handleVerifyOtp() async {
    final phone = _phoneController.text.trim();
    final otp = _otpController.text.trim();

    if (otp.length < 4 ||
        (kUseFirebaseOtp ? !_otpService.hasPendingSession : _otpSessionId == null)) {
      setState(() => _errorMessage = 'Please enter the OTP received');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (kUseFirebaseOtp) {
        // Firebase Phone Auth: the confirmed ID token is exactly what
        // /v1/auth/mpin/reset expects (firebase_admin verification).
        final idToken = await _otpService.confirmOtp(otp);
        setState(() {
          _verifiedFirebaseIdToken = idToken;
          _step = 3;
          _isLoading = false;
        });
      } else {
        final auth = await ApiService.verifyOtp(
          rawPhone: phone,
          otp: otp,
          otpSessionId: _otpSessionId!,
        );
        setState(() {
          _verifiedFirebaseIdToken = auth.accessToken;
          _step = 3;
          _isLoading = false;
        });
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

  Future<void> _handleResetMpin() async {
    final newMpin = _newMpinController.text.trim();
    if (newMpin.length != 4) {
      setState(() => _errorMessage = 'MPIN must be exactly 4 digits');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (_verifiedFirebaseIdToken != null) {
        await ApiService.resetMpin(
          idToken: _verifiedFirebaseIdToken!,
          newMpin: newMpin,
        );
      }
      if (mounted) {
        Navigator.pop(context, newMpin);
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _step == 1
                    ? 'Reset MPIN (OTP)'
                    : _step == 2
                        ? 'Verify OTP'
                        : 'Set New MPIN',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryDarkGreen,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_errorMessage != null)
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(
                _errorMessage!,
                style: GoogleFonts.inter(color: AppColors.errorRed, fontSize: 13),
              ),
            ),

          if (_step == 1) ...[
            Text(
              'Enter your registered WhatsApp / Mobile Number to receive an OTP.',
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              decoration: InputDecoration(
                prefixText: '+91 ',
                labelText: 'Mobile Number',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isLoading ? null : _handleSendOtp,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : Text('Send OTP', style: GoogleFonts.inter(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ] else if (_step == 2) ...[
            Text(
              'Enter the 6-digit verification code sent to +91 ${_phoneController.text}.',
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.textMuted),
            ),
            if (!kUseFirebaseOtp && _devOtp != null) ...[
              const SizedBox(height: 6),
              Text(
                'Test Mode OTP: $_devOtp',
                style: GoogleFonts.inter(fontSize: 13, color: AppColors.primaryGreen, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                labelText: 'OTP Code',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isLoading ? null : _handleVerifyOtp,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : Text('Verify OTP', style: GoogleFonts.inter(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ] else if (_step == 3) ...[
            Text(
              'Enter your new 4-digit security MPIN.',
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _newMpinController,
              keyboardType: TextInputType.number,
              obscureText: true,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: InputDecoration(
                labelText: 'New 4-Digit MPIN',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isLoading ? null : _handleResetMpin,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : Text('Update MPIN & Return', style: GoogleFonts.inter(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ],
      ),
    );
  }
}
