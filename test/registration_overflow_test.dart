import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/registration_wizard_screen.dart';

/// Regression: the wizard step-1 title badge Row overflowed by ~3px on
/// narrow screens (the inner text Column was not flexed). Render at phone
/// width and assert zero RenderFlex overflows.
void main() {
  testWidgets('wizard step 1 renders without overflow at 412x892', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final mock = MockClient((req) async => http.Response.bytes(
        utf8.encode(jsonEncode({'error': {'code': 'X'}})), 500,
        headers: {'content-type': 'application/json; charset=utf-8'}));

    final errors = <FlutterErrorDetails>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d);

    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    try {
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RegistrationWizardScreen(
                onSwitchToLogin: () {},
                currentLanguage: 'mr',
              ),
            ),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      }, () => mock);
    } finally {
      FlutterError.onError = prev;
    }

    final overflows = errors.where((d) => d.exceptionAsString().contains('overflowed')).toList();
    expect(overflows, isEmpty, reason: overflows.map((e) => e.exceptionAsString()).join('\n'));
    await tester.pumpWidget(const SizedBox());
  });
}
