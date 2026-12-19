import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/profile/document_vault_screen.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';
import 'package:agrovercity_mobile/widgets/media_picker_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared media pickers (2026-12-19 user decision): every image upload
/// across all personas offers BOTH "Take Photo" (system camera) and
/// "Choose from gallery"; document features use the file_picker flow.
/// These tests pin the chooser contract + the vault upload gating.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('showMediaSourceSheet', () {
    testWidgets('offers Take Photo (system camera) + Choose from gallery (en)',
        (tester) async {
      ImageSource? result;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async => result = await showMediaSourceSheet(ctx),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Take Photo'), findsOneWidget);
      expect(find.text('Choose from gallery'), findsOneWidget);
      await tester.tap(find.text('Take Photo'));
      await tester.pumpAndSettle();
      expect(result, ImageSource.camera);
    });

    testWidgets('gallery choice returns ImageSource.gallery', (tester) async {
      ImageSource? result;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async => result = await showMediaSourceSheet(ctx),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();
      expect(result, ImageSource.gallery);
    });

    testWidgets('labels localize (hi)', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async => showMediaSourceSheet(ctx, lang: 'hi'),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('फोटो खींचें'), findsOneWidget);
      expect(find.text('गैलरी से चुनें'), findsOneWidget);
    });
  });

  group('DocumentVaultScreen upload', () {
    testWidgets('upload sheet gates on a picked file and offers the file chooser',
        (tester) async {
      final mock = MockClient((request) async => http.Response(
          jsonEncode({'data': <dynamic>[]}), 200,
          headers: const {'content-type': 'application/json; charset=utf-8'}));
      SharedPreferences.setMockInitialValues({});
      await StorageService.saveTokens(
          accessToken:
              'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
          refreshToken:
              'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig');
      await StorageService.saveUser(UserModel(
          id: 'u1', name: 'Tester', phone: '9876543210', activeProfile: 'farmer', linkedProfiles: const ['farmer']));
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: DocumentVaultScreen()));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FloatingActionButton, 'Upload Document'));
        await tester.pumpAndSettle();
        expect(find.text('Upload Document to Vault'), findsOneWidget);
        expect(find.text('Choose File (PDF / Image)'), findsOneWidget);
        final button = tester.widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Upload Document'));
        expect(button.onPressed, isNull); // disabled until a file is picked
      }, () => mock);
    });
  });
}
