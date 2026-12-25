import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';
import 'package:agrovercity_mobile/screens/transporter/booking_requests_page.dart';
import 'package:agrovercity_mobile/screens/transporter/my_connections_page.dart';

/// Transporter phase 2 (docs/06) + web /transporter/inbox parity 2026-12-14 —
/// Booking Requests (Farmer Booking Requests (N) header, filter bar, verbatim
/// empty-state trio, Load Templates) and My Connections, against a mocked
/// /v1/transport/* + /v1/chat/* backend.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> requestedLoad() => {
        'id': 'load-new',
        'pickup': 'Nifad',
        'drop': 'Mumbai Vashi',
        'commodity': 'Grapes',
        'weightQuintals': 55,
        'pickupDate': '2026-12-12',
        'vehicleType': 'Tata Ace',
        'targetFareRupees': 8200,
        'farmerName': 'Ramesh Patil',
        'isUrgent': true,
        'directRequest': true,
      };

  Map<String, dynamic> catalogItem() => {
        'type': 'Tata Ace',
        'baseFare': 500.0,
        'perKmRate': 35.0,
        'capacityTonnes': 0.75,
      };

  Map<String, dynamic> template() => {
        'id': 'tpl-1',
        'name': 'Nifad → Vashi weekly',
        'pickupLocation': 'Nifad',
        'dropLocation': 'Mumbai Vashi',
        'crop': 'Grapes',
        'quantityQuintals': 55,
        'targetFare': 8000,
      };

  Future<http.Response> handlePhase2(http.Request req) async {
    switch (req.url.path) {
      case '/v1/users/me':
        // 2026-12-25: the bid sheet shows/requires the MPIN field only when
        // the account has one on file (hasMpin) — this persona has.
        return jsonResp({'id': 'dev-tr', 'hasMpin': true}, 200);
      case '/v1/transport/loads':
        return jsonResp({'data': [requestedLoad()], 'total': 1}, 200);
      case '/v1/transport/bookings':
        return jsonResp({
          'data': [
            {
              'id': 'bk-new', 'pickup': 'Nifad', 'drop': 'Mumbai Vashi',
              'status': 'requested', 'farmerName': 'Ramesh Patil',
            },
          ],
          'page': 1, 'pageSize': 20, 'total': 1,
        }, 200);
      case '/v1/transport/vehicles':
        return jsonResp({'data': [catalogItem()]}, 200);
      case '/v1/transport/load-templates':
        return jsonResp({'data': [template()]}, 200);
      case '/v1/transport/drivers':
        return jsonResp({'data': [], 'total': 0}, 200);
      case '/v1/chat/rooms':
        return jsonResp({
          'data': [
            {'id': 'room-1', 'title': 'Ramesh Patil', 'lastMessage': 'Truck pahuncha?', 'unreadCount': 2},
          ],
        }, 200);
      case '/v1/chat/direct':
        return jsonResp({'chatRoomId': 'room-9'}, 200);
      default:
        return jsonResp({'error': {'code': 'X'}}, 500);
    }
  }

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {MockClient? mock, Future<void> Function()? act}) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, () => mock ?? MockClient(handlePhase2));
  }

  group('TransporterBookingRequestsPage', () {
    testWidgets('shows Farmer Booking Requests (N) with filters and the request card',
        (tester) async {
      await pumpPage(tester, const TransporterBookingRequestsPage());
      expect(find.text('Farmer Booking Requests (1)'), findsOneWidget);
      expect(find.text('Crop'), findsOneWidget);
      expect(find.text('Pickup contains'), findsOneWidget);
      expect(find.text('Drop contains'), findsOneWidget);
      expect(find.text('All vehicle types'), findsOneWidget);
      expect(find.text('mm/dd/yyyy'), findsOneWidget);
      expect(find.text('Urgent only'), findsOneWidget);
      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('Reset'), findsOneWidget);
      // Card + actions.
      expect(find.text('Nifad ➔ Mumbai Vashi'), findsOneWidget);
      expect(find.text('Accept Job'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
      expect(find.text('Chat unlocks after the farmer confirms your bid'), findsOneWidget);
      expect(find.text('Urgent'), findsOneWidget);
      // Load Templates section.
      expect(find.text('Load Templates'), findsOneWidget);
      expect(find.text('New Template'), findsOneWidget);
      expect(find.text('Nifad → Vashi weekly'), findsOneWidget);
      // No empty-state trio while a request is visible.
      expect(find.text('Inbox zero'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('filters apply on Filter and clear on Reset', (tester) async {
      await pumpPage(tester, const TransporterBookingRequestsPage(), act: () async {
        await tester.enterText(find.widgetWithText(TextField, 'Pickup contains'), 'Pune');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Filter'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Farmer Booking Requests (0)'), findsOneWidget);
        expect(find.text('No farmer booking requests match these filters right now.'),
            findsOneWidget);
        expect(find.text('Inbox zero'), findsOneWidget);
        expect(find.text('New booking requests from farmers will appear here for accept/reject.'),
            findsOneWidget);
        // Reset brings the card back.
        await tester.tap(find.widgetWithText(OutlinedButton, 'Reset'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Farmer Booking Requests (1)'), findsOneWidget);
        expect(find.text('Nifad ➔ Mumbai Vashi'), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('accept sheet opens the bid sheet and posts to .../loads/{id}/bid', (tester) async {
      // 2026-12-24: the board lists LOADS — "accepting" a job is placing a
      // bid (POST /loads/{id}/bid). The old flow hit
      // /bookings/{loadId}/accept and the server answered BOOKING_NOT_FOUND.
      String? bidPath;
      Map<String, dynamic>? bidBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/transport/loads/load-new/bid') {
          bidPath = req.url.path;
          bidBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResp({'ok': true}, 201);
        }
        return handlePhase2(req);
      });
      await pumpPage(tester, const TransporterBookingRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Accept Job'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 200));
        // 2026-12-25: the "Chat with farmer" tile is GONE — it fired
        // /v1/chat/direct {bookingId: <loadId>} and the server answered
        // BOOKING_NOT_FOUND (no load-level chat context exists; the chat
        // opens under My Connections once the farmer confirms the bid).
        expect(find.text('Chat with farmer'), findsNothing);
        expect(find.textContaining('Chat unlocks once the farmer confirms'), findsOneWidget);
        await tester.tap(find.text('Place a bid').last);
        await tester.pump(const Duration(milliseconds: 400));
        // Fare required.
        await tester.tap(find.text('Submit bid'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(bidPath, isNull);
        // Terms required.
        await tester.enterText(
            find.widgetWithText(TextField, 'Your fare (₹) *'), '4500');
        await tester.tap(find.text('Submit bid'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(bidPath, isNull);
        await tester.tap(find.byType(Checkbox).last);
        await tester.pump(const Duration(milliseconds: 200));
        // MPIN required (server enforces it — WRONG_MPIN).
        await tester.tap(find.text('Submit bid'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(bidPath, isNull);
        await tester.enterText(
            find.widgetWithText(TextField, '4-digit MPIN *'), '1234');
        await tester.tap(find.text('Submit bid'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 200));
        expect(bidPath, '/v1/transport/loads/load-new/bid');
        expect(bidBody!['quotedFare'], 4500);
        expect(bidBody!['termsAccepted'], isTrue);
        expect(bidBody!['mpin'], '1234');
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Reject dialog requires a reason and declines the load', (tester) async {
      // 2026-12-24: rejection on the load board is POST /loads/{id}/decline.
      String? rejectPath;
      String? rejectBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/transport/loads/load-new/decline') {
          rejectPath = req.url.path;
          rejectBody = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handlePhase2(req);
      });
      await pumpPage(tester, const TransporterBookingRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Reject'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Reject'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(rejectPath, isNull);
        expect(find.textContaining('Enter a reason'), findsOneWidget);
        await tester.enterText(
            find.widgetWithText(TextField, 'Reason (required)'), 'Vehicle busy');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Reject'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(rejectPath, '/v1/transport/loads/load-new/decline');
        expect(jsonDecode(rejectBody!), {'reason': 'Vehicle busy'});
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('New Template sheet saves name/pickup/drop payload', (tester) async {
      String? tplBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/transport/load-templates') {
          tplBody = req.body;
          return jsonResp({'id': 'tpl-2'}, 201);
        }
        return handlePhase2(req);
      });
      await pumpPage(tester, const TransporterBookingRequestsPage(), mock: mock, act: () async {
        await tester.ensureVisible(find.text('New Template'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text('New Template'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.enterText(find.widgetWithText(TextField, 'Template name *'), 'Weekly lane');
        await tester.enterText(find.widgetWithText(TextField, 'Pickup *'), 'Nifad');
        await tester.enterText(find.widgetWithText(TextField, 'Drop *'), 'Vashi');
        final save = find.widgetWithText(ElevatedButton, 'Save Template');
        await tester.ensureVisible(save);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(save);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 200));
        expect(tplBody, isNotNull);
        expect(jsonDecode(tplBody!), {
          'name': 'Weekly lane',
          'pickupLocation': 'Nifad',
          'dropLocation': 'Vashi',
          'packaging': 'Gunny Bags',
        });
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('New Template vehicle dropdown lists the on-device fallback types when the server catalog is empty',
        (tester) async {
      // 2026-12-25 (user report: "the vehicle is not selected due to vehicles
      // are not listed"): GET /v1/transport/vehicles returns {"data":[]} until
      // the backend catalog seed deploys — the dropdown must still offer the
      // canonical type list so a preference can be picked and saved.
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/transport/vehicles') {
          return jsonResp({'data': []}, 200);
        }
        return handlePhase2(req);
      });
      await pumpPage(tester, const TransporterBookingRequestsPage(), mock: mock, act: () async {
        await tester.ensureVisible(find.text('New Template'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text('New Template'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 200));
        // The sheet's vehicle-type dropdown (labelled "Vehicle type" inside
        // the modal sheet) opens with the fallback list even though the
        // catalog was empty.
        final sheetTypeDropdown = find.ancestor(
          of: find.text('Vehicle type'),
          matching: find.byType(DropdownButtonFormField<String>),
        );
        expect(sheetTypeDropdown, findsOneWidget);
        await tester.tap(sheetTypeDropdown);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Tata Ace'), findsWidgets);
        expect(find.text('Truck 10T'), findsWidgets);
        expect(find.text('Container 19T'), findsWidgets);
        await tester.tap(find.text('Truck 10T').last, warnIfMissed: true);
        await tester.pump(const Duration(milliseconds: 300));
        // Selected value is kept and sent with the template.
        await tester.enterText(find.widgetWithText(TextField, 'Template name *'), 'Fallback lane');
        await tester.enterText(find.widgetWithText(TextField, 'Pickup *'), 'Nifad');
        await tester.enterText(find.widgetWithText(TextField, 'Drop *'), 'Vashi');
        String? tplBody;
        final mock2 = MockClient((req) async {
          if (req.method == 'POST' && req.url.path == '/v1/transport/load-templates') {
            tplBody = req.body;
            return jsonResp(template(), 201);
          }
          if (req.url.path == '/v1/transport/vehicles') {
            return jsonResp({'data': []}, 200);
          }
          return handlePhase2(req);
        });
        await http.runWithClient(() async {
          final save = find.widgetWithText(ElevatedButton, 'Save Template');
          await tester.ensureVisible(save);
          await tester.tap(save);
          await tester.pump(const Duration(milliseconds: 600));
          await tester.pump(const Duration(milliseconds: 300));
        }, () => mock2);
        expect(tplBody, isNotNull);
        expect(jsonDecode(tplBody!), containsPair('preferredVehicleType', 'Truck 10T'));
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('New Template falls back to a device-local save when the server rejects every vehicle type',
        (tester) async {
      // 2026-12-24: POST /v1/transport/load-templates is broken server-side —
      // its vehicle-type validator rejects EVERY value. The app saves the
      // template on the device (ON DEVICE badge), deletable locally.
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/transport/load-templates') {
          return jsonResp({
            'error': {
              'code': 'UNKNOWN_VEHICLE_TYPE',
              'message': 'unknown vehicle type',
              'fieldErrors': {'vehicleType': 'unknown type'},
            },
          }, 400);
        }
        return handlePhase2(req);
      });
      await pumpPage(tester, const TransporterBookingRequestsPage(), mock: mock, act: () async {
        await tester.ensureVisible(find.text('New Template'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text('New Template'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.enterText(find.widgetWithText(TextField, 'Template name *'), 'Local lane');
        await tester.enterText(find.widgetWithText(TextField, 'Pickup *'), 'Nifad');
        await tester.enterText(find.widgetWithText(TextField, 'Drop *'), 'Vashi');
        final save = find.widgetWithText(ElevatedButton, 'Save Template');
        await tester.ensureVisible(save);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(save);
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 300));
        // Saved locally: ON DEVICE badge + stored in the prefs.
        expect(find.text('Local lane'), findsOneWidget);
        expect(find.text('ON DEVICE'), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        final stored = jsonDecode(prefs.getString('transport_local_templates')!) as List;
        expect(stored, hasLength(1));
        expect(stored.first['name'], 'Local lane');
        expect(stored.first['id'], startsWith('local_tmp_'));
        // Local delete removes it without any server call.
        await tester.tap(find.byTooltip('Delete template').first);
        await tester.pump(const Duration(milliseconds: 500));
        final after = jsonDecode(prefs.getString('transport_local_templates')!) as List;
        expect(after, isEmpty);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('TransporterConnectionsPage', () {
    testWidgets('chat rooms load persona-scoped (?persona=transporter)', (tester) async {
      // 2026-12-24: persona-separated chat windows — the page must request
      // ONLY the transporter's rooms so another persona's threads never mix in.
      String? roomsQuery;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/chat/rooms') roomsQuery = req.url.query;
        return handlePhase2(req);
      });
      await pumpPage(tester, const TransporterConnectionsPage(), mock: mock, act: () async {
        expect(roomsQuery, isNotNull);
        expect(roomsQuery!, contains('persona=transporter'));
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('counterparties from bookings + chat rooms list render', (tester) async {
      await pumpPage(tester, const TransporterConnectionsPage(), act: () async {
        expect(find.text('From my bookings'), findsOneWidget);
        expect(find.text('Ramesh Patil'), findsWidgets);
        expect(find.text('Truck pahuncha?'), findsOneWidget);
        // Counterparty chat icon → POST /v1/chat/direct → ChatThreadPage.
        await tester.tap(find.byIcon(Icons.chat_bubble_outline_rounded).first);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(ChatThreadPage), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });
}
