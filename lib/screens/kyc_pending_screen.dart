import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/kyc_model.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import 'kyc_verification_screen.dart';

/// Post-login pending-KYC gate.
///
/// Shown once after a successful login when the user's KYC is still
/// incomplete (DigiLocker verification or details skipped during
/// registration). The user completes e-KYC or skips to reach the dashboard.
/// Note: the current backend runs in test mode and never reports
/// `kycStatus: verified`, so skipping must always remain possible.
class KycPendingScreen extends StatefulWidget {
  final UserModel user;
  final VoidCallback onDone;

  const KycPendingScreen({
    super.key,
    required this.user,
    required this.onDone,
  });

  @override
  State<KycPendingScreen> createState() => _KycPendingScreenState();
}

class _KycPendingScreenState extends State<KycPendingScreen> {
  Map<String, dynamic>? _kycMe;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    try {
      final me = await ApiService.getKycMe();
      if (mounted) setState(() => _kycMe = me);
    } catch (_) {}
  }

  Future<void> _openKyc() async {
    final result = await Navigator.push<KycVerificationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => const KycVerificationScreen(
          isStandalone: true,
          stepLabel: 'e-KYC',
        ),
      ),
    );
    if (result != null && result.isVerified && mounted) {
      // Completing the registration lifecycle upgrades the account (full
      // token scope); then remove the farmer persona the server auto-linked
      // when it was not chosen during registration, and flush any profile
      // edits that were queued while the account was pendingKyc.
      var completed = false;
      try {
        final sid = result.transactionId;
        if (sid.startsWith('kycs_')) {
          completed = await ApiService.completeRegistration(sessionId: sid);
        }
      } catch (_) {}
      if (completed) {
        try {
          await ApiService.flushPendingProfileUpdate();
        } catch (_) {}
        try {
          await ApiService.flushPendingAvatar();
        } catch (_) {}
      }
      try {
        final chosen = await StorageService.getChosenPersonas();
        if (chosen != null && !chosen.contains('farmer')) {
          await ApiService.unlinkProfile('farmer');
        }
      } catch (_) {}
      // Verification completed in this session — proceed even if the
      // (test-mode) server has not flipped its status yet.
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _kycMe?['kycStatus']?.toString() ?? 'pending';
    final masked = _kycMe?['maskedAadhaar']?.toString();
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: AppColors.emeraldLight,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified_user_rounded,
                        color: AppColors.emeraldGreen, size: 34),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Complete Your KYC',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF14532D),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your identity verification is pending. Finish e-KYC to unlock loans, insurance, subsidies and faster payouts.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: const Color(0xFF64748B),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8E1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFFE082)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.pending_actions_rounded,
                            color: Color(0xFFF9A825), size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Status: $status'
                            '${masked != null && masked.isNotEmpty ? ' • $masked' : ''}',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF7A5800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: AppColors.buttonGradient,
                    ),
                    child: ElevatedButton.icon(
                      onPressed: _openKyc,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.account_balance_rounded,
                          color: Colors.white, size: 20),
                      label: Text(
                        'Complete KYC with DigiLocker →',
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: widget.onDone,
                    child: Text(
                      'Skip for now',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
