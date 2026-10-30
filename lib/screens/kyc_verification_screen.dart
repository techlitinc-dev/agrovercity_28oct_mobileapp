import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/kyc_model.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../widgets/app_header.dart';
import '../widgets/kyc_verification_card.dart';

/// Standalone Plug-and-Play KYC Verification Screen
/// Meets the architectural isolation requirement: can be loaded standalone or
/// as part of any wizard/pipeline with zero core registration dependencies.
class KycVerificationScreen extends StatefulWidget {
  final ValueChanged<KycVerificationResult>? onVerificationComplete;
  final VoidCallback? onSkipped;
  final String? stepLabel;
  final bool showHeader;
  final bool isStandalone;

  const KycVerificationScreen({
    super.key,
    this.onVerificationComplete,
    this.onSkipped,
    this.stepLabel,
    this.showHeader = true,
    this.isStandalone = true,
  });

  @override
  State<KycVerificationScreen> createState() => _KycVerificationScreenState();
}

class _KycVerificationScreenState extends State<KycVerificationScreen> {
  String _selectedLanguage = 'hi';

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final lang = await StorageService.getLanguage();
    if (mounted) {
      setState(() => _selectedLanguage = lang);
    }
  }

  void _onLanguageChanged(String lang) {
    setState(() => _selectedLanguage = lang);
    StorageService.saveLanguage(lang);
  }

  void _handleVerified(KycVerificationResult result) {
    if (widget.onVerificationComplete != null) {
      widget.onVerificationComplete!(result);
    } else if (widget.isStandalone && Navigator.canPop(context)) {
      Navigator.pop(context, result);
    }
  }

  void _handleSkipped() {
    if (widget.onSkipped != null) {
      widget.onSkipped!();
    } else if (widget.isStandalone && Navigator.canPop(context)) {
      Navigator.pop(context, null);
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
              // 1. Standard Agrovercity Top Bar
              if (widget.showHeader) ...[
                AppHeader(
                  selectedLanguage: _selectedLanguage,
                  onLanguageChanged: _onLanguageChanged,
                ),
                const SizedBox(height: 8),
              ],

              // 2. Modular Step Pill Indicator
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildStepPill(),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 3. Main Elevated Card Container
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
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
                  child: KycVerificationCard(
                    currentLanguage: _selectedLanguage,
                    onVerified: _handleVerified,
                    onSkip: _handleSkipped,
                  ),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // Modular step pill widget
  Widget _buildStepPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.emeraldLight,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.emeraldBorder, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.emeraldGreen,
            ),
            child: const Icon(Icons.shield_rounded, size: 10, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Text(
            widget.stepLabel ?? 'ई-केवाईसी (e-KYC)',
            style: GoogleFonts.notoSansDevanagari(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: AppColors.emeraldDark,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.emeraldBorder),
            ),
            child: Text(
              'वैकल्पिक / Optional',
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.emeraldGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
