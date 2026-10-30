/// App Feature Flags for modular onboarding configuration
class AppFeatureConfig {
  /// Toggle to enable or completely decouple KYC from the registration wizard
  static bool enableKyc = true;
}

/// Identifiers for wizard steps
enum WizardStepType {
  mobileOtp,
  mpin,
  kyc,
  farmDetails,
}

/// Metadata definition for dynamically configured registration wizard steps
class WizardStepDefinition {
  final WizardStepType type;
  final String id;
  final String titleHi;
  final String titleEn;
  final String titleMr;
  final bool isOptional;

  const WizardStepDefinition({
    required this.type,
    required this.id,
    required this.titleHi,
    required this.titleEn,
    required this.titleMr,
    this.isOptional = false,
  });

  String getLocalizedLabel(String languageCode, {int? stepNumber}) {
    final prefix = stepNumber != null ? '$stepNumber. ' : '';
    switch (languageCode) {
      case 'hi':
        return isOptional ? '$titleHi (वैकल्पिक)' : '$prefix$titleHi';
      case 'mr':
        return isOptional ? '$titleMr (ऐच्छिक)' : '$prefix$titleMr';
      case 'en':
      default:
        return isOptional ? '$titleEn (Optional)' : '$prefix$titleEn';
    }
  }
}

/// Decoupled verification payload returned by the plug-and-play KYC screen.
/// If user skips or KYC is disabled, registration proceeds with null.
class KycVerificationResult {
  final String aadhaarNumber;
  final String maskedAadhaar;
  final bool isVerified;
  final String transactionId;
  final DateTime verifiedAt;
  final String provider;

  const KycVerificationResult({
    required this.aadhaarNumber,
    required this.maskedAadhaar,
    this.isVerified = true,
    required this.transactionId,
    required this.verifiedAt,
    this.provider = 'UIDAI e-KYC',
  });

  Map<String, dynamic> toJson() {
    return {
      'maskedAadhaar': maskedAadhaar,
      'isVerified': isVerified,
      'transactionId': transactionId,
      'verifiedAt': verifiedAt.toIso8601String(),
      'provider': provider,
    };
  }

  @override
  String toString() =>
      'KycVerificationResult(masked: $maskedAadhaar, verified: $isVerified, tx: $transactionId)';
}
