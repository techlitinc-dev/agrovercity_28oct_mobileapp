import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';

/// ChatThreadPage closed-thread handling (2026-12-25, transporter My
/// Connections user report): when the server rejects a message with
/// "this thread is closed chat is read only" (admin-sealed thread, muted
/// user, or a room whose booking was cancelled/completed), the page shows a
/// clear trilingual notice — instead of the raw server string — disables the
/// composer, and says monitoring/export is admin-only. Other send errors
/// keep the plain error toast.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response jsonResp(Map<String, dynamic> body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  const closedError = {
    'error': {
      'code': 'THREAD_CLOSED',
      'message': 'this thread is closed chat is read only',
    },
  };

  Future<void> pumpThread(
    WidgetTester tester, {
    required Map<String, dynamic> sendResponse,
    required int sendStatus,
    Future<void> Function()? act,
  }) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
    });
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/chat/rooms/room-1/messages') {
        if (req.method == 'POST') return jsonResp(sendResponse, sendStatus);
        return jsonResp({
          'data': [
            {'id': 'm1', 'text': 'hello', 'fromId': 'other-user', 'createdAt': '2026-12-25T04:00:00Z'},
          ],
        }, 200);
      }
      if (req.url.path == '/v1/chat/rooms/room-1/read') {
        return jsonResp({'ok': true}, 200);
      }
      return jsonResp({'data': []}, 200);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        home: ChatThreadPage(roomId: 'room-1', title: 'Ramesh Patil'),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act?.call();
    }, () => mock);
  }

  testWidgets(
      'a closed/read-only thread shows the notice banner, disables the composer and keeps chats private-to-admin wording',
      (tester) async {
    await pumpThread(tester, sendResponse: closedError, sendStatus: 403,
        act: () async {
      await tester.enterText(find.widgetWithText(TextField, 'Type a message…'), 'namaste');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 200));
      // Trilingual notice instead of the raw server string.
      expect(
        find.textContaining('This chat thread is closed — new messages cannot be sent here.'),
        findsOneWidget,
      );
      expect(find.textContaining('only the admin can monitor or export them'), findsOneWidget);
      expect(find.textContaining('this thread is closed'), findsNothing);
      // The failed message is NOT appended to the thread and is kept in the
      // (disabled) composer so the user doesn't lose it.
      expect(find.text('hello'), findsOneWidget);
      expect(find.text('namaste'), findsOneWidget); // retained in the field
      // Composer disabled: the send affordance becomes a lock.
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      final field = tester.widget<TextField>(
          find.widgetWithText(TextField, 'Type a message…'));
      expect(field.enabled, isFalse);
      // Dismissing the banner re-enables typing.
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump(const Duration(milliseconds: 300));
      final field2 = tester.widget<TextField>(
          find.widgetWithText(TextField, 'Type a message…'));
      expect(field2.enabled, isTrue);
      expect(find.byIcon(Icons.send_rounded), findsOneWidget);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a non-closed send error keeps the plain toast and the composer stays enabled',
      (tester) async {
    await pumpThread(
      tester,
      sendResponse: const {
        'error': {'code': 'X', 'message': 'Network error sending message'},
      },
      sendStatus: 500,
      act: () async {
        await tester.enterText(find.widgetWithText(TextField, 'Type a message…'), 'hi there');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('This chat thread is closed'), findsNothing);
        expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
        final field = tester.widget<TextField>(
            find.widgetWithText(TextField, 'Type a message…'));
        expect(field.enabled, isTrue);
      },
    );
    await tester.pumpWidget(const SizedBox());
  });
}
