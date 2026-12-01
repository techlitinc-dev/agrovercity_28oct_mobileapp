import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agrovercity_mobile/screens/login_screen.dart';
import 'package:agrovercity_mobile/screens/registration_wizard_screen.dart';
import 'package:agrovercity_mobile/theme/app_colors.dart';

/// Verifies the form-validation contract: no hardcoded prefills, and
/// required fields block progression with an inline error.
void main() {
  testWidgets('registration step 1 starts empty (no hardcoded values)',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
        const MaterialApp(home: LoginScreen(initialTab: 1)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RegistrationWizardScreen), findsOneWidget);

    // Name & phone fields render their placeholders, not prefilled values
    expect(find.text('Enter your full name'), findsOneWidget);
    expect(find.text('Enter 10-digit mobile number'), findsOneWidget);
    expect(find.text('Ram Singh'), findsNothing);
    expect(find.text('9823456789'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('empty name blocks Send OTP with validation error',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
        const MaterialApp(home: LoginScreen(initialTab: 1)));
    await tester.pump(const Duration(seconds: 1));

    await tester.ensureVisible(find.text('Send OTP →'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Send OTP →'));
    await tester.pump(const Duration(milliseconds: 300));

    // Error shown, wizard stays on step 1 (no OTP field appears)
    expect(
      find.text('Please enter your full name'),
      findsOneWidget,
    );
    expect(find.text('✓ Verify OTP & Continue →'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('empty phone blocks Send OTP after name is entered',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
        const MaterialApp(home: LoginScreen(initialTab: 1)));
    await tester.pump(const Duration(seconds: 1));

    await tester.enterText(
        find.widgetWithText(TextField, 'Enter your full name'),
        'Ramesh Patil');
    await tester.ensureVisible(find.text('Send OTP →'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Send OTP →'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text(
          'Please enter a valid 10-digit mobile number'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('login blocks empty phone and MPIN', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'agrovercity_has_launched': true});
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('Secure Login'));
    await tester.pump(const Duration(milliseconds: 300));

    // Default language is English — validation error blocks the login
    expect(find.text('Please enter a valid 10-digit WhatsApp number'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('login tab is clearly visible in English (white on green)',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'agrovercity_has_launched': true});
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pump(const Duration(seconds: 1));

    // English tab labels (default language)
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('+ Register'), findsOneWidget);

    // Selected Login tab text is white…
    final loginText = tester.widget<Text>(find.text('Login'));
    expect(loginText.style?.color, equals(Colors.white));

    // …on the emerald selected-tab background (not the old pale 0xFFF2FAF4)
    final containers =
        tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer));
    final hasGreenSelectedTab = containers.any((c) {
      final d = c.decoration;
      return d is BoxDecoration && d.color == AppColors.primaryGreen;
    });
    expect(hasGreenSelectedTab, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
