/// Localized strings for the auth surfaces — the login form and the
/// registration wizard.
///
/// Supported languages mirror the app's language selector: English (default),
/// Hindi and Marathi. The website lists 9 supported languages
/// (`i18n.ts` SUPPORTED_LANGUAGES); the remaining six can be added here as
/// translations are verified.
class AuthStrings {
  /// 'en' | 'hi' | 'mr' — anything else falls back to English.
  final String lang;

  const AuthStrings(this.lang);

  factory AuthStrings.of(String? lang) =>
      AuthStrings(lang == 'hi' ? 'hi' : lang == 'mr' ? 'mr' : 'en');

  String _t(String en, String hi, String mr) =>
      lang == 'hi' ? hi : lang == 'mr' ? mr : en;

  // ------------------------------------------------------------------
  // Login form
  // ------------------------------------------------------------------
  String get whatsappNumberLabel =>
      _t('Whatsapp Number', 'व्हाट्सएप नंबर', 'व्हॉट्सॲप नंबर');

  String get enterMobileHint => _t(
      'Enter 10-digit mobile number',
      '10 अंकों का मोबाइल नंबर दर्ज करें',
      '१० अंकी मोबाइल नंबर टाका');

  String get mpinLabel => 'MPIN';

  String get enterMpinHint => _t(
      'Enter 4-digit MPIN',
      '4 अंकों का MPIN दर्ज करें',
      '४ अंकी MPIN टाका');

  String get forgotMpinLink =>
      _t('MPIN Forget? ', 'MPIN भूल गए? ', 'MPIN विसरलात? ');

  String get secureLoginButton =>
      _t('Secure Login', 'सुरक्षित लॉगिन', 'सुरक्षित लॉगिन');

  // ------------------------------------------------------------------
  // Registration wizard — step 1: mobile + OTP
  // ------------------------------------------------------------------
  String get mobileVerificationTitle => _t(
      'Mobile Number Verification (OTP)',
      'मोबाइल नंबर सत्यापन (OTP)',
      'मोबाइल नंबर पडताळणी (OTP)');

  String get enterNameAndMobile =>
      _t('Please enter your name and mobile number',
          'कृपया अपना नाम और मोबाइल नंबर दर्ज करें',
          'कृपया तुमचे नाव आणि मोबाइल नंबर टाका');

  String get fullNameLabel => _t('Full Name *', 'पूरा नाम *', 'पूर्ण नाव *');

  String get enterFullNameHint => _t(
      'Enter your full name',
      'अपना पूरा नाम दर्ज करें',
      'तुमचे पूर्ण नाव टाका');

  String get stateLabel => _t('State *', 'राज्य *', 'राज्य *');

  String get mobileNumberLabel =>
      _t('Mobile Number *', 'मोबाइल नंबर *', 'मोबाइल नंबर *');

  String get enterOtpLabel =>
      _t('Enter 4-digit OTP:', '4 अंकों का OTP दर्ज करें:', '४ अंकी OTP टाका:');

  String get otpHint => 'OTP';

  String resendOtp(int seconds) => seconds > 0
      ? _t('Resend OTP (${seconds}s)', 'OTP पुनः भेजें (${seconds}s)',
          'OTP पुन्हा पाठवा (${seconds}s)')
      : _t('Resend OTP', 'OTP पुनः भेजें', 'OTP पुन्हा पाठवा');

  String get verifyOtpButton => _t(
      '✓ Verify OTP & Continue →',
      '✓ OTP सत्यापित करें और जारी रखें →',
      '✓ OTP पडताळा आणि पुढे जा →');

  String get sendOtpButton =>
      _t('Send OTP →', 'OTP भेजें →', 'OTP पाठवा →');

  String get alreadyHaveAccountLogin => _t(
      'Already have an account? Login →',
      'पहले से खाता है? लॉगिन करें →',
      'आधीच खाते आहे? लॉगिन करा →');

