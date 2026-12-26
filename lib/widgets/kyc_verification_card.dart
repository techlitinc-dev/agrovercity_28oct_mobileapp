import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/kyc_model.dart';
import '../services/api_service.dart';
import '../l10n/auth_strings.dart';
import '../theme/app_colors.dart';

/// Modular, plug-and-play KYC Verification Card — "Login with DigiLocker".
/// Creates a DigiLocker KYC session (POST /v1/kyc/sessions, method digilocker),
/// opens the consent page, and polls the session until verified. Decoupled
/// from registration state with zero hard dependencies.
class KycVerificationCard extends StatefulWidget {
  final ValueChanged<KycVerificationResult> onVerified;
  final VoidCallback onSkip;
  final String currentLanguage;

  const KycVerificationCard({
    super.key,
    required this.onVerified,
    required this.onSkip,
    this.currentLanguage = 'en',
  });

  @override
  State<KycVerificationCard> createState() => _KycVerificationCardState();
}

class _KycVerificationCardState extends State<KycVerificationCard> {
  // DigiLocker session state
  KycSession? _kycSession;
  bool _isStarting = false;
  bool _awaitingConsent = false;
  bool _isCompleting = false;
  bool _consentGiven = true;
  String? _errorMessage;
  String? _successMessage;

  Timer? _pollTimer;
  int _pollAttempts = 0;
  static const int _maxPollAttempts = 90; // ~3 minutes at 2s intervals

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  // --- DigiLocker Flow ---

