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

/// Live KYC session returned by `/v1/kyc/sessions` endpoints.
class KycSession {
  final String id;
  final String context;
  final String method;
  final String status;
  final String provider;
  final String authorizationUrl;
  final String? verifiedName;
  final String? maskedAadhaar;
  final String? error;

  const KycSession({
    required this.id,
    this.context = 'registration',
    this.method = 'aadhaar_okyc',
    this.status = 'created',
    this.provider = 'mock',
    this.authorizationUrl = '',
    this.verifiedName,
    this.maskedAadhaar,
    this.error,
  });

  bool get isVerified => status == 'verified';

  factory KycSession.fromJson(Map<String, dynamic> json) {
    return KycSession(
      id: json['id'] as String? ?? '',
      context: json['context'] as String? ?? 'registration',
      method: json['method'] as String? ?? 'aadhaar_okyc',
      status: json['status'] as String? ?? 'created',
      provider: json['provider'] as String? ?? 'mock',
      authorizationUrl: json['authorizationUrl'] as String? ?? '',
      verifiedName: json['verifiedName'] as String?,
      maskedAadhaar: (json['maskedAadhaar'] as String?) ??
          (json['aadhaarLast4'] as String?),
      error: json['error']?.toString(),
    );
  }
}

/// Result of `POST /v1/kyc/sessions/{id}/aadhaar-otp`.
/// In server test mode the response carries a `devOtp` for autofill.
class KycAadhaarOtpResult {
  final KycSession session;
  final String? devOtp;

  const KycAadhaarOtpResult({required this.session, this.devOtp});

  factory KycAadhaarOtpResult.fromJson(Map<String, dynamic> json) {
    return KycAadhaarOtpResult(
      session: KycSession.fromJson(
          (json['session'] as Map<String, dynamic>?) ?? const {}),
      devOtp: json['devOtp'] as String?,
    );
  }
}

/// A KYC case (`POST /v1/kyc/cases`) with its document slots.
class KycCase {
  final String caseId;
  final String persona;
  final String status;
  final List<KycCaseDoc> docs;

  const KycCase({
    required this.caseId,
    required this.persona,
    this.status = 'pending',
    this.docs = const [],
  });

  factory KycCase.fromJson(Map<String, dynamic> json) {
    return KycCase(
      caseId: json['caseId'] as String? ?? json['id'] as String? ?? '',
      persona: json['persona'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      docs: (json['docs'] as List<dynamic>?)
              ?.map((e) => KycCaseDoc.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}

class KycCaseDoc {
  final String docId;
  final String type;
  final String status;
  final String? storagePath;

  const KycCaseDoc({
    required this.docId,
    required this.type,
    this.status = 'pending',
    this.storagePath,
  });

  factory KycCaseDoc.fromJson(Map<String, dynamic> json) {
    return KycCaseDoc(
      docId: json['docId'] as String? ?? json['id'] as String? ?? '',
      type: json['type'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      storagePath: json['storagePath'] as String?,
    );
  }
}
