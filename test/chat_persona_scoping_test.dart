import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/farmer/my_connections_page.dart';
import 'package:agrovercity_mobile/screens/vyapari/my_connections_page.dart' as vyapari;
import 'package:agrovercity_mobile/services/api_service.dart';
import 'package:agrovercity_mobile/services/storage_service.dart';

/// Chat persona-scoping (2026-12-25 wiring for backend c0fce6d): every
/// room list is filtered to the surface's persona and every
/// `POST /v1/chat/direct` carries the caller's persona, so one account
/// with two personas gets strictly separate windows per persona pair.
/// Pre-deploy servers ignore the extra query param / body field
/// (live-verified), so nothing regresses until the backend deploys.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonRes(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {required MockClient mock}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'tok',
    });
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }, () => mock);
  }

  testWidgets('farmer My Connections requests rooms scoped to persona=farmer',
      (tester) async {
    final personas = <String?>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/chat/rooms') {
        personas.add(req.url.queryParameters['persona']);
        return jsonRes({'data': []});
      }
      if (req.url.path == '/v1/users/me') {
        return jsonRes({'id': 'fm1', 'kycStatus': 'verified', 'activeProfile': 'farmer'});
      }
      return jsonRes({'data': []});
    });
    await pumpPage(tester, const MyConnectionsPage(lang: 'en'), mock: mock);
    expect(personas, isNotEmpty);
    expect(personas.every((p) => p == 'farmer'), isTrue,
        reason: 'every /v1/chat/rooms request (page + AllConnectionsList) must be persona-scoped');
  });

  testWidgets('vyapari My Connections requests rooms scoped to persona=seller',
      (tester) async {
    final personas = <String?>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/chat/rooms') {
        personas.add(req.url.queryParameters['persona']);
        return jsonRes({'data': []});
      }
      return jsonRes({'data': []});
    });
    await pumpPage(tester, const vyapari.VyapariConnectionsPage(lang: 'en'), mock: mock);
    expect(personas, isNotEmpty);
    expect(personas.every((p) => p == 'seller'), isTrue,
        reason: 'the vyapari surface acts as the server profile type `seller`');
  });

  test('POST /v1/chat/direct carries the caller persona in server spelling', () async {
    SharedPreferences.setMockInitialValues({
      // A valid-shape, non-expired JWT so ensureAuth takes the fast path —
      // a junk token would fire the quick-login fallback, which re-saves
      // blank auth data and wipes the seeded user mid-test.
      'agrovercity_access_token':
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LWZhcm1lciIsInR5cGUiOiJhY2Nlc3MiLCJleHAiOjQwMDAwMDAwMDAsImlhdCI6MTcwMDAwMDAwMH0.testsig',
      // App-key spelling `milkVendor` must be sent as the server's
      // `milkSeller` (serverProfileType mapping).
      'agrovercity_user': jsonEncode(
          {'id': 'u1', 'name': 'Dairy Dev', 'phone': '9999999999', 'activeProfile': 'milkVendor'}),
    });
    final bodies = <Map<String, dynamic>>[];
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/chat/direct') {
        bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
        return jsonRes({'chatRoomId': 'room-1'});
      }
      return jsonRes({'data': []});
    });
    await http.runWithClient(() async {
      expect((await StorageService.getUser())?.activeProfile, 'milkVendor');
      await ApiService.openBookingChatRoom('bk-1');
      await ApiService.openEquipmentNegotiationChat('bk-2');
    }, () => mock);
    expect(bodies.length, 2);
    for (final b in bodies) {
      expect(b['persona'], 'milkSeller',
          reason: 'direct-chat opens must stamp the caller persona so the room is scoped');
    }
    expect(bodies[0]['bookingId'], 'bk-1');
    expect(bodies[1]['equipmentBookingId'], 'bk-2');
  });

  test('direct-chat persona falls back to empty when no profile is cached', () async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'tok',
    });
    Map<String, dynamic>? body;
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/chat/direct') {
        body = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonRes({'chatRoomId': 'room-1'});
      }
      return jsonRes({'data': []});
    });
    await http.runWithClient(() async {
      await ApiService.openBookingChatRoom('bk-9');
    }, () => mock);
    expect(body!['persona'], '');
  });
}
