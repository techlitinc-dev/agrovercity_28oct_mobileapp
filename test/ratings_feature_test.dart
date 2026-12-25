import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/ecosystem/course_player_page.dart';
import 'package:agrovercity_mobile/screens/ecosystem/ratings_center_page.dart';
import 'package:agrovercity_mobile/screens/farmer/book_vehicle_page.dart';
import 'package:agrovercity_mobile/screens/farmer/my_produce_page.dart';
import 'package:agrovercity_mobile/screens/transporter/transporter_trip_detail_page.dart';
import 'package:agrovercity_mobile/screens/user_profile_screen.dart';
import 'package:agrovercity_mobile/screens/vyapari/my_connections_page.dart';
import 'package:agrovercity_mobile/widgets/agrovercity_menu_sheet.dart';

/// Ratings & Reviews as a common feature (2026-12-25 user request):
/// 1. All Tools tile appears for the six transactional personas and stays
///    hidden for the others (the sheet is persona-scoped).
/// 2. The center can rate transport_shipper and land_lease pending prompts.
/// 3. Farmer rates the transporter on a delivered trip (Book Vehicle).
/// 4. Transporter rates the farmer on a delivered trip (trip detail,
///    POST .../rate-farmer).
/// 5. Farmer rates the buyer on a deal-completed lead (lot_sale).
/// 6. Vyapari rates the farmer on a completed deal (lot_purchase).
/// 7. A finished student rates the course (POST /v1/courses/{id}/reviews).
/// 8. User Profile shows the public ratings badge (average/count/trust tier).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  const token =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';

  Future<void> pump(
    WidgetTester tester,
    Widget page,
    Future<http.Response> Function(http.Request) handler, {
    Future<void> Function()? act,
  }) async {
    SharedPreferences.setMockInitialValues({'agrovercity_access_token': token});
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await act?.call();
    }, () => MockClient(handler));
  }

  Future<http.Response> empty(http.Request req) async => jsonResp({'data': []}, 200);

  // ------------------------------ 1. menu tile ------------------------------

  testWidgets('All Tools sheet: Ratings & Reviews tile for the six personas only',
      (tester) async {
    for (final persona in ['farmer', 'landlord', 'transporter', 'seller', 'instructor', 'equipmentOwner']) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: AgrovercityMenuSheet(lang: 'en', persona: persona, onClose: () {})),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Ratings & Reviews'), findsOneWidget, reason: 'tile for $persona');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Milk vendor (and any other persona) keeps the 13-tile grid.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: AgrovercityMenuSheet(lang: 'en', persona: 'milkVendor', onClose: () {})),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ratings & Reviews'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  // --------------------------- 2. center mapping ----------------------------

  testWidgets('center: transport_shipper and land_lease prompts are rateable', (tester) async {
    await pump(tester, const RatingsCenterPage(lang: 'en'), (req) async {
      if (req.url.path == '/v1/ratings/pending') {
        return jsonResp({
          'data': [
            {'id': 'p1', 'transactionId': 'bk-1', 'kind': 'transport_shipper', 'createdAt': '2026-12-25T00:00:00Z'},
            {'id': 'p2', 'transactionId': 'lead-1', 'kind': 'land_lease', 'createdAt': '2026-12-25T00:00:00Z'},
            {'id': 'p3', 'transactionId': 'dlv-1', 'kind': 'dairy_collection', 'createdAt': '2026-12-25T00:00:00Z'},
          ],
        }, 200);
      }
      if (req.url.path == '/v1/ratings/mine') {
        return jsonResp({'average': null, 'count': 0, 'trustTier': null, 'recent': []}, 200);
      }
      return jsonResp({'items': []}, 200);
    }, act: () async {
      expect(find.text('Rate now'), findsNWidgets(2));
      expect(find.textContaining('Rate from the relevant module'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });

  // --------------------- 3. farmer rates the transporter ---------------------

  testWidgets('Book Vehicle: delivered trip shows Rate transporter and posts transport rating',
      (tester) async {
    Map<String, dynamic>? ratingBody;
    await pump(tester, const BookVehiclePage(lang: 'en'), (req) async {
      if (req.method == 'POST' && req.url.path == '/v1/ratings') {
        ratingBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'ok': true}, 201);
      }
      if (req.url.path == '/v1/transport/bookings') {
        return jsonResp({
          'data': [
            {
              'id': 'bk-1', 'pickup': 'Nifad', 'drop': 'Vashi', 'status': 'delivered',
              'transporterName': 'Ganesh Gadiwala', 'fareRupees': 8000,
            },
          ],
        }, 200);
      }
      return empty(req);
    }, act: () async {
      // My Transport Trips tab content.
      expect(find.text('Rate transporter'), findsOneWidget);
      await tester.tap(find.text('Rate transporter'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Rate this trip'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Review (optional)'), 'On time, careful driving');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Submit Rating'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(ratingBody, isNotNull);
      expect(ratingBody!['bookingKind'], 'transport');
      expect(ratingBody!['bookingId'], 'bk-1');
      expect(ratingBody!['stars'], 5);
      expect(ratingBody!['comment'], 'On time, careful driving');
    });
    await tester.pumpWidget(const SizedBox());
  });

  // --------------------- 4. transporter rates the farmer ---------------------

  testWidgets('Trip detail: delivered trip shows Rate farmer and posts rate-farmer',
      (tester) async {
    Map<String, dynamic>? body;
    String? path;
    await pump(tester, const TransporterTripDetailPage(bookingId: 'bk-1', lang: 'en'), (req) async {
      if (req.method == 'POST' && req.url.path.endsWith('/rate-farmer')) {
        path = req.url.path;
        body = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'ok': true}, 200);
      }
      if (req.url.path == '/v1/transport/bookings/bk-1') {
        return jsonResp({
          'id': 'bk-1', 'status': 'delivered', 'pickup': 'Nifad', 'drop': 'Vashi',
          'farmerName': 'Ramesh Patil',
        }, 200);
      }
      return empty(req);
    }, act: () async {
      expect(find.text('Rate farmer'), findsOneWidget);
      await tester.tap(find.text('Rate farmer'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Rate the farmer'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Submit Rating'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(path, '/v1/transport/bookings/bk-1/rate-farmer');
      expect(body, isNotNull);
      expect(body!['rating'], 5);
    });
    await tester.pumpWidget(const SizedBox());
  });

  // ------------------------ 5. farmer rates the buyer ------------------------

  testWidgets('My Produce: deal-completed lead shows Rate buyer and posts lot_sale',
      (tester) async {
    Map<String, dynamic>? ratingBody;
    await pump(tester, const MyProducePage(lang: 'en'), (req) async {
      if (req.method == 'POST' && req.url.path == '/v1/ratings') {
        ratingBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'ok': true}, 201);
      }
      if (req.url.path == '/v1/leads/mine') {
        return jsonResp({
          'data': [
            {
              'id': 'lead-1', 'status': 'dealDone', 'lotCrop': 'Onion', 'finalRate': 1400,
              'buyerContact': {'fullName': 'Daya Vyapari', 'phone': '9876500000'},
            },
          ],
        }, 200);
      }
      return empty(req);
    }, act: () async {
      // Buyer Leads section renders below the lots list.
      await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -1200));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Rate buyer'), findsOneWidget);
      await tester.tap(find.text('Rate buyer'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Submit Rating'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(ratingBody, isNotNull);
      expect(ratingBody!['bookingKind'], 'lot_sale');
      expect(ratingBody!['bookingId'], 'lead-1');
    });
    await tester.pumpWidget(const SizedBox());
  });

  // ----------------------- 6. vyapari rates the farmer -----------------------

  testWidgets('Vyapari deals: completed deal shows Rate farmer and posts lot_purchase',
      (tester) async {
    Map<String, dynamic>? ratingBody;
    await pump(tester, const VyapariConnectionsPage(lang: 'en'), (req) async {
      if (req.method == 'POST' && req.url.path == '/v1/ratings') {
        ratingBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'ok': true}, 201);
      }
      if (req.url.path == '/v1/broker/deals') {
        return jsonResp({
          'data': [
            {'id': 'deal-1', 'commodity': 'Onion', 'buyerName': 'Daya Vyapari', 'quantityQuintals': 20, 'status': 'completed'},
          ],
        }, 200);
      }
      return empty(req);
    }, act: () async {
      await tester.tap(find.text('Deals (1)'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Rate farmer'), findsOneWidget);
      await tester.tap(find.text('Rate farmer'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Submit Rating'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(ratingBody, isNotNull);
      expect(ratingBody!['bookingKind'], 'lot_purchase');
      expect(ratingBody!['bookingId'], 'deal-1');
    });
    await tester.pumpWidget(const SizedBox());
  });

  // ------------------------- 7. student rates the course -------------------------

  testWidgets('Course player: completed course shows Rate this course and posts the review',
      (tester) async {
    Map<String, dynamic>? reviewBody;
    String? path;
    await pump(tester, const CoursePlayerPage(courseId: 'course-1', lang: 'en', initialTitle: 'Organic Farming'), (req) async {
      if (req.method == 'POST' && req.url.path == '/v1/courses/course-1/reviews') {
        path = req.url.path;
        reviewBody = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResp({'ok': true}, 201);
      }
      if (req.url.path == '/v1/courses/course-1/learn') {
        return jsonResp({
          'title': 'Organic Farming',
          'modules': [
            {'id': 'm1', 'title': 'Basics', 'lessons': [
              {'id': 'l1', 'title': 'Intro', 'kind': 'pdf', 'durationMinutes': 10, 'order': 1, 'isPreviewFree': true},
            ]},
          ],
        }, 200);
      }
      if (req.url.path == '/v1/courses/course-1/progress') {
        return jsonResp({'progressPercent': 100, 'completedLessonIds': ['l1'], 'certificateId': 'cert-1'}, 200);
      }
      return empty(req);
    }, act: () async {
      expect(find.text('Rate this course'), findsOneWidget);
      await tester.tap(find.text('Rate this course'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(find.widgetWithText(TextField, 'Review *'), 'Very practical course');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Submit Rating'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(path, '/v1/courses/course-1/reviews');
      expect(reviewBody, isNotNull);
      expect(reviewBody!['rating'], 5);
      expect(reviewBody!['reviewText'], 'Very practical course');
      // After rating, the button hides for the session.
      expect(find.text('Rate this course'), findsNothing);
    });
    await tester.pumpWidget(const SizedBox());
  });

  // ----------------------------- 8. profile badge -----------------------------

  testWidgets('User Profile shows the ratings badge from /v1/ratings/mine', (tester) async {
    await pump(tester, const UserProfileScreen(), (req) async {
      if (req.url.path == '/v1/users/me') {
        return jsonResp({
          'id': 'u1', 'name': 'Ramesh Patil', 'phone': '+919876501234',
          'activeProfile': 'farmer', 'personas': ['farmer'],
        }, 200);
      }
      if (req.url.path == '/v1/ratings/mine') {
        return jsonResp({'average': 4.5, 'count': 7, 'trustTier': 'Gold', 'recent': []}, 200);
      }
      return empty(req);
    }, act: () async {
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('4.5 ★ · 7'), findsOneWidget);
      expect(find.text('Gold'), findsOneWidget);
      expect(find.text('Ratings & Reviews ›'), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });
}