  // ------------------------------------------------------------------
  // Registration wizard — step 2: MPIN + personas
  // ------------------------------------------------------------------
  String get setMpinTitle => _t(
      'Set a Secure 4-Digit MPIN',
      'सुरक्षित 4 अंकों का MPIN बनाएं',
      'सुरक्षित ४ अंकी MPIN बनवा');

  String get createSecretPinSubtitle => _t(
      'Create your 4-digit secret PIN for login',
      'लॉगिन के लिए अपना 4 अंकों का गुप्त PIN बनाएं',
      'लॉगिनसाठी तुमचा ४ अंकी गुप्त PIN बनवा');

  String get createMpinLabel =>
      _t('Create New 4-Digit MPIN *', 'नया 4 अंकों का MPIN बनाएं *', 'नवीन ४ अंकी MPIN बनवा *');

  String get createMpinHint => _t(
      'Enter 4-digit MPIN (e.g. 1234)',
      '4 अंकों का MPIN दर्ज करें (जैसे 1234)',
      '४ अंकी MPIN टाका (उदा. 1234)');

  String get confirmMpinLabel =>
      _t('Confirm MPIN *', 'MPIN की पुष्टि करें *', 'MPINची पुष्टी करा *');

  String get reenterMpinHint => _t(
      'Re-enter the same MPIN',
      'वही MPIN दोबारा दर्ज करें',
      'तोच MPIN पुन्हा टाका');

  String get selectPersonasLabel => _t(
      'Select Your Personas *',
      'अपनी भूमिका चुनें *',
      'तुमची व्यक्तिरेखा निवडा *');

  String get selectPersonasSubtitle => _t(
      'The first persona you select becomes your primary profile — you can switch or add more anytime from the Profile Switcher',
      'आपकी चुनी हुई पहली भूमिका आपकी प्राथमिक प्रोफ़ाइल बनती है — आप प्रोफ़ाइल स्विचर से कभी भी बदल या जोड़ सकते हैं',
      'तुम्ही निवडलेली पहिली व्यक्तिरेखा तुमची प्राथमिक प्रोफाइल बनेल — तुम्ही प्रोफाइल स्विचरमधून कधीही बदलू किंवा जोडू शकता');

  String get saveMpinButton => _t(
      '🔒 Save MPIN & Continue →',
      '🔒 MPIN सहेजें और जारी रखें →',
      '🔒 MPIN सेव्ह करा आणि पुढे जा →');

  // ------------------------------------------------------------------
  // Registration wizard — step 4: farm details
  // ------------------------------------------------------------------
  String get farmDetailsTitle =>
      _t('Farm & Crop Details', 'खेत और फसल विवरण', 'शेती व पिक तपशील');

  String get farmDetailsSubtitle => _t(
      'Select your land size and crops grown',
      'अपनी ज़मीन का आकार और उगाई गई फसलें चुनें',
      'तुमच्या जमिनीचा आकार आणि पिके निवडा');

  String ekycVerified(String masked) => _t(
      'e-KYC Verified: $masked',
      'e-KYC सत्यापित: $masked',
      'e-KYC पडताळले: $masked');

  String get villageLabel => _t('Village *', 'गांव *', 'गाव *');

  String get enterVillageHint =>
      _t('Enter village', 'गांव दर्ज करें', 'गाव टाका');

  String get tehsilLabel => _t('Tehsil', 'तहसील', 'तालुका');

  String get enterTehsilHint =>
      _t('Enter tehsil', 'तहसील दर्ज करें', 'तालुका टाका');

  String get landAreaLabel => _t('Land Area:', 'भूमि क्षेत्र:', 'जमीन क्षेत्र:');

  String get landAreaHint => _t(
      'Enter land area', 'भूमि क्षेत्र दर्ज करें', 'जमीन क्षेत्र टाका');

  String get soilTypeLabel => _t('Soil Type:', 'मिट्टी का प्रकार:', 'मातीचा प्रकार:');

