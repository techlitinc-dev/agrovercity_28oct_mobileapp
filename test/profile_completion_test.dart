import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/profile/edit_profile_screen.dart';
import 'package:agrovercity_mobile/screens/profile/user_details_screen.dart';
import 'package:agrovercity_mobile/widgets/profile_completion_badge.dart';

UserModel _bareUser() => UserModel(
      id: 'u1',
      name: '',
      phone: '+919876543210',
      activeProfile: 'farmer',
    );

UserModel _fullUser() => UserModel(
      id: 'u1',
      name: 'Test User',
      phone: '+919876543210',
      email: 'test@example.com',
      state: 'Maharashtra',
      district: 'Nashik',
      village: 'Dindori',
      landAreaAcres: 2.5,
      soilType: 'Black Cotton Soil',
      irrigationType: 'Drip Irrigation',
      activeCrops: const ['Soybean'],
      activeProfile: 'farmer',
    );

/// Same as [_fullUser] but with email + soil type skipped (copyWith cannot
/// clear fields — a null argument means "keep the old value").
UserModel _partialUser() => UserModel(
      id: 'u1',
      name: 'Test User',
      phone: '+919876543210',
      state: 'Maharashtra',
      district: 'Nashik',
      village: 'Dindori',
      landAreaAcres: 2.5,
      irrigationType: 'Drip Irrigation',
      activeCrops: const ['Soybean'],
      activeProfile: 'farmer',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ProfileCompletion', () {
    test('blank user (skipped KYC / empty fields) scores 0%', () {
      expect(ProfileCompletion.percentOf(_bareUser()), 0);
      expect(ProfileCompletion.filledCount(_bareUser()), 0);
    });

    test('fully filled profile WITHOUT KYC scores 90% (10 items total)', () {
      expect(ProfileCompletion.percentOf(_fullUser()), 90);
      expect(ProfileCompletion.percentOf(_fullUser(), kycVerified: true), 100);
    });

    test('partial user scores proportional percentage', () {
      final user = _partialUser();
      expect(ProfileCompletion.filledCount(user), 7);
      expect(ProfileCompletion.percentOf(user), 70);
      expect(ProfileCompletion.percentOf(user, kycVerified: true), 80);
    });
  });

  group('UserModel.fromJson persona fallback chain', () {
    test('server activeProfile wins', () {
      final u = UserModel.fromJson({
        'id': 'u1',
        'name': 'A',
        'phone': 'p',
        'activeProfile': 'womenHub',
        'primaryProfile': 'farmer',
        'linkedProfiles': ['farmer', 'womenHub'],
      });
      expect(u.activeProfile, 'womenHub');
    });

    test('falls back to primaryProfile when activeProfile is missing', () {
      final u = UserModel.fromJson({
        'id': 'u1',
        'name': 'A',
        'phone': 'p',
        'primaryProfile': 'womenHub',
      });
      expect(u.activeProfile, 'womenHub');
    });

    test('falls back to first linked profile when neither is present', () {
      final u = UserModel.fromJson({
        'id': 'u1',
        'name': 'A',
        'phone': 'p',
        'linkedProfiles': ['womenHub', 'farmer'],
      });
      expect(u.activeProfile, 'womenHub');
    });

    test('missing name is empty string, never a fabricated default', () {
      final u = UserModel.fromJson({'id': 'u1', 'phone': 'p'});
      expect(u.name, '');
    });
  });

  group('EditProfileScreen — no fabricated prefill', () {
    testWidgets('skipped fields stay empty with placeholder hints',
        (tester) async {
      // Tall viewport so the lazy ListView builds every form field.
      await tester.binding.setSurfaceSize(const Size(800, 3200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        home: EditProfileScreen(user: _bareUser()),
      ));
      await tester.pumpAndSettle();

      // The old hardcoded demo data must be gone entirely.
      expect(find.text('rajesh.farmer@agrovercity.in'), findsNothing);
      expect(find.text('राजेश कुमार'), findsNothing);
      expect(find.text('Nashik'), findsNothing);
      expect(find.text('Dindori'), findsNothing);
      expect(find.text('Maharashtra'), findsNothing);

      // Placeholder hints guide the user instead.
      expect(find.text('Enter your email address'), findsOneWidget);
      expect(find.text('Enter your village'), findsOneWidget);
      expect(find.text('e.g. 2.5'), findsOneWidget);

      // No pre-selected soil / irrigation / crops fabrications.
      expect(find.text('Black Cotton Soil'), findsNothing);
      expect(find.text('Drip Irrigation'), findsNothing);
      // Crop options are offered, but none are pre-selected.
      for (final crop in ['Roma Tomato', 'Nashik Red Onion', 'Soybean']) {
        final chip = tester.widget<FilterChip>(
          find.widgetWithText(FilterChip, crop),
        );
        expect(chip.selected, isFalse, reason: '$crop must not be pre-selected');
      }
    });
  });

  group('ProfileCompletionBadge', () {
    Future<void> pumpBadge(
      WidgetTester tester,
      UserModel user, {
      required String kycStatus,
    }) async {
      SharedPreferences.setMockInitialValues({
        'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
        'agrovercity_refresh_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig',
      });
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await http.runWithClient(
        () async {
          await tester.pumpWidget(MaterialApp(
            home: Scaffold(body: ProfileCompletionBadge(user: user)),
          ));
          await tester.pumpAndSettle();
        },
        () => MockClient((request) async {
          expect(request.url.path, '/v1/kyc/me');
          return http.Response(
              jsonEncode({
                'kycStatus': kycStatus,
                'registrationStatus':
                    kycStatus == 'verified' ? 'completed' : 'pendingKyc',
              }),
              200);
        }),
      );
    }

    testWidgets('shows percentage and pending line when KYC unverified',
        (tester) async {
      await pumpBadge(tester, _partialUser(), kycStatus: 'unverified');
      expect(find.text('Complete your profile — 70%'), findsOneWidget);
      expect(find.text('e-KYC: pending verification'), findsOneWidget);
      expect(find.text('Complete now'), findsOneWidget);
    });

    testWidgets('full profile + unverified KYC caps at 90% with Verify e-KYC',
        (tester) async {
      await pumpBadge(tester, _fullUser(), kycStatus: 'unverified');
      expect(find.text('Complete your profile — 90%'), findsOneWidget);
      expect(find.text('e-KYC: pending verification'), findsOneWidget);
      expect(find.text('Verify e-KYC'), findsOneWidget);
    });

    testWidgets('renders nothing when profile and KYC are complete',
        (tester) async {
      await pumpBadge(tester, _fullUser(), kycStatus: 'verified');
      expect(find.textContaining('Complete your profile'), findsNothing);
    });

    testWidgets('treats unreachable KYC service as unverified (badge stays)',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'agrovercity_access_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig',
        'agrovercity_refresh_token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0LXVzZXIiLCJ0eXBlIjoicmVmcmVzaCIsImV4cCI6NDAwMDAwMDAwMCwiaWF0IjoxNzAwMDAwMDAwfQ.testsig',
      });
      await http.runWithClient(
        () async {
          await tester.pumpWidget(MaterialApp(
            home: Scaffold(body: ProfileCompletionBadge(user: _fullUser())),
          ));
          await tester.pumpAndSettle();
        },
        () => MockClient(
            (request) async => http.Response('{"error":{"code":"X"}}', 500)),
      );
      expect(find.text('Complete your profile — 90%'), findsOneWidget);
    });
  });

  group('UserDetailsScreen — skipped fields show Not added', () {
    testWidgets('missing email shows Not added, never the fake default',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(MaterialApp(
        home: UserDetailsScreen(initialUser: _bareUser()),
      ));
      // Let the (failing, offline) profile load settle.
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(find.text('rajesh.farmer@agrovercity.in'), findsNothing);
      expect(find.text('Not added'), findsWidgets);
      expect(find.text('Black Cotton Soil'), findsNothing);
      expect(find.text('Dindori'), findsNothing);
    });
  });
}
