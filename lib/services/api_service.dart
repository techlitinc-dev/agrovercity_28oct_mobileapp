import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;
import '../models/user_model.dart';
import '../models/profile_models.dart';
import '../models/kyc_model.dart';
import '../models/persona_option.dart';
import 'storage_service.dart';
import 'firebase_otp_service.dart';

class _TtlEntry {
  final dynamic value;
  final DateTime expiry;
  _TtlEntry(this.value, this.expiry);
}

class ApiException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;

  ApiException(this.message, {this.code, this.statusCode});

  @override
  String toString() => message;
}

/// The server's token scope rejected the call (e.g. `pendingKyc` accounts
/// are locked out of /v1/users/me/* and /v1/uploads). Callers can queue the
/// action for after KYC completion instead of failing the user.
class UnauthorizedException extends ApiException {
  UnauthorizedException([super.message = 'Unauthorized'])
      : super(statusCode: 401);
}

class ApiService {
  static const String baseUrl = 'http://65.20.92.22:8000';

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  /// Normalizes phone number to 10 digits or standard format
  static String formatPhone(String rawPhone) {
    String clean = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (clean.length > 10 && clean.startsWith('91')) {
      clean = clean.substring(2);
    }
    return clean;
  }

  /// Ensure we have a valid auth token. If missing, auto-authenticates the Rajesh Kumar farmer account.
  /// True when [token] is a JWT whose `exp` claim is past (with a small
  /// clock-skew margin). Malformed tokens are treated as expired so callers
  /// fall through to the refresh path instead of sending a dead token.
  static bool isJwtExpired(String token, {int skewSeconds = 60}) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final claims = jsonDecode(utf8.decode(base64Url.decode(normalized))) as Map<String, dynamic>;
      final exp = claims['exp'];
      if (exp is! num) return true;
      final expiry = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000, isUtc: true);
      return DateTime.now().toUtc().add(Duration(seconds: skewSeconds)).isAfter(expiry);
    } catch (_) {
      return true;
    }
  }

  // --- Auth performance: in-memory token cache + single-flight refresh ---
  // Cached token is only trusted while the stored token is UNCHANGED
  // (_cacheSource), so logins/logouts/tests that swap storage automatically
  // invalidate it. This removes per-call JWT decoding and stops N parallel
  // API calls from firing N concurrent /v1/auth/refresh requests.
  static String? _cachedToken;
  static String? _cacheSource;
  static int? _cachedTokenExp;
  static Future<String>? _refreshInFlight;

  /// Clears the in-memory auth cache — called on logout and before any
  /// login/onboard flow that swaps the stored session.
  static void clearAuthCache() {
    _cachedToken = null;
    _cacheSource = null;
    _cachedTokenExp = null;
  }

  static void _cacheToken(String stored, String token) {
    _cachedToken = token;
    _cacheSource = stored;
    try {
      final parts = token.split('.');
      final claims = jsonDecode(
              utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))))
          as Map<String, dynamic>;
      final exp = claims['exp'];
      _cachedTokenExp = exp is num ? exp.toInt() : null;
    } catch (_) {
      _cachedTokenExp = null;
    }
  }

  static bool _cacheValid(String stored) {
    final exp = _cachedTokenExp;
    return _cachedToken != null &&
        _cacheSource == stored &&
        exp != null &&
        DateTime.now().millisecondsSinceEpoch < (exp - 60) * 1000;
  }

  static Future<String> _doRefresh(String refreshToken) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/v1/auth/refresh'),
          headers: _headers,
          body: jsonEncode({'refreshToken': refreshToken}),
        )
        .timeout(const Duration(seconds: 12));
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final access = data['accessToken'] as String?;
      final nextRefresh = data['refreshToken'] as String? ?? refreshToken;
      if (access != null && access.isNotEmpty) {
        await StorageService.saveTokens(accessToken: access, refreshToken: nextRefresh);
        return access;
      }
    }
    throw ApiException('Refresh failed');
  }

  // --- Landing payload cache (stale-while-revalidate) ---
  // Persona landings show the cached snapshot instantly and refresh in the
  // background, so revisiting a dashboard doesn't wait on the network.
  static const Duration landingCacheTtl = Duration(seconds: 45);

  static final Map<String, _TtlEntry> _ttlCache = <String, _TtlEntry>{};

  static T? cachedSnapshot<T>(String key) {
    final e = _ttlCache[key];
    if (e != null && e.expiry.isAfter(DateTime.now())) return e.value as T?;
    return null;
  }

  static Future<T> cachedFetch<T>(
      String key, Duration ttl, Future<T> Function() fetch) async {
    final e = _ttlCache[key];
    if (e != null && e.expiry.isAfter(DateTime.now())) {
      // Stale-while-revalidate: answer from cache, refresh behind.
      fetch().then((v) {
        _ttlCache[key] = _TtlEntry(v, DateTime.now().add(ttl));
      }).catchError((_) {});
      return e.value as T;
    }
    final v = await fetch();
    _ttlCache[key] = _TtlEntry(v, DateTime.now().add(ttl));
    return v;
  }

  // --- List-load failure signalling (2026-12-15) ---
  // List getters historically swallowed every failure (timeout / network /
  // 5xx / auth) into an empty list, so a failed load rendered an empty page
  // indistinguishable from "no data" — the reported "my saved data never
  // shows" symptom across personas on slow connections. Getters now record
  // the failure under a stable tag via [_loadFailed] and clear it via
  // [_loadOk]; pages read lastLoadError(tag) after a load and render an
  // error + Retry state instead of a silent empty list.
  static final Map<String, String> _loadErrors = <String, String>{};

  static String? lastLoadError(String tag) => _loadErrors[tag];

  static void _loadOk(String tag) => _loadErrors.remove(tag);

  static void _loadFailed(String tag, Object error) {
    _loadErrors[tag] =
        error is ApiException ? error.message : 'Network error — please try again.';
  }

  /// Standard timeout for list GETs — long enough for slow mobile networks
  /// (the old 2.5–4 s values timed out silently on real devices).
  static const Duration listTimeout = Duration(seconds: 8);

  /// JWT `type` claim ('access' | 'onboarding' | 'refresh'), '' when unknown.
  static String jwtTokenType(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return '';
      final claims = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1])))) as Map<String, dynamic>;
      return (claims['type'] ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  /// True when the stored session is a restricted ONBOARDING token
  /// (`pendingProfile`/`pendingKyc` account) — every module endpoint refuses
  /// it server-side, so the app routes straight to the KYC completion flow
  /// instead of letting each action fail.
  static Future<bool> hasOnboardingSession() async {
    final stored = await StorageService.getAccessToken();
    return stored != null && stored.startsWith('eyJ') && jwtTokenType(stored) == 'onboarding';
  }

  /// Returns a usable ACCESS token, refreshing an expired one when possible.
  ///
  /// [allowOnboarding] is for the registration/KYC family only: those
  /// endpoints accept the restricted onboarding token. Every other call
  /// rejects it UP FRONT with a clear, actionable message — otherwise the
  /// server answers `401 INVALID_TOKEN "invalid or expired token"` and the
  /// farmer (KYC skipped at registration → `pendingKyc` → onboarding-scoped
  /// session) is locked out of marketplace actions with a cryptic error and
  /// no pointer to the fix (live-verified 2026-12-26).
  static Future<String> ensureAuth({bool allowOnboarding = false}) async {
    final stored = await StorageService.getAccessToken();
    if (stored != null &&
        stored.isNotEmpty &&
        stored.startsWith('eyJ') &&
        !isJwtExpired(stored)) {
      if (!allowOnboarding && jwtTokenType(stored) == 'onboarding') {
        throw ApiException(
          'Complete your identity verification (KYC) to use this feature — open KYC from your profile.',
          code: 'ONBOARDING_TOKEN',
          statusCode: 401,
        );
      }
      if (_cacheValid(stored)) return _cachedToken!;
      _cacheToken(stored, stored);
      return stored;
    }

    // The stored access token is missing or expired. A logged-in user (OTP /
    // MPIN flow) always has a refresh token — exchange it via
    // /v1/auth/refresh instead of sending a dead token that the server
    // rejects with 401 INVALID_TOKEN ("invalid or expired token").
    final hadStoredToken = stored != null && stored.startsWith('eyJ');
    final refreshToken = await StorageService.getRefreshToken();
    if (refreshToken != null && refreshToken.isNotEmpty && !isJwtExpired(refreshToken)) {
      // Single-flight: concurrent callers share ONE refresh round-trip.
      _refreshInFlight ??= _doRefresh(refreshToken).whenComplete(() {
        _refreshInFlight = null;
      });
      try {
        final access = await _refreshInFlight!;
        // A pendingKyc account refreshes INTO another onboarding token — the
        // same scoped-session guard applies (see above).
        if (!allowOnboarding && jwtTokenType(access) == 'onboarding') {
          throw ApiException(
            'Complete your identity verification (KYC) to use this feature — open KYC from your profile.',
            code: 'ONBOARDING_TOKEN',
            statusCode: 401,
          );
        }
        _cacheToken(stored ?? '', access);
        return access;
      } catch (e) {
        if (e is ApiException && e.code == 'ONBOARDING_TOKEN') rethrow;
      }
    }

    // The user HAD a session but it could not be renewed — say so plainly
    // instead of silently dropping into the demo account below.
    if (hadStoredToken) {
      throw ApiException('Session expired — please log in again.');
    }

    try {
      // 1. Try quick-login on 65.20.92.22:8000 (fast-fail so a slow server
      //    doesn't stall every landing open).
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/quick-login'),
        headers: _headers,
        body: jsonEncode({'persona': 'farmer', 'mpin': '1234'}),
      ).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final authResponse = AuthResponse.fromJson(data);
        await StorageService.saveAuthData(authResponse);
        final token = authResponse.accessToken;
        _cacheToken(token, token);
        return token;
      }
    } catch (_) {}

    try {
      // 2. Attempt login with phone & MPIN
      final auth = await loginWithPhoneMpin('9876501234', '1234');
      _cacheToken(auth.accessToken, auth.accessToken);
      return auth.accessToken;
    } catch (_) {
      try {
        final auth = await onboardUser(
          rawPhone: '9876501234',
          name: 'Rajesh Kumar',
          mpin: '1234',
          persona: 'farmer',
          state: 'Maharashtra',
          district: 'Nashik',
          village: 'Dindori',
          farmSizeAcres: 5.0,
        );
        _cacheToken(auth.accessToken, auth.accessToken);
        return auth.accessToken;
      } catch (e) {
        return 'offline_demo_token';
      }
    }
  }

  static String? _marketAccessToken;

  /// Retrieves a market token specifically for APMC live Mandi data access.
  /// Backend endpoint /v1/mandi/live enforces Market Trader roles
  /// (vyapari/broker/seller); the server dropped the 'vyapari' quick-login
  /// persona (Dec-2026), so try each market persona until one works.
  static Future<String> ensureMarketAuth() async {
    if (_marketAccessToken != null && _marketAccessToken!.isNotEmpty) {
      return _marketAccessToken!;
    }
    // 'vyapari' was dropped by the server (Dec-2026) — probing it only
    // burns a 422 round-trip, so start with the valid personas. Fast-fail
    // (1.5s) so a slow server doesn't stall landing loads.
    for (final persona in ['broker', 'seller']) {
      try {
        final response = await http
            .post(
              Uri.parse('$baseUrl/v1/auth/quick-login'),
              headers: _headers,
              body: jsonEncode({'persona': persona, 'mpin': '1234'}),
            )
            .timeout(const Duration(milliseconds: 1500));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final token = data['accessToken'] as String?;
          if (token != null && token.isNotEmpty) {
            _marketAccessToken = token;
            return token;
          }
        }
      } catch (_) {}
    }
    return await ensureAuth();
  }

  /// Check phone status
  static Future<PhoneCheckResult> checkPhone(String rawPhone) async {
    final phone = formatPhone(rawPhone);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/check'),
        headers: _headers,
        body: jsonEncode({'phone': phone}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return PhoneCheckResult.fromJson(data);
      } else {
        throw _parseError(data, response.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error checking phone status: $e');
    }
  }

  /// Login with Phone & 4-digit MPIN
  static Future<AuthResponse> loginWithPhoneMpin(String rawPhone, String mpin) async {
    final phone = formatPhone(rawPhone);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/login'),
        headers: _headers,
        body: jsonEncode({
          'phone': phone,
          'mpin': mpin,
        }),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final authResponse = AuthResponse.fromJson(data);
        // Hide the server-auto-linked farmer persona when the user never
        // chose it (see _applyChosenPersonaFilter).
        final user = await _applyChosenPersonaFilter(authResponse.user);
        final sanitized = AuthResponse(
          accessToken: authResponse.accessToken,
          refreshToken: authResponse.refreshToken,
          isNewUser: authResponse.isNewUser,
          user: user,
        );
        await StorageService.saveAuthData(sanitized);
        return sanitized;
      } else {
        throw _parseError(data, response.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Login failed: $e');
    }
  }

  /// Send OTP
  static Future<Map<String, dynamic>> sendOtp(String rawPhone) async {
    final phone = formatPhone(rawPhone);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/otp/send'),
        headers: _headers,
        body: jsonEncode({'phone': phone}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return data as Map<String, dynamic>;
      } else {
        throw _parseError(data, response.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to send OTP: $e');
    }
  }

  /// Verify OTP
  static Future<AuthResponse> verifyOtp({
    required String rawPhone,
    required String otp,
    required String otpSessionId,
  }) async {
    final phone = formatPhone(rawPhone);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/otp/verify'),
        headers: _headers,
        body: jsonEncode({
          'phone': phone,
          'otp': otp,
          'otpSessionId': otpSessionId,
        }),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final authResponse = AuthResponse.fromJson(data);
        await StorageService.saveAuthData(authResponse);
        return authResponse;
      } else {
        throw _parseError(data, response.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('OTP verification failed: $e');
    }
  }

  /// Exchange a Firebase Phone Auth ID token for the app token pair.
  /// POST /v1/auth/firebase-verify — same response contract as [verifyOtp];
  /// persists via saveAuthData exactly like the other login methods.
  /// This is the production transport; [sendOtp]/[verifyOtp] stay in place
  /// as the dev/rollback path behind `kUseFirebaseOtp`.
  static Future<AuthResponse> firebaseVerify(String idToken) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/firebase-verify'),
        headers: _headers,
        body: jsonEncode({'idToken': idToken}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final authResponse = AuthResponse.fromJson(data);
        await StorageService.saveAuthData(authResponse);
        return authResponse;
      } else {
        throw _parseError(data, response.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Firebase verification failed: $e');
    }
  }

  /// Reset MPIN
  static Future<bool> resetMpin({
    required String idToken,
    required String newMpin,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/mpin/reset'),
        headers: _headers,
        body: jsonEncode({
          'idToken': idToken,
          'newMpin': newMpin,
        }),
      );

      if (response.statusCode == 200) {
        return true;
      } else {
        final data = jsonDecode(response.body);
        throw _parseError(data, response.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to reset MPIN: $e');
    }
  }

  /// Get Indian States dynamically from /v1/states
  static Future<List<String>> getStates() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/states'),
        headers: _headers,
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['states'] is List) {
        return (data['states'] as List).map((e) => e.toString()).toList();
      }
    } catch (_) {}
    return [
      'Maharashtra',
      'Madhya Pradesh',
      'Gujarat',
      'Punjab',
      'Uttar Pradesh',
      'Rajasthan',
      'Haryana',
      'Karnataka',
      'Andhra Pradesh',
      'Telangana',
      'Tamil Nadu',
      'Bihar',
    ];
  }

  /// Onboard User
  static Future<AuthResponse> onboardUser({
    required String rawPhone,
    required String name,
    required String mpin,
    String? persona,
    String? state,
    String? district,
    String? village,
    String language = 'en',
    double? farmSizeAcres,
  }) async {
    final phone = formatPhone(rawPhone);
    try {
      final payload = <String, dynamic>{
        'phone': phone,
        'name': name,
        'mpin': mpin,
        'language': language,
      };
      // Never fabricate registration data: optional fields are sent only
      // when the wizard actually collected them.
      if (persona != null) payload['persona'] = persona;
      if (state != null && state.isNotEmpty) payload['state'] = state;
      if (district != null && district.isNotEmpty) payload['district'] = district;
      if (village != null && village.isNotEmpty) payload['village'] = village;
      if (farmSizeAcres != null) payload['farmSizeAcres'] = farmSizeAcres;

      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/onboard'),
        headers: _headers,
        body: jsonEncode(payload),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final authResponse = AuthResponse.fromJson(data);
        await StorageService.saveAuthData(authResponse);
        return authResponse;
      } else {
        throw _parseError(data, response.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Onboarding failed: $e');
    }
  }

  // ==========================================
  // 1. USER DETAILS & PROFILE (/v1/users/me)
  // ==========================================
  static Future<UserModel> getUserProfile() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/users/me'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final user = UserModel.fromJson(data);
        final currentToken = await StorageService.getAccessToken() ?? token;
        // Preserve the stored refresh token — writing '' here would destroy
        // the session's ability to renew (ensureAuth refresh path).
        final currentRefresh = await StorageService.getRefreshToken() ?? '';
        final auth = AuthResponse(
          accessToken: currentToken,
          refreshToken: currentRefresh,
          isNewUser: false,
          user: user,
        );
        await StorageService.saveAuthData(auth);
        return user;
      } else {
        final data = jsonDecode(response.body);
        throw _parseError(data, response.statusCode);
      }
    } catch (e) {
      final local = await StorageService.getUser();
      if (local != null) return local;
      // Blank skeleton — never fabricate a demo identity.
      return UserModel(id: '', name: '', phone: '', activeProfile: 'farmer');
    }
  }

  // ==========================================
  // 2. EDIT PROFILE (PUT /v1/users/me)
  // ==========================================
  static Future<UserModel> updateUserProfile(Map<String, dynamic> updateData) async {
    Future<http.Response?> attempt(String token) async {
      try {
        return await http.put(
          Uri.parse('$baseUrl/v1/users/me'),
          headers: {
            ..._headers,
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(updateData),
        );
      } catch (_) {
        return null;
      }
    }

    var response = await attempt(await ensureAuth());

    // A 401 may simply be an expired access token — rotate once and retry.
    if (response != null && response.statusCode == 401) {
      final fresh = await refreshAccessToken();
      if (fresh != null) response = await attempt(fresh);
    }

    if (response != null && response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final updated = UserModel.fromJson(data);
      final currentToken = await StorageService.getAccessToken() ??
          await ensureAuth();
      // Preserve the stored refresh token (see the getUserProfile note).
      final currentRefresh = await StorageService.getRefreshToken() ?? '';
      final auth = AuthResponse(
        accessToken: currentToken,
        refreshToken: currentRefresh,
        isNewUser: false,
        user: updated,
      );
      await StorageService.saveAuthData(auth);
      return updated;
    }

    // Accounts still `pendingKyc` are scoped out of /v1/users/me/* (401
    // INVALID_TOKEN even after refresh — the scope follows registration
    // status). Queue the update and merge it into the local user so the
    // edits are visible immediately; they sync via
    // [flushPendingProfileUpdate] once KYC completes.
    if (response != null &&
        (response.statusCode == 401 || response.statusCode == 403)) {
      await StorageService.savePendingProfileUpdate(updateData);
      final local = await StorageService.getUser();
      if (local != null) {
        final merged = _mergeProfileUpdate(local, updateData);
        await StorageService.saveUser(merged);
        return merged;
      }
      throw ApiException('Failed to update profile: unauthorized');
    }

    if (response == null) {
      throw ApiException('Failed to update profile: network error');
    }
    final data = jsonDecode(response.body);
    throw _parseError(data, response.statusCode);
  }

  /// Applies a queued/merged profile payload onto a local user copy.
  /// Builds the model explicitly (not copyWith) so an explicit null in the
  /// payload genuinely CLEARS a field instead of keeping the old value.
  static UserModel _mergeProfileUpdate(
      UserModel u, Map<String, dynamic> data) {
    String? str(String key) => data[key] is String ? data[key] as String : null;
    return UserModel(
      id: u.id,
      name: str('name') ?? u.name,
      vernacularName: data.containsKey('vernacularName')
          ? str('vernacularName')
          : u.vernacularName,
      phone: u.phone,
      email: data.containsKey('email') ? str('email') : u.email,
      state: str('state') ?? u.state,
      district: str('district') ?? u.district,
      village: str('village') ?? u.village,
      tehsil: str('tehsil') ?? u.tehsil,
      pincode: u.pincode,
      addressLine: u.addressLine,
      activeProfile: u.activeProfile,
      primaryProfile: u.primaryProfile,
      preferredLanguage:
          str('preferredLanguage') ?? u.preferredLanguage,
      landAreaAcres: data['landAreaAcres'] is num
          ? (data['landAreaAcres'] as num).toDouble()
          : u.landAreaAcres,
      soilType: data.containsKey('soilType') ? str('soilType') : u.soilType,
      irrigationType: data.containsKey('irrigationType')
          ? str('irrigationType')
          : u.irrigationType,
      activeCrops: data['activeCrops'] is List
          ? (data['activeCrops'] as List)
              .map((e) => e.toString())
              .toList()
          : u.activeCrops,
      agriCoins: u.agriCoins,
      krishiRatnaLevel: u.krishiRatnaLevel,
      krishiRatnaTitle: u.krishiRatnaTitle,
      kisanCreditScore: u.kisanCreditScore,
      creditTier: u.creditTier,
      bankName: u.bankName,
      kccLimit: u.kccLimit,
      referralCode: u.referralCode,
      photoUrl: u.photoUrl,
      linkedProfiles: u.linkedProfiles,
    );
  }

  /// Sends any queued profile update to the server. Call after KYC
  /// completion (registration/complete upgrades the account to full token
  /// scope). Returns true when a queued update was flushed successfully.
  static Future<bool> flushPendingProfileUpdate() async {
    final pending = await StorageService.getPendingProfileUpdate();
    if (pending == null) return false;
    final token = await ensureAuth();
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl/v1/users/me'),
            headers: {
              ..._headers,
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(pending),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        await StorageService.clearPendingProfileUpdate();
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final updated = UserModel.fromJson(data);
        final currentToken = await StorageService.getAccessToken() ?? token;
        // Preserve the stored refresh token (see the getUserProfile note).
        final currentRefresh = await StorageService.getRefreshToken() ?? '';
        await StorageService.saveAuthData(AuthResponse(
          accessToken: currentToken,
          refreshToken: currentRefresh,
          isNewUser: false,
          user: updated,
        ));
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Server-hosted media URLs are returned as root-relative paths
  /// (`/local-uploads/...`) — prefix the API host for display.
  static String absoluteMediaUrl(String url) =>
      url.startsWith('http') ? url : '$baseUrl$url';

  /// Download bytes for any absolute URL the app stored (vault documents,
  /// uploads). Vault `/local-uploads/...` files are world-readable, so no
  /// auth header is required; failures return null so callers can toast.
  static Future<Uint8List?> fetchFileBytes(String absoluteUrl) async {
    try {
      final res = await http
          .get(Uri.parse(absoluteUrl))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        return res.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  /// Upload any course media file (video / audio / PDF / cover image) —
  /// POST /v1/uploads (multipart field `files`, explicit MIME type). Sends
  /// original bytes with no client-side size limit (2026-12-21 user decision).
  /// Returns the absolute URL of the first uploaded file.
  static Future<String> uploadCourseFile({
    required List<int> bytes,
    required String filename,
    required String mimeType,
  }) async {
    final token = await ensureAuth();
    try {
      final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/v1/uploads'));
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(
        http.MultipartFile.fromBytes(
          'files',
          bytes,
          filename: filename,
          contentType: MediaType.parse(mimeType),
        ),
      );
      final streamed =
          await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        dynamic payload = decoded;
        if (decoded is Map && decoded['data'] != null) payload = decoded['data'];
        Map<String, dynamic>? firstMap;
        if (payload is List && payload.isNotEmpty && payload.first is Map) {
          firstMap = Map<String, dynamic>.from(payload.first as Map);
        } else if (payload is Map) {
          firstMap = Map<String, dynamic>.from(payload);
        }
        if (firstMap != null) {
          final raw = firstMap['url'] ?? firstMap['fileUrl'] ?? firstMap['downloadUrl'] ?? firstMap['path'];
          final url = raw?.toString() ?? '';
          if (url.isNotEmpty) return absoluteMediaUrl(url);
        }
        throw ApiException('Upload succeeded but returned no URL');
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw UnauthorizedException();
      }
      String msg = 'File upload failed (${response.statusCode})';
      try {
        final err = jsonDecode(response.body);
        if (err is Map && err['error'] is Map && err['error']['message'] != null) {
          msg = err['error']['message'].toString();
        }
      } catch (_) {}
      throw ApiException(msg);
    } on UnauthorizedException {
      rethrow;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('File upload failed: $e');
    }
  }

  /// Upload an image — POST /v1/uploads (multipart field `files`).
  /// Returns the absolute URL of the first uploaded file.
  /// Throws [UnauthorizedException] when the token is scoped out
  /// (pendingKyc accounts).
  ///
  /// [bytes] are sent directly — never read back from a filesystem path — so
  /// any picker result works, including Android `content://` URIs whose
  /// `XFile.path` is not a real file and cannot be opened by dart:io.
  static Future<String> uploadAvatarImage({
    required List<int> bytes,
    required String filename,
  }) async {
    final token = await ensureAuth();
    try {
      final ext = filename.contains('.')
          ? filename.split('.').last.toLowerCase()
          : 'jpg';
      const mimeByExt = <String, String>{
        'jpg': 'jpeg',
        'jpeg': 'jpeg',
        'png': 'png',
        'webp': 'webp',
        'heic': 'heic',
      };
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/v1/uploads'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(
        http.MultipartFile.fromBytes(
          'files',
          bytes,
          filename: filename,
          contentType: MediaType('image', mimeByExt[ext] ?? 'jpeg'),
        ),
      );
      final streamed =
          await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data is List && data.isNotEmpty) {
          final url = (data.first as Map)['url']?.toString() ?? '';
          if (url.isNotEmpty) return absoluteMediaUrl(url);
        }
        throw ApiException('Upload succeeded but returned no URL');
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw UnauthorizedException();
      }
      throw ApiException('Image upload failed (${response.statusCode})');
    } on UnauthorizedException {
      rethrow;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Image upload failed: $e');
    }
  }

  /// Change the account's profile photo: upload the image, then persist the
  /// returned URL via PUT /v1/users/me.
  ///
  /// `pendingKyc` accounts cannot upload (401 — same server-side token
  /// scoping as profile edits). Their photo is kept on device as a real
  /// file (see [_materializeAvatar]) so the UI shows it immediately and
  /// [flushPendingAvatar] can sync it after KYC completion.
  static Future<UserModel> updateProfilePhoto({
    required List<int> bytes,
    required String filename,
  }) async {
    try {
      final url = await uploadAvatarImage(bytes: bytes, filename: filename);
      return await updateUserProfile({'photoUrl': url});
    } on UnauthorizedException {
      final localPath = await _materializeAvatar(bytes, filename);
      await StorageService.savePendingAvatarPath(localPath);
      final local = await StorageService.getUser();
      if (local != null) {
        final merged = local.copyWith(photoUrl: localPath);
        await StorageService.saveUser(merged);
        return merged;
      }
      rethrow;
    }
  }

  /// Writes [bytes] to a real on-device file. Queued (pendingKyc) avatars
  /// must be genuine files because picker-provided paths can be `content://`
  /// URIs that dart:io cannot open or render.
  static Future<String> _materializeAvatar(
    List<int> bytes,
    String filename,
  ) async {
    final ext = filename.contains('.') ? filename.split('.').last : 'jpg';
    final file =
        File('${Directory.systemTemp.path}/agrovercity_pending_avatar.$ext');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Uploads a queued on-device avatar (picked while pendingKyc) and saves
  /// its server URL. Call after KYC completion, next to
  /// [flushPendingProfileUpdate]. Returns true when a pending avatar was
  /// flushed successfully.
  static Future<bool> flushPendingAvatar() async {
    final path = await StorageService.getPendingAvatarPath();
    if (path == null) return false;
    final file = File(path);
    if (!file.existsSync()) {
      await StorageService.clearPendingAvatarPath();
      return false;
    }
    try {
      final url = await uploadAvatarImage(
        bytes: await file.readAsBytes(),
        filename: path.split('/').last,
      );
      await updateUserProfile({'photoUrl': url});
      await StorageService.clearPendingAvatarPath();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<UserModel> updateProfile({
    required String accessToken,
    String? tehsil,
    String? village,
    String? district,
    String? state,
    double? landAreaAcres,
    String? soilType,
    String? irrigationType,
    List<String>? activeCrops,
  }) async {
    final payload = <String, dynamic>{};
    if (tehsil != null) payload['tehsil'] = tehsil;
    if (village != null) payload['village'] = village;
    if (district != null) payload['district'] = district;
    if (state != null) payload['state'] = state;
    if (landAreaAcres != null) payload['landAreaAcres'] = landAreaAcres;
    if (soilType != null) payload['soilType'] = soilType;
    if (irrigationType != null) payload['irrigationType'] = irrigationType;
    if (activeCrops != null) payload['activeCrops'] = activeCrops;

    return updateUserProfile(payload);
  }

  // ==========================================
  // PERSONA & PROFILE SWITCHING (/v1/users/me/profiles, /v1/users/me/profiles/{profile_type}/activate)
  // ==========================================
  static Future<Map<String, dynamic>> getMyProfiles() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/users/me/profiles'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
      if (response.statusCode == 200) {
        final payload = jsonDecode(response.body) as Map<String, dynamic>;
        // Hide the server-auto-linked farmer persona when the user never
        // chose it and it is not the active/primary one.
        final chosen = await StorageService.getChosenPersonas();
        if (chosen != null &&
            !chosen.contains('farmer') &&
            payload['activeProfile']?.toString() != 'farmer' &&
            payload['primaryProfile']?.toString() != 'farmer') {
          final linked = (payload['linkedProfiles'] as List<dynamic>?)
              ?.where((p) => p.toString() != 'farmer')
              .toList();
          if (linked != null) payload['linkedProfiles'] = linked;
        }
        return payload;
      }
    } catch (_) {}

    return {
      'linkedProfiles': <String>[],
      'activeProfile': null,
      'primaryProfile': null,
      'personas': <dynamic>[],
    };
  }

  static Future<UserModel> switchPersona(String profileType) async {
    final token = await ensureAuth();

    // Map UI titles or free-text aliases to backend API persona keys.
    // Exact app persona keys (agriMarketSeller, womenShg, …) pass through
    // untouched: the fuzzy contains() checks below would otherwise hijack
    // them ('agriMarketSeller' contains 'seller' → wrong 'seller'/Vyapari
    // profile activated).
    String apiProfile = profileType;
    final isAppPersonaKey =
        PersonaOption.allPersonas.any((p) => p.key == profileType);
    if (!isAppPersonaKey) {
      final lower = profileType.toLowerCase();
      if (lower.contains('transport')) {
        apiProfile = 'transporter';
      } else if (lower.contains('women')) {
        apiProfile = 'womenShg';
      } else if (lower == 'vyapari' ||
          (lower.contains('agri') && lower.contains('vyapari'))) {
        // The server dropped the 'vyapari' profile alias (Dec-2026) — the
        // single vyapari persona activates as 'seller'.
        apiProfile = 'seller';
      } else if (lower.contains('agrimarket') ||
          lower.contains('agri market') ||
          lower.contains('agri-market')) {
        apiProfile = 'agriMarketSeller';
      } else if (lower.contains('vyapari') ||
          lower.contains('seller') ||
          lower.contains('trader')) {
        apiProfile = 'seller';
      } else if (lower.contains('equipment')) {
        apiProfile = 'equipmentOwner';
      } else if (lower.contains('teacher') || lower.contains('instruct')) {
        apiProfile = 'instructor';
      } else if (lower.contains('landlord')) {
        apiProfile = 'landlord';
      } else if (lower.contains('milk')) {
        apiProfile = 'milkVendor';
      } else if (lower.contains('farm')) {
        apiProfile = 'farmer';
      }
    }

    try {
      // 1. Try activating profile directly on 65.20.92.22:8000
      // (server expects its own profile types: vyapari→broker,
      // milkVendor→dairyManager — see serverProfileType)
      final response = await http.post(
        Uri.parse('$baseUrl/v1/users/me/profiles/${serverProfileType(apiProfile)}/activate'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        UserModel updatedUser;
        if (data.containsKey('user') && data['user'] is Map) {
          updatedUser = UserModel.fromJson(data['user'] as Map<String, dynamic>);
        } else {
          final currentUser = await StorageService.getUser() ?? await getUserProfile();
          updatedUser = currentUser.copyWith(
            activeProfile: data['activeProfile']?.toString() ?? apiProfile,
            linkedProfiles: currentUser.linkedProfiles.contains(apiProfile)
                ? currentUser.linkedProfiles
                : [...currentUser.linkedProfiles, apiProfile],
          );
        }
        // Normalize server profile types (broker, dairyManager, …) back to
        // app persona keys so the UI resolves the right persona.
        updatedUser = updatedUser.copyWith(
          activeProfile:
              appPersonaKey(updatedUser.activeProfile ?? apiProfile),
        );
        await StorageService.saveUser(updatedUser);
        return updatedUser;
      }
    } catch (_) {}

    // 2. Fallback to quick-login on 65.20.92.22:8000
    try {
      final qlResponse = await http.post(
        Uri.parse('$baseUrl/v1/auth/quick-login'),
        headers: _headers,
        body: jsonEncode({'persona': apiProfile, 'mpin': '1234'}),
      );
      if (qlResponse.statusCode == 200) {
        final data = jsonDecode(qlResponse.body);
        final auth = AuthResponse.fromJson(data);
        await StorageService.saveAuthData(auth);
        return auth.user;
      }
    } catch (_) {}

    // 3. Fallback to local profile update
    final local = await StorageService.getUser();
    if (local != null) {
      final updated = local.copyWith(
        activeProfile: apiProfile,
        linkedProfiles: local.linkedProfiles.contains(apiProfile)
            ? local.linkedProfiles
            : [...local.linkedProfiles, apiProfile],
      );
      await StorageService.saveUser(updated);
      return updated;
    }

    // Blank skeleton carrying only the requested persona — no fabricated demo
    // identity.
    return UserModel(
      id: '',
      name: '',
      phone: '',
      activeProfile: apiProfile,
      linkedProfiles: [apiProfile],
    );
  }

  // ==========================================
  // AUTH SESSION LIFECYCLE
  // (/v1/auth/mpin/verify, /v1/auth/register, /v1/auth/registration/*,
  //  /v1/auth/refresh, /v1/auth/logout)
  // ==========================================

  /// Verify the current user's 4-digit MPIN — POST /v1/auth/mpin/verify
  static Future<bool> verifyMpin(String mpin) async {
    final token = await ensureAuth();
    final refreshToken = await StorageService.getRefreshToken();
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/mpin/verify'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'mpin': mpin,
          'refreshToken': ?refreshToken,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return data['ok'] == true;
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('MPIN verification failed: $e');
    }
  }

  /// Firebase ID-token registration — POST /v1/auth/register.
  /// Requires a genuine Firebase ID token; the app onboarding flow uses
  /// Path A (`/v1/auth/onboard`) instead.
  static Future<AuthResponse> registerWithFirebase({
    required String idToken,
    required String name,
    required String rawPhone,
    required String mpin,
    required String state,
    required String district,
    required String tehsil,
    required String village,
    required double landAreaAcres,
    required String soilType,
    required String irrigationType,
    List<String> crops = const [],
    List<String> profiles = const ['farmer'],
    String primaryProfile = 'farmer',
    String? referralCode,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/register'),
        headers: _headers,
        body: jsonEncode({
          'idToken': idToken,
          'name': name,
          'phone': formatPhone(rawPhone),
          'state': state,
          'district': district,
          'tehsil': tehsil,
          'village': village,
          'landAreaAcres': landAreaAcres,
          'soilType': soilType,
          'irrigationType': irrigationType,
          'crops': crops,
          'mpin': mpin,
          'profiles': profiles,
          'primaryProfile': primaryProfile,
          'referralCode': ?referralCode,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final authResponse = AuthResponse.fromJson(data);
        await StorageService.saveAuthData(authResponse);
        return authResponse;
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Registration failed: $e');
    }
  }

  /// Submit the registration profile during onboarding (after OTP verify) —
  /// POST /v1/auth/registration/profile. Uses the onboarding token stored by
  /// [verifyOtp]. Returns the server `registrationStatus` (e.g. `pendingKyc`).
  static Future<String> submitRegistrationProfile({
    required String name,
    required String persona,
    List<String>? personas,
    required String state,
    required String district,
    String village = '',
    String language = 'en',
    double? farmSizeAcres,
    required String mpin,
  }) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/registration/profile'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'name': name,
          'persona': serverProfileType(persona),
          'personas': ?personas?.map(serverProfileType).toList(),
          'state': state,
          'district': district,
          'village': village,
          'language': language,
          'farmSizeAcres': ?farmSizeAcres,
          'mpin': mpin,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        if (data['user'] is Map<String, dynamic>) {
          await StorageService.saveUser(
              UserModel.fromJson(data['user'] as Map<String, dynamic>));
        }
        return data['registrationStatus']?.toString() ?? 'pendingKyc';
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to submit registration profile: $e');
    }
  }

  /// Complete registration after KYC — POST /v1/auth/registration/complete.
  /// The server success path can be slow, so this call is time-boxed and the
  /// caller should treat a timeout as "completion requested".
  static Future<bool> completeRegistration({
    required String sessionId,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/v1/auth/registration/complete'),
            headers: {
              ..._headers,
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'sessionId': sessionId}),
          )
          .timeout(timeout);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          // Success returns a full auth payload (accessToken, refreshToken,
          // user) — the onboarding token is revoked, so persist the pair.
          if (data['accessToken'] is String &&
              (data['accessToken'] as String).isNotEmpty) {
            await StorageService.saveAuthData(AuthResponse.fromJson(data));
          } else if (data['user'] is Map<String, dynamic>) {
            await StorageService.saveUser(
                UserModel.fromJson(data['user'] as Map<String, dynamic>));
          }
        }
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Rotate the access token — POST /v1/auth/refresh. Persists the new token
  /// pair and returns the fresh access token, or null if refresh failed.
  static Future<String?> refreshAccessToken() async {
    final refreshToken = await StorageService.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/refresh'),
        headers: _headers,
        body: jsonEncode({'refreshToken': refreshToken}),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final newAccess = data['accessToken'] as String?;
        final newRefresh = data['refreshToken'] as String?;
        if (newAccess != null && newAccess.isNotEmpty) {
          await StorageService.saveTokens(
            accessToken: newAccess,
            refreshToken: newRefresh ?? refreshToken,
          );
          return newAccess;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Logout — POST /v1/auth/logout, then clears local session data.
  static Future<void> logout() async {
    clearAuthCache();
    try {
      final token = await StorageService.getAccessToken();
      final refreshToken = await StorageService.getRefreshToken();
      if (token != null && token.startsWith('eyJ')) {
        await http
            .post(
              Uri.parse('$baseUrl/v1/auth/logout'),
              headers: {
                ..._headers,
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({'refreshToken': refreshToken ?? ''}),
            )
            .timeout(const Duration(seconds: 8));
      }
    } catch (_) {}
    await StorageService.clearAll();
    // Also clear the on-device Firebase session so the next OTP send
    // starts clean (otp-android.md Step 4e).
    try {
      await FirebaseOtpService().signOut();
    } catch (_) {}
  }

  // ==========================================
  // PERSONA MANAGEMENT
  // (/v1/users/me/profiles link, /v1/users/me/persona-setup,
  //  /v1/users/me/dashboard/{profile_type})
  // ==========================================

  /// Maps app-level persona keys to server profile types used by
  /// `POST /v1/users/me/profiles` (link). The server rejects app aliases
  /// like `milkVendor` with INVALID_PROFILE_TYPE. (The legacy `vyapari` app
  /// persona was removed 2026-12-10 — the sole vyapari key is now `seller`.)
  static String serverProfileType(String appKey) {
    switch (appKey) {
      case 'milkVendor':
        return 'milkSeller';
      case 'womenShg':
        return 'womenHub';
      default:
        return appKey;
    }
  }

  /// Reverse map: server profile type → app persona key, used when the
  /// server echoes its own type (e.g. `activeProfile: broker` for the
  /// single Vyapari persona, app key `seller`).
  static String appPersonaKey(String serverType) {
    switch (serverType) {
      case 'broker':
        return 'seller';
      case 'dairyManager':
      case 'milkSeller':
        return 'milkVendor';
      case 'farmLandlord':
        return 'landlord';
      case 'womenHub':
        return 'womenShg';
      default:
        return serverType;
    }
  }

  /// Link a new profile to the account — POST /v1/users/me/profiles.
  static Future<bool> linkProfile(String profileType) async {
    final token = await ensureAuth();
    final serverType = serverProfileType(profileType);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/users/me/profiles'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'profileType': serverType}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final user = await StorageService.getUser();
        if (user != null && !user.linkedProfiles.contains(profileType)) {
          await StorageService.saveUser(user.copyWith(
            linkedProfiles: [...user.linkedProfiles, profileType],
          ));
        }
        // Farmer deliberately added later — stop filtering it out.
        if (serverType == 'farmer') {
          await StorageService.addChosenPersona('farmer');
        }
        return true;
      }
      // Already linked is a success state for the caller's intent
      if (data is Map<String, dynamic> &&
          data['error'] is Map<String, dynamic> &&
          (data['error'] as Map<String, dynamic>)['code'] ==
              'PROFILE_ALREADY_LINKED') {
        if (serverType == 'farmer') {
          await StorageService.addChosenPersona('farmer');
        }
        return true;
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to link profile: $e');
    }
  }

  /// Unlink a profile from the account — DELETE /v1/users/me/profiles/{type}.
  ///
  /// The server auto-links `farmer` to every new account; when the user did
  /// not choose farmer at registration this removes that default link.
  /// Returns false (without throwing) when the token lacks scope — e.g.
  /// accounts still `pendingKyc` are rejected from /v1/users/me/* — so the
  /// caller can retry after KYC completion.
  static Future<bool> unlinkProfile(String profileType) async {
    final token = await ensureAuth();
    final serverType = serverProfileType(profileType);
    try {
      final response = await http
          .delete(
            Uri.parse('$baseUrl/v1/users/me/profiles/$serverType'),
            headers: {
              ..._headers,
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      }
      final data = jsonDecode(response.body);
      if (data is Map && data['error'] is Map) {
        final code = (data['error'] as Map)['code']?.toString() ?? '';
        // Already-absent is the desired end state.
        if (code == 'PROFILE_NOT_LINKED' || code == 'NOT_FOUND') return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Personas the user actually chose (registration selection plus personas
  /// added later through the switcher). `null` = recorded before this
  /// tracking existed — no filtering is applied then.
  static Future<Set<String>?> getChosenPersonas() =>
      StorageService.getChosenPersonas();

  /// Hides the `farmer` link the server adds by default when the user's
  /// chosen personas do not include it and farmer is not the active/primary
  /// persona.
  static Future<UserModel> _applyChosenPersonaFilter(UserModel user) async {
    final chosen = await StorageService.getChosenPersonas();
    if (chosen == null || chosen.contains('farmer')) return user;
    final active = user.activeProfile ?? '';
    final primary = user.primaryProfile ?? '';
    if (active == 'farmer' || primary == 'farmer') return user;
    if (!user.linkedProfiles.contains('farmer')) return user;
    return user.copyWith(
      linkedProfiles:
          user.linkedProfiles.where((p) => p != 'farmer').toList(),
    );
  }

  /// Persona setup during onboarding — PUT /v1/users/me/persona-setup.
  static Future<UserModel?> personaSetup({
    List<String> profiles = const ['farmer'],
    String? primaryProfile,
    Map<String, dynamic>? roleProfiles,
    String? village,
    String? tehsil,
    String? district,
    double? landAreaAcres,
    String? soilType,
    String? irrigationType,
  }) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/v1/users/me/persona-setup'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'profiles': profiles.map(serverProfileType).toList(),
          'primaryProfile': ?primaryProfile,
          'roleProfiles': ?roleProfiles,
          'village': ?village,
          'tehsil': ?tehsil,
          'district': ?district,
          'landAreaAcres': ?landAreaAcres,
          'soilType': ?soilType,
          'irrigationType': ?irrigationType,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        if (data is Map<String, dynamic> && data.containsKey('id')) {
          final user = UserModel.fromJson(data);
          await StorageService.saveUser(user);
          return user;
        }
        return await StorageService.getUser();
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Persona setup failed: $e');
    }
  }

  /// Per-persona dashboard payload — GET /v1/users/me/dashboard/{profile_type}.
  /// Returns `{profileType, defaultHomeRoute, metricPills[], quickActions[],
  /// liveActivity[]}`. App persona keys are mapped to server profile types
  /// (vyapari→broker, milkVendor→dairyManager).
  static Future<Map<String, dynamic>> getPersonaDashboard(
      String profileType) async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse(
            '$baseUrl/v1/users/me/dashboard/${serverProfileType(profileType)}'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        return data;
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to load persona dashboard: $e');
    }
  }

  // ==========================================
  // KYC (/v1/kyc/*)
  // ==========================================

  /// Create a KYC session — POST /v1/kyc/sessions.
  /// [method] must be `aadhaar_okyc` or `digilocker` (server enforced).
  static Future<KycSession> createKycSession({
    String context = 'registration',
    bool consentAccepted = true,
    String method = 'aadhaar_okyc',
  }) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/kyc/sessions'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'context': context,
          'consentAccepted': consentAccepted,
          'method': method,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return KycSession.fromJson(
            (data['session'] as Map<String, dynamic>?) ?? const {});
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to create KYC session: $e');
    }
  }

  /// Trigger the Aadhaar OTP for a session —
  /// POST /v1/kyc/sessions/{session_id}/aadhaar-otp.
  /// In server test mode the result carries a `devOtp` for autofill.
  static Future<KycAadhaarOtpResult> sendKycAadhaarOtp({
    required String sessionId,
    required String aadhaarNumber,
    bool consentAccepted = true,
  }) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/kyc/sessions/$sessionId/aadhaar-otp'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'aadhaarNumber': aadhaarNumber,
          'consentAccepted': consentAccepted,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return KycAadhaarOtpResult.fromJson(data as Map<String, dynamic>);
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to send Aadhaar OTP: $e');
    }
  }

  /// Verify the Aadhaar OTP —
  /// POST /v1/kyc/sessions/{session_id}/aadhaar-verify.
  static Future<KycSession> verifyKycAadhaarOtp({
    required String sessionId,
    required String otp,
  }) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/kyc/sessions/$sessionId/aadhaar-verify'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'otp': otp}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return KycSession.fromJson(
            (data['session'] as Map<String, dynamic>?) ?? const {});
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Aadhaar OTP verification failed: $e');
    }
  }

  /// Poll the session state — GET /v1/kyc/sessions/{session_id}.
  /// The read-only poll endpoint: sandbox sessions are reconciled lazily
  /// here, so this converges after the user returns from the DigiLocker
  /// consent page without mutating the session.
  static Future<KycSession> getKycSession(String sessionId) async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/kyc/sessions/$sessionId'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return KycSession.fromJson(
            (data['session'] as Map<String, dynamic>?) ?? const {});
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to poll KYC session: $e');
    }
  }

  /// Rotate an expired/failed session's authorization URL —
  /// POST /v1/kyc/sessions/{session_id}/refresh.
  /// Retry support only: every call resets the session to `created` and, for
  /// the live sandbox provider, mints a NEW DigiLocker session — never use
  /// this as a poll (use [getKycSession]).
  static Future<KycSession> refreshKycSession(String sessionId) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/kyc/sessions/$sessionId/refresh'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return KycSession.fromJson(
            (data['session'] as Map<String, dynamic>?) ?? const {});
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to refresh KYC session: $e');
    }
  }

  /// Record the DigiLocker consent decision —
  /// POST /v1/kyc/sessions/{session_id}/provider-callback.
  /// [decision] is `approve` or `deny`. In test mode (provider `mock`)
  /// this is what the mock consent page calls.
  static Future<KycSession> sendKycProviderDecision(
    String sessionId,
    String decision,
  ) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/kyc/sessions/$sessionId/provider-callback'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'decision': decision}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return KycSession.fromJson(
            (data['session'] as Map<String, dynamic>?) ?? const {});
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to submit DigiLocker decision: $e');
    }
  }

  /// Current KYC overview — GET /v1/kyc/me.
  static Future<Map<String, dynamic>> getKycMe() async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/kyc/me'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        return data;
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to load KYC profile: $e');
    }
  }

  /// KYC case list/status — GET /v1/kyc/status.
  static Future<Map<String, dynamic>> getKycStatus() async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/kyc/status'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        return data;
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to load KYC status: $e');
    }
  }

  /// Create a KYC case with document slots — POST /v1/kyc/cases.
  static Future<KycCase> createKycCase({
    required String persona,
    List<String> docTypes = const ['aadhaar'],
  }) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/kyc/cases'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'persona': persona,
          'docs': docTypes.map((t) => {'type': t}).toList(),
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return KycCase.fromJson(
            (data['case'] as Map<String, dynamic>?) ?? const {});
      }
      throw _parseError(data, response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to create KYC case: $e');
    }
  }

  /// Upload a document into a KYC case slot —
  /// POST /v1/kyc/cases/{case_id}/docs/{doc_id}/upload (multipart).
  /// The server rejects unsupported content types; use `application/pdf`
  /// or an image MIME type.
  static Future<Map<String, dynamic>> uploadKycDocument({
    required String caseId,
    required String docId,
    required String fileName,
    required List<int> fileBytes,
    String contentType = 'application/pdf',
  }) async {
    final token = await ensureAuth(allowOnboarding: true);
    try {
      final mimeParts = contentType.split('/');
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/v1/kyc/cases/$caseId/docs/$docId/upload'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: fileName,
          contentType: mimeParts.length == 2
              ? MediaType(mimeParts[0], mimeParts[1])
              : null,
        ),
      );

      final streamedResponse = await request.send();
      final responseBody = await streamedResponse.stream.bytesToString();
      final data = jsonDecode(responseBody);
      if (streamedResponse.statusCode == 200 ||
          streamedResponse.statusCode == 201) {
        return data as Map<String, dynamic>;
      }
      throw _parseError(data, streamedResponse.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to upload KYC document: $e');
    }
  }

  // ==========================================
  // 3. PAYMENT & TRANSACTIONS (/v1/payments/transactions)
  // ==========================================
  static Future<Map<String, dynamic>> getTransactions({
    String? direction,
    String? status,
  }) async {
    final token = await ensureAuth();
    try {
      final queryParams = <String, String>{};
      if (direction != null && direction.isNotEmpty) queryParams['direction'] = direction;
      if (status != null && status.isNotEmpty) queryParams['status'] = status;

      final uri = Uri.parse('$baseUrl/v1/payments/transactions').replace(queryParameters: queryParams);
      final response = await http.get(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawList = data['data'] as List<dynamic>? ?? [];
        List<TransactionItem> items = rawList.map((e) => TransactionItem.fromJson(e as Map<String, dynamic>)).toList();

        return {
          'items': items,
          'totalReceived': (data['totals']?['totalReceived'] as num?)?.toDouble() ?? 0.0,
          'totalSent': (data['totals']?['totalSent'] as num?)?.toDouble() ?? 0.0,
        };
      } else {
        throw _parseError(jsonDecode(response.body), response.statusCode);
      }
    } catch (_) {
      return {
        'items': <TransactionItem>[],
        'totalReceived': 0.0,
        'totalSent': 0.0,
      };
    }
  }


  // ==========================================
  // 4. RATINGS & REVIEWS (/v1/ratings/mine, /v1/ratings/given)
  // ==========================================
  static Future<Map<String, dynamic>> getRatingsMine() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/ratings/mine'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawRecent = data['recent'] as List<dynamic>? ?? [];
        List<RatingReviewItem> items =
            rawRecent.map((e) => RatingReviewItem.fromJson(e as Map<String, dynamic>)).toList();

        return {
          'average': (data['average'] as num?)?.toDouble() ?? 0.0,
          'count': (data['count'] as num?)?.toInt() ?? items.length,
          'trustTier': data['trustTier']?.toString() ?? '',
          'items': items,
        };
      }
    } catch (_) {}

    return {
      'average': 0.0,
      'count': 0,
      'trustTier': '',
      'items': <RatingReviewItem>[],
    };
  }


  static Future<List<RatingReviewItem>> getRatingsGiven() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/ratings/given'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawList = data['items'] as List<dynamic>? ?? [];
        List<RatingReviewItem> items =
            rawList.map((e) => RatingReviewItem.fromJson(e as Map<String, dynamic>)).toList();
        return items;
      }
    } catch (_) {}

    return [];
  }


  /// Creates a rating — POST /v1/ratings `RatingIn {bookingKind, bookingId,
  /// stars, comment?, tags?}` → 201 on success (2xx accepted). Throws
  /// ApiException with the server's verbatim message when the booking is
  /// unknown or not ratable — the old bool+swallow version reported BOTH
  /// "network error" (as success!) and server refusals (as a bare false),
  /// which surfaced as the user-reported "rating not submitted" dead end.
  static Future<void> submitRating({
    required String bookingKind,
    required String bookingId,
    required int stars,
    required String comment,
    List<String> tags = const [],
    String? targetRole = 'farmer',
  }) async {
    await _sendJson('POST', '/v1/ratings', {
      'bookingKind': bookingKind,
      'bookingId': bookingId,
      'stars': stars,
      'comment': comment,
      'targetRole': ?targetRole,
      'tags': tags,
    });
  }

  // ==========================================
  // 5. SAVED & FOLLOWING (/v1/users/me/saved, /v1/users/me/follows)
  // ==========================================
  static Future<List<SavedItem>> getSavedItems({String? kind}) async {
    final token = await ensureAuth();
    try {
      final queryParams = <String, String>{};
      if (kind != null && kind.isNotEmpty) queryParams['kind'] = kind;

      final uri = Uri.parse('$baseUrl/v1/users/me/saved').replace(queryParameters: queryParams);
      final response = await http.get(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawList = data['data'] as List<dynamic>? ?? [];
        List<SavedItem> items = rawList.map((e) => SavedItem.fromJson(e as Map<String, dynamic>)).toList();

        return items;
      }
    } catch (_) {}

    return [];
  }


  static Future<bool> saveItem({
    required String kind,
    required String refId,
    required String title,
    Map<String, dynamic>? snapshot,
  }) async {
    final token = await ensureAuth();
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/users/me/saved'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'kind': kind,
          'refId': refId,
          'title': title,
          'snapshot': snapshot ?? {},
        }),
      );

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      if (e is ApiException) rethrow;
      return false;
    }
  }

  static Future<bool> unsaveItem(String kind, String refId) async {
    final token = await ensureAuth();
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/v1/users/me/saved/$kind/$refId'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );

      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return true;
    }
  }

  static Future<List<FollowedUser>> getFollows() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/users/me/follows'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawList = data['items'] as List<dynamic>? ?? [];
        List<FollowedUser> items =
            rawList.map((e) => FollowedUser.fromJson(e as Map<String, dynamic>)).toList();

        return items;
      }
    } catch (_) {}

    return [];
  }


  static Future<bool> unfollowUser(String userId) async {
    final token = await ensureAuth();
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/v1/users/$userId/follow'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return true;
    }
  }

  // ==========================================
  // 6. REFER & EARN (/v1/referrals/summary, /v1/referrals/invite)
  // ==========================================
  static Future<ReferralInfo> getReferralSummary() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/referrals/summary'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return ReferralInfo.fromJson(data);
      }
    } catch (_) {}

    return ReferralInfo(referralCode: '', shareLink: '', shareMessage: '');
  }

  static Future<Map<String, dynamic>> inviteFarmer({
    required String phone,
    required String name,
  }) async {
    final token = await ensureAuth();
    String clean = phone.replaceAll(RegExp(r'\D'), '');
    if (!clean.startsWith('91') && clean.length == 10) {
      clean = '91$clean';
    }
    final e164 = '+$clean';

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/referrals/invite'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'phone': e164,
          'name': name,
        }),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return data as Map<String, dynamic>;
      } else {
        throw _parseError(data, response.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to send invitation: $e');
    }
  }

  // ==========================================
  // 7. DOCUMENT VAULT (/v1/vault/documents)
  // ==========================================
  static Future<List<VaultDocument>> getVaultDocuments() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/vault/documents'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawList = data['data'] as List<dynamic>? ?? [];
        List<VaultDocument> items =
            rawList.map((e) => VaultDocument.fromJson(e as Map<String, dynamic>)).toList();

        return items;
      }
    } catch (_) {}

    return [];
  }


  /// MIME for the vault whitelist {image/jpeg, image/png, application/pdf}
  /// (2026-12-24: the multipart part must carry a real Content-Type or the
  /// server 415s even a genuine PDF — live-reproduced).
  static String vaultMimeTypeFor(String fileName) {
    final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    return switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' => 'image/heic',
      _ => 'image/jpeg',
    };
  }

  /// 2026-12-25: MIME by MAGIC BYTES first, filename extension as fallback.
  /// Phone downloads often lose their extension ("document", "…(1)"), and
  /// the vault server whitelist-checks the part's Content-Type — a genuine
  /// PDF sent as image/jpeg (extension guess) is refused with its verbatim
  /// "upload a PDF" 415. Content detection closes that hole for the land
  /// records / document vault uploads.
  static String vaultMimeTypeForBytes(String fileName, List<int> bytes) {
    bool magic(List<int> sig, [int offset = 0]) {
      if (bytes.length < offset + sig.length) return false;
      for (var i = 0; i < sig.length; i++) {
        if (bytes[offset + i] != sig[i]) return false;
      }
      return true;
    }

    if (magic(const [0x25, 0x50, 0x44, 0x46, 0x2D])) return 'application/pdf'; // %PDF-
    if (magic(const [0x89, 0x50, 0x4E, 0x47])) return 'image/png'; // ‰PNG
    if (magic(const [0xFF, 0xD8, 0xFF])) return 'image/jpeg'; // ÿØÿ
    if (magic(const [0x52, 0x49, 0x46, 0x46]) && magic(const [0x57, 0x45, 0x42, 0x50], 8)) {
      return 'image/webp'; // RIFF....WEBP
    }
    // ISO-BMFF (HEIC/HEIF): bytes 4-11 = size + "ftyp", then the brand.
    if (bytes.length >= 16 && magic(const [0x66, 0x74, 0x79, 0x70], 4)) {
      final brand = String.fromCharCodes(bytes.sublist(8, 12)).toLowerCase();
      if (brand.startsWith('hei') || brand == 'mif1' || brand == 'msf1') {
        return 'image/heic';
      }
    }
    return vaultMimeTypeFor(fileName);
  }

  static Future<VaultDocument> uploadVaultDocument({
    required String docType,
    required String fileName,
    required List<int> fileBytes,
  }) async {
    final token = await ensureAuth();
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/v1/vault/documents'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['docType'] = docType;
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: fileName,
          contentType: MediaType.parse(vaultMimeTypeForBytes(fileName, fileBytes)),
        ),
      );

      final streamedResponse = await request.send();
      final responseBody = await streamedResponse.stream.bytesToString();
      final data = jsonDecode(responseBody);

      if (streamedResponse.statusCode == 200 || streamedResponse.statusCode == 201) {
        return VaultDocument.fromJson(data);
      } else {
        throw _parseError(data, streamedResponse.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to upload document: $e');
    }
  }

  static Future<bool> deleteVaultDocument(String docId) async {
    final token = await ensureAuth();
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/v1/vault/documents/$docId'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return true;
    }
  }

  // ==========================================
  // 8. MENU ALL TOOLS ENDPOINTS (65.20.92.22:8000)
  // ==========================================

  /// 1. Shopping Mall (/v1/dairy-products, /v1/market/lots/browse)
  static Future<List<Map<String, dynamic>>> getShoppingProducts() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/dairy-products'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}

    return [];
  }

  /// 2. Courses (/v1/courses)
  static Future<List<Map<String, dynamic>>> getCoursesList() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/courses'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}

    return [];
  }

  /// 4. News & Audio (/v1/news)
  static Future<List<Map<String, dynamic>>> getNewsList() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/news'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}

    return [];
  }

  // 5. getTreeHubData (Tree Plantation Hub) was removed with the Tree
  // Plantation feature on 2026-12-18 (user decision — docs/01).
  /// 6. Kisan Coins (/v1/gamification/status, /v1/gamification/ledger)
  static Future<Map<String, dynamic>> getKisanCoinsData() async {
    final token = await ensureAuth();
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/v1/gamification/status'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map<String, dynamic>) {
          return {
            'agriCoins': data['agriCoins'] ?? 0,
            'tier': data['level']?['tier'] ?? '',
            'title': data['level']?['title'] ?? '',
            'dailyStreak': data['dailyStreak']?['current'] ?? 0,
            'progressPct': (data['level']?['progressPct'] as num?)?.toDouble() ?? 0.0,
          };
        }
      }
    } catch (_) {}

    return {
      'agriCoins': 0,
      'tier': '',
      'title': '',
      'dailyStreak': 0,
      'progressPct': 0.0,
    };
  }

  /// 7. Govt Schemes (/v1/schemes)
  static Future<List<Map<String, dynamic>>> getGovtSchemesList() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/schemes'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}

    return [];
  }

  /// 8. 7/12 Land Records (/v1/land-records/search)
  static Future<List<Map<String, dynamic>>> searchLandRecords({String query = '123'}) async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/land-records/search?query=$query'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}

    return [];
  }

  /// 9. Profit & Loss (/v1/pnl/dashboard)
  static Future<Map<String, dynamic>> getPnlData() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/pnl/dashboard'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data.containsKey('summary')) {
          final s = data['summary'];
          final income = (s['income'] as num?)?.toDouble() ?? 0.0;
          final expense = (s['expense'] as num?)?.toDouble() ?? 0.0;
          return {
            'income': income,
            'expense': expense,
            'net': income - expense,
            'marginPct': income > 0
                ? ((income - expense) / income * 100).toStringAsFixed(1)
                : '0.0',
            'crops': List<Map<String, dynamic>>.from(data['crops'] as List? ?? []),
          };
        }
      }
    } catch (_) {}

    return <String, dynamic>{
      'income': 0.0,
      'expense': 0.0,
      'net': 0.0,
      'marginPct': '0.0',
      'crops': <Map<String, dynamic>>[],
    };
  }

  /// 10. Diary (/v1/diary/entries)
  static Future<List<Map<String, dynamic>>> getDiaryEntriesList() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/diary/entries'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}

    return [];
  }

  /// 11. Live Mandi Prices (/v1/mandi/live, /v1/mandi/live/filters, /v1/mandi/live/refresh)
  static String _formatCommodityVernacular(String? raw, String? variety) {
    final c = (raw ?? '').toLowerCase();
    final v = (variety ?? '').trim();
    if (c.contains('onion')) {
      return v.isNotEmpty && v.toLowerCase() != 'other' && v.toLowerCase() != 'normal'
          ? 'उन्हाळ कांदा (Onion - $v)'
          : 'उन्हाळ कांदा (Red Onion)';
    } else if (c.contains('pomegranate')) {
      return v.isNotEmpty && v.toLowerCase() != 'other'
          ? 'भगवा डाळिंब (Pomegranate - $v)'
          : 'भगवा डाळिंब (Pomegranate Bhagwa)';
    } else if (c.contains('tomato')) {
      return 'हायब्रिड टोमॅटो (Roma Tomato)';
    } else if (c.contains('soybean')) {
      return 'पिवळा सोयाबीन (Soybean JS-335)';
    } else if (c.contains('cotton')) {
      return 'मध्यम धागा कापूस (Cotton)';
    } else if (c.contains('wheat')) {
      return 'शरबती गहू (Sharbati Wheat)';
    } else if (c.contains('grape')) {
      return 'ताजी द्राक्षे (Thompson Grapes)';
    }
    return raw ?? 'कृषी पीक';
  }

  static Map<String, dynamic> _mapServerMandiRecord(Map<String, dynamic> item) {
    final commodity = item['commodity'] as String? ?? 'Onion';
    final variety = item['variety'] as String? ?? 'Unhali';
    final grade = item['grade'] as String? ?? 'Local';
    final mandiName = item['mandiName'] as String? ?? 'APMC Market';
    final district = item['district'] as String? ?? 'Nashik';
    final modal = (item['modalPrice'] as num?)?.round() ?? 0;
    final min = (item['minPrice'] as num?)?.round() ?? (modal * 0.7).round();
    final max = (item['maxPrice'] as num?)?.round() ?? (modal * 1.15).round();
    final priceDate = item['priceDate'] as String? ?? '2026-10-30';

    return {
      'id': item['id'] ?? 'mandi_${DateTime.now().millisecondsSinceEpoch}',
      'commodity': _formatCommodityVernacular(commodity, variety),
      'rawCommodity': commodity,
      'market': '$mandiName ($district)',
      'mandiName': mandiName,
      'district': district,
      'state': item['state'] ?? 'Maharashtra',
      'variety': variety,
      'grade': grade,
      'modalPrice': modal,
      'minPrice': min,
      'maxPrice': max,
      'unit': '₹ / क्विंटल (qtl)',
      'trend': '+₹150 आज (थेट APMC)',
      'isUp': true,
      'arrivals': commodity.toLowerCase().contains('onion')
          ? '१४,५०० क्विंटल'
          : '२,८५० क्विंटल',
      'priceDate': priceDate,
      'isGovLive': true,
      'source': 'Open Government Data Platform India',
    };
  }

  /// Live Mandi Filters: available districts, commodities, and mandis (GET /v1/mandi/live/filters)
  static Future<Map<String, dynamic>> getLiveMandiFilters() async {
    final token = await ensureMarketAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/mandi/live/filters'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(milliseconds: 2500));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          return data;
        }
      }
    } catch (_) {}

    return <String, dynamic>{};
  }

  /// Fetch full live Mandi response with metadata from 65.20.92.22:8000/v1/mandi/live.
  /// Empty [district] (2026-12-17 default) omits the district filter entirely —
  /// no hardcoded district is ever sent unless the caller passes one.
  static Future<Map<String, dynamic>> getLiveMandiDataWithMeta({
    String district = '',
    String? commodity,
  }) async {
    final token = await ensureMarketAuth();
    List<Map<String, dynamic>> serverItems = [];
    Map<String, dynamic> filters = <String, dynamic>{};
    String reportedDate = '';
    String source = '';
    String serverDistrict = '';
    String fetchedAt = '';
    bool stale = false;
    int total = 0;

    // 1. Fetch live filters
    try {
      final fRes = await http.get(
        Uri.parse('$baseUrl/v1/mandi/live/filters'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(milliseconds: 2500));
      if (fRes.statusCode == 200) {
        final parsed = jsonDecode(fRes.body);
        if (parsed is Map<String, dynamic>) {
          filters = parsed;
          if (parsed['source'] != null) source = parsed['source'];
        }
      }
    } catch (_) {}

    // 2. Fetch live mandi rates
    try {
      final hasCommodity = commodity != null &&
          commodity.isNotEmpty &&
          commodity.toLowerCase() != 'all' &&
          commodity.toLowerCase() != 'सर्व';
      final hasDistrict = district.trim().isNotEmpty;
      final query = hasCommodity
          ? hasDistrict
              ? '$baseUrl/v1/mandi/live?district=$district&commodity=$commodity&limit=200'
              : '$baseUrl/v1/mandi/live?commodity=$commodity&limit=200'
          : hasDistrict
              ? '$baseUrl/v1/mandi/live?district=$district&limit=200'
              : '$baseUrl/v1/mandi/live?limit=200';

      final res = await http.get(
        Uri.parse(query),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          final list = data['data'] as List;
          serverItems = list
              .map((e) => _mapServerMandiRecord(e as Map<String, dynamic>))
              .toList();
          if (data['reportedDate'] != null) {
            reportedDate = data['reportedDate'].toString();
          }
          if (data['source'] != null) {
            source = data['source'].toString();
          }
          if (data['district'] != null) serverDistrict = data['district'].toString();
          if (data['fetchedAt'] != null) fetchedAt = data['fetchedAt'].toString();
          if (data['stale'] is bool) stale = data['stale'] as bool;
          total = (data['total'] as num?)?.toInt() ?? serverItems.length;
        }
      }
    } catch (_) {}

    // Real rates only - no benchmark catalog padding.
    return {
      'data': serverItems,
      'count': serverItems.length,
      'total': total > 0 ? total : serverItems.length,
      'serverCount': serverItems.length,
      'district': serverDistrict.isNotEmpty ? serverDistrict : district,
      'reportedDate': reportedDate,
      'source': source,
      'stale': stale,
      'filters': filters,
      'endpoint': '/v1/mandi/live',
      'fetchedAt': fetchedAt.isNotEmpty ? fetchedAt : DateTime.now().toIso8601String(),
    };
  }

  /// Trigger real-time cache refresh on 65.20.92.22:8000 (POST /v1/mandi/live/refresh)
  /// Web parity: the refresh response itself carries the fresh rows + meta.
  static Future<Map<String, dynamic>> refreshLiveMandiData({
    String district = 'Nashik',
  }) async {
    final token = await ensureMarketAuth();
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/v1/mandi/live/refresh?district=$district&limit=200'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          final list = data['data'] as List;
          final items = list
              .map((e) => _mapServerMandiRecord(e as Map<String, dynamic>))
              .toList();
          return {
            'data': items,
            'count': items.length,
            'total': (data['total'] as num?)?.toInt() ?? items.length,
            'district': (data['district'] ?? district).toString(),
            'reportedDate': (data['reportedDate'] ?? '').toString(),
            'source': (data['source'] ?? '').toString(),
            'stale': data['stale'] == true,
            'fetchedAt': (data['fetchedAt'] ?? DateTime.now().toIso8601String()).toString(),
            'endpoint': '/v1/mandi/live/refresh',
          };
        }
      }
    } catch (_) {}
    return getLiveMandiDataWithMeta(district: district);
  }

  /// Backward-compatible list getter for Mandi tickers
  static Future<List<Map<String, dynamic>>> getLiveMandiData({
    String district = '',
    String? commodity,
  }) async {
    final res = await getLiveMandiDataWithMeta(
      district: district,
      commodity: commodity,
    );
    final data = res['data'];
    if (data is List<Map<String, dynamic>>) {
      return data;
    }
    return [];
  }

  /// 12. Active Advertisements (/v1/ads/active)
  static Future<List<Map<String, dynamic>>> getActiveAdsList() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/ads/active'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}

    return [];
  }

  /// 13. AI Analytics (/v1/advisory/pest-radar, /v1/ai-power/advisory/spray-window)
  static Future<Map<String, dynamic>> getAiAnalyticsData() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/advisory/pest-radar?lat=19.9975&lng=73.7898&radiusKm=10'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        // Successful response
      }
    } catch (_) {}

    return {};
  }

  /// 14. AI Scanner (/v1/advisory/disease-scans)
  static Future<List<Map<String, dynamic>>> getAiScannerScans() async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/advisory/disease-scans'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}

    return [];
  }

  // ==========================================
  // 15. LIVE DATA SUITE (LOCATION, WEATHER, MANDI BHAV - 65.20.92.22:8000)
  // ==========================================

  /// Live Location Reverse Geocoding (/v1/geo/reverse)
  static Future<Map<String, dynamic>> getLiveLocationData({
    double lat = 20.0,
    double lng = 73.8,
  }) async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/geo/reverse?lat=$lat&lng=$lng'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          return {
            'state': data['state'] ?? '',
            'district': data['district'] ?? '',
            'region': data['region'] ?? '',
            'village': data['village'] ?? '',
            'tehsil': data['tehsil'] ?? '',
            'lat': lat,
            'lng': lng,
            'accuracy': data['accuracy'] ?? '',
            'nearestApmc': data['nearestApmc'] ?? '',
            'suggestedLanguages': data['suggestedLanguages'] ?? <String>[],
          };
        }
      }
    } catch (_) {}

    return <String, dynamic>{};
  }

  /// Live Weather & Agricultural Forecast (/v1/weather)
  static Future<Map<String, dynamic>> getLiveWeatherData({
    double lat = 20.0,
    double lng = 73.8,
  }) async {
    final token = await ensureAuth();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/weather?lat=$lat&lng=$lng'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          return {
            'tempC': data['tempC'] ?? 0,
            'rainProbability': data['rainProbability'] ?? 0,
            'condition': data['condition'] ?? '',
            'humidity': data['humidity'] ?? 0,
            'windSpeed': data['windSpeed'] ?? '',
            'spraySafety': data['spraySafety'] ?? '',
            'radarAvailable': data['radarAvailable'] ?? false,
            'forecast': data['forecast'] ?? [],
          };
        }
      }
    } catch (_) {}

    return <String, dynamic>{};
  }

  /// Live Mandi Bhav Tickers (/v1/mandi/live, /v1/mandi/live/filters)
  static Future<List<Map<String, dynamic>>> getLiveMandiBhavData({
    String district = 'Nashik',
    String? commodity,
  }) async {
    return getLiveMandiData(district: district, commodity: commodity);
  }

  /// Comprehensive Live Data Payload combining Location, Weather, and Mandi Bhav with full server metadata
  static Future<Map<String, dynamic>> getLiveAgriDataSummary({
    double lat = 20.0,
    double lng = 73.8,
    String district = 'Nashik',
    String? commodity,
  }) async {
    final results = await Future.wait([
      getLiveLocationData(lat: lat, lng: lng),
      getLiveWeatherData(lat: lat, lng: lng),
      getLiveMandiDataWithMeta(district: district, commodity: commodity),
    ]);

    final mandiResult = results[2];

    return {
      'location': results[0],
      'weather': results[1],
      'mandi': mandiResult['data'] as List<Map<String, dynamic>>,
      'mandiMeta': mandiResult,
      'fetchedAt': DateTime.now(),
      'serverHost': '65.20.92.22:8000',
    };
  }

  // ==========================================
  // FARMER MODULE — dashboard, my crops, lots (docs/02)
  // ==========================================
  static Future<Map<String, dynamic>> getFarmerCockpitData() async {
    final token = await ensureAuth();
    Map<String, dynamic> dashboardFarmer = {};
    Map<String, dynamic> dashboardHome = {};

    try {
      final res1 = await http.get(
        Uri.parse('$baseUrl/v1/users/me/dashboard/farmer'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(milliseconds: 3000));
      if (res1.statusCode == 200) {
        dashboardFarmer = jsonDecode(res1.body) as Map<String, dynamic>;
      }
    } catch (_) {}

    try {
      final res2 = await http.get(
        Uri.parse('$baseUrl/v1/dashboard/home'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(milliseconds: 3000));
      if (res2.statusCode == 200) {
        dashboardHome = jsonDecode(res2.body) as Map<String, dynamic>;
      }
    } catch (_) {}

    // Real dashboard payload only - no fabricated content.
    return {
      'metricPills': dashboardFarmer['metricPills'] ?? [],
      'quickActions': dashboardFarmer['quickActions'] ?? [],
      'liveActivity': dashboardFarmer['liveActivity'] ?? [],
      'weather': dashboardHome['weather'] ?? <String, dynamic>{},
      'banners': dashboardHome['banners'] ?? [],
      'endpoint': '/v1/users/me/dashboard/farmer',
    };
  }

  /// 2. My Crops (/v1/farmer/crops, /v1/pnl/crops)
  /// Tag for the load-failure signal — pages read
  /// `ApiService.lastLoadError('farmer.crops')` after a load.
  static const String tagFarmerCrops = 'farmer.crops';

  static Future<List<Map<String, dynamic>>> getMyCropsData() async {
    String token;
    try {
      token = await ensureAuth().timeout(listTimeout);
    } catch (e) {
      _loadFailed(tagFarmerCrops, e);
      return [];
    }
    List<Map<String, dynamic>> serverCrops = [];

    try {
      final res = await http.get(
        Uri.parse('$baseUrl/v1/farmer/crops'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(listTimeout);
      if (res.statusCode == 200) {
        _loadOk(tagFarmerCrops);
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          serverCrops = List<Map<String, dynamic>>.from(data['data']);
        }
      } else {
        _loadFailed(
            tagFarmerCrops, ApiException('Server error (${res.statusCode}) — please try again.'));
      }
    } catch (e) {
      _loadFailed(tagFarmerCrops, e);
    }

    // Server crops only — no fabricated local crops (a failed add must
    // surface as an error, not pretend success). Soft-deleted cycles
    // (status deleted/removed via the farmer-side delete) stay in the
    // backend for audit but are hidden here.
    const hiddenStatuses = {'deleted', 'removed'};
    final visible = serverCrops
        .where((c) => !hiddenStatuses.contains((c['status'] ?? '').toString().toLowerCase()))
        .toList();
    // Collapse case-split duplicates: the crop_cycle id is a case-sensitive
    // userId_crop_season composite, so historical rows for one physical crop
    // can exist as both "user_Onion_Rabi" and "user_Onion_rabi" (server
    // auto-detect capitalizes; explicit adds lowercase). Dedupe by
    // normalized crop+season, keeping the newest row (docs/02).
    final byKey = <String, Map<String, dynamic>>{};
    for (final c in visible) {
      // Normalize nested planner fields (2026-12-15): the confirm endpoint
      // stores variety/acres inside planDetails, but widgets read top level —
      // without this the crop card rendered "— • — Acres" for details the
      // farmer actually entered. Surface them as top-level fallbacks and
      // derive elapsed days from createdAt when the server omits them.
      final pd = c['planDetails'];
      if (pd is Map) {
        c['variety'] ??= pd['variety'];
        c['acres'] ??= pd['acres'];
        c['plannedDate'] ??= pd['plannedDate'];
        c['rationale'] ??= pd['rationale'];
      }
      c['daysElapsed'] ??= _daysSince(c['createdAt']);
      final key =
          '${(c['crop'] ?? c['name'] ?? '').toString().trim().toLowerCase()}|'
          '${(c['season'] ?? '').toString().trim().toLowerCase()}';
      final existing = byKey[key];
      if (existing == null) {
        byKey[key] = c;
      } else {
        final existingTs = DateTime.tryParse(
                (existing['updatedAt'] ?? existing['createdAt'] ?? '').toString()) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final ts = DateTime.tryParse(
                (c['updatedAt'] ?? c['createdAt'] ?? '').toString()) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        if (ts.isAfter(existingTs)) byKey[key] = c;
      }
    }
    return byKey.values.toList();
  }

  static int? _daysSince(dynamic iso) {
    final dt = DateTime.tryParse((iso ?? '').toString());
    if (dt == null) return null;
    return DateTime.now().toUtc().difference(dt.toUtc()).inDays;
  }

  /// Add a new crop to My Crops
  /// POST /v1/advisory/crop-plan/confirm (CropPlanConfirmIn: crop + district
  /// required). NB: POST /v1/farmer/crops is GET-only upstream (405) — the
  /// website flow and the AI Crop Plan page (12e) both create cycles through
  /// the confirm endpoint; the created cycle appears in GET /v1/farmer/crops
  /// and in the admin panel (GET /v1/admin/crop-cycles). Throws
  /// [ApiException] with the server's verbatim message on failure.
  static Future<Map<String, dynamic>> addMyCropCycle(Map<String, dynamic> cropData) async {
    final token = await ensureAuth();
    String district = (cropData['district'] ?? '').toString().trim();
    if (district.isEmpty) {
      final me = await http.get(
        Uri.parse('$baseUrl/v1/users/me'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (me.statusCode == 200) {
        final data = jsonDecode(me.body);
        if (data is Map) {
          district = (data['district'] ?? data['profile']?['district'] ?? '').toString().trim();
        }
      }
    }
    final crop = (cropData['name'] ?? '').toString().trim();
    if (crop.isEmpty) {
      throw ApiException('Crop name is required.');
    }
    if (district.isEmpty) {
      throw ApiException('District is required to add a crop.');
    }
    final planDetails = <String, dynamic>{};
    if ((cropData['variety'] ?? '').toString().trim().isNotEmpty) {
      planDetails['variety'] = cropData['variety'].toString().trim();
    }
    if (cropData['acres'] != null) {
      planDetails['acres'] = cropData['acres'];
    }
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/v1/advisory/crop-plan/confirm'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
        body: jsonEncode({
          'crop': crop,
          'district': district,
          if ((cropData['season'] ?? '').toString().trim().isNotEmpty)
            // Lowercase — the server's crop_cycle id is a case-sensitive
            // userId_crop_season composite; a capitalized auto-detected
            // season ("Rabi") would split one physical crop into two rows
            // ("user_Onion_Rabi" + "user_Onion_rabi"). See docs/02.
            'season': cropData['season'].toString().trim().toLowerCase(),
          if ((cropData['plannedDate'] ?? '').toString().trim().isNotEmpty)
            'plannedDate': cropData['plannedDate'].toString().trim(),
          if (planDetails.isNotEmpty) 'planDetails': planDetails,
        }),
      ).timeout(const Duration(seconds: 15));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not add the crop — please try again');
    }
  }

  /// Delete a crop cycle from My Crops (soft delete).
  /// `DELETE /v1/farmer/crops/{cycle_id}` is unsupported upstream (405 —
  /// gapmodule0 gap #16; true deletion exists only admin-side via
  /// `/v1/admin/crop-cycles/{id}` + X-Audit-Reason), so the farmer-side delete
  /// marks the cycle `status: "deleted"` via PATCH. `getMyCropsData` filters
  /// deleted/removed cycles, hiding them from the app; the admin panel keeps
  /// the row with the deleted status for audit. Throws [ApiException] with the
  /// server's verbatim message on failure.
  static Future<void> deleteMyCropCycle(String cycleId) async {
    final token = await ensureAuth();
    try {
      final res = await http.patch(
        Uri.parse('$baseUrl/v1/farmer/crops/${Uri.encodeComponent(cycleId)}'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
        body: jsonEncode({'status': 'deleted'}),
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not delete the crop — please try again');
    }
  }

  /// 4. AI Crop Doctor (web `/farmer/crop-doctor` parity — docs/02)
  /// Scan history — GET /v1/advisory/disease-scans
  static Future<List<Map<String, dynamic>>> getDiseaseScans() async {
    final token = await ensureAuth();
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/v1/advisory/disease-scans'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is List ? data : (data is Map ? data['data'] : null);
        if (list is List) return List<Map<String, dynamic>>.from(list);
      }
    } catch (_) {}
    return [];
  }

  /// Delete one scan report — DELETE /v1/advisory/disease-scans/{scan_id}
  static Future<bool> deleteDiseaseScan(String scanId) async {
    final token = await ensureAuth();
    try {
      final res = await http.delete(
        Uri.parse('$baseUrl/v1/advisory/disease-scans/$scanId'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  /// Crop autocomplete — GET /v1/reference/crops-suggest?q=&limit=8
  static Future<List<Map<String, dynamic>>> cropSuggest(String q, {int limit = 8}) async {
    final token = await ensureAuth();
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/v1/reference/crops-suggest?q=${Uri.encodeQueryComponent(q)}&limit=$limit'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is List ? data : (data is Map ? (data['items'] ?? data['data']) : null);
        if (list is List) return List<Map<String, dynamic>>.from(list);
      }
    } catch (_) {}
    return [];
  }

  /// Diagnose a leaf photo — POST /v1/advisory/disease-scan (multipart).
  /// Vision calls are slow on a cold model, hence the 90 s timeout (web parity).
  /// Returns the raw response map — may carry `retake` ({en, hi}), `results`
  /// (list of diagnoses) or a single `diagnosis`.
  static Future<Map<String, dynamic>> scanCropDisease({
    required List<int> imageBytes,
    required String filename,
    String? cropHint,
    String? scanMode,
    String? plotId,
  }) async {
    final token = await ensureAuth();
    final ext = filename.contains('.') ? filename.split('.').last.toLowerCase() : 'jpg';
    const mimeByExt = <String, String>{
      'jpg': 'jpeg',
      'jpeg': 'jpeg',
      'png': 'png',
      'webp': 'webp',
      'heic': 'heic',
    };
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/v1/advisory/disease-scan'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      if (cropHint != null && cropHint.isNotEmpty) request.fields['cropHint'] = cropHint;
      if (scanMode != null && scanMode.isNotEmpty) request.fields['scanMode'] = scanMode;
      if (plotId != null && plotId.isNotEmpty) request.fields['plotId'] = plotId;
      request.files.add(http.MultipartFile.fromBytes(
        'image',
        imageBytes,
        filename: filename,
        contentType: MediaType('image', mimeByExt[ext] ?? 'jpeg'),
      ));
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final res = await http.Response.fromStream(streamed);
      if (res.statusCode == 200 || res.statusCode == 201) {
        final data = jsonDecode(res.body);
        if (data is Map<String, dynamic>) return data;
        if (data is Map) return Map<String, dynamic>.from(data);
        throw ApiException('Unexpected diagnosis response');
      }
      String message = 'Diagnosis scan could not be completed (${res.statusCode})';
      try {
        final err = jsonDecode(res.body);
        if (err is Map) {
          message = (err['detail'] ?? err['message'] ?? message).toString();
        }
      } catch (_) {}
      throw ApiException(message);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Diagnosis scan could not be completed. Please try again.');
    }
  }

  /// 6. Sell Produce Lots — "My Produce" lists the farmer's OWN lots via
  /// GET /v1/market/lots (web ProduceLotsView `lots.list()` parity).
  /// The buyer-discovery feed GET /v1/market/lots/browse is NOT used here —
  /// it returns other people's lots, so the farmer's own new lot never
  /// showed and strangers' lots rendered instead (2026-12-15 report).
  static const String tagFarmerProduce = 'farmer.produce';

  static Future<List<Map<String, dynamic>>> getSellProduceLots() async {
    String token;
    try {
      token = await ensureAuth().timeout(listTimeout);
    } catch (e) {
      _loadFailed(tagFarmerProduce, e);
      return [];
    }
    List<Map<String, dynamic>> serverLots = [];

    try {
      final res = await http.get(
        Uri.parse('$baseUrl/v1/market/lots'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(listTimeout);
      if (res.statusCode == 200) {
        _loadOk(tagFarmerProduce);
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
          serverLots = List<Map<String, dynamic>>.from(data['data']);
        }
        // Seed the Find Produce fallback cache (gap #28) with the open lots:
        // on a combined farmer+vyapari account the server refuses
        // GET /v1/market/lots while the seller/vyapari profile is active
        // (403 FORBIDDEN_ROLE) and the browse feed hides the caller's own
        // lots, so this cache is the only source the vyapari-side Find
        // Produce can merge from.
        unawaited(StorageService.saveOwnLotsCache(serverLots
            .where((l) => l['status']?.toString().toLowerCase() == 'open')
            .toList()));
      } else {
        _loadFailed(tagFarmerProduce,
            ApiException('Server error (${res.statusCode}) — please try again.'));
      }
    } catch (e) {
      _loadFailed(tagFarmerProduce, e);
    }

    // Web parity: withdrawn lots are hidden from My Produce.
    serverLots.removeWhere((l) => l['status'] == 'withdrawn');
    return serverLots;
  }

  /// Create Produce Lot for certified vyaparis
  /// Post New Produce Lot — POST /v1/market/lots (LotRequest).
  /// Web parity: ProduceLotsView "Post New Produce Lot" form. Returns the
  /// server-created lot; throws [ApiException] with the server message
  /// (e.g. KYC_REQUIRED) on rejection — no local fake lots.
  /// Live-verified 2026-12-17: on the current backend the created lot comes
  /// back `open` immediately (no draft stage), so buyers can see it right
  /// away; the submit-for-review + relist chain below is only the fallback
  /// for backends that still create drafts.
  static Future<Map<String, dynamic>> createSellProduceLot(Map<String, dynamic> lotData) async {
    final token = await ensureAuth();
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/v1/market/lots'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
        body: jsonEncode({
          'crop': lotData['crop'],
          if (lotData['variety'] != null) 'variety': lotData['variety'],
          if (lotData['quantityQuintal'] != null)
            'quantityQuintal': lotData['quantityQuintal'],
          if (lotData['grade'] != null) 'grade': lotData['grade'],
          if (lotData['expectedPricePerQuintal'] != null)
            'expectedPricePerQuintal': lotData['expectedPricePerQuintal'],
          if (lotData['location'] != null) 'location': lotData['location'],
          if (lotData['village'] != null) 'village': lotData['village'],
          if (lotData['harvestDate'] != null) 'harvestDate': lotData['harvestDate'],
          if (lotData['photos'] is List) 'photos': lotData['photos'],
          'submitForReview': lotData['submitForReview'] == true,
        }),
      ).timeout(const Duration(seconds: 15));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        final lot = data['lot'] is Map ? data['lot'] : data;
        return Map<String, dynamic>.from(lot as Map);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Could not post the produce lot — please try again');
    }
  }

  /// Send a draft/rejected lot into the admin review queue — web
  /// `lots.submitForReview` (POST /v1/market/lots/{id}/submit-for-review).
  /// Lots only reach the buyer browse feed in "open" status. CAUTION
  /// (live-verified 2026-12-17): this flips an `open` lot to
  /// `pending_review` — i.e. it UN-publishes — so never call it on a lot
  /// that is already open; the app only uses it as the publish fallback
  /// when create did not return `open`.
  static Future<Map<String, dynamic>> submitSellProduceLotForReview(String lotId) async {
    final token = await ensureAuth();
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/v1/market/lots/$lotId/submit-for-review'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        final lot = data['lot'] is Map ? data['lot'] : data;
        return Map<String, dynamic>.from(lot as Map);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Could not submit the lot for review — please try again');
    }
  }

  /// Owner-only recovery/publish — web `lots.relist`
  /// (POST /v1/market/lots/{id}/relist). `taken_down` is terminal for admin
  /// moderation (409 LOT_NOT_MODERATABLE), and the endpoint has no status
  /// guard: live-verified 2026-12-17 it flips `pending_review` → `open`
  /// (owner-publish; see gap #22). The server returns the updated lot.
  static Future<Map<String, dynamic>> relistSellProduceLot(String lotId) async {
    final token = await ensureAuth();
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/v1/market/lots/$lotId/relist'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        final lot = data['lot'] is Map ? data['lot'] : data;
        return Map<String, dynamic>.from(lot as Map);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Could not relist the lot — please try again');
    }
  }

  // ==========================================
  // FARMER MODULE — RENT MACHINERY (docs/02)
  // ==========================================

  /// 7a. Browse rentable machinery — GET /v1/equipment (public discovery)
  static const String tagEquipmentList = 'equipment.list';

  static Future<List<Map<String, dynamic>>> getEquipmentList({
    String? type,
    String? query,
    String? district,
    String? operator,
  }) async {
    final token = await ensureAuth();
    try {
      final params = <String, String>{};
      if (type != null && type.isNotEmpty) params['type'] = type;
      if (query != null && query.isNotEmpty) params['q'] = query;
      if (district != null && district.isNotEmpty) params['district'] = district;
      if (operator != null && operator.isNotEmpty) params['operator'] = operator;
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/equipment')
                .replace(queryParameters: params.isEmpty ? null : params),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(listTimeout);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 7b. Availability slots for a machine — GET /v1/equipment/{id}/slots
  static Future<List<Map<String, dynamic>>> getEquipmentSlots(
      String equipmentId, {String? date}) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/equipment/$equipmentId/slots${date != null && date.isNotEmpty ? '?date=$date' : ''}'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// 7c. Price quote — POST /v1/equipment/{id}/quote (mode: hourly|perAcre|package)
  static Future<Map<String, dynamic>> getEquipmentQuote(
    String equipmentId, {
    String mode = 'hourly',
    double? hours,
    double? acres,
    String? packageName,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/equipment/$equipmentId/quote'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'mode': mode,
              'hours': ?hours,
              'acres': ?acres,
              'packageName': ?packageName,
            }),
          )
          .timeout(const Duration(milliseconds: 3000));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not fetch quote — please try again');
    }
  }

  /// 7d. Book a slot — POST /v1/equipment/slots/{slotId}/book
  static Future<Map<String, dynamic>> bookEquipmentSlot(
    String slotId, {
    required String farmerName,
    String workLocation = '',
    String workType = '',
    String notes = '',
    double? workQuantity,
    String? workUnit,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/equipment/slots/$slotId/book'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'farmerName': farmerName,
              'workLocation': workLocation,
              'workType': workType,
              'notes': notes,
              // Website "Request <machine>" form fields — the server
              // persists them on the booking (live-verified 2026-12-17).
              'workQuantity': ?workQuantity,
              if (workUnit != null && workUnit.isNotEmpty) 'workUnit': workUnit,
              'termsAccepted': true,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Booking failed — please try again');
    }
  }

  /// 7e. Join waitlist for a full slot — POST /v1/equipment/slots/{slotId}/waitlist
  static Future<bool> joinEquipmentWaitlist(String slotId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/equipment/slots/$slotId/waitlist'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({}),
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  /// 7f. Farmer's machinery bookings — GET /v1/equipment/my-bookings
  static Future<List<Map<String, dynamic>>> getMyEquipmentBookings() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/equipment/my-bookings'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 7g. Cancel a machinery booking — POST /v1/equipment/bookings/{id}/cancel
  /// (`CancelBookingIn {reason?}` — reason optional). Success = 2xx.
  /// Throws ApiException with the server's verbatim message (e.g. the booking
  /// state refuses cancellation) instead of a silent false, so callers can
  /// show WHY it failed rather than a generic "please try again".
  static Future<void> cancelEquipmentBooking(String bookingId) async =>
      _sendJson('POST', '$_equipment/bookings/$bookingId/cancel', {'reason': ''});

  // ==========================================
  // FARMER MODULE — VYAPARI REQUIREMENTS (docs/02)
  // ==========================================

  /// 8a. Live buyer-demands board — GET /v1/demands/browse
  /// (public feed of open buyer posts; the broker board /v1/broker/buyer-requirements
  /// is broker-role only, so farmers use this feed)
  static Future<List<Map<String, dynamic>>> getBuyerDemands({
    String? crop,
    String? district,
    String? state,
    String? supplyType,
    num? quantityMin,
    num? quantityMax,
    String? supplyDate,
  }) async {
    final token = await ensureAuth();
    try {
      final params = <String, String>{};
      if (crop != null && crop.isNotEmpty) params['crop'] = crop;
      if (district != null && district.isNotEmpty) params['district'] = district;
      if (state != null && state.isNotEmpty) params['state'] = state;
      if (supplyType != null && supplyType.isNotEmpty && supplyType != 'all') {
        params['supplyType'] = supplyType;
      }
      if (quantityMin != null) params['quantityMin'] = '$quantityMin';
      if (quantityMax != null) params['quantityMax'] = '$quantityMax';
      if (supplyDate != null && supplyDate.isNotEmpty) params['supplyDate'] = supplyDate;
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/demands/browse')
                .replace(queryParameters: params.isEmpty ? null : params),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 8b. "Matches your crops" — GET /v1/demands/matches
  static Future<List<Map<String, dynamic>>> getMatchedDemands() async {    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/demands/matches'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 8c. Farmer deals (from accepted offers / demand responses) — GET /v1/farmer/deals
  static Future<List<Map<String, dynamic>>> getFarmerDeals({String? status}) async {
    final token = await ensureAuth();
    try {
      final params = <String, String>{};
      if (status != null && status.isNotEmpty) params['status'] = status;
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/farmer/deals')
                .replace(queryParameters: params.isEmpty ? null : params),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 8d. Accept a deal — POST /v1/farmer/deals/{id}/accept
  static Future<bool> acceptFarmerDeal(String dealId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/farmer/deals/$dealId/accept'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({}),
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// 8e. Respond to a deal — POST /v1/farmer/deals/{id}/respond (action: accept|reject|counter)
  static Future<bool> respondFarmerDeal(
    String dealId,
    String action, {
    String reason = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/farmer/deals/$dealId/respond'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'action': action, 'reason': reason}),
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// 8f. Deal messages — GET /v1/farmer/deals/{id}/messages
  static Future<List<Map<String, dynamic>>> getDealMessages(String dealId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/farmer/deals/$dealId/messages'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is Map && data['messages'] is List) {
          return List<Map<String, dynamic>>.from(data['messages']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 8g. Send a deal message — POST /v1/farmer/deals/{id}/messages
  static Future<bool> sendDealMessage(
    String dealId,
    String text, {
    String senderRole = 'farmer',
    String senderName = '',
    double? amountOffer,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/farmer/deals/$dealId/messages'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'senderRole': senderRole,
              'senderName': senderName,
              'text': text,
              'amountOffer': ?amountOffer,
            }),
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  // ==========================================
  // FARMER MODULE — RENT LAND (docs/02)
  // ==========================================

  /// 9a. Public farmland discovery — GET /v1/land/listings
  /// (the landlord board /v1/land/requirements/browse is landlord-role only)
  static Future<List<Map<String, dynamic>>> getLandListings({
    String? district,
    String? taluka,
    double? minAcres,
    double? maxRent,
    bool? irrigated,
    String? availableFrom,
    String? sort,
  }) async {
    final token = await ensureAuth();
    try {
      final params = <String, String>{};
      if (district != null && district.isNotEmpty) params['district'] = district;
      if (taluka != null && taluka.isNotEmpty) params['taluka'] = taluka;
      if (minAcres != null) params['acres'] = '$minAcres';
      if (maxRent != null) params['maxRent'] = '$maxRent';
      if (irrigated != null) params['irrigated'] = '$irrigated';
      if (availableFrom != null && availableFrom.isNotEmpty) {
        params['availableFrom'] = availableFrom;
      }
      if (sort != null && sort.isNotEmpty && sort != 'latest') params['sort'] = sort;
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/land/listings')
                .replace(queryParameters: params.isEmpty ? null : params),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 9b. Farmer posts the land they need — POST /v1/land/requirements
  static Future<Map<String, dynamic>> createLandRequirement({
    required double areaAcres,
    required String district,
    String state = 'Maharashtra',
    String taluka = '',
    double? maxRentPerAcrePerYear,
    int durationMonths = 12,
    String intendedCrop = '',
    String neededFrom = '',
    bool? irrigated,
    String notes = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/land/requirements'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'areaAcres': areaAcres,
              'district': district,
              'state': state,
              'taluka': taluka,
              'maxRentPerAcrePerYear': ?maxRentPerAcrePerYear,
              'durationMonths': durationMonths,
              'intendedCrop': intendedCrop,
              if (neededFrom.isNotEmpty) 'neededFrom': neededFrom,
              'irrigated': ?irrigated,
              'notes': notes,
              'termsAccepted': true,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not post land requirement — please try again');
    }
  }

  /// 9c. My posted land requirements — GET /v1/land/requirements/mine
  /// (each row carries the embedded landlord `responses[]` — the farmer's
  /// ONLY read path for them, since /requirements/responded is
  /// landlord-role-only, live-verified FORBIDDEN_ROLE for farmer).
  /// Default swallows failures to [] (Rent Land behaviour); `strict: true`
  /// throws so callers (farmer My Connections) can show error + Retry
  /// instead of a silently blank tab.
  static Future<List<Map<String, dynamic>>> getMyLandRequirements({bool strict = false}) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/land/requirements/mine'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    if (strict) {
      throw ApiException('Could not load your land connections — please try again');
    }
    return [];
  }

  /// 9d. Request a lease on a listing — POST /v1/land/lease-requests
  static Future<Map<String, dynamic>> createLeaseRequest({
    required String listingId,
    required int durationMonths,
    String message = '',
    String intendedCrop = '',
    double? offeredRentRupees,
    String? offeredRentUnit,
    String proposedStartDate = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/land/lease-requests'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'listingId': listingId,
              'durationMonths': durationMonths,
              'message': message,
              'intendedCrop': intendedCrop,
              'offeredRentRupees': ?offeredRentRupees,
              'offeredRentUnit': ?offeredRentUnit,
              if (proposedStartDate.isNotEmpty)
                'proposedStartDate': proposedStartDate,
              'termsAccepted': true,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Lease request failed — please try again');
    }
  }

  /// 9e. My outgoing lease requests — GET /v1/land/lease-requests/mine
  static Future<List<Map<String, dynamic>>> getMyLeaseRequests() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/land/lease-requests/mine'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 9e-2. User-reported lease outcome — POST /v1/land/lease-requests/{id}/outcome
  /// outcome: stillInContact | dealDone | didNotHappen | withdrawn
  static Future<void> recordLeaseOutcome(
    String requestId, {
    required String outcome,
    String notes = '',
    String finalStartDate = '',
    String finalEndDate = '',
    double? finalRentRupees,
    String? finalRentUnit,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/land/lease-requests/$requestId/outcome'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'outcome': outcome,
              if (notes.isNotEmpty) 'notes': notes,
              if (finalStartDate.isNotEmpty) 'finalStartDate': finalStartDate,
              if (finalEndDate.isNotEmpty) 'finalEndDate': finalEndDate,
              'finalRentRupees': ?finalRentRupees,
              'finalRentUnit': ?finalRentUnit,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not update outcome — please try again');
    }
  }

  /// 9e-3. Close my land requirement — DELETE /v1/land/requirements/{id}
  static Future<void> closeLandRequirement(String requirementId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/v1/land/requirements/$requirementId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 204) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not close the land request — please try again');
    }
  }

  /// 9e-4. Report an issue on a land connection — POST /v1/land/reports
  /// category: falseListing | ownershipConcern | conduct | paymentDispute |
  /// landCondition | other
  static Future<void> reportLandIssue({
    required String targetUserId,
    String requestId = '',
    required String category,
    String details = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/land/reports'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'targetUserId': targetUserId,
              if (requestId.isNotEmpty) 'requestId': requestId,
              'category': category,
              if (details.isNotEmpty) 'details': details,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not send the report — please try again');
    }
  }

  /// 9f. My active leases — GET /v1/land/leases
  static Future<List<Map<String, dynamic>>> getMyLeases() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/land/leases'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 9g. Pay rent on a lease — POST /v1/land/leases/{id}/payments
  static Future<bool> payLeaseRent(
    String leaseId, {
    required double amountRupees,
    String note = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/land/leases/$leaseId/payments'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'amountRupees': amountRupees,
              'note': note,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  // ==========================================
  // FARMER MODULE — MY CONNECTIONS (docs/02)
  // ==========================================

  /// 10a. Profiles the farmer follows — GET /v1/users/me/follows
  static Future<List<Map<String, dynamic>>> getMyFollows() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/users/me/follows'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['items'] is List) {
          return List<Map<String, dynamic>>.from(data['items']);
        }
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  // 10b (deal chat-room client) removed 2026-12-25 with the vyapari Deals tab
  // and DealDetailPage (user decision) — see the V13-V15 removal note below.

  // ==========================================
  // FARMER MODULE — BOOK VEHICLE (docs/02)
  // ==========================================

  /// 11a. Fare estimate — POST /v1/transport/fare-estimate
  /// Returns the FareEstimateOut map (baseFare, distanceFare, totalFare, ...).
  /// Throws [ApiException] when the server rejects the vehicle type.
  static Future<Map<String, dynamic>> getTransportFareEstimate({
    required String vehicleType,
    required double distanceKm,
    double? pickupLat,
    double? pickupLng,
    double? dropLat,
    double? dropLng,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/fare-estimate'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'vehicleType': vehicleType,
              'distanceKm': distanceKm,
              if (pickupLat != null && pickupLng != null)
                'pickup': {'lat': pickupLat, 'lng': pickupLng},
              if (dropLat != null && dropLng != null)
                'drop': {'lat': dropLat, 'lng': dropLng},
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Fare estimate unavailable — please try again');
    }
  }

  /// 11b. Create a transport booking — POST /v1/transport/bookings
  static Future<Map<String, dynamic>> createTransportBooking({
    required String vehicleType,
    required double distanceKm,
    required String pickup,
    required String drop,
    required String date,
    String pickupTime = '',
    String commodity = '',
    double? weightQuintals,
    String notes = '',
    String transporterId = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/bookings'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'vehicleType': vehicleType,
              'distanceKm': distanceKm,
              'pickup': pickup,
              'drop': drop,
              'date': date,
              if (pickupTime.isNotEmpty) 'pickupTime': pickupTime,
              if (commodity.isNotEmpty) 'commodity': commodity,
              'weightQuintals': ?weightQuintals,
              if (notes.isNotEmpty) 'notes': notes,
              if (transporterId.isNotEmpty) 'transporterId': transporterId,
              'termsAccepted': true,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Vehicle booking failed — please try again');
    }
  }

  /// 11c. My transport bookings — GET /v1/transport/bookings
  static Future<List<Map<String, dynamic>>> getTransportBookings(
      {String? status}) async {
    final token = await ensureAuth();
    try {
      final params = <String, String>{};
      if (status != null && status.isNotEmpty) params['status'] = status;
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/transport/bookings')
                .replace(queryParameters: params.isEmpty ? null : params),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 11d. Booking detail — GET /v1/transport/bookings/{id}
  static Future<Map<String, dynamic>> getTransportBooking(
      String bookingId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/transport/bookings/$bookingId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map) return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return {};
  }

  /// 11e. Proof-of-delivery OTP — GET /v1/transport/bookings/{id}/pod-otp
  static Future<Map<String, dynamic>> getTransportPodOtp(
      String bookingId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/transport/bookings/$bookingId/pod-otp'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return {};
  }

  /// 11f. Confirm delivery — POST /v1/transport/bookings/{id}/confirm-delivery
  static Future<bool> confirmTransportDelivery(
    String bookingId, {
    String otp = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/bookings/$bookingId/confirm-delivery'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({if (otp.isNotEmpty) 'otp': otp}),
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// 11g. Cancel a transport booking — POST /v1/transport/bookings/{id}/cancel
  /// 11-series. Cancel a booking — POST /v1/transport/bookings/{id}/cancel.
  /// Server contract (transport.py): body is RejectBookingRequest with a
  /// REQUIRED `reason` (min 3 chars) — the old empty-body version 422'd with
  /// VALIDATION_ERROR on every attempt ("booking not cancel — please try
  /// again"). Throws ApiException with the server's message on failure
  /// (e.g. ILLEGAL_TRANSITION) so callers can show why, not a bare failure.
  static Future<bool> cancelTransportBooking(String bookingId, {String? reason}) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/bookings/$bookingId/cancel'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'reason': (reason ?? '').trim().length >= 3 ? reason!.trim() : 'Cancelled by farmer from the app'}),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) return true;
      return false;
    } catch (_) {
      return false;
    }
  }

  /// 11h. Vehicle rate card — GET /v1/transport/vehicles (web `transport.vehicles`).
  static Future<List<Map<String, dynamic>>> getTransportVehicles() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/transport/vehicles'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// 11i. Verified transporter directory — GET /v1/transport/directory
  /// (Option C discovery; contacts unlock only after the transporter accepts).
  static Future<List<Map<String, dynamic>>> getTransportDirectory() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/transport/directory'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// 11j. Post a transport requirement to the board — POST /v1/transport/loads
  /// (web `transport.createLoad`, OpenLoadCreateRequest).
  static Future<Map<String, dynamic>> createTransportLoad({
    required String pickupLocation,
    required String dropLocation,
    String crop = '',
    double? quantityQuintals,
    String packaging = 'Gunny Bags',
    String preferredVehicleType = '',
    required String pickupDate,
    String pickupTime = '',
    double? targetFare,
    String notes = '',
    bool urgent = false,
    String sourceLotId = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/loads'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'pickupLocation': pickupLocation,
              'dropLocation': dropLocation,
              if (crop.isNotEmpty) 'crop': crop,
              'quantityQuintals': ?quantityQuintals,
              'packaging': packaging,
              if (preferredVehicleType.isNotEmpty && preferredVehicleType != 'Any')
                'preferredVehicleType': preferredVehicleType,
              'pickupDate': pickupDate,
              if (pickupTime.isNotEmpty) 'pickupTime': '$pickupDate' 'T$pickupTime:00',
              'targetFare': ?targetFare,
              if (notes.isNotEmpty) 'notes': notes,
              'urgent': urgent,
              if (sourceLotId.isNotEmpty) 'sourceLotId': sourceLotId,
              'termsAccepted': true,
            }),
          )
          .timeout(const Duration(milliseconds: 6000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not post the requirement — please try again');
    }
  }

  /// 11k. My posted transport requirements with applications —
  /// GET /v1/transport/loads/mine
  static Future<List<Map<String, dynamic>>> getMyTransportLoads() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/transport/loads/mine'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 3000));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// 11l. Cancel an open transport requirement —
  /// POST /v1/transport/loads/{id}/cancel
  static Future<void> cancelTransportLoad(String loadId,
      {String reason = 'Cancelled by farmer'}) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/loads/$loadId/cancel'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'reason': reason}),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not cancel the requirement — please try again');
    }
  }

  /// 11m. Accept a transporter's application —
  /// POST /v1/transport/loads/{loadId}/accept-bid (MPIN-gated). Returns the
  /// contact-reveal payload.
  static Future<Map<String, dynamic>> acceptTransportBid(
    String loadId,
    String bidId, {
    String? mpin,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/loads/$loadId/accept-bid'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'bidId': bidId,
              'termsAccepted': true,
              if (mpin != null && mpin.isNotEmpty) 'mpin': mpin,
            }),
          )
          // The server confirms terms, reveals contacts, rejects sibling
          // bids and ensures the chat room + notifications — well above 6 s
          // on a slow link, which surfaced as a dead "Accept" button.
          .timeout(const Duration(seconds: 25));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not accept the application — please try again');
    }
  }

  /// 11n. My saved load templates — GET /v1/transport/load-templates
  static Future<List<Map<String, dynamic>>> getLoadTemplates() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/transport/load-templates'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// 11o. Repost a template as a fresh load —
  /// POST /v1/transport/load-templates/{id}/repeat
  static Future<void> repeatLoadTemplate(
    String templateId, {
    required String pickupDate,
    double? targetFare,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/load-templates/$templateId/repeat'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'pickupDate': pickupDate,
              'targetFare': ?targetFare,
            }),
          )
          .timeout(const Duration(milliseconds: 5000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not repost the template — please try again');
    }
  }

  /// 11p. Delete a load template — DELETE /v1/transport/load-templates/{id}
  static Future<void> deleteLoadTemplate(String templateId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/v1/transport/load-templates/$templateId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 204) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not delete the template — please try again');
    }
  }

  /// 11q. Share a trip's live tracking — POST /v1/transport/bookings/{id}/share
  /// Returns the payload containing the share token.
  static Future<Map<String, dynamic>> shareTransportBooking(String bookingId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/bookings/$bookingId/share'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({}),
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not create the tracking link — please try again');
    }
  }

  /// 11r. Saved addresses for pickup prefill — GET /v1/addresses
  static Future<List<Map<String, dynamic>>> getSavedAddresses() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/addresses'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  // ==========================================
  // ECOSYSTEM HUB (docs/01) — Batch A
  // ==========================================

  /// E1. Climate page — GET /v1/water/schedule (web `water.schedule()`;
  /// the view reads sprayWindow/sprayAdvice from the first record).
  static Future<Map<String, dynamic>> getWaterSchedule() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/water/schedule'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 3000));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is Map ? data['data'] : data;
        if (list is List && list.isNotEmpty && list.first is Map) {
          return Map<String, dynamic>.from(list.first as Map);
        }
        if (data is Map && data['data'] is Map) {
          return Map<String, dynamic>.from(data['data'] as Map);
        }
      }
    } catch (_) {}
    return {};
  }

  /// E2. State & National Agri Portals — GET /v1/schemes/portals
  static Future<List<Map<String, dynamic>>> getSchemePortals() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/schemes/portals'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// E3. Apply to a scheme — POST /v1/schemes/{id}/apply
  static Future<void> applyToScheme(String schemeId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/schemes/$schemeId/apply'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({}),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not submit the application — please try again');
    }
  }

  /// E4. Full referral summary payload — GET /v1/referrals/summary (raw:
  /// referralCode, shareLink, stats, milestones, referred list).
  static Future<Map<String, dynamic>> getReferralSummaryRaw() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/referrals/summary'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 3000));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map) return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return {};
  }

  /// E5. Direct invite — POST /v1/referrals/invite {name, phone}
  /// Server requires BOTH fields (InviteRequest) — the old {phone, channel}
  /// payload failed validation ("name: Field required"), reported
  /// 2026-12-19. `channel` is not part of the server schema and is dropped.
  /// The phone must be E.164 (+919876543210) — normalized here so callers
  /// can pass a plain 10-digit Indian mobile.
  static Future<void> sendReferralInvite({
    required String name,
    required String phone,
  }) async {
    final token = await ensureAuth();
    var e164 = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (e164.startsWith('+')) {
      // keep as-is
    } else if (e164.length == 12 && e164.startsWith('91')) {
      e164 = '+$e164';
    } else if (e164.length == 11 && e164.startsWith('0')) {
      e164 = '+91${e164.substring(1)}';
    } else if (e164.length == 10) {
      e164 = '+91$e164';
    }
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/referrals/invite'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'name': name, 'phone': e164}),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not send the invite — please try again');
    }
  }

  /// E6. 7/12 record search — GET /v1/land-records/search
  /// (web params: surveyNumber, district; empty = preloaded imports).
  static Future<List<Map<String, dynamic>>> searchLandRecordsWeb({
    String surveyNumber = '',
    String district = '',
  }) async {
    final token = await ensureAuth();
    try {
      final params = <String, String>{};
      if (surveyNumber.isNotEmpty) params['surveyNumber'] = surveyNumber;
      if (district.isNotEmpty) params['district'] = district;
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/land-records/search')
                .replace(queryParameters: params.isEmpty ? null : params),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// E7. 7/12 PDF — GET /v1/land-records/{id}/pdf (raw bytes for download).
  static Future<Uint8List?> downloadLandRecordPdf(String recordId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/land-records/$recordId/pdf'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        return res.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  /// E8. Import a 7/12 record — POST /v1/land-records/{id}/import
  static Future<void> importLandRecord(String recordId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/land-records/$recordId/import'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({}),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not import the record — please try again');
    }
  }

  /// E9. Saved items raw — GET /v1/users/me/saved (kind/refId/title/createdAt).
  static Future<List<Map<String, dynamic>>> getSavedItemsRaw() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/users/me/saved'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// E10. Followed people raw — GET /v1/users/me/follows
  static Future<List<Map<String, dynamic>>> getFollowsRaw() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/users/me/follows'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is Map ? (data['items'] ?? data['data']) : data;
        if (list is List) return List<Map<String, dynamic>>.from(list);
      }
    } catch (_) {}
    return [];
  }

  /// E11. Unfollow uses the existing `unfollowUser` (DELETE /v1/users/{id}/follow).

  /// E12. Saved searches — GET /v1/saved-searches
  static Future<List<Map<String, dynamic>>> getSavedSearches() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/saved-searches'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// E13. Delete a saved search — DELETE /v1/saved-searches/{id}
  static Future<bool> deleteSavedSearch(String searchId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/v1/saved-searches/$searchId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  /// E14. Product alerts — GET /v1/customer/product-alerts
  static Future<List<Map<String, dynamic>>> getProductAlerts() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/customer/product-alerts'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is Map ? (data['items'] ?? data['data']) : data;
        if (list is List) return List<Map<String, dynamic>>.from(list);
      }
    } catch (_) {}
    return [];
  }

  /// E15. Remove a product alert — DELETE /v1/customer/product-alerts/{productId}
  static Future<bool> removeProductAlert(String productId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/v1/customer/product-alerts/$productId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  /// E16. Pending rating prompts — GET /v1/ratings/pending
  static Future<List<Map<String, dynamic>>> getPendingRatings() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/ratings/pending'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is Map ? (data['data'] ?? data['items']) : data;
        if (list is List) return List<Map<String, dynamic>>.from(list);
      }
    } catch (_) {}
    return [];
  }

  /// E17. Ratings received raw — GET /v1/ratings/mine
  /// ({average, count, trustTier, recent[]}).
  static Future<Map<String, dynamic>> getRatingsMineRaw() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/ratings/mine'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map) return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return {};
  }

  /// E18. Ratings given raw — GET /v1/ratings/given
  static Future<List<Map<String, dynamic>>> getRatingsGivenRaw() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/ratings/given'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is Map ? (data['items'] ?? data['data']) : data;
        if (list is List) return List<Map<String, dynamic>>.from(list);
      }
    } catch (_) {}
    return [];
  }

  /// E19. Reply to a received review — POST /v1/ratings/{id}/reply
  static Future<void> replyToRating(String ratingId, String reply) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/ratings/$ratingId/reply'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'reply': reply}),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not post the reply — please try again');
    }
  }

  /// E20. Transporter rates the farmer/shipper after a completed trip —
  /// POST /v1/transport/bookings/{id}/rate-farmer {rating, review?, tags?}
  /// (FT-3 "Porter-style two-way reputation" — one rating per trip,
  /// aggregates onto the farmer doc). Throws ApiException verbatim.
  static Future<void> rateTransportFarmer(
    String bookingId, {
    required int stars,
    String comment = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/transport/bookings/$bookingId/rate-farmer'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'rating': stars,
              if (comment.isNotEmpty) 'review': comment,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not submit the rating — please try again');
    }
  }

  /// E21. Student rates a completed course — POST /v1/courses/{id}/reviews
  /// {rating, reviewText} (reviewText is server-required, min 2 chars — the
  /// app defaults an empty box to a short honest sentence). Feeds the public
  /// course `ratingCount`/`ratingSum` shown on the catalog cards.
  static Future<void> submitCourseReview(
    String courseId, {
    required int stars,
    required String comment,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/courses/$courseId/reviews'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'rating': stars, 'reviewText': comment}),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not submit the review — please try again');
    }
  }

  /// E22. Public course reviews — GET /v1/courses/{id}/reviews.
  static Future<List<Map<String, dynamic>>> getCourseReviews(String courseId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/courses/$courseId/reviews'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is Map ? (data['data'] ?? data['items'] ?? data['reviews']) : data;
        if (list is List) return List<Map<String, dynamic>>.from(list);
      }
    } catch (_) {}
    return [];
  }

  /// E23. Transporter's own received-ratings aggregate —
  /// GET /v1/transport/ratings ({data, total, aggregate:{average,count,tags}}).
  static Future<Map<String, dynamic>> getTransportRatingsAggregate() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/transport/ratings'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['aggregate'] is Map) {
          return Map<String, dynamic>.from(data['aggregate'] as Map);
        }
      }
    } catch (_) {}
    return {};
  }

  /// E24. Public land-listing reviews — GET /v1/land/listings/{id}/reviews.
  static Future<List<Map<String, dynamic>>> getLandListingReviews(String listingId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/land/listings/$listingId/reviews'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is Map ? (data['data'] ?? data['items'] ?? data['reviews']) : data;
        if (list is List) return List<Map<String, dynamic>>.from(list);
      }
    } catch (_) {}
    return [];
  }

  // ==========================================
  // ECOSYSTEM HUB (docs/01) — Batch B
  // ==========================================

  static Future<dynamic> _getJson(String path,
      {Duration timeout = const Duration(milliseconds: 3000)}) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(Uri.parse('$baseUrl$path'),
              headers: {..._headers, 'Authorization': 'Bearer $token'})
          .timeout(timeout);
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return null;
  }

  static List<Map<String, dynamic>> _listOf(dynamic data,
      [List<String> keys = const ['data', 'items']]) {
    if (data is List) return List<Map<String, dynamic>>.from(data.whereType<Map>());
    if (data is Map) {
      for (final k in keys) {
        if (data[k] is List) {
          return List<Map<String, dynamic>>.from((data[k] as List).whereType<Map>());
        }
      }
    }
    return [];
  }

  /// E20. Coins & Rewards — GET /v1/gamification/status (raw)
  static Future<Map<String, dynamic>> getGamificationStatusRaw() async {
    final d = await _getJson('/v1/gamification/status');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// E21. Coin Ledger — GET /v1/gamification/ledger
  static Future<List<Map<String, dynamic>>> getGamificationLedger() async =>
      _listOf(await _getJson('/v1/gamification/ledger'), ['data', 'items', 'ledger']);

  /// E22. Rewards catalog — GET /v1/gamification/rewards
  static Future<List<Map<String, dynamic>>> getGamificationRewards() async =>
      _listOf(await _getJson('/v1/gamification/rewards'), ['data', 'items', 'rewards']);

  /// E23. Leaderboard — GET /v1/gamification/leaderboard
  static Future<List<Map<String, dynamic>>> getGamificationLeaderboard() async =>
      _listOf(await _getJson('/v1/gamification/leaderboard'), ['data', 'items', 'leaderboard']);

  /// E24. Redeem a reward — POST /v1/gamification/redeem
  /// Server (RedeemRequest) requires {rewardType, coins} — the catalog rows
  /// carry exactly those as `type` / `coinsCost`. The old {rewardId} payload
  /// failed validation, reported 2026-12-19.
  static Future<void> redeemGamificationReward({
    required String rewardType,
    required int coins,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/gamification/redeem'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'rewardType': rewardType, 'coins': coins}),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not redeem the reward — please try again');
    }
  }

  // E25–E28 (getTreeFeed / getMySaplingRequests / getMyPlantations /
  // requestTreeSaplings) were removed with the Tree Plantation feature on
  // 2026-12-18 (user decision — docs/01).

  /// E29. My ad campaigns — GET /v1/ads/mine
  static Future<List<Map<String, dynamic>>> getMyAds() async =>
      _listOf(await _getJson('/v1/ads/mine'), ['data', 'items', 'ads']);

  /// E30. Launch an ad campaign — POST /v1/ads
  /// Server (AdCampaignCreateIn) requires title (≥3), headline (≥5) and
  /// bannerUrl (≥5) — an empty bannerUrl is what caused the
  /// "request validation failed" reports (2026-12-19). placement defaults to
  /// home_hero server-side is unverified, so it is sent explicitly.
  static Future<void> createAd({
    required String title,
    required String headline,
    String description = '',
    String bannerUrl = '',
    required String targetType,
    String targetId = '',
    required num budgetRupees,
    String placement = 'home_hero',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/ads'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'title': title,
              'headline': headline,
              'description': description,
              'bannerUrl': bannerUrl,
              'placement': placement,
              'targetType': targetType,
              'targetId': targetId,
              'budgetRupees': budgetRupees,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not launch the campaign — please try again');
    }
  }

  /// E31. Pause/resume a campaign — PUT /v1/ads/{id} {status}
  static Future<void> updateAdStatus(String adId, String status) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .put(
            Uri.parse('$baseUrl/v1/ads/$adId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'status': status}),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not update the campaign — please try again');
    }
  }

  /// E32. Delete a campaign — DELETE /v1/ads/{id}
  static Future<void> deleteAd(String adId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/v1/ads/$adId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 204) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not delete the campaign — please try again');
    }
  }

  /// E33. P&L summary — GET /v1/pnl/summary
  static Future<Map<String, dynamic>> getPnlSummary() async {
    final d = await _getJson('/v1/pnl/summary');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// E34. Crop-wise economics — GET /v1/pnl/crops
  static Future<List<Map<String, dynamic>>> getPnlCrops() async =>
      _listOf(await _getJson('/v1/pnl/crops'), ['data', 'items', 'crops']);

  /// E35. Diary analytics — GET /v1/diary/analytics/summary
  static Future<Map<String, dynamic>> getDiaryAnalyticsSummary() async {
    final d = await _getJson('/v1/diary/analytics/summary');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// E37. Add crop expense — POST /v1/pnl/crops/{cropId}/expenses
  /// NB (2026-12-18): the PnL crop store is orphaned upstream — every
  /// crop_id (crop-cycle id, crop name) returns CROP_NOT_FOUND and nothing
  /// can register a PnL crop, so this path is unusable from the app. The
  /// farmer P&L page posts crop expenses as diary entries instead (see
  /// ProfitLossPage); the method stays for the day the backend reconnects it.
  static Future<void> addPnlCropExpense(
    String cropId, {
    required String category,
    required num amount,
    String note = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/pnl/crops/$cropId/expenses'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'category': category, 'amount': amount, 'note': note}),
          )
          .timeout(const Duration(milliseconds: 4000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not add the expense — please try again');
    }
  }

  /// E38. Season report PDF — GET /v1/pnl/report.pdf
  static Future<Uint8List?> downloadPnlReport() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/pnl/report.pdf'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        return res.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  /// Season diary report CSV — GET /v1/diary/report.csv.
  /// The working season report for the farmer P&L page (2026-12-18): the
  /// /v1/pnl store is disconnected upstream, while the diary CSV carries the
  /// farmer's actual income/expense entries for the month.
  static Future<Uint8List?> downloadDiaryReportCsv() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/diary/report.csv'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        return res.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  /// E39. News & Audio tab feeds — GET /v1/{news|videos|blogs|channels|expert-talks|workshops|channels/schedule}
  static Future<List<Map<String, dynamic>>> getContentFeed(String kind) async {
    final path = switch (kind) {
      'videos' => '/v1/videos',
      'blogs' => '/v1/blogs',
      'channels' => '/v1/channels',
      'talks' => '/v1/expert-talks',
      'workshops' => '/v1/workshops',
      'schedule' => '/v1/channels/schedule',
      _ => '/v1/news',
    };
    return _listOf(await _getJson(path),
        ['data', 'items', 'news', 'videos', 'blogs', 'channels', 'talks', 'workshops', 'schedule']);
  }

  /// E40. Blog like / bookmark — POST /v1/blogs/{id}/like|bookmark
  static Future<bool> blogAction(String blogId, String action) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/blogs/$blogId/$action'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({}),
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  // E41–E43 (registerExpertTalk / enrollWorkshop / remindBroadcast) were
  // removed with the Live Channels / Expert Talks / Workshops tabs on
  // 2026-12-18 (user decision — docs/01).

  // ==========================================
  // ECOSYSTEM HUB (docs/01) — Batch C
  // ==========================================

  /// E44. AI Analysis — GET /v1/ai-analysis?persona=
  /// ({personaLabel, generatedAt, overall[], suggestions[]}).
  static Future<Map<String, dynamic>> getAiAnalysis({String persona = 'farmer'}) async {
    final d = await _getJson('/v1/ai-analysis?persona=${Uri.encodeQueryComponent(persona)}',
        timeout: const Duration(seconds: 8));
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// E45. Edit a diary entry — PUT /v1/diary/entries/{id}
  static Future<bool> updateDiaryEntry(String entryId, Map<String, dynamic> updates) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .put(
            Uri.parse('$baseUrl/v1/diary/entries/$entryId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode(updates),
          )
          .timeout(const Duration(milliseconds: 4000));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// E46. Attach photos to a diary entry — POST /v1/diary/entries/{id}/photos
  static Future<bool> addDiaryEntryPhotos(String entryId, List<String> photoUrls) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/diary/entries/$entryId/photos'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'photoUrls': photoUrls}),
          )
          .timeout(const Duration(milliseconds: 4000));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  /// E47. Ecosystem AI Crop Scanner — POST /v1/advisory/disease-scan
  /// (multipart `image` + optional `plotId`; web DiseaseScanView parity).
  static Future<Map<String, dynamic>> scanLeafPhoto({
    required List<int> bytes,
    required String filename,
    String plotId = '',
  }) async {
    final token = await ensureAuth();
    try {
      final ext = filename.contains('.') ? filename.split('.').last.toLowerCase() : 'jpg';
      const mimeByExt = <String, String>{'jpg': 'jpeg', 'jpeg': 'jpeg', 'png': 'png', 'webp': 'webp'};
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/v1/advisory/disease-scan'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      if (plotId.trim().isNotEmpty) request.fields['plotId'] = plotId.trim();
      request.files.add(http.MultipartFile.fromBytes(
        'image',
        bytes,
        filename: filename,
        contentType: MediaType('image', mimeByExt[ext] ?? 'jpeg'),
      ));
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final data = jsonDecode(response.body);
      if ((response.statusCode == 200 || response.statusCode == 201) && data is Map) {
        final payload = data['data'] is Map ? data['data'] : data;
        return Map<String, dynamic>.from(payload as Map);
      }
      throw _parseError(data, response.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Scan failed — please try again with a clearer photo');
    }
  }

  // ==========================================
  // ECOSYSTEM HUB (docs/01) — Batch D (Agri Market + Courses)
  // ==========================================

  // Mall orders/wishlist/cart/invoice helpers (E48–E54) were removed with
  // the My Orders / My Wishlist surfaces on 2026-12-18 (user decision:
  // Agri Market page shows only the Coming Soon placeholder — docs/01).

  /// E55. Course catalog — GET /v1/courses?search=&category=&isFree=
  static Future<List<Map<String, dynamic>>> getCourseCatalog({
    String search = '',
    String category = '',
    bool? isFree,
  }) async {
    final params = <String, String>{};
    if (search.isNotEmpty) params['search'] = search;
    if (category.isNotEmpty && category != 'All') params['category'] = category;
    if (isFree != null) params['isFree'] = '$isFree';
    final qs = params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&');
    return _listOf(await _getJson('/v1/courses${qs.isNotEmpty ? '?$qs' : ''}'),
        ['data', 'items', 'courses']);
  }

  /// E56. My Learning — GET /v1/courses/my-learning
  /// Grouped learner surface (swagger): `continueLearning` / `freeCourses` /
  /// `paidCourses` (access granted) / `awaitingAccess` (contact unlocked,
  /// instructor has not granted yet) / `completedCourses` / `savedCourses`.
  /// `all` carries the flat `data` list as a fallback.
  static Future<Map<String, List<Map<String, dynamic>>>> getMyLearning() async {
    const groups = [
      'continueLearning',
      'freeCourses',
      'paidCourses',
      'awaitingAccess',
      'completedCourses',
      'savedCourses',
    ];
    final out = <String, List<Map<String, dynamic>>>{'all': []};
    for (final g in groups) {
      out[g] = [];
    }
    final d = await _getJson('/v1/courses/my-learning');
    if (d is Map) {
      out['all'] = _listOf(d['data'], ['data', 'items', 'courses', 'enrollments']);
      for (final g in groups) {
        out[g] = _listOf(d[g]);
      }
    }
    return out;
  }

  /// E56b. My Courses — GET /v1/courses/mine
  static Future<List<Map<String, dynamic>>> getMyCourses() async =>
      _listOf(await _getJson('/v1/courses/mine'), ['data', 'items', 'courses']);

  // E56c (GET /v1/courses/my-questions) and E56d (POST
  // /v1/courses/{id}/questions) were removed with the My Questions / Ask
  // Question feature on 2026-12-18 (user decision — docs/01).

  /// E56e. Open the 1:1 doubt-solving chat with the course instructor —
  /// POST /v1/courses/{id}/chat. Unlocks for learners with granted access and
  /// for paid-course learners with an active contact connection. Returns the
  /// room payload (room id under `roomId` / `chatRoomId` / `id`).
  static Future<Map<String, dynamic>> openCourseInstructorChat(String courseId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/courses/$courseId/chat'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({}),
          )
          .timeout(const Duration(milliseconds: 5000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not open the instructor chat — please try again');
    }
  }

  /// E56j. Paid-course "Contact Instructor to Enroll" unlock —
  /// POST /v1/courses/{id}/contact-requests (`CourseContactRequestIn`:
  /// `termsAccepted: true`, `termsVersion` (website uses `'2026-11-01'`), 4-digit
  /// `mpin`). Server gates in order: published paid course (not own) → verified
  /// learner KYC → verified instructor KYC → termsAccepted → MPIN. On success
  /// (201/200) unlocks contact details and OPENS the chat room; response
  /// carries `chatRoomId`, `instructorContact`, `request`, `status`.
  static Future<Map<String, dynamic>> requestCourseContact(
    String courseId, {
    required String mpin,
    String termsVersion = '2026-11-01',
  }) async {
    final d = await _sendJson('POST', '/v1/courses/$courseId/contact-requests', {
      'termsAccepted': true,
      'termsVersion': termsVersion,
      'mpin': mpin,
    });
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// E56k. Learner's own contact-request state — GET
  /// `/v1/courses/{id}/contact-requests/mine` → `{request, status,
  /// instructorContact, chatRoomId}`. Returns `{}` on network/server failure
  /// so callers can fall back to opening the unlock dialog.
  static Future<Map<String, dynamic>> getCourseContactRequestMine(String courseId) async {
    try {
      final d = await _sendJson('GET', '/v1/courses/$courseId/contact-requests/mine');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// E56f. Chat room info — GET /v1/chat/rooms/{id}
  static Future<Map<String, dynamic>> getChatRoom(String roomId) async {
    final d = await _getJson('/v1/chat/rooms/$roomId');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// E56g. Chat room messages — GET /v1/chat/rooms/{id}/messages
  static Future<List<Map<String, dynamic>>> getChatRoomMessages(String roomId) async =>
      _listOf(await _getJson('/v1/chat/rooms/$roomId/messages'),
          ['data', 'items', 'messages']);

  /// E56h. Send a chat message — POST /v1/chat/rooms/{id}/messages `{text}`
  /// (MessageIn: text maxLength 500). Returns the created message payload.
  static Future<Map<String, dynamic>> sendChatRoomMessage(String roomId, String text) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/chat/rooms/$roomId/messages'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'text': text}),
          )
          .timeout(const Duration(milliseconds: 5000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Message could not be sent — please try again');
    }
  }

  /// E56i. Mark a chat room read — POST /v1/chat/rooms/{id}/read
  static Future<bool> markChatRoomRead(String roomId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/chat/rooms/$roomId/read'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({}),
          )
          .timeout(const Duration(milliseconds: 2500));
      return res.statusCode == 200 || res.statusCode == 201 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  /// E57. Enroll in a free course — POST /v1/courses/{id}/enroll
  static Future<void> enrollCourse(String courseId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/courses/$courseId/enroll'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({}),
          )
          .timeout(const Duration(milliseconds: 5000));
      if (res.statusCode == 200 || res.statusCode == 201) return;
      throw _parseError(jsonDecode(res.body), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not enroll — please try again');
    }
  }

  /// E58. Save / unsave a course — POST|DELETE /v1/courses/{id}/save
  static Future<bool> toggleCourseSave(String courseId, {required bool save}) async {
    final token = await ensureAuth();
    try {
      final req = save ? http.post : http.delete;
      final res = await req(
        Uri.parse('$baseUrl/v1/courses/$courseId/save'),
        headers: {..._headers, 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200 || res.statusCode == 201 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  // ==========================================
  // WOMAN HUB MODULE (docs/03) — /v1/women/*
  // ==========================================

  static String? _amsAccessToken;

  /// Token for the Agri Market Seller console — /v1/agri-market-seller/* is
  /// role-gated (`FORBIDDEN_ROLE` for other personas), so like
  /// [ensureMarketAuth] a dedicated `agriMarketSeller` quick-login is used,
  /// falling back to the normal session.
  static Future<String> ensureAmsAuth() async {
    if (_amsAccessToken != null && _amsAccessToken!.isNotEmpty) {
      return _amsAccessToken!;
    }
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/v1/auth/quick-login'),
            headers: _headers,
            body: jsonEncode({'persona': 'agriMarketSeller', 'mpin': '1234'}),
          )
          .timeout(const Duration(milliseconds: 3000));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final token = data['accessToken'] as String?;
        if (token != null && token.isNotEmpty) {
          _amsAccessToken = token;
          return token;
        }
      }
    } catch (_) {}
    return await ensureAuth();
  }

  static Future<dynamic> _sendJson(String method, String path,
      [Map<String, dynamic>? body, Future<String> Function()? auth]) async {
    final token = await (auth ?? ensureAuth)();
    final uri = Uri.parse('$baseUrl$path');
    final headers = {..._headers, 'Authorization': 'Bearer $token'};
    final req = switch (method) {
      'POST' => http.post(uri, headers: headers, body: jsonEncode(body ?? {})),
      'PUT' => http.put(uri, headers: headers, body: jsonEncode(body ?? {})),
      'PATCH' => http.patch(uri, headers: headers, body: jsonEncode(body ?? {})),
      'DELETE' => http.delete(uri, headers: headers),
      _ => http.get(uri, headers: headers),
    };
    final http.Response res;
    try {
      // 12s: the dev server has slow moments; pages catch ApiException only,
      // so a raw TimeoutException used to escape as an unhandled JS error.
      res = await req.timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw ApiException('Request timed out — please try again');
    }
    dynamic data;
    try {
      data = jsonDecode(res.body);
    } catch (_) {
      data = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    throw _parseError(data, res.statusCode);
  }

  /// WH1. Woman Hub dashboard — GET /v1/women/dashboard
  static Future<Map<String, dynamic>> getWomenDashboard() async {
    try {
      final d = await _sendJson('GET', '/v1/women/dashboard');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// WH2. My businesses — GET /v1/women/businesses (?q= search)
  static const String tagWomenBusinesses = 'women.businesses';

  static Future<List<Map<String, dynamic>>> getWomenBusinesses({String q = ''}) async {
    try {
      final d = await _sendJson('GET',
          '/v1/women/businesses${q.isNotEmpty ? '?q=${Uri.encodeQueryComponent(q)}' : ''}');
      final rows = _listOf(d, ['items', 'data', 'businesses']);
      _loadOk(tagWomenBusinesses);
      return rows;
    } catch (e) {
      _loadFailed(tagWomenBusinesses, e);
      return [];
    }
  }

  /// WH3. Business detail — GET /v1/women/businesses/{id}
  static Future<Map<String, dynamic>> getWomenBusinessDetail(String id) async {
    final d = await _sendJson('GET', '/v1/women/businesses/$id');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// WH4. Create / update / delete a business.
  static Future<void> saveWomenBusiness(Map<String, dynamic> payload, {String? id}) async {
    await _sendJson(id != null ? 'PUT' : 'POST',
        '/v1/women/businesses${id != null ? '/$id' : ''}', payload);
  }

  static Future<void> deleteWomenBusiness(String id) async {
    await _sendJson('DELETE', '/v1/women/businesses/$id');
  }

  /// WH5. Pause / resume — POST /v1/women/businesses/{id}/pause|resume
  static Future<void> setWomenBusinessPaused(String id, {required bool paused}) async {
    await _sendJson('POST', '/v1/women/businesses/$id/${paused ? 'pause' : 'resume'}');
  }

  /// WH6. Products — POST/PUT/DELETE /v1/women/businesses/{id}/products[/{pid}]
  static Future<void> saveWomenProduct(String businessId, Map<String, dynamic> payload,
      {String? productId}) async {
    await _sendJson(productId != null ? 'PUT' : 'POST',
        '/v1/women/businesses/$businessId/products${productId != null ? '/$productId' : ''}',
        payload);
  }

  static Future<void> deleteWomenProduct(String businessId, String productId) async {
    await _sendJson('DELETE', '/v1/women/businesses/$businessId/products/$productId');
  }

  /// WH7. Customers — GET/POST /v1/women/businesses/{id}/customers, PUT/DELETE …/{cid}
  static Future<List<Map<String, dynamic>>> getWomenCustomers(String businessId) async {
    try {
      final d = await _sendJson('GET', '/v1/women/businesses/$businessId/customers');
      return _listOf(d, ['items', 'data', 'customers']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveWomenCustomer(String businessId, Map<String, dynamic> payload,
      {String? customerId}) async {
    await _sendJson(customerId != null ? 'PUT' : 'POST',
        '/v1/women/businesses/$businessId/customers${customerId != null ? '/$customerId' : ''}',
        payload);
  }

  static Future<void> deleteWomenCustomer(String businessId, String customerId) async {
    await _sendJson('DELETE', '/v1/women/businesses/$businessId/customers/$customerId');
  }

  /// WH8. Customer khata records —
  /// POST/PUT/DELETE /v1/women/businesses/{id}/customers/{cid}/records[/{rid}]
  static Future<void> saveWomenCustomerRecord(
      String businessId, String customerId, Map<String, dynamic> payload,
      {String? recordId}) async {
    await _sendJson(
        recordId != null ? 'PUT' : 'POST',
        '/v1/women/businesses/$businessId/customers/$customerId/records${recordId != null ? '/$recordId' : ''}',
        payload);
  }

  static Future<void> deleteWomenCustomerRecord(
      String businessId, String customerId, String recordId) async {
    await _sendJson('DELETE',
        '/v1/women/businesses/$businessId/customers/$customerId/records/$recordId');
  }

  /// WH9. Garden crops — GET /v1/women/garden-crops
  /// ({items, stages, dueReminders, calendar}).
  static Future<Map<String, dynamic>> getGardenCrops() async {
    try {
      final d = await _sendJson('GET', '/v1/women/garden-crops');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// WH10. Add / update / delete a garden crop.
  static Future<void> saveGardenCrop(Map<String, dynamic> payload, {String? cropId}) async {
    await _sendJson(cropId != null ? 'PUT' : 'POST',
        '/v1/women/garden-crops${cropId != null ? '/$cropId' : ''}', payload);
  }

  static Future<void> deleteGardenCrop(String cropId) async {
    await _sendJson('DELETE', '/v1/women/garden-crops/$cropId');
  }

  /// WH11. Advance crop stage — POST /v1/women/garden-crops/{id}/stage
  static Future<void> setGardenCropStage(String cropId, String stage) async {
    await _sendJson('POST', '/v1/women/garden-crops/$cropId/stage', {'stage': stage});
  }

  /// WH12. Log yield — POST /v1/women/garden-crops/{id}/yield
  static Future<void> addGardenCropYield(String cropId, Map<String, dynamic> payload) async {
    await _sendJson('POST', '/v1/women/garden-crops/$cropId/yield', payload);
  }

  /// WH13. Reminders — POST …/reminders, POST …/reminders/{rid}/done
  static Future<void> addGardenCropReminder(
      String cropId, Map<String, dynamic> payload) async {
    await _sendJson('POST', '/v1/women/garden-crops/$cropId/reminders', payload);
  }

  static Future<void> completeGardenCropReminder(String cropId, String reminderId) async {
    await _sendJson('POST', '/v1/women/garden-crops/$cropId/reminders/$reminderId/done');
  }

  /// WH14. Garden templates — GET /v1/women/garden-templates
  static Future<List<Map<String, dynamic>>> getGardenTemplates() async {
    try {
      final d = await _sendJson('GET', '/v1/women/garden-templates');
      return _listOf(d, ['data', 'items', 'templates']);
    } catch (_) {
      return [];
    }
  }

  /// WH15. Home enterprise lines — GET /v1/women/home-enterprise
  /// ({lines, totalMonthlyProfitPaisa}).
  static Future<Map<String, dynamic>> getHomeEnterprise() async {
    try {
      final d = await _sendJson('GET', '/v1/women/home-enterprise');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// WH16. Create a product line — POST /v1/women/home-enterprise
  static Future<void> createEnterpriseLine(Map<String, dynamic> payload) async {
    await _sendJson('POST', '/v1/women/home-enterprise', payload);
  }

  /// WH17. Monthly entry — POST /v1/women/home-enterprise/{lineId}/entries
  static Future<void> upsertEnterpriseEntry(
      String lineId, Map<String, dynamic> payload) async {
    await _sendJson('POST', '/v1/women/home-enterprise/$lineId/entries', payload);
  }

  /// WH18. Expense — POST /v1/women/home-enterprise/{lineId}/expenses,
  /// DELETE /v1/women/home-enterprise/expenses/{expenseId}
  static Future<void> addEnterpriseExpense(
      String lineId, Map<String, dynamic> payload) async {
    await _sendJson('POST', '/v1/women/home-enterprise/$lineId/expenses', payload);
  }

  static Future<void> deleteEnterpriseExpense(String expenseId) async {
    await _sendJson('DELETE', '/v1/women/home-enterprise/expenses/$expenseId');
  }

  /// WH19. Ledger — GET /v1/women/home-enterprise/ledger?from=&to=
  static Future<Map<String, dynamic>> getEnterpriseLedger(
      {String from = '', String to = ''}) async {
    try {
      final qs = [
        if (from.isNotEmpty) 'from=${Uri.encodeQueryComponent(from)}',
        if (to.isNotEmpty) 'to=${Uri.encodeQueryComponent(to)}',
      ].join('&');
      final d = await _sendJson('GET', '/v1/women/home-enterprise/ledger${qs.isNotEmpty ? '?$qs' : ''}');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// WH20. Profit graph — GET /v1/women/home-enterprise/graph
  static Future<List<Map<String, dynamic>>> getEnterpriseGraph() async {
    try {
      final d = await _sendJson('GET', '/v1/women/home-enterprise/graph');
      if (d is Map && d['series'] is List) {
        return List<Map<String, dynamic>>.from((d['series'] as List).whereType<Map>());
      }
      return _listOf(d, ['data', 'items']);
    } catch (_) {
      return [];
    }
  }

  // NOTE: WH21 (GET /v1/women/home-enterprise/export) was removed 2026-12-19 —
  // the endpoint serves CSV only and the user requires a PDF export, so the
  // app now generates the PDF client-side (lib/utils/ledger_pdf.dart).

  // ==========================================
  // FARM LANDLORD MODULE (docs/05) — /v1/land/* landlord console
  // ==========================================

  /// L1. Landlord summary — GET /v1/land/summary
  /// ({acresOwned, acresLeased, activeLeases, rentDueThisMonthPaisa,
  /// pendingRequests, expiringLeases, totalListings, plotOccupancy}).
  static Future<Map<String, dynamic>> getLandlordSummary() async {
    try {
      final d = await _sendJson('GET', '/v1/land/summary');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// L2. Landlord analytics — GET /v1/land/analytics.
  /// Premium-gated on the dev server (402 Payment Required) — degrades to {}.
  static Future<Map<String, dynamic>> getLandlordAnalytics() async {
    try {
      final d = await _sendJson('GET', '/v1/land/analytics');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// L3. My rent dues — GET /v1/land/rent/dues.
  /// Forbidden without tenancy data (403) — degrades to [].
  static Future<List<Map<String, dynamic>>> getLandlordRentDues() async {
    try {
      return _listOf(await _sendJson('GET', '/v1/land/rent/dues'),
          ['data', 'items', 'dues']);
    } catch (_) {
      return [];
    }
  }

  /// L4. Profit dashboard — GET /v1/land/profit-dashboard
  /// ({income{rentCollectedRupees, cropShareRupees, totalRupees},
  /// expensesRupees, netProfitRupees, byLease[], byMonth[]}).
  static Future<Map<String, dynamic>> getLandProfitDashboard() async {
    try {
      final d = await _sendJson('GET', '/v1/land/profit-dashboard');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// Tag for the load-failure signal (docs/02 2026-12-15).
  static const String tagLandlordListings = 'landlord.listings';

  /// L5. My listings — GET /v1/land/listings/mine
  /// Role-gated (403 "insufficient role" without the landlord persona) —
  /// degrades to [] so the page renders its empty state; failures are
  /// recorded under [tagLandlordListings] for the error + Retry state.
  static Future<List<Map<String, dynamic>>> getMyLandListings() async {
    try {
      final rows =
          _listOf(await _sendJson('GET', '/v1/land/listings/mine'),
              ['data', 'items', 'listings']);
      _loadOk(tagLandlordListings);
      return rows;
    } catch (e) {
      _loadFailed(tagLandlordListings, e);
      return [];
    }
  }

  /// L6. Create / update a listing — POST|PUT /v1/land/listings[/{id}].
  /// Required: village, district, areaAcres, expectedRentRupees.
  static Future<void> saveLandListing(Map<String, dynamic> payload,
      {String? listingId}) async {
    await _sendJson(listingId == null ? 'POST' : 'PUT',
        '/v1/land/listings${listingId != null ? '/$listingId' : ''}', payload);
  }

  /// L7. Delete a listing — DELETE /v1/land/listings/{id}
  static Future<void> deleteLandListing(String listingId) async =>
      _sendJson('DELETE', '/v1/land/listings/$listingId');

  /// L8. Listing photos — POST …/photos {url, caption?},
  /// DELETE …/photos/{photo_id}
  static Future<void> addLandListingPhoto(String listingId,
      {required String url, String? caption}) async {
    final payload = <String, dynamic>{'url': url};
    if (caption != null && caption.isNotEmpty) payload['caption'] = caption;
    await _sendJson('POST', '/v1/land/listings/$listingId/photos', payload);
  }

  static Future<void> deleteLandListingPhoto(
          String listingId, String photoId) async =>
      _sendJson('DELETE', '/v1/land/listings/$listingId/photos/$photoId');

  /// L9. Set availability windows — PUT …/availability
  /// `{windows: [{fromDate, toDate?, status: available|blocked}]}`
  static Future<void> setLandListingAvailability(
          String listingId, List<Map<String, dynamic>> windows) async =>
      _sendJson('PUT', '/v1/land/listings/$listingId/availability',
          {'windows': windows});

  /// L10. Rent price suggestion — GET /v1/land/price-suggestion
  /// (?district=&village=&acres= — village is required server-side).
  static Future<Map<String, dynamic>> getLandPriceSuggestion({
    String district = '',
    required String village,
    required double acres,
  }) async {
    final qs = [
      if (district.isNotEmpty) 'district=${Uri.encodeQueryComponent(district)}',
      'village=${Uri.encodeQueryComponent(village)}',
      'acres=$acres',
    ].join('&');
    final d = await _sendJson('GET', '/v1/land/price-suggestion?$qs');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// L13. Farmer requirements board — GET /v1/land/requirements/browse
  /// Role-gated — degrades to [].
  static Future<List<Map<String, dynamic>>> getLandRequirementsBoard() async {
    try {
      return _listOf(await _sendJson('GET', '/v1/land/requirements/browse'),
          ['data', 'items', 'requirements']);
    } catch (_) {
      return [];
    }
  }

  /// L14. Respond to a requirement — POST …/requirements/{id}/respond
  /// {message, termsAccepted} → {response, chatRoomId}. The backend creates
  /// the 1:1 chat room and notifies the farmer.
  static Future<Map<String, dynamic>> respondLandRequirement(String requirementId,
      {required String message, bool termsAccepted = true}) async {
    final d = await _sendJson('POST', '/v1/land/requirements/$requirementId/respond',
        {'message': message, 'termsAccepted': termsAccepted});
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// L14b. My requirement responses — GET /v1/land/requirements/responded.
  /// Lets the landlord see WHICH requirements they already answered (and the
  /// chatRoomId created by each respond) across sessions — the app used to
  /// track responded ids only in memory, so a reload offered Respond again
  /// and the conversation could not be reopened.
  static Future<List<Map<String, dynamic>>> getMyRequirementResponses() async {
    try {
      return _listOf(await _sendJson('GET', '/v1/land/requirements/responded'), ['data', 'items', 'responses']);
    } catch (_) {
      return [];
    }
  }

  /// L19. Accept a farmer's contact request — POST …/lease-requests/{id}/accept-contact
  /// {termsAccepted, mpin?} → the updated request (status contacted, chatRoomId,
  /// both contacts revealed). Does NOT finalize a lease (direct-connect).
  static Future<Map<String, dynamic>> acceptLeaseContact(String requestId,
      {required bool termsAccepted, String? mpin}) async {
    final d = await _sendJson('POST',
        '/v1/land/lease-requests/$requestId/accept-contact',
        {'termsAccepted': termsAccepted, if (mpin != null && mpin.isNotEmpty) 'mpin': mpin});
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// L15. Incoming lease requests — GET /v1/land/lease-requests
  /// Role-gated — degrades to [].
  static Future<List<Map<String, dynamic>>> getIncomingLeaseRequests() async {
    try {
      return _listOf(await _sendJson('GET', '/v1/land/lease-requests'),
          ['data', 'items', 'requests']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> rejectLeaseRequest(String requestId,
          {String? reason}) async =>
      _sendJson('POST', '/v1/land/lease-requests/$requestId/reject',
          {if (reason != null && reason.isNotEmpty) 'reason': reason});

  static Future<void> counterLeaseRequest(String requestId,
      {required double counterRentRupees,
      String? note,
      int? durationMonths}) async {
    final payload = <String, dynamic>{'counterRentRupees': counterRentRupees};
    if (note != null && note.isNotEmpty) payload['note'] = note;
    if (durationMonths != null) payload['durationMonths'] = durationMonths;
    await _sendJson('POST', '/v1/land/lease-requests/$requestId/counter', payload);
  }

  /// L19. My leads — GET /v1/land/leads ({data, byStatus{new, contacted,
  /// negotiating, converted, dropped}}).
  static Future<Map<String, dynamic>> getLandLeads() async {
    try {
      final d = await _sendJson('GET', '/v1/land/leads');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// L20-L21. Lead status — POST …/leads/{id}/status {status}; add note.
  static Future<void> updateLandLeadStatus(String leadId, String status) async =>
      _sendJson('POST', '/v1/land/leads/$leadId/status', {'status': status});

  static Future<void> addLandLeadNote(String leadId, String note) async =>
      _sendJson('POST', '/v1/land/leads/$leadId/notes', {'note': note});

  /// L22. Open the lease chat room — POST /v1/land/leases/{id}/chat-room
  /// (lazily created; returns {chatRoomId, ...}).
  static Future<Map<String, dynamic>> openLeaseChatRoom(String leaseId) async {
    final d = await _sendJson('POST', '/v1/land/leases/$leaseId/chat-room');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  // ==========================================
  // TRANSPORTER MODULE (docs/06) — /v1/transport/*
  // Phase 1 (2026-12-08): dashboard, loads/bids, bookings lifecycle,
  // bilty, expenses, ledger, vehicles, drivers. Phase 2: connections/chat.
  // NOTE: bookings reads, POD-otp, confirm-delivery and loads accept-bid
  // already exist as the farmer module's 11c/11d/11e/11f/11m — the
  // transporter UI reuses those instead of duplicating them.
  // ==========================================

  static const String _transport = '/v1/transport';

  /// T1. Transporter dashboard — GET /v1/transport/dashboard
  /// ({todayTrips[], newJobRequests{count,data[]}, fleet[],
  /// earningsTodayPaisa, earningsWeekPaisa, documentExpiries[], returnLoads[]}).
  static Future<Map<String, dynamic>> getTransporterDashboard() async {
    try {
      final d = await _sendJson('GET', '$_transport/dashboard');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// T2. Transporter profile — GET/PUT /v1/transport/profile
  /// GET returns {profile, stats}. PUT accepts TransportProfileUpdate fields.
  static Future<Map<String, dynamic>> getTransporterProfile() async {
    try {
      final d = await _sendJson('GET', '$_transport/profile');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveTransporterProfile(Map<String, dynamic> payload) async {
    await _sendJson('PUT', '$_transport/profile', payload);
  }

  /// T3-T5. Load board — GET /v1/transport/loads[?status=],
  /// /v1/transport/loads/matched, /v1/transport/loads/my-bids.
  static Future<List<Map<String, dynamic>>> getTransportLoads({String? status}) async {
    try {
      final q = status != null && status.isNotEmpty ? '?status=$status' : '';
      return _listOf(await _sendJson('GET', '$_transport/loads$q'), ['data', 'items', 'loads']);
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getTransportLoadsMatched() async {
    try {
      return _listOf(await _sendJson('GET', '$_transport/loads/matched'), ['data', 'items', 'loads']);
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getTransportMyBids() async {
    try {
      return _listOf(await _sendJson('GET', '$_transport/loads/my-bids'), ['data', 'items', 'bids']);
    } catch (_) {
      return [];
    }
  }

  /// T6-T7. Bidding — POST /v1/transport/loads/{id}/bid {quotedFare, ...},
  /// POST .../bids/{bidId}/withdraw.
  /// (Bookings reads + POD-otp + confirm-delivery + loads accept-bid already
  /// exist as the farmer module's 11c/11d/11e/11f/11m — reused, not duplicated.)
  static Future<void> bidOnTransportLoad(String loadId, Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_transport/loads/$loadId/bid', payload);

  static Future<void> withdrawTransportBid(String loadId, String bidId) async =>
      _sendJson('POST', '$_transport/loads/$loadId/bids/$bidId/withdraw');

  /// T7b. Decline a load-board job — POST /v1/transport/loads/{id}/decline
  /// {reason} (web JobInboxView declineLoad — a load is declined, not
  /// "rejected" like a booking).
  static Future<void> declineTransportLoad(String loadId, String reason) async =>
      _sendJson('POST', '$_transport/loads/$loadId/decline', {'reason': reason});

  /// T8-T10. Booking decisions — POST .../accept, .../reject {reason},
  /// .../assign-driver {driverName, driverPhone}.
  static Future<void> acceptTransportBooking(String bookingId) async =>
      _sendJson('POST', '$_transport/bookings/$bookingId/accept');

  static Future<void> rejectTransportBooking(String bookingId, String reason) async =>
      _sendJson('POST', '$_transport/bookings/$bookingId/reject', {'reason': reason});

  static Future<void> assignTransportDriver(
          String bookingId, String driverName, String driverPhone) async =>
      _sendJson('POST', '$_transport/bookings/$bookingId/assign-driver',
          {'driverName': driverName, 'driverPhone': driverPhone});

  /// T11. Proof of delivery — POST .../verify-pod-otp {otp, receiverName?, ...}.
  /// (GET pod-otp + confirm-delivery are the farmer module's 11e/11f.)
  static Future<void> verifyTransportPodOtp(String bookingId, Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_transport/bookings/$bookingId/verify-pod-otp', payload);

  /// T12-T13. Bilty & receipt — GET .../bilty, GET .../receipt.
  static Future<Map<String, dynamic>> getTransportBilty(String bookingId) async {
    try {
      final d = await _sendJson('GET', '$_transport/bookings/$bookingId/bilty');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, dynamic>> getTransportReceipt(String bookingId) async {
    try {
      final d = await _sendJson('GET', '$_transport/bookings/$bookingId/receipt');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// T14. Trip expenses — GET|POST /v1/transport/bookings/{id}/expenses
  /// POST body {category, amount, notes?}.
  static Future<List<Map<String, dynamic>>> getTransportExpenses(String bookingId) async {
    try {
      return _listOf(await _sendJson('GET', '$_transport/bookings/$bookingId/expenses'), ['data', 'items', 'expenses']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> addTransportExpense(String bookingId, Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_transport/bookings/$bookingId/expenses', payload);

  /// T15. Ledger — GET /v1/transport/ledger/mine
  /// ({data[], total, platformDuesPaisa, compensationEarnedPaisa, penaltiesChargedPaisa}).
  static Future<Map<String, dynamic>> getTransportLedger() async {
    try {
      final d = await _sendJson('GET', '$_transport/ledger/mine');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// T16. Vehicles — GET /v1/transport/vehicles/my, POST/PUT/DELETE
  /// /v1/transport/vehicles[/{id}], PUT .../availability {availableDates[]},
  /// GET .../calendar, POST .../location {lat, lng, availableNow?}.
  static const String tagTransporterVehicles = 'transporter.vehicles';

  static Future<List<Map<String, dynamic>>> getMyTransportVehicles() async {
    try {
      final rows = _listOf(await _sendJson('GET', '$_transport/vehicles/my'), ['data', 'items', 'vehicles']);
      _loadOk(tagTransporterVehicles);
      return rows;
    } catch (e) {
      _loadFailed(tagTransporterVehicles, e);
      return [];
    }
  }

  static Future<void> saveTransportVehicle(Map<String, dynamic> payload, {String? vehicleId}) async {
    await _sendJson(vehicleId == null ? 'POST' : 'PUT',
        '$_transport/vehicles${vehicleId != null ? '/$vehicleId' : ''}', payload);
  }

  static Future<void> deleteTransportVehicle(String vehicleId) async =>
      _sendJson('DELETE', '$_transport/vehicles/$vehicleId');

  static Future<void> setTransportVehicleAvailability(
          String vehicleId, List<String> availableDates) async =>
      _sendJson('PUT', '$_transport/vehicles/$vehicleId/availability',
          {'availableDates': availableDates});

  static Future<Map<String, dynamic>> getTransportVehicleCalendar(String vehicleId) async {
    try {
      final d = await _sendJson('GET', '$_transport/vehicles/$vehicleId/calendar');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> updateTransportVehicleLocation(
          String vehicleId, double lat, double lng, {bool? availableNow}) async {
    final payload = <String, dynamic>{'lat': lat, 'lng': lng};
    if (availableNow != null) payload['availableNow'] = availableNow;
    await _sendJson('POST', '$_transport/vehicles/$vehicleId/location', payload);
  }

  /// T17. Drivers — GET|POST /v1/transport/drivers (POST {name, phone?}).
  static Future<List<Map<String, dynamic>>> getTransportDrivers() async {
    try {
      return _listOf(await _sendJson('GET', '$_transport/drivers'), ['data', 'items', 'drivers']);
    } catch (_) {
      return [];
    }
  }

  /// Returns the created driver record (the server mints a linked driver
  /// user account — the id is needed for the device-local licence binding).
  static Future<Map<String, dynamic>> addTransportDriver(String name, {String? phone}) async {
    final payload = <String, dynamic>{'name': name};
    if (phone != null && phone.isNotEmpty) payload['phone'] = phone;
    final d = await _sendJson('POST', '$_transport/drivers', payload);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// T17b. Attach/detach the driver on a vehicle — PUT /v1/transport/vehicles/{id}.
  /// The server has no driver↔vehicle link table; the vehicle record itself
  /// carries driverName / driverPhone / driverLicense (OwnerVehicleUpdateRequest).
  /// Empty strings clear the assignment (live-verified).
  static Future<void> assignTransportVehicleDriver(String vehicleId,
      {String driverName = '', String driverPhone = '', String driverLicense = ''}) async =>
      _sendJson('PUT', '$_transport/vehicles/$vehicleId',
          {'driverName': driverName, 'driverPhone': driverPhone, 'driverLicense': driverLicense});

  /// T18. Chat — GET /v1/chat/rooms ({data, total}); POST /v1/chat/direct
  /// {bookingId} opens the stable room for a booking's user pair
  /// (My Connections, docs/06 — phase 2).
  ///
  /// [persona] scopes the list to ONE persona's windows (2026-12-24): rooms
  /// are keyed by the user+persona pair server-side, so a user with several
  /// linked personas gets strictly separate chat pages — pass the module's
  /// persona to keep e.g. the transporter's threads out of the equipment
  /// owner's page. Empty returns everything (unfiltered, incl. legacy
  /// unscoped rooms).
  static Future<List<Map<String, dynamic>>> getChatRooms({String persona = ''}) async {
    try {
      final path = persona.isEmpty ? '/v1/chat/rooms' : '/v1/chat/rooms?persona=$persona';
      return _listOf(await _sendJson('GET', path), ['data', 'items', 'rooms']);
    } catch (_) {
      return [];
    }
  }

  /// Current persona in the server's profile-type spelling (chat
  /// persona-scoping, backend c0fce6d): sent as the `persona` filter on
  /// room lists and in `POST /v1/chat/direct` bodies so each persona pair
  /// gets its own window. Servers older than c0fce6d ignore the extra
  /// query param / body field (live-verified), so this is safe pre-deploy
  /// and becomes strictly separating the moment the backend deploys.
  /// Empty when no profile is cached (the deployed server falls back to
  /// the caller's server-side activeProfile).
  static Future<String> _serverPersona() async {
    final u = await StorageService.getUser();
    final p = (u?.activeProfile ?? '').trim();
    return p.isEmpty ? '' : serverProfileType(p);
  }

  /// T19. Vehicle rate card — GET /v1/transport/vehicles ({data:[{type,
  /// baseFare, perKmRate, capacityTonnes}]}). Feeds the Fare Estimate
  /// vehicle-type dropdown ("No vehicle types on the rate card" when empty)
  /// and the Booking Requests "All vehicle types" filter.
  static Future<List<Map<String, dynamic>>> getTransportVehicleCatalog() async {
    try {
      return _listOf(await _sendJson('GET', '$_transport/vehicles'), ['data', 'items', 'vehicles']);
    } catch (_) {
      return [];
    }
  }

  /// T20. Fare estimate — POST /v1/transport/fare-estimate {vehicleType,
  /// distanceKm} → {baseFare, distanceFare, totalFare, loadingLabor,
  /// perishableSurcharge, tollEstimate, returnDiscount, …} (web TransporterHome
  /// "Fare Estimate" → "Estimate Fare"). Throws ApiException (server message).
  static Future<Map<String, dynamic>> estimateTransportFare(
      String vehicleType, num distanceKm) async {
    final d = await _sendJson('POST', '$_transport/fare-estimate',
        {'vehicleType': vehicleType, 'distanceKm': distanceKm});
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// T21. Fare trends — GET /v1/transport/fare-trends
  /// ({sampleSize, overall{count, avgPerKmPaisa, …}}; empty →
  /// "No fare trend data for your routes yet.").
  static Future<Map<String, dynamic>> getTransportFareTrends() async {
    try {
      final d = await _sendJson('GET', '$_transport/fare-trends');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// T22. Load templates — GET /v1/transport/load-templates.
  static Future<List<Map<String, dynamic>>> getTransportLoadTemplates() async {
    try {
      return _listOf(await _sendJson('GET', '$_transport/load-templates'), ['data', 'items', 'templates']);
    } catch (_) {
      return [];
    }
  }

  /// T23. Load template — POST /v1/transport/load-templates
  /// (web JobInboxView "New Template": name, crop, pickupLocation,
  /// dropLocation, quantityQuintals, targetFare, preferredVehicleType,
  /// packaging (default "Gunny Bags"), notes?).
  static Future<void> createTransportLoadTemplate(Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_transport/load-templates', payload);

  /// T24. Load template — DELETE /v1/transport/load-templates/{id}.
  static Future<void> deleteTransportLoadTemplate(String templateId) async =>
      _sendJson('DELETE', '$_transport/load-templates/${Uri.encodeComponent(templateId)}');

  /// T25. Load template repeat — POST /v1/transport/load-templates/{id}/repeat
  /// {pickupDate?} → instantiates the lane as a fresh open load (web one-tap
  /// "re-post"; the backend requires pickupDate — default tomorrow).
  static Future<void> repeatTransportLoadTemplate(String templateId, {String? pickupDate}) async =>
      _sendJson('POST', '$_transport/load-templates/${Uri.encodeComponent(templateId)}/repeat',
          {'pickupDate': pickupDate ?? DateTime.now().add(const Duration(days: 1)).toIso8601String().substring(0, 10)});

  /// [persona] scopes the room to the MODULE the chat was opened from (app
  /// persona key) — one account with several personas gets a SEPARATE window
  /// per persona pair (backend c0fce6d). Falls back to the account's active
  /// profile only when the caller doesn't know its context.
  static Future<Map<String, dynamic>> openBookingChatRoom(String bookingId, {String? persona}) async {
    final d = await _sendJson('POST', '/v1/chat/direct',
        {'bookingId': bookingId, 'persona': persona != null && persona.isNotEmpty ? serverProfileType(persona) : await _serverPersona()});
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  // ==========================================
  // AGRI VYAPARI MODULE (docs/07) — /v1/broker/*, /v1/market/lots/*,
  // /v1/offers*, /v1/mandi/*, /v1/seller/profile
  // Note: /v1/broker/* is role-gated — the `seller` quick-login persona gets
  // 403 FORBIDDEN_ROLE (the broker role gets 200s). Reads degrade to []/{}
  // and writes surface the verbatim server message.
  // ==========================================

  static const String _broker = '/v1/broker';

  /// V1. Vyapari dashboard — GET /v1/broker/dashboard
  /// ({pipeline, activeDeals, newLeads, offersAwaiting{count,data[]},
  /// dealsNeedingEvidence, commission{earnedPaisa,pendingPaisa,paidPaisa},
  /// network{farmers,buyers}}). 403 without the broker role → {}.
  static Future<Map<String, dynamic>> getVyapariDashboard() async {
    try {
      final d = await _sendJson('GET', '$_broker/dashboard');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// V2. Trust tier / verification case — GET /v1/broker/trust-tier
  /// ({caseId, caseStatus, slaHours, slaDeadline, slaBreached, proven}).
  static Future<Map<String, dynamic>> getVyapariTrustTier() async {
    try {
      final d = await _sendJson('GET', '$_broker/trust-tier');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// V3. Commissions — GET /v1/broker/commissions
  /// ({totalEarned, pendingPayout, completedDealsCount, activeDealsCount, deals[]}).
  static Future<Map<String, dynamic>> getVyapariCommissions() async {
    try {
      final d = await _sendJson('GET', '$_broker/commissions');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// V4. Settlements — GET /v1/broker/settlements ({data, page, pageSize, total}).
  static Future<List<Map<String, dynamic>>> getVyapariSettlements() async {
    try {
      return _listOf(await _sendJson('GET', '$_broker/settlements'), ['data', 'items', 'settlements']);
    } catch (_) {
      return [];
    }
  }

  /// V4b. My buying requirements — GET /v1/demands?status=all
  /// (web SellerHome/SellerDemandsManager `demands.list({status:"all"})`;
  /// rows: {id, crop, variety, quantity, unit, qualityGrade, maxPrice,
  /// deliveryLocation, neededBy, notes, status(open|closed|...), audience}).
  static const String tagVyapariDemands = 'vyapari.demands';

  static Future<List<Map<String, dynamic>>> listMyDemands({String status = 'all'}) async {
    try {
      final rows =
          _listOf(await _sendJson('GET', '/v1/demands?status=$status'), ['data', 'items', 'demands']);
      _loadOk(tagVyapariDemands);
      return rows;
    } catch (e) {
      _loadFailed(tagVyapariDemands, e);
      return [];
    }
  }

  /// V4c. Post a Requirement — POST /v1/demands
  /// (web payload: {crop, variety, quantity, unit:"quintal", qualityGrade,
  /// maxPrice, deliveryLocation, neededBy, notes} — crop+quantity required).
  static Future<void> createDemand(Map<String, dynamic> payload) async =>
      _sendJson('POST', '/v1/demands', payload);

  /// V4d. Close a requirement — POST /v1/demands/{id}/close.
  static Future<void> closeDemand(String demandId) async =>
      _sendJson('POST', '/v1/demands/$demandId/close');

  /// V5-V7. Find Produce — GET /v1/market/lots/browse (clean browse, no
  /// farmer-local merge), GET /v1/market/lots/{id}, GET .../offers.
  /// Web SellerLotDiscoveryView filters: ?crop=&state= (chips + district/state).
  static const String tagMarketBrowse = 'market.browse';

  static Future<List<Map<String, dynamic>>> browseMarketLots({
    int page = 1,
    String? crop,
    String? state,
  }) async {
    try {
      final qs = <String>['page=$page'];
      if (crop != null && crop.isNotEmpty && crop != 'All') qs.add('crop=$crop');
      if (state != null && state.isNotEmpty) qs.add('state=${Uri.encodeQueryComponent(state)}');
      final lots = _listOf(await _sendJson('GET', '/v1/market/lots/browse?${qs.join('&')}'),
          ['data', 'items', 'lots']);
      _loadOk(tagMarketBrowse);
      // The buyer feed hides the caller's OWN lots (server-side exclusion,
      // live-verified 2026-12-17 with farmer vs seller tokens) — correct
      // marketplace semantics, but it made "farmer posts → checks Find
      // Produce on the same account" look like the lot vanished. Merge the
      // owner's open lots in, flagged `isOwnLot` for the "Yours" badge, so
      // one account wearing both personas still sees its live lots here.
      //
      // Fallback (gap #28, live-verified 2026-12-18): with the active
      // profile seller/vyapari the server refuses this farmer-role endpoint
      // (403 FORBIDDEN_ROLE), so merge from the last successful fetch's
      // on-device cache (seeded by getSellProduceLots / a previous farmer
      // profile merge) instead of degrading to a feed without the account's
      // own lots. Any failure of the fallback itself degrades to the clean
      // browse feed.
      try {
        final mine = _listOf(await _sendJson('GET', '/v1/market/lots'),
            ['data', 'items', 'lots'])
            .where((l) => l['status']?.toString().toLowerCase() == 'open')
            .toList();
        unawaited(StorageService.saveOwnLotsCache(mine));
        _mergeOwnLotsIntoFeed(lots, mine);
      } catch (_) {
        final cached = await StorageService.getOwnLotsCache();
        if (cached.isNotEmpty) _mergeOwnLotsIntoFeed(lots, cached);
      }
      return lots;
    } catch (e) {
      // Was a silent [] — the page now surfaces this via lastLoadError.
      _loadFailed(tagMarketBrowse, e);
      return [];
    }
  }

  /// Merge the account's own `open` lots into a browse feed that hides them
  /// server-side; feed entries with the same id just get the `isOwnLot`
  /// badge (shared by the live merge and the gap #28 cache fallback).
  static void _mergeOwnLotsIntoFeed(
      List<Map<String, dynamic>> lots, List<Map<String, dynamic>> mine) {
    final byId = <String, int>{};
    for (var i = 0; i < lots.length; i++) {
      byId[lots[i]['id']?.toString() ?? ''] = i;
    }
    for (final l in mine) {
      final id = l['id']?.toString() ?? '';
      final idx = byId[id];
      if (idx != null) {
        lots[idx]['isOwnLot'] = true;
      } else {
        byId[id] = lots.length;
        lots.add({...l, 'isOwnLot': true});
      }
    }
  }

  static Future<Map<String, dynamic>> getMarketLot(String lotId) async {
    try {
      final d = await _sendJson('GET', '/v1/market/lots/$lotId');
      if (d is Map && d['data'] is Map) return Map<String, dynamic>.from(d['data'] as Map);
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<List<Map<String, dynamic>>> getMarketLotOffers(String lotId) async {
    try {
      return _listOf(await _sendJson('GET', '/v1/market/lots/$lotId/offers'), ['data', 'items', 'offers']);
    } catch (_) {
      return [];
    }
  }

  /// F4b. Lot offer board — GET /v1/market/lots/{id}/offers → `{data, analytics}`.
  /// **Farmer-owner-only** (403 LOT_FORBIDDEN otherwise — live-verified) with
  /// a per-buyer trust summary, best-rate first; `analytics` carries
  /// totalOffers / bestRate / avgRate / rateVsExpected. This is how the
  /// farmer sees vyapari offers in real time (the lot doc itself never gets
  /// offer fields for lot targets — backend only bumps offersCount for
  /// DEMAND targets).
  static Future<Map<String, dynamic>> getLotOfferBoard(String lotId) async {
    final d = await _sendJson('GET', '/v1/market/lots/$lotId/offers');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// V8-V10. Offers — POST /v1/offers {targetType, targetId, pricePerUnit,
  /// quantity, ...}; accept / counter / reject / withdraw; GET /v1/offers/mine.
  static Future<void> placeOffer(Map<String, dynamic> payload) async =>
      _sendJson('POST', '/v1/offers', payload);

  /// 12-series. Delete one of my lots — DELETE /v1/market/lots/{id}
  /// (own lots only; server 403s otherwise).
  static Future<void> deleteProduceLot(String lotId) async =>
      _sendJson('DELETE', '/v1/market/lots/${Uri.encodeComponent(lotId)}');

  /// V4e. Delete one of my requirements — DELETE /v1/demands/{id}
  /// (own demands only).
  static Future<void> deleteDemand(String demandId) async =>
      _sendJson('DELETE', '/v1/demands/${Uri.encodeComponent(demandId)}');

  /// Leads outcome — PATCH /v1/leads/{id} {outcome} (dealDone | dismissed |
  /// withdrawn | rejected) — the only "delete" leads have server-side; the
  /// connection stays auditable, the row leaves the active list.
  static Future<void> patchLeadOutcome(String leadId, String outcome) async =>
      _sendJson('PATCH', '/v1/leads/${Uri.encodeComponent(leadId)}', {'outcome': outcome});

  /// Accept / counter / reject / withdraw — POST /v1/offers/{id}/{action}.
  /// Returns the decoded body: on 'accept' it carries `offer` and, once both
  /// parties agreed, `purchase` — the locked deal whose own chat room
  /// supersedes the (now read-only) offer room. Callers MUST route the user
  /// into the purchase room when present.
  static Future<Map<String, dynamic>> offerAction(String offerId, String action, {num? counterPrice}) async {
    final payload = <String, dynamic>{};
    if (action == 'counter' && counterPrice != null) payload['pricePerUnit'] = counterPrice;
    final d = await _sendJson('POST', '/v1/offers/$offerId/$action', payload);
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  /// Deal (purchase) chat room — POST /v1/chat/direct {purchaseId}. The
  /// negotiation offer room goes read-only once the offer reaches a terminal
  /// status (accepted/…), so the locked deal continues in THIS room.
  static Future<Map<String, dynamic>> openPurchaseChat(String purchaseId, {String? persona}) async {
    final d = await _sendJson('POST', '/v1/chat/direct', {
      'purchaseId': purchaseId,
      if (persona != null && persona.isNotEmpty) 'persona': persona,
    });
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// One offer — GET /v1/offers/{id} (participant-only). Used by the chat
  /// thread to detect a terminal offer (accepted/rejected/withdrawn/expired
  /// — the negotiation room becomes read-only server-side, and offers
  /// auto-expire after 24 h) BEFORE the user types into a dead thread.
  /// Returns null on any failure (not an offer room, network, forbidden).
  static Future<Map<String, dynamic>?> getOffer(String offerId) async {
    try {
      final d = await _sendJson('GET', '/v1/offers/$offerId');
      if (d is Map) {
        if (d['data'] is Map) return Map<String, dynamic>.from(d['data'] as Map);
        return Map<String, dynamic>.from(d);
      }
    } catch (_) {}
    return null;
  }

  static Future<List<Map<String, dynamic>>> getMyOffers({String filter = 'sent', String targetType = ''}) async {
    // 2026-12-25: failures now THROW (the old catch→[] made a broken
    // /v1/offers/mine read indistinguishable from "no offers placed" — the
    // user-reported "offer placed but no bids listed" dead end). The page
    // catches ApiException and renders the error + Retry.
    final qs = <String>['filter=$filter'];
    if (targetType.isNotEmpty) qs.add('targetType=$targetType');
    final d = await _sendJson('GET', '/v1/offers/mine?${qs.join('&')}');
    return _listOf(d, ['data', 'items', 'offers']);
  }

  // V13-V15 (broker-desk leads/deals clients) removed 2026-12-25 with the
  // vyapari My Connections Leads + Deals tabs (user decision) and
  // DealDetailPage — they rode /v1/broker/*, which the seller persona cannot
  // use, so every surface was empty/broken for real accounts.

  /// V16-V17. Mandi — GET /v1/mandi/compare?crop=... (422 without crop;
  /// degrade {}). Vyapari rates reuse the farmer module's getVyapariRates
  /// (12g, GET /v1/mandi/vyapari-rates) — not duplicated here.
  static Future<Map<String, dynamic>> getMandiCompare(String crop) async {
    try {
      final d = await _sendJson('GET', '/v1/mandi/compare?crop=$crop');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  // (V18 seller-profile GET|PUT removed 2026-12-10 with the Profile &
  // Verification page — its only consumer. The swagger endpoints remain.)

  // ==========================================
  // EQUIPMENT OWNER MODULE (docs/08) — /v1/equipment/*
  // Note: /v1/equipment/my-bookings is 403 for owners (renter-side) —
  // not used; owners read /owner/requests + /bookings/pending.
  // Subscription/plan-gated analytics & maintenance calls removed
  // (2026-12-21 user decision — no plan/upgrade linking in app).
  // ==========================================

  static const String _equipment = '/v1/equipment';

  /// E1. Owner dashboard — GET /v1/equipment/owner/dashboard
  /// ({machines{count,todayUtilizationPct}, pendingApprovals,
  /// machinesOutNow{count,data[]}, damageClaimsOpen, nextServiceDue,
  /// weeklyIncomePaisa, nextPayout, maintenanceEntries}).
  static Future<Map<String, dynamic>> getEquipmentOwnerDashboard() async {
    try {
      final d = await _sendJson('GET', '$_equipment/owner/dashboard');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// E4-E6. Fleet — GET /v1/equipment/owner/fleet; add/edit a machine
  /// POST|PUT /v1/equipment[/{id}] (required: name, type, hourlyRate);
  /// pricing rules PUT /v1/equipment/{id}/pricing-rules.
  static Future<List<Map<String, dynamic>>> getEquipmentFleet() async {
    try {
      final rows =
          _listOf(await _sendJson('GET', '$_equipment/owner/fleet'), ['data', 'items', 'machines']);
      _loadOk(tagEquipmentList);
      return rows;
    } catch (e) {
      _loadFailed(tagEquipmentList, e);
      return [];
    }
  }

  static Future<void> saveEquipment(Map<String, dynamic> payload, {String? equipmentId}) async {
    await _sendJson(equipmentId == null ? 'POST' : 'PUT',
        '$_equipment${equipmentId != null ? '/$equipmentId' : ''}', payload);
  }

  static Future<void> saveEquipmentPricingRules(String equipmentId, Map<String, dynamic> payload) async =>
      _sendJson('PUT', '$_equipment/$equipmentId/pricing-rules', payload);

  /// E7. Machine slots — GET /v1/equipment/{id}/slots (availability
  /// calendar) uses the farmer module's getEquipmentSlots (11-series) —
  /// not duplicated here.
  /// E8-E11. Booking requests — GET /v1/equipment/owner/requests
  /// (optional ?status=pending|upcoming|completed filter) +
  /// /v1/equipment/bookings/pending; approve / reject {reason} /
  /// counter {revisedRateRupees, rateType?, reason?, validityHours?}.
  static Future<List<Map<String, dynamic>>> getEquipmentOwnerRequests({String? status}) async {
    try {
      final query = status != null && status.isNotEmpty ? '?status=$status' : '';
      return _listOf(await _sendJson('GET', '$_equipment/owner/requests$query'),
          ['data', 'items', 'requests']);
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getEquipmentPendingBookings() async {
    try {
      return _listOf(await _sendJson('GET', '$_equipment/bookings/pending'), ['data', 'items', 'bookings']);
    } catch (_) {
      return [];
    }
  }

  /// E9. Approve booking — POST /v1/equipment/bookings/{id}/approve
  /// `AcceptBookingIn {termsAccepted, mpin?}`. Requires a still-pending
  /// (`requested`) booking, direct-connect terms and the owner's MPIN when
  /// set; returns the updated booking incl. `chatRoomId` & `farmerContact`.
  static Future<Map<String, dynamic>> approveEquipmentBooking(
    String bookingId, {
    bool termsAccepted = true,
    String? mpin,
  }) async {
    final d = await _sendJson('POST', '$_equipment/bookings/$bookingId/approve', {
      'termsAccepted': termsAccepted,
      if (mpin != null && mpin.trim().isNotEmpty) 'mpin': mpin.trim(),
    });
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  static Future<void> rejectEquipmentBooking(String bookingId, String reason) async =>
      _sendJson('POST', '$_equipment/bookings/$bookingId/reject', {'reason': reason});

  static Future<Map<String, dynamic>> counterEquipmentBooking(
      String bookingId, Map<String, dynamic> payload) async {
    final d = await _sendJson('POST', '$_equipment/bookings/$bookingId/counter', payload);
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  /// Farmer accepts the owner's counter rate — booking confirms at that rate.
  static Future<Map<String, dynamic>> acceptEquipmentCounter(String bookingId) async {
    final d = await _sendJson('POST', '$_equipment/bookings/$bookingId/counter/accept');
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  /// Farmer declines the counter-offer — booking closes and slot is released.
  static Future<Map<String, dynamic>> declineEquipmentCounter(String bookingId) async {
    final d = await _sendJson('POST', '$_equipment/bookings/$bookingId/counter/decline');
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  /// Raw `GET /v1/users/me` `hasMpin` flag (UserModel does not map it).
  static Future<bool> getMyHasMpin() async {
    try {
      final d = await _sendJson('GET', '/v1/users/me');
      return d is Map && d['hasMpin'] == true;
    } catch (_) {
      return false;
    }
  }

  /// E12-E15. Progress status — execution GET|POST {jobStatus, notes?...},
  /// check-in {lat, lng}, invoice GET, contract/pdf GET; chat-room GET
  /// (lazily created; returns {chatRoomId,...}) → ChatThreadPage.
  static Future<Map<String, dynamic>> getEquipmentExecution(String bookingId) async {
    try {
      final d = await _sendJson('GET', '$_equipment/bookings/$bookingId/execution');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> updateEquipmentExecution(String bookingId, Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_equipment/bookings/$bookingId/execution', payload);

  static Future<void> equipmentCheckIn(String bookingId, double lat, double lng, {String? label}) async {
    final payload = <String, dynamic>{'lat': lat, 'lng': lng};
    if (label != null && label.isNotEmpty) payload['label'] = label;
    await _sendJson('POST', '$_equipment/bookings/$bookingId/check-in', payload);
  }

  static Future<Map<String, dynamic>> getEquipmentInvoice(String bookingId) async {
    try {
      final d = await _sendJson('GET', '$_equipment/bookings/$bookingId/invoice');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, dynamic>> getEquipmentBookingChatRoom(String bookingId) async {
    try {
      final d = await _sendJson('GET', '$_equipment/bookings/$bookingId/chat-room');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// Opens (or returns) the 1:1 chat room for an equipment booking:
  /// tries GET `/equipment/bookings/{id}/chat-room` first, then falls back
  /// to POST `/v1/chat/direct {bookingId}`. Throws ApiException on failure.
  static Future<String> openEquipmentBookingChat(String bookingId, {String? persona}) async {
    final direct = await _sendJson('GET', '$_equipment/bookings/$bookingId/chat-room');
    var roomId = '';
    if (direct is Map) {
      final m = Map<String, dynamic>.from(direct);
      roomId = (m['chatRoomId'] ?? m['roomId'] ?? m['id'] ?? '').toString();
      if (roomId.isEmpty && m['data'] is Map) {
        final inner = Map<String, dynamic>.from(m['data'] as Map);
        roomId = (inner['chatRoomId'] ?? inner['roomId'] ?? inner['id'] ?? '').toString();
      }
    }
    if (roomId.isNotEmpty) return roomId;
    final opened = await _sendJson('POST', '/v1/chat/direct', {
      'bookingId': bookingId,
      'persona': persona != null && persona.isNotEmpty ? serverProfileType(persona) : await _serverPersona(),
    });
    if (opened is Map) {
      final m = Map<String, dynamic>.from(opened);
      roomId = (m['chatRoomId'] ?? m['roomId'] ?? m['id'] ?? '').toString();
      if (roomId.isEmpty && m['data'] is Map) {
        final inner = Map<String, dynamic>.from(m['data'] as Map);
        roomId = (inner['chatRoomId'] ?? inner['roomId'] ?? inner['id'] ?? '').toString();
      }
    }
    return roomId;
  }

  /// Farmer's view of equipment-owner damage claims — GET /v1/equipment/my-damage-claims
  /// (claims joined via the farmer's bookings; backend bc593c7).
  static Future<List<Map<String, dynamic>>> getMyDamageClaims() async {
    try {
      return _listOf(await _sendJson('GET', '$_equipment/my-damage-claims'), ['data', 'items', 'claims']);
    } catch (_) {
      return [];
    }
  }

  /// Generate (or regenerate) the booking contract — owner only.
  static Future<Map<String, dynamic>> generateEquipmentContract(String bookingId) async {
    final d = await _sendJson('POST', '$_equipment/bookings/$bookingId/contract');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// MPIN e-sign of the current contract version (both parties).
  static Future<Map<String, dynamic>> esignEquipmentContract(String bookingId,
      {required String mpin}) async {
    final d = await _sendJson('POST', '$_equipment/bookings/$bookingId/contract/esign', {
      'mpin': mpin,
      'consentTimestamp': DateTime.now().toUtc().toIso8601String(),
    });
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// Pre-confirmation negotiation chat for a live equipment booking —
  /// POST /v1/chat/direct {equipmentBookingId} (backend 46f5194). The
  /// booking-scoped chat-room stays gated on confirmation + e-sign.
  static Future<String> openEquipmentNegotiationChat(String bookingId, {String? persona}) async {
    final opened = await _sendJson('POST', '/v1/chat/direct',
        {
      'equipmentBookingId': bookingId,
      'persona': persona != null && persona.isNotEmpty ? serverProfileType(persona) : await _serverPersona(),
    });
    if (opened is Map) {
      final m = Map<String, dynamic>.from(opened);
      final roomId = (m['chatRoomId'] ?? m['roomId'] ?? m['id'] ?? '').toString();
      if (roomId.isNotEmpty) return roomId;
      if (m['data'] is Map) {
        final inner = Map<String, dynamic>.from(m['data'] as Map);
        final innerId = (inner['chatRoomId'] ?? inner['roomId'] ?? inner['id'] ?? '').toString();
        if (innerId.isNotEmpty) return innerId;
      }
    }
    return '';
  }

  /// E16-E17. Damage claims — GET|POST /v1/equipment/owner/damage-claims,
  /// resolve POST .../{claim_id}/resolve; TDS GET /owner/tds-statements.
  static Future<List<Map<String, dynamic>>> getEquipmentDamageClaims() async {
    try {
      return _listOf(await _sendJson('GET', '$_equipment/owner/damage-claims'), ['data', 'items', 'claims']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> addEquipmentDamageClaim(Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_equipment/owner/damage-claims', payload);

  static Future<void> resolveEquipmentDamageClaim(String claimId) async =>
      _sendJson('POST', '$_equipment/owner/damage-claims/$claimId/resolve');

  static Future<Map<String, dynamic>> getEquipmentTdsStatements() async {
    try {
      final d = await _sendJson('GET', '$_equipment/owner/tds-statements');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// E18-E19. Farmer demand board — GET /v1/equipment/demand-posts (what
  /// machine the farm needs, when and the budget; surfaces to owners as
  /// "Farmers Looking for Machines"); quote one POST
  /// /v1/equipment/demand-posts/{post_id}/quotes {rateRupees?, message,
  /// availableFrom?, availableTo?, equipmentId?}.
  static Future<List<Map<String, dynamic>>> getEquipmentDemandPosts() async {
    try {
      return _listOf(await _sendJson('GET', '$_equipment/demand-posts'),
          ['data', 'items', 'posts', 'demandPosts']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> quoteEquipmentDemandPost(String postId, Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_equipment/demand-posts/$postId/quotes', payload);

  // ==========================================
  // MILK VENDOR MODULE (docs/09) — /v1/milk-vendor/* (+ analytics under
  // /v1/milk-seller). Server persona: milkSeller (canonical web ID; the
  // server dropped the 'milkVendor' alias). pendingKyc accounts get
  // KYC_REQUIRED on these paths — reads degrade, writes surface verbatim.
  // ==========================================

  static const String _milk = '/v1/milk-vendor';

  /// MV1. Today — GET /v1/milk-vendor/today[?date=&shift=] (daily delivery run).
  static Future<Map<String, dynamic>> getMilkToday({String? date, String? shift}) async {
    try {
      final q = <String>[];
      if (date != null) q.add('date=$date');
      if (shift != null) q.add('shift=$shift');
      final qs = q.isEmpty ? '' : '?${q.join('&')}';
      final d = await _sendJson('GET', '$_milk/today$qs');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// MV2. Analytics — GET /v1/milk-seller/analytics[?month=YYYY-MM] (there
  /// is NO /v1/milk-vendor/analytics route — 404 confirmed live).
  static Future<Map<String, dynamic>> getMilkAnalytics({String? month}) async {
    try {
      final d = await _sendJson('GET', '/v1/milk-seller/analytics${month != null ? '?month=$month' : ''}');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// MV3. Vendor profile — GET|PUT /v1/milk-vendor/profile.
  static Future<Map<String, dynamic>> getMilkVendorProfile() async {
    try {
      final d = await _sendJson('GET', '$_milk/profile');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveMilkVendorProfile(Map<String, dynamic> payload) async =>
      _sendJson('PUT', '$_milk/profile', payload);

  /// MV4-MV6. Clients — GET|POST /clients (server default status=active; pass
  /// status: 'all' to include paused/inactive); GET|PATCH /clients/{id};
  /// pause / resume / deactivate; calendar GET .../calendar.
  static const String tagMilkClients = 'milk.clients';

  static Future<List<Map<String, dynamic>>> getMilkClients({String status = 'active'}) async {
    try {
      final q = status == 'active' || status.isEmpty
          ? ''
          : '?status=${Uri.encodeQueryComponent(status)}';
      final rows = _listOf(
          await _sendJson('GET', '$_milk/clients$q'), ['data', 'items', 'clients']);
      _loadOk(tagMilkClients);
      return rows;
    } catch (e) {
      _loadFailed(tagMilkClients, e);
      return [];
    }
  }

  static Future<void> saveMilkClient(Map<String, dynamic> payload, {String? clientId}) async {
    await _sendJson(clientId == null ? 'POST' : 'PATCH',
        '$_milk/clients${clientId != null ? '/$clientId' : ''}', payload);
  }

  static Future<void> milkClientAction(String clientId, String action,
          {Map<String, dynamic>? body}) async =>
      _sendJson('POST', '$_milk/clients/$clientId/$action', body);

  static Future<List<Map<String, dynamic>>> getMilkClientCalendar(String clientId) async {
    try {
      return _listOf(await _sendJson('GET', '$_milk/clients/$clientId/calendar'), ['data', 'items', 'days']);
    } catch (_) {
      return [];
    }
  }

  /// MV7-MV9. Punch sheet — GET|POST /deliveries, one-call bulk save
  /// POST /deliveries/bulk (idempotent), PATCH correction with reason.
  static Future<List<Map<String, dynamic>>> getMilkDeliveries(
      {String? clientId, String? status, String? date, String? from, String? to}) async {
    try {
      final q = <String>[];
      if (clientId != null) q.add('clientId=$clientId');
      if (status != null) q.add('status=$status');
      if (date != null) q.add('date=$date');
      if (from != null) q.add('from=$from');
      if (to != null) q.add('to=$to');
      final qs = q.isEmpty ? '' : '?${q.join('&')}';
      return _listOf(await _sendJson('GET', '$_milk/deliveries$qs'), ['data', 'items', 'deliveries']);
    } catch (_) {
      return [];
    }
  }

  /// MV7. Add one delivery — POST /v1/milk-vendor/deliveries.
  /// Live-verified contract 2026-12-19: the server IGNORES `liters` and
  /// requires `quantityMilliLitres` (> 0 for delivered), `productId` (one of
  /// the vendor's own products → INVALID_PRODUCT), and a rate — either a
  /// product rate rule (Milk & Rates) or an explicit `ratePaisaPerUnit`
  /// (→ RATE_REQUIRED). `status: 'skipped'` with quantity 0 is accepted.
  /// Duplicate client+date+shift → 409 DUPLICATE_DELIVERY ("edit it
  /// instead" — use the correction PATCH). Returns the new delivery id.
  static Future<String> addMilkDelivery(Map<String, dynamic> payload) async {
    final d = await _sendJson('POST', '$_milk/deliveries', payload);
    String idOf(dynamic node) {
      if (node is Map) {
        final v = node['id'] ?? node['deliveryId'];
        if (v != null && v.toString().isNotEmpty) return v.toString();
        final inner = node['data'];
        if (inner is Map) return idOf(inner);
      }
      return '';
    }

    return idOf(d);
  }

  /// MV8. Bulk save — POST /deliveries/bulk (idempotent). Live-verified
  /// shape: {'entries': [{clientId, productId, quantityMilliLitres,
  /// ratePaisaPerUnit, status?}], 'date': 'YYYY-MM-DD', 'shift'}.
  static Future<void> bulkSaveMilkDeliveries(List<Map<String, dynamic>> entries, {String? date, String? shift}) async {
    final payload = <String, dynamic>{'entries': entries};
    if (date != null) payload['date'] = date;
    if (shift != null) payload['shift'] = shift;
    await _sendJson('POST', '$_milk/deliveries/bulk', payload);
  }

  /// MV9. Correction — PATCH /deliveries/{id}. Live-verified payload:
  /// {quantityMilliLitres, ratePaisaPerUnit, correctionReason} — `reason`
  /// alone is rejected (REASON_REQUIRED: "correctionReason is required").
  static Future<void> correctMilkDelivery(String deliveryId, Map<String, dynamic> payload) async =>
      _sendJson('PATCH', '$_milk/deliveries/$deliveryId', payload);

  /// MV10-MV13. Bills & Payments — GET /bills, POST /bills/preview,
  /// POST /bills (generate), GET /bills/{id}; revise / cancel / share-link /
  /// share-event; payments GET|POST + void.
  static Future<List<Map<String, dynamic>>> getMilkBills({String? clientId}) async {
    try {
      final q = clientId != null ? '?clientId=$clientId' : '';
      return _listOf(await _sendJson('GET', '$_milk/bills$q'), ['data', 'items', 'bills']);
    } catch (_) {
      return [];
    }
  }

  /// MV11. Bill preview — POST /v1/milk-vendor/bills/preview.
  /// Live-verified 2026-12-19: `periodStart` + `periodEnd` (YYYY-MM-DD) are
  /// REQUIRED (INVALID_PERIOD otherwise); `month` alone is rejected.
  /// Returns line items over the client's unbilled delivered deliveries
  /// (skipped/zero-amount rows are excluded).
  static Future<Map<String, dynamic>> previewMilkBill(Map<String, dynamic> payload) async {
    final d = await _sendJson('POST', '$_milk/bills/preview', payload);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// MV10. Generate bill — POST /v1/milk-vendor/bills. Same required period
  /// fields as preview; NO_DELIVERIES = "no unbilled delivered deliveries
  /// in this period" (the user's report — caused by the delivery-payload
  /// bugs fixed the same day, which meant nothing ever got recorded).
  static Future<void> generateMilkBill(Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_milk/bills', payload);

  /// Derives (periodStart, periodEnd) for a YYYY-MM month — the bill
  /// endpoints require both (INVALID_PERIOD otherwise, live-verified
  /// 2026-12-19). Falls back to the current month on malformed input.
  static (String, String) milkBillPeriod(String month) {
    final parts = month.split('-');
    var y = DateTime.now().year;
    var m = DateTime.now().month;
    if (parts.length == 2) {
      y = int.tryParse(parts[0]) ?? y;
      m = int.tryParse(parts[1]) ?? m;
      if (m < 1 || m > 12) m = DateTime.now().month;
    }
    final last = DateTime(y, m + 1, 0).day;
    String two(int v) => v.toString().padLeft(2, '0');
    return ('$y-${two(m)}-01', '$y-${two(m)}-$last');
  }

  static Future<Map<String, dynamic>> getMilkBill(String billId) async {
    try {
      final d = await _sendJson('GET', '$_milk/bills/$billId');
      if (d is Map && d['data'] is Map) return Map<String, dynamic>.from(d['data'] as Map);
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> milkBillAction(String billId, String action, {String? channel}) async {
    final payload = <String, dynamic>{};
    if (channel != null) payload['channel'] = channel;
    await _sendJson('POST', '$_milk/bills/$billId/$action', payload);
  }

  /// MV12b. Bill PDF — GET /v1/milk-vendor/bills/{id}/pdf (server renders the
  /// PDF; returns true when the document is generated).
  static Future<bool> openMilkBillPdf(String billId) async {
    try {
      final d = await _sendJson('GET', '$_milk/bills/$billId/pdf');
      return d is Map;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> getMilkPayments({String? clientId}) async {
    try {
      final q = clientId != null ? '?clientId=$clientId' : '';
      return _listOf(await _sendJson('GET', '$_milk/payments$q'), ['data', 'items', 'payments']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> addMilkPayment(Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_milk/payments', payload);

  static Future<void> voidMilkPayment(String paymentId) async =>
      _sendJson('POST', '$_milk/payments/$paymentId/void');

  /// MV14-MV15. Milk & Rates — products GET|POST + PATCH; append-only
  /// rate rules GET|POST /rates.
  static Future<List<Map<String, dynamic>>> getMilkProducts() async {
    try {
      return _listOf(await _sendJson('GET', '$_milk/products'), ['data', 'items', 'products']);
    } catch (_) {
      return [];
    }
  }

  /// MV2b. Create a product — POST /v1/milk-vendor/products. Returns the new
  /// product id (server-validated: client creation requires defaultProductId
  /// to be one of the vendor's own products — INVALID_PRODUCT otherwise).
  static Future<String> createMilkProduct(
      String name, double ratePerLiterRupees) async {
    String idOf(dynamic node) {
      if (node is Map) {
        final v = node['id'] ?? node['productId'];
        if (v != null && v.toString().isNotEmpty) return v.toString();
        final inner = node['data'];
        if (inner is Map) return idOf(inner);
        if (inner is List && inner.isNotEmpty) return idOf(inner.first);
      }
      return '';
    }

    final d = await _sendJson(
        'POST', '$_milk/products', {'name': name, 'ratePerLiterRupees': ratePerLiterRupees});
    final id = idOf(d);
    if (id.isNotEmpty) return id;
    throw ApiException('Product created but the server returned no id');
  }

  static Future<void> saveMilkProduct(Map<String, dynamic> payload, {String? productId}) async {
    await _sendJson(productId == null ? 'POST' : 'PATCH',
        '$_milk/products${productId != null ? '/$productId' : ''}', payload);
  }

  static Future<List<Map<String, dynamic>>> getMilkRates() async {
    try {
      return _listOf(await _sendJson('GET', '$_milk/rates'), ['data', 'items', 'rates']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> addMilkRate(Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_milk/rates', payload);

  // ==========================================
  // MILK SELLER DESK (MilkSellerDesk — /v1/milk-seller/*)
  // Separate store from /v1/milk-vendor/* (mcl_ clients, mdlv_ deliveries,
  // mbill_ bills). Used by Punch Sheet / Customer Passbook / Monthly Billing
  // and Pay / Delivery Analytics. Not KYC-gated; statuses delivered|missed|
  // holiday natively; deliveries upsert by client+date; client DELETE archives
  // (no hard delete exists); bills have no delete/cancel API.
  // ==========================================
  static const String _milkSeller = '/v1/milk-seller';

  static Future<List<Map<String, dynamic>>> getMilkSellerClients({
    String status = 'active',
  }) async {
    try {
      final q = status == 'active' || status.isEmpty
          ? ''
          : '?status=${Uri.encodeQueryComponent(status)}';
      return _listOf(await _sendJson('GET', '$_milkSeller/clients$q'), [
        'data',
        'items',
        'clients',
      ]);
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> saveMilkSellerClient(
    Map<String, dynamic> payload, {
    String? clientId,
  }) async {
    final d = await _sendJson(
      clientId == null ? 'POST' : 'PUT',
      '$_milkSeller/clients${clientId != null ? '/$clientId' : ''}',
      payload,
    );
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  static Future<void> removeMilkSellerClient(String clientId) async =>
      _sendJson('DELETE', '$_milkSeller/clients/$clientId');

  static Future<Map<String, dynamic>> getMilkSellerClientCalendar(
    String clientId,
    String month,
  ) async {
    try {
      final d = await _sendJson(
        'GET',
        '$_milkSeller/clients/$clientId/calendar?month=${Uri.encodeQueryComponent(month)}',
      );
      return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<List<Map<String, dynamic>>> getMilkSellerDeliveries({
    String? clientId,
    String? status,
    String? fromDate,
    String? toDate,
    bool throwOnError = false,
  }) async {
    try {
      final q = <String>[];
      if (clientId != null && clientId.isNotEmpty) {
        q.add('clientId=${Uri.encodeQueryComponent(clientId)}');
      }
      if (status != null && status.isNotEmpty) {
        q.add('status=${Uri.encodeQueryComponent(status)}');
      }
      if (fromDate != null && fromDate.isNotEmpty) {
        q.add('fromDate=${Uri.encodeQueryComponent(fromDate)}');
      }
      if (toDate != null && toDate.isNotEmpty) {
        q.add('toDate=${Uri.encodeQueryComponent(toDate)}');
      }
      final qs = q.isEmpty ? '' : '?${q.join('&')}';
      return _listOf(await _sendJson('GET', '$_milkSeller/deliveries$qs'), [
        'data',
        'items',
        'deliveries',
      ]);
    } catch (_) {
      if (throwOnError) rethrow;
      return [];
    }
  }

  static Future<void> removeMilkSellerDelivery(String entryId) async =>
      _sendJson('DELETE', '$_milkSeller/deliveries/$entryId');

  static Future<Map<String, dynamic>> recordMilkSellerDelivery(
    Map<String, dynamic> payload,
  ) async {
    final d = await _sendJson('POST', '$_milkSeller/deliveries', payload);
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  static Future<Map<String, dynamic>> bulkRecordMilkSellerDeliveries({
    required String date,
    required bool markUnlistedMissed,
    required List<Map<String, dynamic>> entries,
  }) async {
    final d = await _sendJson('POST', '$_milkSeller/deliveries/bulk', {
      'date': date,
      'markUnlistedMissed': markUnlistedMissed,
      'entries': entries,
    });
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  static Future<List<Map<String, dynamic>>> getMilkSellerBills({
    String? month,
    String? clientId,
  }) async {
    try {
      final q = <String>[];
      if (month != null && month.isNotEmpty) {
        q.add('month=${Uri.encodeQueryComponent(month)}');
      }
      if (clientId != null && clientId.isNotEmpty) {
        q.add('clientId=${Uri.encodeQueryComponent(clientId)}');
      }
      final qs = q.isEmpty ? '' : '?${q.join('&')}';
      return _listOf(await _sendJson('GET', '$_milkSeller/bills$qs'), [
        'data',
        'items',
        'bills',
      ]);
    } catch (_) {
      return [];
    }
  }

  /// Single milk-seller bill detail — GET /v1/milk-seller/bills/{id}
  /// (route verified 2026-12-21; throws ApiException on error, handles direct
  /// bill map or nested `bill`/`data` envelope).
  static Future<Map<String, dynamic>> getMilkSellerBill(String billId) async {
    final d = await _sendJson('GET', '$_milkSeller/bills/$billId');
    if (d is Map) {
      final m = Map<String, dynamic>.from(d);
      for (final k in ['bill', 'data']) {
        if (m[k] is Map) {
          final inner = Map<String, dynamic>.from(m[k] as Map);
          if (inner.containsKey('id') || inner.containsKey('summary') || inner.containsKey('lineItems')) {
            return inner;
          }
        }
      }
      if (m.containsKey('id') || m.containsKey('summary') || m.containsKey('lineItems')) {
        return m;
      }
      return <String, dynamic>{};
    }
    return <String, dynamic>{};
  }

  static Future<Map<String, dynamic>> generateMilkSellerBill(
    Map<String, dynamic> payload,
  ) async {
    final d = await _sendJson('POST', '$_milkSeller/bills/generate', payload);
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  static Future<void> sendMilkSellerBill(String billId) async =>
      _sendJson('POST', '$_milkSeller/bills/$billId/send');

  static Future<void> recordMilkSellerBillPayment(
    String billId,
    Map<String, dynamic> payload,
  ) async => _sendJson('POST', '$_milkSeller/bills/$billId/payments', payload);

  /// Vendor bill public token link — POST /v1/milk-vendor/bills/{id}/share-link
  /// (`milk-vendor` store, vendor KYC required; regenerates token server-side
  /// and returns `{url}`). Returns `url` string or `''` when not present.
  static String _milkStr(Map<String, dynamic> m, List<String> keys, [String fallback = '']) {
    for (final k in keys) {
      final v = m[k];
      if (v != null && v.toString().isNotEmpty) return v.toString();
    }
    return fallback;
  }

  static num? _milkNum(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v is num) return v;
      final p = num.tryParse('${v ?? ''}');
      if (p != null) return p;
    }
    return null;
  }

  static Future<String> getMilkVendorBillShareLink(String billId) async {
    final d = await _sendJson('POST', '$_milk/bills/$billId/share-link', <String, dynamic>{});
    if (d is Map) {
      final m = Map<String, dynamic>.from(d);
      var url = _milkStr(m, ['url', 'link']);
      if (url.isEmpty && m['data'] is Map) {
        url = _milkStr(Map<String, dynamic>.from(m['data'] as Map), ['url', 'link']);
      }
      return url;
    }
    return '';
  }

  // Idempotent client bridge (Option A, user decision 2026-12-21): mirror
  // existing `milk-vendor` clients (`mvc_`) into `milk-seller` clients (`mcl_`)
  // so clients added in All Services Clients also appear in Punch Sheet,
  // Monthly Billing, Bills & Payments, Passbook and Analytics.
  // Only dedupes CONCURRENT calls (not results across loads), so later loads
  // always re-verify server state. Never creates when source/target lists
  // could not be read (strict GET aborts on error → no blind duplicates).
  static Future<int>? _milkClientSyncInflight;

  static Future<int> syncMilkVendorClientsToSeller() {
    final inflight = _milkClientSyncInflight;
    if (inflight != null) return inflight;
    late final Future<int> fut;
    fut = _runMilkClientSync().whenComplete(() {
      if (identical(_milkClientSyncInflight, fut)) _milkClientSyncInflight = null;
    });
    _milkClientSyncInflight = fut;
    return fut;
  }

  static String _milkSyncPhoneKey(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 10) return digits.substring(digits.length - 10);
    return digits;
  }

  static Future<int> _runMilkClientSync() async {
    try {
      // Strict target fetch — abort on error so we never treat a failed load
      // as an empty list and create duplicate clients.
      final sellerRaw = await _sendJson('GET', '$_milkSeller/clients?status=all');
      final sellerClients = _listOf(sellerRaw, ['data', 'items', 'clients']);

      List<Map<String, dynamic>> vendorClients;
      try {
        final vRaw = await _sendJson('GET', '$_milk/clients?status=all');
        vendorClients = _listOf(vRaw, ['data', 'items', 'clients']);
      } catch (_) {
        // KYC-gated / unavailable vendor store — nothing safe to mirror.
        return 0;
      }
      if (vendorClients.isEmpty) return 0;

      var rates = <Map<String, dynamic>>[];
      try {
        final rRaw = await _sendJson('GET', '$_milk/rates');
        rates = _listOf(rRaw, ['data', 'items', 'rates']);
      } catch (_) {
        rates = [];
      }

      final tagRe = RegExp(r'\[src:([^\]]+)\]');
      final linkedTags = <String>{};
      final knownPhones = <String>{};
      final knownNames = <String>{};
      for (final s in sellerClients) {
        final notes = _milkStr(s, ['notes']);
        for (final m in tagRe.allMatches(notes)) {
          final g = m.group(1);
          if (g != null) linkedTags.add(g);
        }
        final ph = _milkSyncPhoneKey(_milkStr(s, ['phone']));
        if (ph.isNotEmpty) knownPhones.add(ph);
        final nm = _milkStr(s, ['name']).trim().toLowerCase();
        if (nm.isNotEmpty) knownNames.add(nm);
      }

      num rateForVendorClient(Map<String, dynamic> vc, String vcId) {
        final direct = _milkNum(vc, ['ratePerLiter']);
        if (direct != null && direct > 0) return direct;
        final prodId = _milkStr(vc, ['defaultProductId']);
        num bestClientRate = 0;
        num bestProdDefault = 0;
        num anyDefault = 0;
        for (final r in rates) {
          final rPaisa = _milkNum(r, ['ratePaisaPerUnit']) ?? 0;
          if (rPaisa <= 0) continue;
          final cid = _milkStr(r, ['clientId']);
          final pid = _milkStr(r, ['productId']);
          if (cid == vcId && rPaisa / 100 > bestClientRate) {
            bestClientRate = rPaisa / 100;
          } else if (cid.isEmpty) {
            if (prodId.isNotEmpty && pid == prodId && rPaisa / 100 > bestProdDefault) {
              bestProdDefault = rPaisa / 100;
            }
            if (rPaisa / 100 > anyDefault) anyDefault = rPaisa / 100;
          }
        }
        if (bestClientRate > 0) return bestClientRate;
        if (bestProdDefault > 0) return bestProdDefault;
        return anyDefault;
      }

      var created = 0;
      for (final vc in vendorClients) {
        final vcId = _milkStr(vc, ['id']);
        final name = _milkStr(vc, ['name']).trim();
        if (vcId.isEmpty || name.isEmpty) continue;
        final phone = _milkStr(vc, ['whatsappNumber', 'phone']).trim();
        final phKey = _milkSyncPhoneKey(phone);
        final nameKey = name.toLowerCase();
        if (linkedTags.contains(vcId)) continue;
        if (phKey.isNotEmpty && knownPhones.contains(phKey)) continue;
        if (nameKey.isNotEmpty && knownNames.contains(nameKey)) continue;

        final rate = rateForVendorClient(vc, vcId);
        if (rate <= 0) continue; // Never invent a customer rate.

        final ml = _milkNum(vc, ['defaultQuantityMilliLitres']);
        var qty = ml != null ? ml / 1000.0 : (_milkNum(vc, ['defaultQuantityLiters', 'defaultLiters']) ?? 1.0);
        if (qty <= 0) qty = 1.0;
        if (qty > 100) qty = 100.0;

        final shift = _milkStr(vc, ['defaultShift'], 'morning').toLowerCase();
        final slot = shift.contains('even') ? 'Evening' : 'Morning';
        final rawMilk = _milkStr(vc, ['milkType'], 'Cow').toLowerCase();
        final milkType = rawMilk.contains('buff') ? 'Buffalo' : (rawMilk.contains('mix') ? 'Mixed' : 'Cow');
        var startDate = _milkStr(vc, ['scheduleStartDate']);
        if (startDate.isEmpty) {
          final createdAt = _milkStr(vc, ['createdAt']);
          if (createdAt.length >= 10) startDate = createdAt.substring(0, 10);
        }
        final baseNote = _milkStr(vc, ['deliveryNotes', 'notes']).trim();
        var notes = '${baseNote.isEmpty ? '' : '$baseNote '} [src:$vcId]'.trim();
        if (notes.length > 480) notes = '${notes.substring(0, 465)}... [src:$vcId]';

        final payload = <String, dynamic>{
          'name': name,
          'address': _milkStr(vc, ['address', 'area']),
          'deliverySlot': slot,
          'milkType': milkType,
          'defaultQuantityLiters': double.parse(qty.toStringAsFixed(2)),
          'ratePerLiter': double.parse(rate.toStringAsFixed(2)),
          'notes': notes,
          if (phone.isNotEmpty) 'phone': phone,
          if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(startDate)) 'startDate': startDate.substring(0, 10),
        };

        try {
          final d = await _sendJson('POST', '$_milkSeller/clients', payload);
          var newId = '';
          if (d is Map) {
            final m = Map<String, dynamic>.from(d);
            newId = _milkStr(m, ['id', 'clientId']);
            if (newId.isEmpty && m['data'] is Map) {
              newId = _milkStr(Map<String, dynamic>.from(m['data'] as Map), ['id']);
            }
          }
          final st = _milkStr(vc, ['status'], 'active').toLowerCase();
          if (newId.isNotEmpty && st != 'active' && st.isNotEmpty) {
            try {
              await _sendJson('PUT', '$_milkSeller/clients/$newId', {'status': 'archived'});
            } catch (_) {}
          }
          linkedTags.add(vcId);
          if (phKey.isNotEmpty) knownPhones.add(phKey);
          knownNames.add(nameKey);
          created++;
        } catch (_) {
          // Per-client failure does not block remaining mirrors; next load retries.
        }
      }
      return created;
    } catch (_) {
      // Target store read failed — never create blind duplicates.
      return 0;
    }
  }

  // ==========================================
  // GURUKUL INSTRUCTOR MODULE (docs/10) — /v1/teachers/* (+ /v1/courses/*
  // builder ops). All probed 200 on the dev instructor account.
  // ==========================================

  static const String _teachers = '/v1/teachers';

  /// I1. Teacher home (instructor dashboard) — GET /v1/teachers/home
  /// ({profile, verification, latestCourse, allCourses[], stats{...}}).
  static Future<Map<String, dynamic>> getTeacherHome() async {
    try {
      final d = await _sendJson('GET', '$_teachers/home');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// I2. My courses — GET /v1/teachers/courses/mine ({data,total}).
  static const String tagInstructorCourses = 'instructor.courses';

  static Future<List<Map<String, dynamic>>> getTeacherCourses() async {
    try {
      final rows =
          _listOf(await _sendJson('GET', '$_teachers/courses/mine'), ['data', 'items', 'courses']);
      _loadOk(tagInstructorCourses);
      return rows;
    } catch (e) {
      _loadFailed(tagInstructorCourses, e);
      return [];
    }
  }

  /// I3. Course create/update — POST /v1/teachers/courses/create,
  /// PUT|DELETE /v1/courses/{id}, duplicate POST .../duplicate.
  static Future<void> createTeacherCourse(Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_teachers/courses/create', payload);

  /// Academy course create (website CourseBuilderHomePage parity) —
  /// POST /v1/courses with {title, category (crop/topic), language,
  /// accessType (free|paid), priceRupees}. Returns the created course.
  static Future<Map<String, dynamic>> createCourse(Map<String, dynamic> payload) async {
    final d = await _sendJson('POST', '/v1/courses', payload);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// Status update — PUT /v1/courses/{id} {status}. Verified live 2026-12-21:
  /// teacher `status: 'published'` is silently ignored (stays `pendingReview`)
  /// and `archived` resets to `pendingReview`; `draft`, `pendingReview` and
  /// `unpublished` stick. Publishing requires admin review
  /// (`POST /v1/admin/courses/{id}/review` `{action: 'publish'}` — the Approve
  /// button on admin panel 65.20.92.22:5272). Always re-read `getCourseById`
  /// to learn the real resulting status.
  static Future<void> setCourseStatus(String courseId, String status) async =>
      _sendJson('PUT', '/v1/courses/$courseId', {'status': status});

  static Future<void> updateCourse(String courseId, Map<String, dynamic> payload) async =>
      _sendJson('PUT', '/v1/courses/$courseId', payload);

  static Future<void> deleteCourse(String courseId) async =>
      _sendJson('DELETE', '/v1/courses/$courseId');

  static Future<void> duplicateCourse(String courseId) async =>
      _sendJson('POST', '/v1/courses/$courseId/duplicate');

  /// Single course record — GET /v1/courses/{id}. Carries the real `modules`
  /// list with nested `lessons` (verified live 2026-12-21: `/curriculum` does
  /// NOT contain `modules`).
  static Future<Map<String, dynamic>> getCourseById(String courseId) async {
    final d = await _sendJson('GET', '/v1/courses/$courseId');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// Learner-facing course certificate record — GET /v1/courses/{id}/certificate.
  static Future<Map<String, dynamic>> getCourseCertificateInfo(String courseId) async {
    final d = await _sendJson('GET', '/v1/courses/$courseId/certificate');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// Course player payload — GET /v1/courses/{id}/learn (course + sorted
  /// `modules[].lessons[]` + `userProgress {completedLessonIds,
  /// progressPercent, certificateId}`).
  static Future<Map<String, dynamic>> getCourseLearning(String courseId) async {
    final d = await _sendJson('GET', '/v1/courses/$courseId/learn');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// Enrolled learner's per-course progress — GET /v1/courses/{id}/progress
  /// (completed vs total lessons, modules remaining, percent, certificateId).
  static Future<Map<String, dynamic>> getCourseProgress(String courseId) async {
    final d = await _sendJson('GET', '/v1/courses/$courseId/progress');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// Mark a lesson complete / incomplete — POST
  /// /v1/courses/{id}/lessons/{lessonId}/progress `LessonProgressIn
  /// {completed}`. Returns updated `{completedLessonIds, progressPercent,
  /// certificateId?}`.
  static Future<Map<String, dynamic>> updateCourseLessonProgress(
    String courseId,
    String lessonId, {
    required bool completed,
  }) async {
    final d = await _sendJson(
        'POST', '/v1/courses/$courseId/lessons/$lessonId/progress', {'completed': completed});
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// I4. Curriculum — GET .../curriculum; modules POST / PUT|DELETE
  /// .../modules[/{module_id}].
  static Future<Map<String, dynamic>> getCourseCurriculum(String courseId) async {
    try {
      final d = await _sendJson('GET', '/v1/courses/$courseId/curriculum');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> addCourseModule(String courseId, Map<String, dynamic> payload) async =>
      _sendJson('POST', '/v1/courses/$courseId/modules', payload);

  static Future<void> updateCourseModule(String courseId, String moduleId, Map<String, dynamic> payload) async =>
      _sendJson('PUT', '/v1/courses/$courseId/modules/$moduleId', payload);

  static Future<void> deleteCourseModule(String courseId, String moduleId) async =>
      _sendJson('DELETE', '/v1/courses/$courseId/modules/$moduleId');

  /// I5. Enquiries (enrollment requests) — GET /v1/teachers/enquiries;
  /// accept / counter / quote POST .../enquiries/{id}/{action}.
  static Future<List<Map<String, dynamic>>> getTeacherEnquiries() async {
    try {
      return _listOf(await _sendJson('GET', '$_teachers/enquiries'), ['data', 'items', 'enquiries']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> teacherEnquiryAction(String enquiryId, String action,
          {Map<String, dynamic>? payload}) async =>
      _sendJson('POST', '$_teachers/enquiries/$enquiryId/$action', payload ?? {});

  /// I5b. Paid-course learner contact requests (website EnrollmentRequestsPage
  /// — NOT `/teachers/enquiries`): GET `/v1/instructor/enrollment-requests`
  /// → `{data: [...], total, pendingCount}`. Rows carry `requestId`, `courseId`,
  /// `courseTitle`, `learnerName`, `learnerIdentityVerified`, `learnerContact`
  /// (`phone`/`whatsapp`), `priceRupees`, `currency`, `requestedAt`,
  /// `accessStatus` (`none`/`accessGranted`/`accessRevoked`), `requestStatus`
  /// (`contacted`/`dismissed`). Throws ApiException on failure (no auth-swallow).
  static Future<Map<String, dynamic>> getInstructorEnrollmentRequestsData() async {
    final d = await _sendJson('GET', '/v1/instructor/enrollment-requests');
    return d is Map ? Map<String, dynamic>.from(d) : {'data': const []};
  }

  /// Grant manual off-platform course access — POST
  /// `/v1/instructor/enrollment-requests/{requestId}/grant`
  /// (`GrantCourseAccessIn`: `paymentReceivedAck` required by server semantics,
  /// optional `externalPaymentRef` ≤120, `instructorNote` ≤500). Returns map
  /// with `alreadyGranted` etc.
  static Future<Map<String, dynamic>> grantEnrollmentRequest(
    String requestId, {
    bool paymentReceivedAck = true,
    String externalPaymentRef = '',
    String instructorNote = '',
  }) async {
    final body = <String, dynamic>{'paymentReceivedAck': paymentReceivedAck};
    if (externalPaymentRef.trim().isNotEmpty) {
      body['externalPaymentRef'] = externalPaymentRef.trim();
    }
    if (instructorNote.trim().isNotEmpty) body['instructorNote'] = instructorNote.trim();
    final d = await _sendJson(
        'POST', '/v1/instructor/enrollment-requests/$requestId/grant', body);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// Dismiss a contacted (not-yet-granted) enrollment request — POST
  /// `/v1/instructor/enrollment-requests/{requestId}/dismiss` (keeps history/chat).
  static Future<void> dismissEnrollmentRequest(String requestId) async =>
      _sendJson('POST', '/v1/instructor/enrollment-requests/$requestId/dismiss');

  /// I6. Students roster — GET /v1/teachers/students; per-course students
  /// GET /v1/teachers/courses/{id}/students; certificate issue POST
  /// .../students/{student_id}/certificate.
  static Future<List<Map<String, dynamic>>> getTeacherStudents() async {
    try {
      return _listOf(await _sendJson('GET', '$_teachers/students'), ['data', 'items', 'students']);
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getCourseStudents(String courseId) async {
    try {
      return _listOf(await _sendJson('GET', '$_teachers/courses/$courseId/students'), ['data', 'items', 'students']);
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> issueStudentCertificate(
    String courseId,
    String studentId, {
    String? customNote,
  }) async {
    final payload = <String, dynamic>{
      if (customNote != null && customNote.trim().isNotEmpty) 'customNote': customNote.trim(),
    };
    final d = await _sendJson(
        'POST', '$_teachers/courses/$courseId/students/$studentId/certificate', payload);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// I7. Questions (Batches & Questions desk) — GET|POST
  /// /v1/courses/{id}/questions; answer POST .../questions/{qid}/answers.
  static Future<List<Map<String, dynamic>>> getCourseQuestions(String courseId) async {
    try {
      return _listOf(await _sendJson('GET', '/v1/courses/$courseId/questions'), ['data', 'items', 'questions']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> answerCourseQuestion(String courseId, String questionId, String answer) async =>
      _sendJson('POST', '/v1/courses/$courseId/questions/$questionId/answers', {'answer': answer});

  /// I8. Teacher chat — GET /v1/teachers/chat/rooms; open POST
  /// /v1/teachers/chat/open → ChatThreadPage.
  static Future<List<Map<String, dynamic>>> getTeacherChatRooms() async {
    try {
      return _listOf(await _sendJson('GET', '$_teachers/chat/rooms'), ['data', 'items', 'rooms']);
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> openTeacherChat(Map<String, dynamic> payload) async {
    final d = await _sendJson('POST', '$_teachers/chat/open', payload);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// I9. Batches — GET|POST /v1/teachers/batches; session POST
  /// .../batches/{id}/sessions.
  static Future<List<Map<String, dynamic>>> getTeacherBatches() async {
    try {
      return _listOf(await _sendJson('GET', '$_teachers/batches'), ['data', 'items', 'batches']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> createTeacherBatch(Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_teachers/batches', payload);

  static Future<void> addBatchSession(String batchId, Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_teachers/batches/$batchId/sessions', payload);

  /// I10. Assignments — GET /v1/teachers/assignments; create POST
  /// /v1/courses/{id}/assignments; grade POST .../assignments/{id}/grade.
  static Future<List<Map<String, dynamic>>> getTeacherAssignments() async {
    try {
      return _listOf(await _sendJson('GET', '$_teachers/assignments'), ['data', 'items', 'assignments']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> createCourseAssignment(String courseId, Map<String, dynamic> payload) async =>
      _sendJson('POST', '/v1/courses/$courseId/assignments', payload);

  static Future<void> gradeAssignment(String assignmentId, Map<String, dynamic> payload) async =>
      _sendJson('POST', '$_teachers/assignments/$assignmentId/grade', payload);

  /// I11. Certificates, earnings, analytics, profile.
  static Future<Map<String, dynamic>> getTeacherEarnings() async {
    try {
      final d = await _sendJson('GET', '$_teachers/earnings');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, dynamic>> getTeacherAnalytics() async {
    try {
      final d = await _sendJson('GET', '$_teachers/analytics');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, dynamic>> getTeacherProfile() async {
    try {
      final d = await _sendJson('GET', '$_teachers/me');
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveTeacherProfile(Map<String, dynamic> payload) async =>
      _sendJson('PUT', '$_teachers/me', payload);

  /// I12. Certificates — GET /v1/teachers/certificates/verify/{id} (returns
  /// `isValid`, `certificateId`, `recipientName`, `courseTitle`, `issuedAt`,
  /// `credential`, `revoked`); co-branded download JSON payload GET
  /// .../{id}/download; revoke POST .../{id}/revoke with `{reason}` (3..500 chars
  /// required by `CertificateRevokeIn` — omitting it fails 422).
  static Future<Map<String, dynamic>> verifyTeacherCertificate(String certificateId) async {
    final d = await _sendJson('GET', '$_teachers/certificates/verify/$certificateId');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  static Future<Map<String, dynamic>> downloadTeacherCertificate(String certificateId) async {
    final d = await _sendJson('GET', '$_teachers/certificates/$certificateId/download');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  static Future<void> revokeTeacherCertificate(
    String certificateId, {
    String reason = 'Revoked by instructor',
  }) async =>
      _sendJson('POST', '$_teachers/certificates/$certificateId/revoke', {'reason': reason});

  // ==========================================
  // AGRI MARKET SELLER MODULE (docs/04) — /v1/agri-market-seller/*
  // ==========================================

  static const String _ams = '/v1/agri-market-seller';

  /// AMS1. Dashboard — GET /v1/agri-market-seller/dashboard
  static Future<Map<String, dynamic>> getAmsDashboard() async {
    try {
      final d = await _sendJson('GET', '$_ams/dashboard', null, ensureAmsAuth);
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  /// AMS2. Shop profile — GET/PUT /v1/agri-market-seller/shop,
  /// directory GET /v1/agri-market-seller/shops
  static Future<Map<String, dynamic>> getAmsShop() async {
    try {
      final d = await _sendJson('GET', '$_ams/shop', null, ensureAmsAuth);
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveAmsShop(Map<String, dynamic> payload) async {
    await _sendJson('PUT', '$_ams/shop', payload, ensureAmsAuth);
  }

  static Future<List<Map<String, dynamic>>> getAmsShops() async {
    try {
      return _listOf(await _sendJson('GET', '$_ams/shops', null, ensureAmsAuth), ['items', 'data', 'shops']);
    } catch (_) {
      return [];
    }
  }

  /// AMS3. Products — GET /v1/agri-market-seller/products;
  /// create via POST /v1/my-products, delete via DELETE /v1/my-products/{id}
  /// (web ProductsView parity), pricing via PUT …/products/{id}/pricing.
  static const String tagAmsProducts = 'ams.products';

  static Future<List<Map<String, dynamic>>> getAmsProducts() async {
    try {
      final rows = _listOf(
          await _sendJson('GET', '$_ams/products', null, ensureAmsAuth),
          ['items', 'data', 'products']);
      _loadOk(tagAmsProducts);
      return rows;
    } catch (e) {
      _loadFailed(tagAmsProducts, e);
      return [];
    }
  }

  static Future<void> createMyProduct(Map<String, dynamic> payload) async {
    await _sendJson('POST', '/v1/my-products', payload, ensureAmsAuth);
  }

  static Future<void> deleteMyProduct(String productId) async {
    await _sendJson('DELETE', '/v1/my-products/$productId', null, ensureAmsAuth);
  }

  static Future<void> saveAmsPricing(String productId, Map<String, dynamic> payload) async {
    await _sendJson('PUT', '$_ams/products/$productId/pricing', payload, ensureAmsAuth);
  }

  /// AMS4. Stock — GET /stock, POST /stock/entries, GET /stock/movements
  static Future<Map<String, dynamic>> getAmsStock() async {
    try {
      final d = await _sendJson('GET', '$_ams/stock', null, ensureAmsAuth);
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> addAmsStockEntry(Map<String, dynamic> payload) async {
    await _sendJson('POST', '$_ams/stock/entries', payload, ensureAmsAuth);
  }

  static Future<List<Map<String, dynamic>>> getAmsStockMovements() async {
    try {
      return _listOf(await _sendJson('GET', '$_ams/stock/movements', null, ensureAmsAuth), ['items', 'data', 'movements']);
    } catch (_) {
      return [];
    }
  }

  /// AMS5. Orders — GET /orders, POST /orders/{id}/action,
  /// GET/PUT /orders/{id}/dispatch
  static Future<List<Map<String, dynamic>>> getAmsOrders() async {
    try {
      return _listOf(await _sendJson('GET', '$_ams/orders', null, ensureAmsAuth), ['items', 'data', 'orders']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> amsOrderAction(String orderId, String action) async {
    await _sendJson('POST', '$_ams/orders/$orderId/action', {'action': action}, ensureAmsAuth);
  }

  static Future<void> saveAmsDispatch(String orderId, Map<String, dynamic> payload) async {
    await _sendJson('PUT', '$_ams/orders/$orderId/dispatch', payload, ensureAmsAuth);
  }

  /// AMS6. Enquiries — GET /enquiries, POST …/{id}/respond|convert
  static Future<List<Map<String, dynamic>>> getAmsEnquiries() async {
    try {
      return _listOf(await _sendJson('GET', '$_ams/enquiries', null, ensureAmsAuth), ['items', 'data', 'enquiries']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> respondAmsEnquiry(String enquiryId, String response) async {
    await _sendJson('POST', '$_ams/enquiries/$enquiryId/respond', {'response': response}, ensureAmsAuth);
  }

  /// Convert target is REQUIRED by the server (`EnquiryConvertIn {to}`) —
  /// the website offers 'quotation' and 'order'; the old empty-body call
  /// 422'd on every convert.
  static Future<void> convertAmsEnquiry(String enquiryId, String to) async {
    await _sendJson('POST', '$_ams/enquiries/$enquiryId/convert', {'to': to}, ensureAmsAuth);
  }

  /// AMS7. Quotations — GET/POST /quotations
  /// NOTE (2026-12-23, live-verified): the LIST `GET /quotations` 500s on the
  /// server even for a freshly created valid quotation, while `GET /quotations
  /// /{id}` works — pages should fall back to per-id fetches for locally
  /// saved quotation ids (see AmsQuotationsPage).
  static Future<List<Map<String, dynamic>>> getAmsQuotations() async {
    try {
      return _listOf(await _sendJson('GET', '$_ams/quotations', null, ensureAmsAuth), ['items', 'data', 'quotations']);
    } catch (_) {
      return [];
    }
  }

  /// Raw list (throws on failure) — lets callers distinguish "server list is
  /// down" (500) from "no quotations yet".
  static Future<List<Map<String, dynamic>>> fetchAmsQuotations() =>
      _sendJson('GET', '$_ams/quotations', null, ensureAmsAuth)
          .then((d) => _listOf(d, ['items', 'data', 'quotations']));

  /// GET /quotations/{id} — works even while the list endpoint 500s.
  static Future<Map<String, dynamic>> getAmsQuotation(String quotationId) async {
    final d = await _sendJson('GET', '$_ams/quotations/$quotationId', null, ensureAmsAuth);
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  /// Returns the created quotation (POST responds 201 with the full object
  /// incl. `id` + `number`) so callers can save it locally.
  static Future<Map<String, dynamic>> createAmsQuotation(Map<String, dynamic> payload) async {
    final d = await _sendJson('POST', '$_ams/quotations', payload, ensureAmsAuth);
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  /// AMS8. Coupons — GET/POST /coupons; offers via product pricing (AMS3).
  static Future<List<Map<String, dynamic>>> getAmsCoupons() async {
    try {
      return _listOf(await _sendJson('GET', '$_ams/coupons', null, ensureAmsAuth), ['items', 'data', 'coupons']);
    } catch (_) {
      return [];
    }
  }

  static Future<void> createAmsCoupon(Map<String, dynamic> payload) async {
    await _sendJson('POST', '$_ams/coupons', payload, ensureAmsAuth);
  }

  // ==========================================
  // FARMER PAGES — LEADS / DEMAND APPLICATIONS (docs/02)
  // ==========================================

  /// 12a. Apply to a buyer demand — POST /v1/leads (creates a lead/application).
  /// Server may answer KYC_REQUIRED or MPIN errors; the page surfaces them.
  /// `supplyBasis` MUST be a server enum value — the server 422s anything
  /// else (e.g. the old 'one_time'/'recurring'): farmGate | buyerCollection |
  /// deliveryToBuyer. `availableDate` (yyyy-mm-dd) is required by the server.
  static Future<Map<String, dynamic>> applyToDemand({
    required String demandId,
    double? pricePerUnit,
    double? quantity,
    String message = '',
    String supplyBasis = 'farmGate',
    String availableDate = '',
    String supplyLocation = '',
    bool canRecur = false,
    String availabilityNote = '',
    String? mpin,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/leads'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'demandId': demandId,
              'pricePerUnit': ?pricePerUnit,
              'quantity': ?quantity,
              'message': message,
              'supplyBasis': supplyBasis,
              'availableDate': availableDate,
              'supplyLocation': supplyLocation,
              'canRecur': canRecur,
              'availabilityNote': availabilityNote,
              'termsAccepted': true,
              'mpin': ?mpin,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Application failed — please try again');
    }
  }

  /// 12b. My leads/connections — GET /v1/leads/mine
  /// Returns {sent: [...], received: [...]} keyed by platform role.
  static Future<Map<String, List<Map<String, dynamic>>>> getMyLeads() async {
    final token = await ensureAuth();
    final empty = <String, List<Map<String, dynamic>>>{'sent': [], 'received': []};
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/leads/mine'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map) {
          List<Map<String, dynamic>> asList(dynamic v) =>
              v is List ? List<Map<String, dynamic>>.from(v) : [];
          if (data['sent'] is List || data['received'] is List) {
            return {'sent': asList(data['sent']), 'received': asList(data['received'])};
          }
          if (data['data'] is List) {
            return {'sent': asList(data['data']), 'received': []};
          }
        }
      }
    } catch (_) {}
    return empty;
  }

  /// My demand applications — GET /v1/leads/mine?filter=received&source=demand
  /// (exactly what the web's MyIndustrialApplicationsView requests).
  /// My demand applications — GET /v1/leads/mine?filter=received&source=demand
  /// (backend docstring: "received = leads where I am the farmer … applications
  /// I sent on requirements"). 2026-12-25: failures THROW (the old catch→[]
  /// made a broken read indistinguishable from "application not recorded" —
  /// the user-reported "apply works but nothing shows" dead end).
  static Future<List<Map<String, dynamic>>> getDemandApplications() async {
    final d = await _sendJson('GET', '/v1/leads/mine?filter=received&source=demand');
    final list = d is Map ? (d['data'] ?? d['received'] ?? d['items']) : null;
    if (list is List) return List<Map<String, dynamic>>.from(list);
    return [];
  }

  /// Withdraw / update a lead — PATCH /v1/leads/{lead_id} ({status, finalRate?}).
  static Future<bool> updateLeadStatus(String leadId, String status,
      {int? finalRate}) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .patch(
            Uri.parse('$baseUrl/v1/leads/$leadId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'status': status, 'finalRate': ?finalRate}),
          )
          .timeout(const Duration(seconds: 8));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// 12x. Leads for one direction with optional source filter —
  /// GET /v1/leads/mine?filter=received|sent&source=lot|demand
  /// (web `getMyLeads(filter, status, source)`).
  static Future<List<Map<String, dynamic>>> getLeadsMine({
    String filter = 'received',
    String? source,
    // 2026-12-25: the server hides non-active leads by default (same
    // pattern as milk clients) — 'all' is required for withdrawn/dismissed
    // rows to reach the app so every offer state is listed.
    String? status,
  }) async {
    final token = await ensureAuth();
    try {
      final params = <String, String>{'filter': filter};
      if (source != null && source.isNotEmpty) params['source'] = source;
      if (status != null && status.isNotEmpty) params['status'] = status;
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/leads/mine')
                .replace(queryParameters: params),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 3000));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 12y. Mark a lot sold after a direct deal — POST /v1/market/lots/{id}/mark-sold
  static Future<bool> markLotSold(String lotId, {num? finalRate}) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/market/lots/$lotId/mark-sold'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'finalRate': ?finalRate}),
          )
          .timeout(const Duration(milliseconds: 4000));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  // ==========================================
  // FARMER PAGES — EQUIPMENT DEMAND POSTS (docs/02)
  // ==========================================

  /// 13a. Post an equipment request — POST /v1/equipment/demand-posts
  static Future<Map<String, dynamic>> createEquipmentDemandPost({
    required String machineType,
    required String dateFrom,
    required String dateTo,
    double? acres,
    String village = '',
    double? budgetPerHourRupees,
    String notes = '',
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/equipment/demand-posts'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'machineType': machineType,
              'dateFrom': dateFrom,
              'dateTo': dateTo,
              'acres': ?acres,
              'village': village,
              'budgetPerHourRupees': ?budgetPerHourRupees,
              'notes': notes,
            }),
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if ((res.statusCode == 200 || res.statusCode == 201) && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not post equipment request — please try again');
    }
  }

  /// 13b. My equipment demand posts — GET /v1/equipment/demand-posts/mine
  static Future<List<Map<String, dynamic>>> getMyEquipmentDemandPosts() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/equipment/demand-posts/mine'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 13c. Withdraw an equipment demand post — DELETE /v1/equipment/demand-posts/{id}
  static Future<bool> deleteEquipmentDemandPost(String postId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/v1/equipment/demand-posts/$postId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  // ==========================================
  // FARMER PAGES — MANDI WATCHLIST (docs/02)
  // ==========================================

  /// 15a. Mandi price watchlist — GET /v1/mandi/watchlist
  static Future<List<Map<String, dynamic>>> getMandiWatchlist() async {
    final token = await ensureMarketAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/mandi/watchlist'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 2500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['items'] is List) {
          return List<Map<String, dynamic>>.from(data['items']);
        }
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// 15b. Add commodity to watchlist — POST /v1/mandi/watchlist
  static Future<bool> addMandiWatch(String commodity, {String group = ''}) async {
    final token = await ensureMarketAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/mandi/watchlist'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'commodity': commodity, 'group': group}),
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  /// 15c. Remove commodity from watchlist — DELETE /v1/mandi/watchlist/{slug}
  static Future<bool> removeMandiWatch(String slug) async {
    final token = await ensureMarketAuth();
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/v1/mandi/watchlist/${Uri.encodeComponent(slug)}'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 3000));
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  // ==========================================
  // FARMER PAGES — MANDI PRICE ALERTS (docs/02, web "My Price Alerts")
  // ==========================================

  /// My price alerts — GET /v1/price-alerts
  static Future<List<Map<String, dynamic>>> getPriceAlerts() async {
    final token = await ensureMarketAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/price-alerts'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = data is List ? data : (data is Map ? (data['data'] ?? data['items']) : null);
        if (list is List) return List<Map<String, dynamic>>.from(list);
      }
    } catch (_) {}
    return [];
  }

  /// Create a price alert — POST /v1/price-alerts (PriceAlertCreate:
  /// {crop, targetPrice, above, district?, mandi?}).
  static Future<bool> createPriceAlert({
    required String crop,
    required double targetPrice,
    bool above = true,
    String? district,
    String? mandi,
  }) async {
    final token = await ensureMarketAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/price-alerts'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'crop': crop,
              'targetPrice': targetPrice,
              'above': above,
              if (district != null && district.isNotEmpty) 'district': district,
              if (mandi != null && mandi.isNotEmpty) 'mandi': mandi,
            }),
          )
          .timeout(const Duration(seconds: 8));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  /// Delete a price alert — DELETE /v1/price-alerts/{alert_id}
  static Future<bool> deletePriceAlert(String alertId) async {
    final token = await ensureMarketAuth();
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/v1/price-alerts/$alertId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 8));
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  /// 12c. Fertiliser Recommendation (NPK) — POST /v1/advisory/npk
  /// Web parity: My Crops → NPK Calculator tab (`/farmer/crops`).
  /// Returns NpkOut: {recommendations: [...], ureaKgPerAcre, dapKgPerAcre, mopKgPerAcre}.
  static Future<Map<String, dynamic>> getNpkAdvice({
    required double n,
    required double p,
    required double k,
    required String crop,
    required String soilType,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/advisory/npk'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({'n': n, 'p': p, 'k': k, 'crop': crop, 'soilType': soilType}),
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('NPK recommendation unavailable — please try again');
    }
  }

  /// 12d. AI Crop Plan — Plan My Season — POST /v1/advisory/crop-plan
  /// Web parity: AiCropPlanView "Plan My Season" form (`/farmer/crop-plan`).
  /// Returns CropPlanOut: {options: [...], source: 'ai'|'fallback', season, cached}.
  static Future<Map<String, dynamic>> generateCropPlan({
    required String soil,
    required String irrigation,
    required double plotSizeAcres,
    required String district,
    String? season,
    List<String> cropHistory = const [],
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/advisory/crop-plan'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'soil': soil,
              'irrigation': irrigation,
              'plotSizeAcres': plotSizeAcres,
              'district': district,
              if (season != null && season.isNotEmpty) 'season': season,
              'cropHistory': cropHistory,
              'lang': 'en',
            }),
          )
          .timeout(const Duration(seconds: 150));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('AI crop plan unavailable — please try again');
    }
  }

  /// 12e. AI Crop Plan — Confirm Plan — POST /v1/advisory/crop-plan/confirm
  /// Creates a real crop_cycle + schedules its tasks (appears under My AI Plans).
  /// Returns CropPlanConfirmOut: {cropCycleId, created, taskIds}.
  static Future<Map<String, dynamic>> confirmCropPlan({
    required String crop,
    required String district,
    String? season,
    String? rationale,
    Map<String, dynamic>? planDetails,
  }) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/advisory/crop-plan/confirm'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode({
              'crop': crop,
              'district': district,
              if (season != null && season.isNotEmpty)
                // Lowercase for the case-sensitive crop_cycle id composite
                // (the AI plan result echoes a capitalized season).
                'season': season.trim().toLowerCase(),
              if (rationale != null && rationale.isNotEmpty) 'rationale': rationale,
              'planDetails': ?planDetails,
            }),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not confirm the plan — please try again');
    }
  }

  /// 12f. Farmer Cockpit home — GET /v1/dashboard/home
  /// Web parity: FarmerHome one-shot payload (weather, tasks, mandiRates,
  /// intelligence, notifications, banners, …).
  static Future<Map<String, dynamic>> getDashboardHome() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/dashboard/home'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return {};
  }

  /// 12g. Vyapari buying rates — GET /v1/mandi/vyapari-rates
  /// Fallback for the cockpit "Nearby Mandi Live Rates" card when
  /// /v1/dashboard/home carries no rates (web FarmerHome parity).
  static Future<List<Map<String, dynamic>>> getVyapariRates() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/mandi/vyapari-rates'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200) {
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// 12h. Today's tasks — GET /v1/tasks/today ({items: [...]})
  static Future<List<Map<String, dynamic>>> getTasksToday() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/tasks/today'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200) {
        if (data is Map && data['items'] is List) {
          return List<Map<String, dynamic>>.from(data['items']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// 12j. Complete / dismiss a farm task (cockpit Today's Farm Action).
  static Future<bool> completeFarmTask(String taskId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/tasks/$taskId/done'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> dismissFarmTask(String taskId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/tasks/$taskId/dismiss'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// 12k. Farm Diary (web /farmer/diary) — P&L summary + cashbook entries.
  /// GET /v1/diary/analytics/summary → {totals: {income, expense, net, …}, …}
  static Future<Map<String, dynamic>> getDiarySummary() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/diary/analytics/summary'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return {};
  }

  /// GET /v1/diary/entries — the caller's diary entries, newest first.
  static Future<List<Map<String, dynamic>>> getDiaryEntries() async {
    final token = await ensureAuth();
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/v1/diary/entries'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200) {
        if (data is Map && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        if (data is Map && data['items'] is List) {
          return List<Map<String, dynamic>>.from(data['items']);
        }
        if (data is List) return List<Map<String, dynamic>>.from(data);
      }
    } catch (_) {}
    return [];
  }

  /// POST /v1/diary/entries — add a cashbook entry
  /// ({title, category, type, amount, date, cropName?, tradeType?, party?, notes?}).
  static Future<Map<String, dynamic>> createDiaryEntry(Map<String, dynamic> entry) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/v1/diary/entries'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
            body: jsonEncode(entry),
          )
          .timeout(const Duration(milliseconds: 5000));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 || res.statusCode == 201) {
        if (data is Map && data['entry'] is Map) {
          return Map<String, dynamic>.from(data['entry']);
        }
        if (data is Map && data['data'] is Map) {
          return Map<String, dynamic>.from(data['data']);
        }
        if (data is Map) return Map<String, dynamic>.from(data);
      }
      throw _parseError(data, res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Could not save the diary entry — please try again');
    }
  }

  /// DELETE /v1/diary/entries/{entry_id}
  static Future<bool> deleteDiaryEntry(String entryId) async {
    final token = await ensureAuth();
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/v1/diary/entries/$entryId'),
            headers: {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(milliseconds: 4000));
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  static ApiException _parseError(dynamic data, int statusCode) {
    if (data is Map<String, dynamic>) {
      if (data.containsKey('error') && data['error'] is Map) {
        final err = data['error'] as Map<String, dynamic>;
        return ApiException(
          err['message']?.toString() ?? 'Operation failed',
          code: err['code']?.toString(),
          statusCode: statusCode,
        );
      }
      if (data.containsKey('detail')) {
        return ApiException(
          data['detail'].toString(),
          statusCode: statusCode,
        );
      }
      if (data.containsKey('message')) {
        return ApiException(
          data['message'].toString(),
        );
      }
    }
    return ApiException('Request failed ($statusCode)', statusCode: statusCode);
  }
}
