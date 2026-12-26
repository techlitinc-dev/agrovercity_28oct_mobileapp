import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/services/api_service.dart';

/// Market/chat contract regressions (2026-12-26 batch):
/// 1. openBookingChatRoom/openPurchaseChat carry an explicit module persona
///    (one account with several personas gets a separate window per pair —
///    backend c0fce6d), mapped through serverProfileType.
/// 2. offerAction returns the server body incl. the locked `purchase`.
/// 3. deleteProduceLot / deleteDemand hit the swagger DELETE endpoints.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MockClient recorder(List<String> log, {Map<String, dynamic>? reply}) => MockClient((request) async {
        log.add('${request.method} ${request.url.path} ${request.body}');
        if (request.url.path == '/v1/chat/direct') {
          return http.Response(
            jsonEncode(reply ?? {'chatRoomId': 'room_probe1', 'id': 'room_probe1'}),
            200,
          );
        }
        return http.Response(jsonEncode(reply ?? {'ok': true}), 200);
      });

  String bodyOf(List<String> log, String needle) {
    final row = log.singleWhere((r) => r.contains(needle));
    return row.split(' ').sublist(2).join(' ');
  }

  test('openBookingChatRoom stamps the module persona on /v1/chat/direct', () async {
    SharedPreferences.setMockInitialValues({});
    final log = <String>[];
    await http.runWithClient(
      () => ApiService.openBookingChatRoom('trb_x', persona: 'transporter'),
      () => recorder(log),
    );
    final sent = jsonDecode(bodyOf(log, '/v1/chat/direct'));
    expect(sent['bookingId'], 'trb_x');
    expect(sent['persona'], 'transporter');
  });

  test('module persona keys map through serverProfileType (seller stays seller)', () async {
    SharedPreferences.setMockInitialValues({});
    final log = <String>[];
    await http.runWithClient(
      () => ApiService.openBookingChatRoom('trb_y', persona: 'seller'),
      () => recorder(log),
    );
    final sent = jsonDecode(bodyOf(log, '/v1/chat/direct'));
    expect(sent['persona'], 'seller');
  });

  test('openPurchaseChat posts purchaseId (deal room after offer accept)', () async {
    SharedPreferences.setMockInitialValues({});
    final log = <String>[];
    final room = await http.runWithClient(
      () => ApiService.openPurchaseChat('pur_probe1', persona: 'farmer'),
      () => recorder(log),
    );
    final sent = jsonDecode(bodyOf(log, '/v1/chat/direct'));
    expect(sent['purchaseId'], 'pur_probe1');
    expect(sent['persona'], 'farmer');
    expect((room['chatRoomId'] ?? ''), 'room_probe1');
  });

  test('offerAction passes the server body back (purchase for the deal room)', () async {
    SharedPreferences.setMockInitialValues({});
    final log = <String>[];
    final res = await http.runWithClient(
      () => ApiService.offerAction('off_1', 'accept'),
      () => recorder(log, reply: {
        'offer': {'id': 'off_1', 'status': 'accepted'},
        'purchase': {'id': 'pur_9', 'status': 'active'},
      }),
    );
    expect(log.singleWhere((r) => r.contains('/v1/offers/off_1/accept')), isNotNull);
    final purchase = res['purchase'];
    expect(purchase, isA<Map>());
    expect((purchase as Map)['id'], 'pur_9');
  });

  test('deleteProduceLot / deleteDemand hit the swagger DELETE endpoints', () async {
    SharedPreferences.setMockInitialValues({});
    final log = <String>[];
    await http.runWithClient(
      () async {
        await ApiService.deleteProduceLot('lot_1');
        await ApiService.deleteDemand('dem_1');
      },
      () => recorder(log),
    );
    expect(log.any((r) => r.startsWith('DELETE /v1/market/lots/lot_1 ')), isTrue);
    expect(log.any((r) => r.startsWith('DELETE /v1/demands/dem_1 ')), isTrue);
  });
}
