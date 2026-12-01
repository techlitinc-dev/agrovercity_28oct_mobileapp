import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agrovercity_mobile/widgets/profile_switcher_sheet.dart';

/// Switcher contract: only LINKED personas appear in the list; unlinked
/// ones are reachable solely via "+ Add Persona" (web "Enable in Profile").
/// Linking itself is API-backed and not mocked here.
void main() {
  testWidgets(
      'switcher shows only linked personas (empty state) + Add Persona sheet lists unlinked',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ProfileSwitcherSheet(),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    // Only 'farmer' is linked and it is the active persona → no switch
    // options, empty-state hint instead of the full persona list.
    expect(find.text('Current Persona'), findsOneWidget);
    expect(find.text('No other personas yet. Tap "+ Add Persona" below to link one.'),
        findsOneWidget);
    expect(find.text('Transpoter'), findsNothing);
    expect(find.text('Add Persona'), findsOneWidget);

    // Open the add sheet — unlinked personas appear here with the web's
    // "Enable in Profile" action.
    await tester.ensureVisible(find.text('Add Persona'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Add Persona'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Enable in Profile'), findsWidgets);
    expect(find.text('Transpoter'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}
