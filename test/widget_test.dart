import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agrovercity_mobile/main.dart';

void main() {
  testWidgets('App renders login screen for returning logged-out user',
      (WidgetTester tester) async {
    // Returning user (app launched before) with no active session
    // lands on the Login tab after the splash.
    SharedPreferences.setMockInitialValues({
      'agrovercity_has_launched': true,
      'agrovercity_permissions_onboarding_done': true,
    });
    await tester.pumpWidget(const AgrovercityApp());
    await tester.pump(const Duration(seconds: 4)); // splash anim + hold
    await tester.pump(const Duration(seconds: 1)); // fade transition
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('AGROVERCITY'), findsWidgets);
    expect(find.text('Whatsapp Number'), findsOneWidget);
    expect(find.text('MPIN'), findsOneWidget);
    expect(find.text('Secure Login'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
