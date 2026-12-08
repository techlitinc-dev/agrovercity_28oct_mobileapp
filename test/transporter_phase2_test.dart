import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';
import 'package:agrovercity_mobile/screens/transporter/booking_requests_page.dart';
import 'package:agrovercity_mobile/screens/transporter/my_connections_page.dart';

/// Transporter phase 2 (docs/06) — Booking Requests inbox and
/// My Connections, against a mocked /v1/transport/* + /v1/chat/* backend.
void main() {
  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, dynamic> requestedBooking() => {
        'id': 'bk-new',
        'pickup': 'Nifad',
        'drop': 'Mumbai Vashi',
        'status': 'requested',
        'farmerName': 'Ramesh Patil',
        'farmerPhone': '+919812345678',
        'date': '2026-12-12',
        'commodity': 'Grapes',
        'weightQuintals': 55,
        'vehicleType': 'Tata Ace',
        'fareRupees': 8200,
        'createdAt': '2026-12-08T08:00:00',
      };

  Map<String, dynamic> activeBooking() => {
        'id': 'bk-live',
        'pickup': 'Nashik',
        'drop': 'Surat',
        'status': 'in_transit',
        'farmerName': 'Sunita Kadam',
        'date': '2026-12-07',
        'fareRupees': 5400,
        'createdAt': '2026-12-07T08:00:00',
      };

  Future<http.Response> handlePhase2(http.Request req) async {
    switch (req.url.path) {
      case '/v1/transport/bookings':
        return jsonResp({'data': [requestedBooking(), activeBooking()], 'page': 1, 'pageSize': 20, 'total': 2}, 200);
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
    testWidgets('New bucket shows requested booking with Accept/Reject', (tester) async {
      await pumpPage(tester, const TransporterBookingRequestsPage());
      expect(find.text('Nifad ➔ Mumbai Vashi'), findsOneWidget);
      expect(find.text('Ramesh Patil'), findsOneWidget);
      expect(find.text('₹8200'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Active bucket shows in-transit trip with Open trip action', (tester) async {
      await pumpPage(tester, const TransporterBookingRequestsPage(), act: () async {
        await tester.tap(find.text('Active'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Nashik ➔ Surat'), findsOneWidget);
        expect(find.text('Open trip'), findsOneWidget);
        expect(find.text('Accept'), findsNothing);
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Accept posts to .../accept and reloads', (tester) async {
      String? acceptPath;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/transport/bookings/bk-new/accept') {
          acceptPath = req.url.path;
          return jsonResp({'ok': true}, 200);
        }
        return handlePhase2(req);
      });
      await pumpPage(tester, const TransporterBookingRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Accept'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(acceptPath, '/v1/transport/bookings/bk-new/accept');
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Reject dialog requires a reason and posts it', (tester) async {
      String? rejectPath;
      String? rejectBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/transport/bookings/bk-new/reject') {
          rejectPath = req.url.path;
          rejectBody = req.body;
          return jsonResp({'ok': true}, 200);
        }
        return handlePhase2(req);
      });
      await pumpPage(tester, const TransporterBookingRequestsPage(), mock: mock, act: () async {
        await tester.tap(find.text('Reject'));
        await tester.pump(const Duration(milliseconds: 300));
        // Empty reason → inline error, no request.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Reject'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(rejectPath, isNull);
        expect(find.textContaining('Enter a reason'), findsOneWidget);
        // With reason → request fires.
        await tester.enterText(
            find.widgetWithText(TextField, 'Reason (required)'), 'Vehicle busy');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Reject'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(rejectPath, '/v1/transport/bookings/bk-new/reject');
        expect(jsonDecode(rejectBody!), {'reason': 'Vehicle busy'});
      });
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('TransporterConnectionsPage', () {
    testWidgets('counterparties from bookings + chat rooms list render', (tester) async {
      await pumpPage(tester, const TransporterConnectionsPage(), act: () async {
        expect(find.text('From my bookings'), findsOneWidget);
        expect(find.text('Ramesh Patil'), findsWidgets); // counterpart + room tile
        expect(find.text('Sunita Kadam'), findsOneWidget);
        expect(find.text('Chat rooms'), findsOneWidget);
        expect(find.text('Truck pahuncha?'), findsOneWidget);
        expect(find.text('2'), findsOneWidget); // unread badge
      });
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('chat icon opens /v1/chat/direct and lands on ChatThreadPage', (tester) async {
      String? directBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/chat/direct') {
          directBody = req.body;
          return jsonResp({'chatRoomId': 'room-9'}, 200);
        }
        return handlePhase2(req);
      });
      await pumpPage(tester, const TransporterConnectionsPage(), mock: mock, act: () async {
        await tester.tap(find.byTooltip('Chat').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(directBody, isNotNull);
        expect(jsonDecode(directBody!), {'bookingId': 'bk-new'});
        expect(find.byType(ChatThreadPage), findsOneWidget);
      });
      await tester.pumpWidget(const SizedBox());
    });
  });
}
