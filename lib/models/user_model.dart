class UserModel {
  final String id;
  final String name;
  final String? vernacularName;
  final String phone;
  final String? email;
  final String? state;
  final String? district;
  final String? village;
  final String? tehsil;
  final String? pincode;
  final String? addressLine;
  final String? activeProfile;
  final String? primaryProfile;
  final String? preferredLanguage;
  final double landAreaAcres;
  final String? soilType;
  final String? irrigationType;
  final List<String> activeCrops;
  final int agriCoins;
  final int krishiRatnaLevel;
  final String? krishiRatnaTitle;
  final int kisanCreditScore;
  final String? creditTier;
  final String? bankName;
  final int kccLimit;
  final String? referralCode;
  final String? photoUrl;
  final List<String> linkedProfiles;
  final String? kycStatus;
  final String? registrationStatus;

  UserModel({
    required this.id,
    required this.name,
    this.vernacularName,
    required this.phone,
    this.email,
    this.state,
    this.district,
    this.village,
    this.tehsil,
    this.pincode,
    this.addressLine,
    this.activeProfile,
    this.primaryProfile,
    this.preferredLanguage,
    this.landAreaAcres = 0.0,
    this.soilType,
    this.irrigationType,
    this.activeCrops = const [],
    this.agriCoins = 0,
    this.krishiRatnaLevel = 1,
    this.krishiRatnaTitle,
    this.kisanCreditScore = 0,
    this.creditTier,
    this.bankName,
    this.kccLimit = 0,
    this.referralCode,
    this.photoUrl,
    this.linkedProfiles = const [],
    this.kycStatus,
    this.registrationStatus,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final linkedProfiles = (json['linkedProfiles'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    return UserModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      vernacularName: json['vernacularName'] as String?,
      phone: json['phone'] as String? ?? '',
      email: json['email'] as String?,
      state: json['state'] as String?,
      district: json['district'] as String?,
      village: json['village'] as String?,
      tehsil: json['tehsil'] as String?,
      pincode: json['pincode'] as String?,
      addressLine: json['addressLine'] as String?,
      // Fall back through primaryProfile → first linked profile when the
      // server omits activeProfile, so a fresh login lands on the persona
      // the user actually selected at registration (never a fabricated
      // default — 'farmer' is applied only as a last resort by the UI).
      activeProfile: json['activeProfile'] as String? ??
          json['primaryProfile'] as String? ??
          (linkedProfiles.isNotEmpty ? linkedProfiles.first : null),
      primaryProfile: json['primaryProfile'] as String?,
      preferredLanguage: json['preferredLanguage'] as String? ?? json['language'] as String?,
      landAreaAcres: (json['landAreaAcres'] as num?)?.toDouble() ?? 0.0,
      soilType: json['soilType'] as String?,
      irrigationType: json['irrigationType'] as String?,
      activeCrops: (json['activeCrops'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      agriCoins: (json['agriCoins'] as num?)?.toInt() ?? 0,
      krishiRatnaLevel: (json['krishiRatnaLevel'] as num?)?.toInt() ?? 1,
      krishiRatnaTitle: json['krishiRatnaTitle'] as String?,
      kisanCreditScore: (json['kisanCreditScore'] as num?)?.toInt() ?? 0,
      creditTier: json['creditTier'] as String?,
      bankName: json['bankName'] as String?,
      kccLimit: (json['kccLimit'] as num?)?.toInt() ?? 0,
      referralCode: json['referralCode'] as String?,
      photoUrl: json['photoUrl'] as String?,
      linkedProfiles: linkedProfiles,
      kycStatus: json['kycStatus'] as String?,
      registrationStatus: json['registrationStatus'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'vernacularName': vernacularName,
      'phone': phone,
      'email': email,
      'state': state,
      'district': district,
      'village': village,
      'tehsil': tehsil,
      'pincode': pincode,
      'addressLine': addressLine,
      'activeProfile': activeProfile,
      'primaryProfile': primaryProfile,
      'preferredLanguage': preferredLanguage,
      'landAreaAcres': landAreaAcres,
      'soilType': soilType,
      'irrigationType': irrigationType,
      'activeCrops': activeCrops,
      'agriCoins': agriCoins,
      'krishiRatnaLevel': krishiRatnaLevel,
      'krishiRatnaTitle': krishiRatnaTitle,
      'kisanCreditScore': kisanCreditScore,
      'creditTier': creditTier,
      'bankName': bankName,
      'kccLimit': kccLimit,
      'referralCode': referralCode,
      'photoUrl': photoUrl,
      'linkedProfiles': linkedProfiles,
      'kycStatus': kycStatus,
      'registrationStatus': registrationStatus,
    };
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? vernacularName,
    String? phone,
    String? email,
    String? state,
    String? district,
    String? village,
    String? tehsil,
    String? pincode,
    String? addressLine,
    String? activeProfile,
    String? primaryProfile,
    String? preferredLanguage,
    double? landAreaAcres,
    String? soilType,
    String? irrigationType,
    List<String>? activeCrops,
    int? agriCoins,
    int? krishiRatnaLevel,
    String? krishiRatnaTitle,
    int? kisanCreditScore,
    String? creditTier,
    String? bankName,
    int? kccLimit,
    String? referralCode,
    String? photoUrl,
    List<String>? linkedProfiles,
    String? kycStatus,
    String? registrationStatus,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      vernacularName: vernacularName ?? this.vernacularName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      state: state ?? this.state,
      district: district ?? this.district,
      village: village ?? this.village,
      tehsil: tehsil ?? this.tehsil,
      pincode: pincode ?? this.pincode,
      addressLine: addressLine ?? this.addressLine,
      activeProfile: activeProfile ?? this.activeProfile,
      primaryProfile: primaryProfile ?? this.primaryProfile,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      landAreaAcres: landAreaAcres ?? this.landAreaAcres,
      soilType: soilType ?? this.soilType,
      irrigationType: irrigationType ?? this.irrigationType,
      activeCrops: activeCrops ?? this.activeCrops,
      agriCoins: agriCoins ?? this.agriCoins,
      krishiRatnaLevel: krishiRatnaLevel ?? this.krishiRatnaLevel,
      krishiRatnaTitle: krishiRatnaTitle ?? this.krishiRatnaTitle,
      kisanCreditScore: kisanCreditScore ?? this.kisanCreditScore,
      creditTier: creditTier ?? this.creditTier,
      bankName: bankName ?? this.bankName,
      kccLimit: kccLimit ?? this.kccLimit,
      referralCode: referralCode ?? this.referralCode,
      photoUrl: photoUrl ?? this.photoUrl,
      linkedProfiles: linkedProfiles ?? this.linkedProfiles,
      kycStatus: kycStatus ?? this.kycStatus,
      registrationStatus: registrationStatus ?? this.registrationStatus,
    );
  }
}

class AuthResponse {
  final String accessToken;
  final String refreshToken;
  final bool isNewUser;
  final UserModel user;

  AuthResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.isNewUser,
    required this.user,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      isNewUser: json['isNewUser'] as bool? ?? false,
      user: UserModel.fromJson(json['user'] as Map<String, dynamic>? ?? {}),
    );
  }
}

class PhoneCheckResult {
  final bool exists;
  final bool hasMpin;
  final String? name;
  final String? preferredLanguage;
  final String? activeProfile;

  PhoneCheckResult({
    required this.exists,
    required this.hasMpin,
    this.name,
    this.preferredLanguage,
    this.activeProfile,
  });

  factory PhoneCheckResult.fromJson(Map<String, dynamic> json) {
    return PhoneCheckResult(
      exists: json['exists'] as bool? ?? false,
      hasMpin: json['hasMpin'] as bool? ?? false,
      name: json['name'] as String?,
      preferredLanguage: json['preferredLanguage'] as String?,
      activeProfile: json['activeProfile'] as String?,
    );
  }
}