  String get irrigationLabel => _t('Irrigation:', 'सिंचाई:', 'सिंचन:');

  String get cropsLabel => _t('Crops:', 'फसलें:', 'पिके:');

  String get addCropButton => _t('+ Add Crop', '+ फसल जोड़ें', '+ पीक जोडा');

  String get addCropDialogTitle =>
      _t('Add Crop', 'फसल जोड़ें', 'पीक जोडा');

  String get addCropDialogHint =>
      _t('e.g. Mustard, Cotton', 'जैसे सरसों, कपास', 'उदा. मोहरी, कापूस');

  String get cancelButton => _t('Cancel', 'रद्द करें', 'रद्द करा');

  String get completeRegistrationButton => _t(
      '✓ Complete Registration →',
      '✓ पंजीकरण पूरा करें →',
      '✓ नोंदणी पूर्ण करा →');

  // ------------------------------------------------------------------
  // Validation errors / snackbars
  // ------------------------------------------------------------------
  String get errFullName =>
      _t('Please enter your full name', 'कृपया अपना पूरा नाम दर्ज करें', 'कृपया तुमचे पूर्ण नाव टाका');

  String get errMobileNumber => _t(
      'Please enter a valid 10-digit mobile number',
      'कृपया वैध 10 अंकों का मोबाइल नंबर दर्ज करें',
      'कृपया वैध १० अंकी मोबाइल नंबर टाका');

  String get errOtp => _t('Please enter the 4-digit OTP',
      'कृपया 4 अंकों का OTP दर्ज करें', 'कृपया ४ अंकी OTP टाका');

  String get errMpinLength => _t('Please create a 4-digit MPIN',
      'कृपया 4 अंकों का MPIN बनाएं', 'कृपया ४ अंकी MPIN बनवा');

  String get errMpinMismatch =>
      _t('MPINs do not match', 'MPIN मेल नहीं खाता', 'MPIN जुळत नाही');

  String get errSelectPersona => _t(
      'Please select at least one persona',
      'कृपया कम से कम एक भूमिका चुनें',
      'कृपया किमान एक व्यक्तिरेखा निवडा');

  String get errVillage => _t('Please enter your village name',
      'कृपया अपने गांव का नाम दर्ज करें', 'कृपया तुमच्या गावाचे नाव टाका');

  String get errAlreadyRegistered => _t(
      'This number is already registered — please log in with your MPIN.',
      'यह नंबर पहले से पंजीकृत है — कृपया अपने MPIN से लॉगिन करें।',
      'हा क्रमांक आधीच नोंदणीकृत आहे — कृपया तुमच्या MPINने लॉगिन करा.');

  String identityVerified(String masked) => _t(
      'Identity verified: $masked',
      'पहचान सत्यापित: $masked',
      'ओळख पडताळली: $masked');

  String get registrationSuccess => _t(
      'Registration successful! Please login with your MPIN.',
      'पंजीकरण सफल! कृपया अपने MPIN से लॉगिन करें।',
      'नोंदणी यशस्वी! कृपया तुमच्या MPINने लॉगिन करा.');

  // ------------------------------------------------------------------
  // KYC verification card (DigiLocker)
  // ------------------------------------------------------------------
  String get digilockerTitle => _t(
      'Verify Identity with DigiLocker',
      'डिजिलॉकर से पहचान सत्यापित करें',
      'डिजिलॉकरने ओळख पडताळा');

  String get digilockerSubtitle => _t(
      'Government e-KYC — no Aadhaar number typing needed',
      'सरकारी ई-केवाईसी — आधार नंबर टाइप करने की ज़रूरत नहीं',
      'सरकारी ई-केवायसी — आधार क्रमांक टाइप करण्याची गरज नाही');

  String get digilockerButton => _t(
      'Login with DigiLocker →',
      'डिजिलॉकर से लॉगिन करें →',
      'डिजिलॉकरने लॉगिन करा →');
}
