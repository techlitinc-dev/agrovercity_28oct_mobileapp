import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/services/api_service.dart';

/// Transport flow contract regressions (2026-12-26 bug-fix batch):
/// 1. cancelTransportBooking must send the server-required `reason`
///    (RejectBookingRequest.reason min_length=3) — the old empty body 422'd
///    with VALIDATION_ERROR on every attempt.
/// 2. acceptTransportBid must post {bidId, termsAccepted, mpin?} and pass the
///    server's {booking, load, contactReveal} response through untouched —
///    the UI reads contactReveal.transporter (nested shape).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const serverMirror = {
    'transporter': {
      'name': 'Sham Rao',
      'phoneDigits': '919876543210',
      'whatsappDigits': '919876543210',
    },
    'revealedAt': '2026-12-26T00:00:00+00:00',
  };

  MockClient transportMirror(List<String> log) => MockClient((request) async {
        final path = request.url.path;
        log.add('${request.method} $path ${request.body}');
        if (path.endsWith('/cancel')) {
          final body = jsonDecode(request.body.isEmpty ? '{}' : request.body);
          final reason = body is Map ? (body['reason'] ?? '') : '';
          if (reason.toString().trim().length < 3) {
            return http.Response(
              jsonEncode({
                'error': {
                  'code': 'VALIDATION_ERROR',
                  'message': 'reason: ensure this value has at least 3 characters',
                },
              }),
              422,
            );
          }
          return http.Response(jsonEncode({'status': 'cancelled'}), 200);
        }
        if (path.endsWith('/accept-bid')) {
          final body = jsonDecode(request.body.isEmpty ? '{}' : request.body);
          if (body is! Map || (body['bidId'] ?? '').toString().isEmpty || body['termsAccepted'] != true) {
            return http.Response(
              jsonEncode({'error': {'code': 'VALIDATION_ERROR', 'message': 'bidId + termsAccepted required'}}),
              422,
            );
          }
          return http.Response(
            jsonEncode({
              'booking': {
                'id': 'trb_abc123',
                'status': 'accepted',
                'fare': 3200,
              },
              'load': {'id': 'lod_1', 'status': 'booked'},
              'contactReveal': {
                'farmer': {'name': 'Farm Patil', 'phoneDigits': '911111111111'},
                ...serverMirror,
              },
            }),
            200,
          );
        }
        // ensure-session / users/me / listings — permissive default.
        return http.Response('{"data":[]}', 200);
      });

  test('cancelTransportBooking sends a server-valid reason and succeeds', () async {
    SharedPreferences.setMockInitialValues({});
    final log = <String>[];
    final ok = await http.runWithClient(
      () => ApiService.cancelTransportBooking('trb_x1'),
      () => transportMirror(log),
    );
    expect(ok, isTrue);
    final sent = jsonDecode(log.singleWhere((r) => r.contains('/cancel')).split(' ').sublist(2).join(' '));
    expect((sent['reason'] as String).trim().length, greaterThanOrEqualTo(3));
  });

  test('cancelTransportBooking honours an explicit reason', () async {
    SharedPreferences.setMockInitialValues({});
    final log = <String>[];
    final ok = await http.runWithClient(
      () => ApiService.cancelTransportBooking('trb_x2', reason: 'driver never arrived'),
      () => transportMirror(log),
    );
    expect(ok, isTrue);
    final sent = jsonDecode(log.singleWhere((r) => r.contains('/cancel')).split(' ').sublist(2).join(' '));
    expect(sent['reason'], 'driver never arrived');
  });

  test('acceptTransportBid posts the contract body and returns the nested reveal', () async {
    SharedPreferences.setMockInitialValues({});
    final log = <String>[];
    final res = await http.runWithClient(
      () => ApiService.acceptTransportBid('lod_1', 'bid_9', mpin: '4321'),
      () => transportMirror(log),
    );
    final sent = jsonDecode(log.singleWhere((r) => r.contains('/accept-bid')).split(' ').sublist(2).join(' '));
    expect(sent['bidId'], 'bid_9');
    expect(sent['termsAccepted'], isTrue);
    expect(sent['mpin'], '4321');
    final booking = res['booking'];
    expect(booking, isA<Map>());
    expect((booking as Map)['id'], 'trb_abc123');
    final reveal = res['contactReveal'];
    expect(reveal, isA<Map>());
    expect((reveal as Map)['transporter'], isA<Map>());
  });
}
