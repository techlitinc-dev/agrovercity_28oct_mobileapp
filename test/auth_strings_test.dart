import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/l10n/auth_strings.dart';
import 'package:agrovercity_mobile/screens/login_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthStrings', () {
    test('English is the default and unknown codes fall back to it', () {
      expect(AuthStrings.of(null).whatsappNumberLabel, 'Whatsapp Number');
      expect(AuthStrings.of('en').secureLoginButton, 'Secure Login');
      expect(AuthStrings.of('pa').secureLoginButton, 'Secure Login');
    });

    test('Hindi translations', () {
      final s = AuthStrings.of('hi');
      expect(s.whatsappNumberLabel, 'व्हाट्सएप नंबर');
      expect(s.secureLoginButton, 'सुरक्षित लॉगिन');
      expect(s.forgotMpinLink, 'MPIN भूल गए? ');
      expect(s.mobileVerificationTitle, 'मोबाइल नंबर सत्यापन (OTP)');
      expect(s.selectPersonasLabel, 'अपनी भूमिका चुनें *');
      expect(s.errSelectPersona, 'कृपया कम से कम एक भूमिका चुनें');
      expect(s.resendOtp(25), 'OTP पुनः भेजें (25s)');
      expect(s.digilockerTitle, 'डिजिलॉकर से पहचान सत्यापित करें');
    });

    test('Marathi translations', () {
      final s = AuthStrings.of('mr');
      expect(s.whatsappNumberLabel, 'व्हॉट्सॲप नंबर');
      expect(s.mobileVerificationTitle, 'मोबाइल नंबर पडताळणी (OTP)');
      expect(s.villageLabel, 'गाव *');
      expect(s.tehsilLabel, 'तालुका');
      expect(s.errMpinMismatch, 'MPIN जुळत नाही');
      expect(s.resendOtp(0), 'OTP पुन्हा पाठवा');
    });

    test('lang property reflects the resolved code', () {
      expect(AuthStrings.of('hi').lang, 'hi');
      expect(AuthStrings.of('mr').lang, 'mr');
      expect(AuthStrings.of('xyz').lang, 'en');
    });
  });

  group('Login + registration forms react to the selected language', () {
    testWidgets('login form renders English by default', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Whatsapp Number'), findsOneWidget);
      expect(find.text('Secure Login'), findsOneWidget);
      expect(find.text('Enter 10-digit mobile number'), findsOneWidget);
    });

    testWidgets('login form renders Hindi when the saved language is hi',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {'agrovercity_language': 'hi'});
      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
      await tester.pumpAndSettle();
      expect(find.text('व्हाट्सएप नंबर'), findsOneWidget);
      expect(find.text('सुरक्षित लॉगिन'), findsOneWidget);
      expect(find.text('10 अंकों का मोबाइल नंबर दर्ज करें'), findsOneWidget);
      // English label must be gone.
      expect(find.text('Whatsapp Number'), findsNothing);
    });

    testWidgets('registration wizard renders Marathi when language is mr',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {'agrovercity_language': 'mr'});
      await tester.pumpWidget(
          const MaterialApp(home: LoginScreen(initialTab: 1)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('मोबाइल नंबर पडताळणी (OTP)'), findsOneWidget);
      expect(find.text('पूर्ण नाव *'), findsOneWidget);
      expect(find.text('OTP पाठवा →'), findsOneWidget);
      expect(find.text('Mobile Number Verification (OTP)'), findsNothing);
    });

    testWidgets('switching language via the header dropdown relocalizes the form',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Whatsapp Number'), findsOneWidget);

      // Open the header language popup and pick Hindi — the same path
      // as tapping the pill on a real device.
      await tester.tap(find.byIcon(Icons.language));
      await tester.pumpAndSettle();
      await tester.tap(find.text('हिन्दी (Hindi)'));
      await tester.pumpAndSettle();

      expect(find.text('व्हाट्सएप नंबर'), findsOneWidget);
      expect(find.text('सुरक्षित लॉगिन'), findsOneWidget);
      expect(find.text('Whatsapp Number'), findsNothing);
    });
  });
}