  Future<void> _startDigiLockerFlow() async {
    FocusScope.of(context).unfocus();

    if (!_consentGiven) {
      setState(() {
        _errorMessage =
            'Please accept the DigiLocker verification consent';
      });
      return;
    }

    setState(() {
      _isStarting = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      // 1. Create the DigiLocker KYC session (POST /v1/kyc/sessions)
      final session = await ApiService.createKycSession(
        context: 'registration',
        consentAccepted: true,
        method: 'digilocker',
      );
      _kycSession = session;

      // 2. Open the DigiLocker consent page in the system browser
      if (session.authorizationUrl.isNotEmpty) {
        final uri = Uri.parse(session.authorizationUrl);
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }

      if (!mounted) return;
      setState(() {
        _isStarting = false;
        _awaitingConsent = true;
        _successMessage =
            'DigiLocker page opened — return here after giving consent';
      });
      _startPolling();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isStarting = false;
        _errorMessage = 'Failed to start DigiLocker session: $e';
      });
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollAttempts = 0;
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      final session = _kycSession;
      if (session == null || !mounted) {
        _pollTimer?.cancel();
        return;
      }
      _pollAttempts++;
      if (_pollAttempts > _maxPollAttempts) {
        _pollTimer?.cancel();
        setState(() {
          _awaitingConsent = false;
          _errorMessage =
              'DigiLocker consent timed out — please try again';
        });
        return;
      }
      try {
        // Read-only poll — never POST /refresh here: refresh rotates the
        // authorization URL and, with the live sandbox provider, mints a new
        // DigiLocker session, which would orphan the consent page the user
        // is actually on.
        final updated = await ApiService.getKycSession(session.id);
        if (!mounted) return;
        _kycSession = updated;
        if (updated.isVerified) {
          _pollTimer?.cancel();
          await _completeVerified(updated);
        } else if (updated.status == 'denied' ||
            updated.status == 'failed' ||
            updated.status == 'expired') {
          _pollTimer?.cancel();
          setState(() {
            _awaitingConsent = false;
            _errorMessage =
                'DigiLocker consent denied/expired (${updated.status}) — please try again';
          });
        }
      } catch (_) {
        // Transient poll error — keep polling until timeout
      }
    });
  }

  /// Test-mode helper: mirrors the mock consent page's approve/deny buttons
  /// (POST /v1/kyc/sessions/{id}/provider-callback).
  Future<void> _simulateProviderDecision(String decision) async {
    final session = _kycSession;
    if (session == null) return;
    setState(() => _errorMessage = null);
    try {
      final updated =
          await ApiService.sendKycProviderDecision(session.id, decision);
      if (!mounted) return;
      _kycSession = updated;
      if (updated.isVerified) {
        _pollTimer?.cancel();
        await _completeVerified(updated);
      } else if (decision == 'deny') {
        _pollTimer?.cancel();
        setState(() {
          _awaitingConsent = false;
          _errorMessage = 'DigiLocker consent denied';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to submit decision: $e');
    }
  }

  Future<void> _completeVerified(KycSession session) async {
    setState(() {
      _isCompleting = true;
      _awaitingConsent = false;
    });
    await _uploadVerificationReceipt(session);
    if (!mounted) return;
    setState(() => _isCompleting = false);
    widget.onVerified(KycVerificationResult(
      aadhaarNumber: '',
      maskedAadhaar: session.maskedAadhaar ?? 'XXXXXXXXXXXX',
      isVerified: true,
      transactionId: session.id,
      verifiedAt: DateTime.now(),
      provider: 'DigiLocker (live)',
    ));
  }

  void _cancelWaiting() {
    _pollTimer?.cancel();
    setState(() {
      _awaitingConsent = false;
      _kycSession = null;
      _successMessage = null;
    });
  }

  /// After a verified session, files the KYC case (POST /v1/kyc/cases) and
  /// uploads the DigiLocker verification receipt into the `aadhaar` doc slot
  /// (POST /v1/kyc/cases/{case_id}/docs/{doc_id}/upload). Best-effort:
  /// failures never block the verification result.
  Future<void> _uploadVerificationReceipt(KycSession session) async {
    try {
      final kycCase = await ApiService.createKycCase(
        persona: 'farmer',
        docTypes: const ['aadhaar'],
      );
      if (kycCase.caseId.isEmpty || kycCase.docs.isEmpty) return;

      final receipt = StringBuffer()
        ..writeln('Agrovercity DigiLocker e-KYC Verification Receipt')
        ..writeln('Session: ${session.id}')
        ..writeln('Verified Name: ${session.verifiedName ?? '-'}')
        ..writeln('Masked Aadhaar: ${session.maskedAadhaar ?? '-'}')
        ..writeln('Method: ${session.method}')
        ..writeln('Verified At: ${DateTime.now().toIso8601String()}');

      await ApiService.uploadKycDocument(
        caseId: kycCase.caseId,
        docId: kycCase.docs.first.docId,
        fileName: 'digilocker_ekyc_receipt.pdf',
        fileBytes: utf8.encode(receipt.toString()),
        contentType: 'application/pdf',
      );
    } catch (_) {}
  }

  // --- UI ---

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHeadingSection(),

        const SizedBox(height: 20),

        // Error Banner
        if (_errorMessage != null) ...[
          _buildBanner(
            message: _errorMessage!,
            background: const Color(0xFFFEF2F2),
            border: const Color(0xFFFCA5A5),
            icon: Icons.error_outline_rounded,
            iconColor: AppColors.errorRed,
            textColor: AppColors.errorRed,
          ),
          const SizedBox(height: 16),
        ],

        // Success / info Banner
        if (_successMessage != null) ...[
          _buildBanner(
            message: _successMessage!,
            background: AppColors.emeraldLight,
            border: AppColors.emeraldBorder,
            icon: Icons.check_circle_rounded,
            iconColor: AppColors.emeraldGreen,
            textColor: AppColors.emeraldDark,
          ),
          const SizedBox(height: 16),
        ],

        // Consent checkbox
        _buildConsentRow(),

        const SizedBox(height: 18),

        // Main action: Login with DigiLocker / waiting state
        if (_awaitingConsent)
          _buildWaitingPanel()
        else
          _buildDigiLockerButton(),

        const SizedBox(height: 14),

        // Skip (kept — e-KYC is optional in the wizard)
        Center(
          child: TextButton.icon(
            onPressed: widget.onSkip,
            icon: const Icon(Icons.skip_next_rounded,
                size: 18, color: AppColors.textMuted),
            label: Text(
              'Skip for now →',
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeadingSection() {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: AppColors.emeraldLight,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.account_balance_rounded,
              color: AppColors.emeraldGreen, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AuthStrings.of(widget.currentLanguage).digilockerTitle,
                style: GoogleFonts.notoSansDevanagari(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              Text(
                AuthStrings.of(widget.currentLanguage).digilockerSubtitle,
                style: GoogleFonts.notoSansDevanagari(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConsentRow() {
    return InkWell(
      onTap: () => setState(() => _consentGiven = !_consentGiven),
      borderRadius: BorderRadius.circular(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: Checkbox(
              value: _consentGiven,
              activeColor: AppColors.emeraldGreen,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5)),
              onChanged: (v) => setState(() => _consentGiven = v ?? false),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'I consent to verify my Aadhaar/identity details via DigiLocker (UIDAI consent)',
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 11.5,
                color: AppColors.textMuted,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDigiLockerButton() {
    final busy = _isStarting || _isCompleting;
    return Container(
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
        onPressed: busy ? null : _startDigiLockerFlow,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2.4, color: Colors.white),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.account_balance_rounded,
                      color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    AuthStrings.of(widget.currentLanguage).digilockerButton,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildWaitingPanel() {
    final isMock = _kycSession?.provider == 'mock';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.emeraldLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.emeraldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.2, color: AppColors.emeraldGreen),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Waiting for DigiLocker consent in the browser…',
                  style: GoogleFonts.notoSansDevanagari(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.emeraldDark,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),

          // Test-mode helper: mirrors the mock consent page buttons
          if (isMock) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _simulateProviderDecision('approve'),
                    icon: const Icon(Icons.check_rounded,
                        size: 16, color: AppColors.emeraldGreen),
                    label: Text(
                      'Approve (test)',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.emeraldGreen,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.emeraldGreen),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _simulateProviderDecision('deny'),
                    icon: const Icon(Icons.close_rounded,
                        size: 16, color: AppColors.errorRed),
                    label: Text(
                      'Deny (test)',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.errorRed,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.errorRed),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _cancelWaiting,
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBanner({
    required String message,
    required Color background,
    required Color border,
    required IconData icon,
    required Color iconColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.notoSansDevanagari(
                color: textColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
