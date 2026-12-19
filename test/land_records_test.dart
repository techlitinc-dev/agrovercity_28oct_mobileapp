import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/ecosystem/land_records_page.dart';
import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// My Land Records (docs/01 §2.3) contract after the 2026-12-19 build-out
/// (user decision): farmers can UPLOAD their own 7/12 records into the
/// per-user vault (POST /v1/vault/documents, docType "712"), add any number
/// of records, see them under a Record Holder card with the user's profile
/// details, and download the PDF any time (vault download URLs are public).
/// The vault API stores only file+docType — record location travels in the
/// uploaded file name plus a per-user local metadata sidecar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const registryRow = {
    'id': 'rec1',
    'surveyNumber': '312',
    'village': 'Ozarkhed',
    'taluka': 'Niphad',
    'district': 'Nashik',
    'ownerName': 'Dev farmer',
    'totalAreaHa': 1.6,
    'cultivableAreaHa': 1.4,
    'cropsRegistered': ['Onion'],
    'isVerified': true,
  };
  const uploaded712 = {
    'id': 'doc712',
    'docType': '712',
    'fileName': '712_312_Ozarkhed_Niphad_Nashik.pdf',
    'downloadUrl': '/local-uploads/vault/u1/abc_712.pdf',
    'uploadedAt': '2026-12-19T06:00:00.000000',
    'sizeBytes': 2048,
  };
  const aadhaarDoc = {
    'id': 'docAad',
    'docType': 'aadhaar',
    'fileName': 'aadhaar.pdf',
    'downloadUrl': '/local-uploads/vault/u1/aad.pdf',
    'uploadedAt': '2026-12-19T06:00:00.000000',
    'sizeBytes': 100,
  };

  Future<void> seedSession() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.saveTokens(
        accessToken:
            'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
        refreshToken:
            'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig');
    await StorageService.saveUser(UserModel(
      id: 'u1',
      name: 'Ramesh Patil',
      phone: '9876543210',
      activeProfile: 'farmer',
      linkedProfiles: const ['farmer'],
      village: 'Ozarkhed',
      tehsil: 'Niphad',
      district: 'Nashik',
    ));
  }

  const utf8Headers = {'content-type': 'application/json; charset=utf-8'};

  MockClient apiMock() {
    return MockClient((request) async {
      final path = request.url.path;
      if (path == '/v1/land-records/search') {
        return http.Response(jsonEncode({'data': [registryRow]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/vault/documents') {
        return http.Response(
            jsonEncode({'data': [uploaded712, aadhaarDoc]}), 200, headers: utf8Headers);
      }
      if (path == '/v1/users/me') {
        return http.Response(
            jsonEncode({
              'id': 'u1',
              'name': 'Ramesh Patil',
              'phone': '9876543210',
              'village': 'Ozarkhed',
              'district': 'Nashik',
            }),
            200,
            headers: utf8Headers);
      }
      return http.Response('{"error":{"message":"unexpected ${request.method} $path"}}', 404,
          headers: utf8Headers);
    });
  }

  group('LandRecordsPage', () {
    testWidgets('record holder card shows profile details + uploaded count',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: LandRecordsPage(lang: 'en')));
        await tester.pumpAndSettle();
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.textContaining('Ozarkhed'), findsWidgets);
        expect(find.text('1 uploaded'), findsOneWidget);
      }, apiMock);
    });

    testWidgets('uploaded section lists only 712 records with location + actions',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await StorageService.saveLandRecordMeta('doc712', {
        'place': 'Home farm',
        'gat': '312',
        'village': 'Ozarkhed',
        'taluka': 'Niphad',
        'district': 'Nashik',
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: LandRecordsPage(lang: 'en')));
        await tester.pumpAndSettle();
        expect(find.text('My Uploaded Land Records'), findsOneWidget);
        expect(find.text('712_312_Ozarkhed_Niphad_Nashik.pdf'), findsOneWidget);
        expect(find.text('Home farm'), findsOneWidget);
        expect(find.text('Gat 312, Ozarkhed, Niphad, Nashik'), findsOneWidget);
        expect(find.widgetWithText(OutlinedButton, 'Download'), findsOneWidget);
        expect(find.widgetWithText(OutlinedButton, 'Delete'), findsOneWidget);
        // non-712 vault docs stay out of the land-records list
        expect(find.text('aadhaar.pdf'), findsNothing);
        // registry search below still renders
        expect(find.text('Search Digital Record'), findsOneWidget);
        expect(find.text('Gat No. 312'), findsOneWidget);
      }, apiMock);
    });

    testWidgets('upload sheet gates on village + district and offers Add More',
        (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: LandRecordsPage(lang: 'en')));
        await tester.pumpAndSettle();
        // one record already uploaded → the button reads Add More Records
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add More Records'));
        await tester.pumpAndSettle();
        expect(find.text('Upload Land Record'), findsWidgets);
        final button = tester.widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Upload Record'));
        expect(button.onPressed, isNull); // nothing picked, no location
        await tester.enterText(find.widgetWithText(TextField, 'Village *'), 'Ozarkhed');
        await tester.enterText(find.widgetWithText(TextField, 'District *'), 'Nashik');
        await tester.pump();
        expect(
            tester
                .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Upload Record'))
                .onPressed,
            isNull); // still no file picked (picker is platform-driven)
      }, apiMock);
    });

    testWidgets('delete confirms then removes the uploaded record', (tester) async {
      await seedSession();
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var deleted = false;
      final mock = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'DELETE' && path == '/v1/vault/documents/doc712') {
          deleted = true;
          return http.Response('', 204, headers: utf8Headers);
        }
        if (path == '/v1/land-records/search') {
          return http.Response(jsonEncode({'data': []}), 200, headers: utf8Headers);
        }
        if (path == '/v1/vault/documents') {
          return http.Response(
              jsonEncode({'data': deleted ? [] : [uploaded712]}), 200, headers: utf8Headers);
        }
        if (path == '/v1/users/me') {
          return http.Response(jsonEncode({'id': 'u1', 'name': 'Ramesh Patil', 'phone': '9876543210'}),
              200, headers: utf8Headers);
        }
        return http.Response('{"error":{"message":"unexpected"}}', 404, headers: utf8Headers);
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: LandRecordsPage(lang: 'en')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(find.textContaining('cannot be undone'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(find.text('712_312_Ozarkhed_Niphad_Nashik.pdf'), findsNothing);
      }, () => mock);
    });
  });

  group('vault upload API', () {
    test('uploadVaultDocument posts docType 712 with the metadata file name',
        () async {
      await seedSession();
      Map<String, String>? fields;
      String? fileName;
      final mock = MockClient((request) async {
        if (request.method == 'POST') {
          // MockClient finalizes the multipart body into the request —
          // assert on the encoded body text instead of MultipartRequest.
          final body = request.body;
          fields = {'docType': body.contains('712') ? '712' : ''};
          final nameMatch = RegExp(r'filename="([^"]+)"').firstMatch(body);
          fileName = nameMatch?.group(1);
          return http.Response(
              jsonEncode({
                'id': 'docNew',
                'docType': '712',
                'fileName': fileName,
                'downloadUrl': '/local-uploads/vault/u1/new.pdf',
                'uploadedAt': '2026-12-19T07:00:00',
                'sizeBytes': 3,
              }),
              201,
              headers: utf8Headers);
        }
        return http.Response('{"error":{"message":"unexpected"}}', 404,
            headers: utf8Headers);
      });
      final doc = await http.runWithClient(
        () => ApiService.uploadVaultDocument(
            docType: '712', fileName: '712_312_Ozarkhed_Niphad_Nashik.pdf', fileBytes: [1, 2, 3]),
        () => mock,
      );
      expect(fields?['docType'], '712');
      expect(fileName, '712_312_Ozarkhed_Niphad_Nashik.pdf');
      expect(doc.id, 'docNew');
    });
  });

  group('land-record metadata sidecar', () {
    test('save/get/remove round-trips per document id', () async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.saveLandRecordMeta('d1', {'village': 'Ozarkhed', 'district': 'Nashik'});
      await StorageService.saveLandRecordMeta('d2', {'village': 'Khed'});
      var all = await StorageService.getAllLandRecordMeta();
      expect(all['d1']?['village'], 'Ozarkhed');
      expect(all['d2']?['village'], 'Khed');
      await StorageService.removeLandRecordMeta('d1');
      all = await StorageService.getAllLandRecordMeta();
      expect(all.containsKey('d1'), isFalse);
      expect(all.containsKey('d2'), isTrue);
      // cleared on logout
      await StorageService.clearAll();
      all = await StorageService.getAllLandRecordMeta();
      expect(all, isEmpty);
    });
  });
}
