import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';
import 'package:agrovercity_mobile/screens/equipment/booking_requests_page.dart';
import 'package:agrovercity_mobile/screens/equipment/equipment_chat_page.dart';
import 'package:agrovercity_mobile/screens/farmer/rent_machinery_page.dart';

void main() {
  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  http.Response jsonResp(Object body, int status) => http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  Future<void> pumpPage(
    WidgetTester tester,
    Widget page,
    MockClient mock, {
    Future<void> Function()? act,
  }) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': fakeAccess,
      'agrovercity_user': jsonEncode({
        'id': 'u1',
        'name': 'Test User',
        'phone': '+919999999999',
        'activeProfile': 'equipmentOwner',
      }),
    });
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await act?.call();
    }, () => mock);
  }

  group('EquipmentChatPage (My Chat)', () {
    testWidgets('lists booking chats + all rooms, resolves farmer name, searches and opens ChatThreadPage',
        (tester) async {
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment/owner/requests') {
          return jsonResp({
            'data': [
              {
                'id': 'eqb-1',
                'farmerName': 'Ramesh Patil',
                'equipmentName': 'Mahindra 575 DI',
                'status': 'booked',
                'chatRoomId': 'room-eqb-1',
              },
              {
                'id': 'eqb-2',
                'farmerName': 'Sunita Kadam',
                'equipmentName': 'Rotavator',
                'status': 'pending',
              },
            ],
          }, 200);
        }
        if (req.url.path == '/v1/chat/rooms') {
          return jsonResp({
            'data': [
              {'id': 'room-eqb-1', 'bookingId': 'eqb-1', 'lastMessage': 'See you at 6 AM', 'unreadCount': 2},
            ],
          }, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-eqb-1') {
          return jsonResp({'id': 'room-eqb-1'}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-eqb-1/messages') {
          return jsonResp({'data': []}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-eqb-1/read') {
          return jsonResp({'ok': true}, 200);
        }
        return jsonResp({'error': 'unexpected ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const EquipmentChatPage(), mock, act: () async {
        expect(find.text('Booking chats'), findsOneWidget);
        expect(find.text('All conversations'), findsOneWidget);
        expect(find.text('Ramesh Patil'), findsNWidgets(2));
        expect(find.text('Sunita Kadam'), findsOneWidget);
        expect(find.text('See you at 6 AM'), findsOneWidget);
        expect(find.text('2'), findsNWidgets(2)); // section count + unread badge

        await tester.enterText(find.byKey(const ValueKey('equipmentChatSearch')), 'Sunita');
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Ramesh Patil'), findsNothing);
        expect(find.text('Sunita Kadam'), findsOneWidget);

        await tester.enterText(find.byKey(const ValueKey('equipmentChatSearch')), '');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.widgetWithText(OutlinedButton, 'Chat').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(ChatThreadPage), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('EquipmentChatPage locked-chat unlock sheet', () {
    testWidgets('CHAT_LOCKED offers Accept Booking / Generate Contract / E-sign / Retry',
        (tester) async {
      final calls = <String>[];
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment/owner/requests') {
          return jsonResp({
            'data': [
              {'id': 'eqb-9', 'farmerName': 'Pending Farmer', 'equipmentName': 'Sprayer', 'status': 'pending'},
            ],
          }, 200);
        }
        if (req.url.path == '/v1/chat/rooms') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/bookings/eqb-9/chat-room') {
          return jsonResp({'error': {'code': 'CHAT_LOCKED', 'message': 'locked'}}, 409);
        }
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/eqb-9/approve') {
          calls.add('approve');
          return jsonResp({'id': 'eqb-9', 'status': 'booked'}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/eqb-9/contract') {
          calls.add('contract');
          return jsonResp({'bookingId': 'eqb-9', 'status': 'generated', 'currentVersion': 1}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/eqb-9/contract/esign') {
          calls.add('esign:${(jsonDecode(req.body) as Map)['mpin']}');
          return jsonResp({'bookingId': 'eqb-9', 'status': 'signed'}, 200);
        }
        return jsonResp({'error': 'unexpected ${req.method} ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const EquipmentChatPage(), mock, act: () async {
        await tester.tap(find.widgetWithText(OutlinedButton, 'Chat'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        // locked sheet appears with the unlock actions
        expect(find.text('Accept Booking'), findsOneWidget);
        expect(find.text('Generate Contract'), findsOneWidget);
        expect(find.text('E-sign Contract'), findsOneWidget);
        expect(find.text('Retry Chat'), findsOneWidget);

        await tester.tap(find.text('Accept Booking'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('Generate Contract'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('E-sign Contract'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(find.byType(TextField).last, '1234');
        await tester.tap(find.text('E-sign'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(calls, ['approve', 'contract', 'esign:1234']);
        await tester.pump(const Duration(seconds: 5));
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Equipment owner Counter → Chat negotiation', () {
    testWidgets('Counter posts EquipmentCounterQuoteIn and Open Chat opens ChatThreadPage', (tester) async {
      Map<String, dynamic>? counterBody;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment/owner/requests') {
          return jsonResp({
            'data': [
              {
                'id': 'eqb-1',
                'farmerName': 'Ramesh Patil',
                'equipmentName': 'Mahindra 575 DI',
                'status': 'pending',
                'priceRupees': 450,
              },
            ],
          }, 200);
        }
        if (req.url.path == '/v1/equipment/bookings/pending') {
          return jsonResp({'data': []}, 200);
        }
        if (req.url.path == '/v1/equipment/demand-posts') {
          return jsonResp({'data': []}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/eqb-1/counter') {
          counterBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'id': 'eqb-1', 'status': 'countered'}, 200);
        }
        if (req.url.path == '/v1/equipment/bookings/eqb-1/chat-room') {
          return jsonResp({'chatRoomId': 'room-eqb-1'}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-eqb-1') {
          return jsonResp({'id': 'room-eqb-1'}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-eqb-1/messages') {
          return jsonResp({'data': []}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-eqb-1/read') {
          return jsonResp({'ok': true}, 200);
        }
        return jsonResp({'error': 'unexpected ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const EquipmentBookingRequestsPage(), mock, act: () async {
        await tester.tap(find.text('Counter'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(find.widgetWithText(TextField, 'Revised rate (₹/hr) *'), '520');
        await tester.enterText(find.widgetWithText(TextField, 'Reason (optional)'), 'Fuel surcharge');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Send'));
        await tester.pump(const Duration(milliseconds: 600));

        expect(counterBody, {
          'revisedRateRupees': 520,
          'rateType': 'hourly',
          'validityHours': 48,
          'reason': 'Fuel surcharge',
        });
        expect(find.text('Counter sent'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Open Chat'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(ChatThreadPage), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Farmer Rent Machinery — Counter tab, filters & negotiation', () {
    Map<String, dynamic> bk(String id, String machine, String status, {num? counterRate}) => {
          'id': id,
          'equipmentName': machine,
          'machineType': 'Tractor',
          'ownerName': 'Owner $id',
          'status': status,
          'date': '2026-12-22',
          'slotName': '6:00 AM – 10:00 AM',
          'priceRupees': 800,
          'revisedRateRupees': ?counterRate,
          if (counterRate != null) 'counterReason': 'Diesel rate revised',
        };

    testWidgets('countered offers live under All/Pending (Counter tab removed); Accept Counter hits the endpoint and opens the chat',
        (tester) async {
      final store = <Map<String, dynamic>>[
        bk('b-pend', 'Pending Tractor', 'pending'),
        bk('b-cnt', 'Counter Tractor', 'countered', counterRate: 750),
        bk('b-acc', 'Accepted Tractor', 'accepted'),
        bk('b-app', 'Approved Tractor', 'approved'),
        bk('b-done', 'Done Tractor', 'completed'),
        bk('b-rej', 'Rejected Tractor', 'rejected'),
      ];
      final posts = <Map<String, dynamic>>[
        {'id': 'dp-open', 'machineType': 'Open Harvester Post', 'status': 'open', 'dateFrom': '2026-12-22', 'dateTo': '2026-12-23'},
        {'id': 'dp-closed', 'machineType': 'Closed Sprayer Post', 'status': 'closed', 'dateFrom': '2026-12-20', 'dateTo': '2026-12-21'},
      ];
      final calls = <String>[];

      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-bookings') return jsonResp({'data': store}, 200);
        if (req.url.path == '/v1/equipment/demand-posts/mine') return jsonResp({'data': posts}, 200);
        if (req.url.path == '/v1/equipment/my-damage-claims') return jsonResp({'data': []}, 200);
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/b-cnt/counter/accept') {
          calls.add('accept');
          store.firstWhere((b) => b['id'] == 'b-cnt')['status'] = 'booked';
          return jsonResp({'id': 'b-cnt', 'status': 'booked'}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/b-pend/counter') {
          calls.add('farmer-counter');
          return jsonResp({'id': 'b-pend', 'status': 'countered'}, 200);
        }
        // Post-accept chat: booking room still gated → negotiation fallback.
        if (req.url.path == '/v1/equipment/bookings/b-cnt/chat-room') {
          return jsonResp({'error': {'code': 'CHAT_LOCKED', 'message': 'locked'}}, 409);
        }
        if (req.method == 'POST' && req.url.path == '/v1/chat/direct') {
          return jsonResp({'chatRoomId': 'room-acc'}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-acc') return jsonResp({'id': 'room-acc'}, 200);
        if (req.url.path == '/v1/chat/rooms/room-acc/messages') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/chat/rooms/room-acc/read') return jsonResp({'ok': true}, 200);
        return jsonResp({'error': 'unexpected ${req.method} ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const RentMachineryPage(lang: 'en'), mock, act: () async {
        await tester.tap(find.text('My Requests (6)'));
        await tester.pump(const Duration(milliseconds: 500));

        // Counter filter tab is gone (user decision 2026-12-23) — countered
        // offers surface under All / Pending with their card actions.
        expect(find.byKey(const ValueKey('reqFilter_countered')), findsNothing);
        expect(find.text('Counter Tractor'), findsOneWidget);
        expect(find.text('Owner counter rate: ₹750'), findsOneWidget);
        expect(find.text('“Diesel rate revised”'), findsOneWidget);

        // Accept Counter confirms at the countered rate, then the chat window
        // opens automatically (user requirement).
        await tester.tap(find.widgetWithText(ElevatedButton, 'Accept Counter'));
        await tester.pump(const Duration(milliseconds: 800));
        expect(calls, ['accept']);
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.byType(ChatThreadPage), findsOneWidget);
        // Let the push transition finish before popping (pop mid-push is
        // dropped), then return to My Requests.
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(ChatThreadPage))).pop();
        await tester.pumpAndSettle();

        // Accepted / Upcoming includes both `booked` (just accepted), `accepted`, `approved`.
        await tester.tap(find.byKey(const ValueKey('reqFilter_upcoming')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Counter Tractor'), findsOneWidget);
        expect(find.text('Accepted Tractor'), findsOneWidget);
        expect(find.text('Approved Tractor'), findsOneWidget);
        expect(find.text('Pending Tractor'), findsNothing);
        expect(find.text('Done Tractor'), findsNothing);
        expect(find.text('Open Harvester Post'), findsNothing);

        // Pending shows pending booking + open demand post, not closed post.
        await tester.tap(find.byKey(const ValueKey('reqFilter_pending')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Pending Tractor'), findsOneWidget);
        expect(find.text('Open Harvester Post'), findsOneWidget);
        expect(find.text('Closed Sprayer Post'), findsNothing);
        expect(find.text('Done Tractor'), findsNothing);

        // Completed shows only completed bookings (no demand posts).
        await tester.tap(find.byKey(const ValueKey('reqFilter_completed')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Done Tractor'), findsOneWidget);
        expect(find.text('Rate owner'), findsOneWidget);
        expect(find.text('Open Harvester Post'), findsNothing);
        expect(find.text('Closed Sprayer Post'), findsNothing);

        // Declined / Cancelled shows rejected booking + closed demand post only.
        await tester.tap(find.byKey(const ValueKey('reqFilter_closed')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Rejected Tractor'), findsOneWidget);
        expect(find.text('Closed Sprayer Post'), findsOneWidget);
        expect(find.text('Open Harvester Post'), findsNothing);
        expect(find.text('Pending Tractor'), findsNothing);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('three aligned tabs: Find Equipment / My Requests / Chat; Chat tab opens threads',
        (tester) async {
      final store = <Map<String, dynamic>>[
        bk('b-pend', 'Pending Tractor', 'pending'),
      ];
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-bookings') return jsonResp({'data': store}, 200);
        if (req.url.path == '/v1/equipment/demand-posts/mine') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-damage-claims') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/bookings/b-pend/chat-room') {
          return jsonResp({'error': {'code': 'CHAT_LOCKED', 'message': 'locked'}}, 409);
        }
        if (req.method == 'POST' && req.url.path == '/v1/chat/direct') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (body['equipmentBookingId'] == 'b-pend') {
            return jsonResp({'chatRoomId': 'room-neg-1'}, 200);
          }
          return jsonResp({'error': {'code': 'VALIDATION_ERROR'}}, 422);
        }
        if (req.url.path == '/v1/chat/rooms/room-neg-1') return jsonResp({'id': 'room-neg-1'}, 200);
        if (req.url.path == '/v1/chat/rooms/room-neg-1/messages') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/chat/rooms/room-neg-1/read') return jsonResp({'ok': true}, 200);
        return jsonResp({'error': 'unexpected ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const RentMachineryPage(lang: 'en'), mock, act: () async {
        expect(find.text('Find Equipment'), findsOneWidget);
        expect(find.text('My Requests (1)'), findsOneWidget);
        expect(find.text('Chat'), findsOneWidget);

        // 2026-12-23 pro block: the selected pill fill lives in the Material
        // UNDER the InkWell (solid on tap) and its ripple tints white.
        final findEqTab = find.text('Find Equipment');
        final pillMat = tester
            .widget<Material>(find.ancestor(of: findEqTab, matching: find.byType(Material)).first);
        expect(pillMat.color, const Color(0xFF6D28D9));
        final pillInk = tester
            .widget<InkWell>(find.ancestor(of: findEqTab, matching: find.byType(InkWell)).first);
        expect(pillInk.splashColor, Colors.white24);

        // Damage claims window shows its empty line (always-visible block).
        await tester.tap(find.text('My Requests (1)'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Damage Claims (0)'), findsOneWidget);
        expect(find.text('No damage claims filed against your bookings.'), findsOneWidget);

        await tester.tap(find.text('Chat').first); // tab pill (card buttons also say Chat)
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Owner b-pend'), findsOneWidget);
        await tester.tap(find.text('Chat').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        // CHAT_LOCKED → negotiation window via /v1/chat/direct {equipmentBookingId}
        expect(find.byType(ChatThreadPage), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('owner damage claims render in My Requests on every filter tab (always-visible window)',
        (tester) async {
      final claims = <Map<String, dynamic>>[
        {
          'id': 'claim-1', 'equipmentName': 'John Deere 5050', 'incidentDate': '2026-12-20',
          'description': 'Broken tine', 'estimatedRepairCostRupees': 3500.0,
          'claimPaisa': 350000, 'status': 'open', 'farmerBookingStatus': 'completed',
        },
      ];
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-bookings') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/demand-posts/mine') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-damage-claims') return jsonResp({'data': claims}, 200);
        return jsonResp({'error': 'unexpected ${req.url.path}'}, 500);
      });
      await pumpPage(tester, const RentMachineryPage(lang: 'en'), mock, act: () async {
        await tester.tap(find.text('My Requests (0)'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Damage Claims (1)'), findsOneWidget);
        expect(find.textContaining('John Deere 5050'), findsOneWidget);
        expect(find.textContaining('Broken tine'), findsOneWidget);
        expect(find.text('OPEN'), findsOneWidget);
        // The window stays visible when another request tab is selected.
        await tester.tap(find.byKey(const ValueKey('reqFilter_pending')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Damage Claims (1)'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Cancel Booking: 2xx cancels; a server refusal shows its verbatim message', (tester) async {
      final store = <Map<String, dynamic>>[
        bk('b-c1', 'Cancel One', 'pending'),
        bk('b-c2', 'Cancel Two', 'pending'),
      ];
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-bookings') return jsonResp({'data': store}, 200);
        if (req.url.path == '/v1/equipment/demand-posts/mine') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-damage-claims') return jsonResp({'data': []}, 200);
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/b-c1/cancel') {
          store.firstWhere((b) => b['id'] == 'b-c1')['status'] = 'cancelled';
          return jsonResp({'ok': true}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/b-c2/cancel') {
          return jsonResp({
            'error': {'code': 'BOOKING_STATE', 'message': 'Work already started — cannot cancel now'}
          }, 409);
        }
        return jsonResp({'error': 'unexpected ${req.method} ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const RentMachineryPage(lang: 'en'), mock, act: () async {
        await tester.tap(find.text('My Requests (2)'));
        await tester.pump(const Duration(milliseconds: 500));

        // First booking cancels cleanly.
        await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel Booking').first);
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Booking cancelled'), findsOneWidget);

        // Second booking's refusal surfaces the server's verbatim reason
        // (clear the first SnackBar — they queue, not stack).
        ScaffoldMessenger.of(tester.element(find.byType(RentMachineryPage))).hideCurrentSnackBar();
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel Booking').first);
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Work already started — cannot cancel now'), findsOneWidget);
        ScaffoldMessenger.of(tester.element(find.byType(RentMachineryPage))).hideCurrentSnackBar();
        await tester.pumpAndSettle();
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Rate owner posts RatingIn to /v1/ratings and surfaces server refusals verbatim',
        (tester) async {
      final store = <Map<String, dynamic>>[
        bk('b-done', 'Done Tractor', 'completed'),
      ];
      var ratingStatus = 404;
      Map<String, dynamic>? ratingBody;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-bookings') return jsonResp({'data': store}, 200);
        if (req.url.path == '/v1/equipment/demand-posts/mine') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-damage-claims') return jsonResp({'data': []}, 200);
        if (req.method == 'POST' && req.url.path == '/v1/ratings') {
          ratingBody = jsonDecode(req.body) as Map<String, dynamic>;
          if (ratingStatus == 404) {
            return jsonResp({
              'error': {'code': 'BOOKING_NOT_FOUND', 'message': 'booking not found'}
            }, 404);
          }
          return jsonResp({'id': 'r1'}, 201);
        }
        return jsonResp({'error': 'unexpected ${req.method} ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const RentMachineryPage(lang: 'en'), mock, act: () async {
        await tester.tap(find.text('My Requests (1)'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.byKey(const ValueKey('reqFilter_completed')));
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.text('Rate owner'));
        await tester.pump(const Duration(milliseconds: 400));
        // Server refusal → verbatim message, dialog stays open for a retry.
        await tester.tap(find.text('Submit Rating'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(ratingBody, containsPair('bookingKind', 'equipment'));
        expect(find.text('booking not found'), findsOneWidget);
        expect(find.text('Submit Rating'), findsOneWidget);

        // Success path (201) → thanks toast and the dialog closes (clear the
        // refusal SnackBar first — they queue, not stack).
        ScaffoldMessenger.of(tester.element(find.byType(RentMachineryPage))).hideCurrentSnackBar();
        await tester.pumpAndSettle();
        ratingStatus = 201;
        await tester.tap(find.text('Submit Rating'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Thanks! Your rating was recorded.'), findsOneWidget);
        ScaffoldMessenger.of(tester.element(find.byType(RentMachineryPage))).hideCurrentSnackBar();
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 1));
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Decline Counter confirm posts /counter/decline and Chat opens thread from chatRoomId',
        (tester) async {
      final store = <Map<String, dynamic>>[
        {...bk('b-cnt', 'Counter Tractor', 'countered', counterRate: 750), 'chatRoomId': 'room-b-cnt'},
      ];
      var declined = false;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/equipment') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-bookings') return jsonResp({'data': store}, 200);
        if (req.url.path == '/v1/equipment/demand-posts/mine') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/equipment/my-damage-claims') return jsonResp({'data': []}, 200);
        if (req.method == 'POST' && req.url.path == '/v1/equipment/bookings/b-cnt/counter/decline') {
          declined = true;
          store[0]['status'] = 'declined';
          return jsonResp({'id': 'b-cnt', 'status': 'declined'}, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-b-cnt') return jsonResp({'id': 'room-b-cnt'}, 200);
        if (req.url.path == '/v1/chat/rooms/room-b-cnt/messages') return jsonResp({'data': []}, 200);
        if (req.url.path == '/v1/chat/rooms/room-b-cnt/read') return jsonResp({'ok': true}, 200);
        return jsonResp({'error': 'unexpected ${req.url.path}'}, 500);
      });

      await pumpPage(tester, const RentMachineryPage(lang: 'en'), mock, act: () async {
        await tester.tap(find.text('My Requests (1)'));
        await tester.pump(const Duration(milliseconds: 500));

        await tester.tap(find.widgetWithText(OutlinedButton, 'Chat'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(ChatThreadPage), findsOneWidget);
        Navigator.of(tester.element(find.byType(ChatThreadPage))).pop();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        await tester.tap(find.widgetWithText(OutlinedButton, 'Decline Counter'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(declined, isFalse);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Decline Counter'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(declined, isTrue);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Counter Tractor'), findsOneWidget); // still visible under All with declined chip

        // No dedicated Counter tab anymore (user decision 2026-12-23).
        expect(find.byKey(const ValueKey('reqFilter_countered')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('reqFilter_closed')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Counter Tractor'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });
}
