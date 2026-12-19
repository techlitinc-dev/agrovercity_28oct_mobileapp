import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';

class StorageService {
  static const String _keyAccessToken = 'agrovercity_access_token';
  static const String _keyRefreshToken = 'agrovercity_refresh_token';
  static const String _keyUser = 'agrovercity_user';
  static const String _keyLanguage = 'agrovercity_language';
  static const String _keyLoginTime = 'agrovercity_login_time';
  static const String _keyLastLogoutTime = 'agrovercity_last_logout_time';
  static const String _keyHasLaunched = 'agrovercity_has_launched';
  static const String _keyFreshLogin = 'agrovercity_fresh_login';
  static const String _keyChosenPersonas = 'agrovercity_chosen_personas';
  static const String _keyPendingProfileUpdate =
      'agrovercity_pending_profile_update';
  static const String _keyPendingAvatarPath =
      'agrovercity_pending_avatar_path';

  static Future<void> saveAuthData(AuthResponse auth) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAccessToken, auth.accessToken);
    await prefs.setString(_keyRefreshToken, auth.refreshToken);
    await prefs.setString(_keyUser, jsonEncode(auth.user.toJson()));
    await prefs.setString(_keyLoginTime, DateTime.now().toIso8601String());
  }

  static Future<void> saveUser(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUser, jsonEncode(user.toJson()));
  }

  static Future<String?> getAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAccessToken);
  }

  static Future<String?> getRefreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyRefreshToken);
  }

  static Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAccessToken, accessToken);
    await prefs.setString(_keyRefreshToken, refreshToken);
  }

  static Future<UserModel?> getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userStr = prefs.getString(_keyUser);
    if (userStr == null) return null;
    try {
      return UserModel.fromJson(jsonDecode(userStr));
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveLanguage(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLanguage, lang);
  }

  static Future<String> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLanguage) ?? 'en'; // Default to English
  }

  /// Current session start (set on every successful auth).
  static Future<DateTime?> getLoginTime() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLoginTime);
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  /// Previous session end (survives `clearAll` so the next login can show it).
  static Future<DateTime?> getLastLogoutTime() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLastLogoutTime);
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  /// Set by the login screen on successful login; consumed (read + cleared)
  /// by HomeScreen to decide whether the post-login pending-KYC gate shows.
  static Future<void> setFreshLoginPending() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyFreshLogin, true);
  }

  static Future<bool> consumeFreshLoginFlag() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getBool(_keyFreshLogin) ?? false;
    if (value) await prefs.remove(_keyFreshLogin);
    return value;
  }

  /// Whether the app has been opened before (survives logout by design —
  /// a logged-out user is a returning user, not a first-time one).
  static Future<bool> hasLaunchedBefore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyHasLaunched) ?? false;
  }

  static Future<void> markLaunched() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHasLaunched, true);
  }

  /// Personas the user chose at registration (plus personas added later via
  /// the profile switcher). Survives logout. `null` when never recorded
  /// (accounts registered before this tracking) — callers then skip the
  /// farmer-default filtering.
  static Future<void> saveChosenPersonas(List<String> personas) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyChosenPersonas, personas);
  }

  static Future<void> addChosenPersona(String persona) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getStringList(_keyChosenPersonas) ?? <String>[];
    if (!current.contains(persona)) {
      await prefs.setStringList(_keyChosenPersonas, [...current, persona]);
    }
  }

  static Future<Set<String>?> getChosenPersonas() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_keyChosenPersonas);
    if (list == null) return null;
    return list.toSet();
  }

  /// Profile edits queued while the account is `pendingKyc` (its token is
  /// scoped out of PUT /v1/users/me). Flushed once KYC completes.
  static Future<void> savePendingProfileUpdate(
      Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPendingProfileUpdate, jsonEncode(payload));
  }

  static Future<Map<String, dynamic>?> getPendingProfileUpdate() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPendingProfileUpdate);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearPendingProfileUpdate() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyPendingProfileUpdate);
  }

  /// On-device path of a profile photo picked while the account was
  /// pendingKyc (uploads are token-scoped out). Uploaded by
  /// ApiService.flushPendingAvatar after KYC completion.
  static Future<void> savePendingAvatarPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPendingAvatarPath, path);
  }

  static Future<String?> getPendingAvatarPath() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyPendingAvatarPath);
  }

  static Future<void> clearPendingAvatarPath() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyPendingAvatarPath);
  }

  static const String _keyLandUnit = 'agrovercity_land_unit';

  /// The user's preferred land-area unit (a [LandUnit] key from
  /// lib/utils/land_units.dart). The server has no unit field, so the
  /// choice is remembered locally and used to convert acres for display
  /// and entry.
  static Future<void> saveLandUnit(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLandUnit, key);
  }

  static Future<String?> getLandUnitKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLandUnit);
  }

  static const String _keyOwnLotsCache = 'agrovercity_own_lots_cache';

  /// The account's own open sell-produce lots, last seen from a successful
  /// farmer-profile fetch (GET /v1/market/lots — My Produce or the Find
  /// Produce own-lot merge). Written on every successful refresh; read by
  /// ApiService.browseMarketLots as a fallback when the live own-lot fetch
  /// is refused: with the active profile seller/vyapari the server gates
  /// that endpoint to the farmer role (403 FORBIDDEN_ROLE) while the browse
  /// feed also hides the caller's own lots, which would otherwise leave the
  /// account's lots unreachable in Find Produce (gap #28, live-verified
  /// 2026-12-18). Cleared on logout so lots never leak across accounts.
  static Future<void> saveOwnLotsCache(List<Map<String, dynamic>> lots) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyOwnLotsCache, jsonEncode(lots));
  }

  static Future<List<Map<String, dynamic>>> getOwnLotsCache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyOwnLotsCache);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {
      // Corrupt cache — behave as empty.
    }
    return [];
  }

  static Future<void> clearOwnLotsCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyOwnLotsCache);
  }

  static const String _keyLandRecordMeta = 'agrovercity_land_record_meta';

  /// Per-user metadata for uploaded 7/12 vault documents (village/taluka/
  /// district/gat/place), keyed by vault document id. The vault upload API
  /// accepts only file+docType, so record location lives here for in-app
  /// display AND in the uploaded file name (server/admin-visible). Cleared
  /// on logout so records never leak across accounts.
  static Future<void> saveLandRecordMeta(String docId, Map<String, dynamic> meta) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await getAllLandRecordMeta();
    all[docId] = meta;
    await prefs.setString(_keyLandRecordMeta, jsonEncode(all));
  }

  static Future<Map<String, Map<String, dynamic>>> getAllLandRecordMeta() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLandRecordMeta);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(
            k.toString(),
            v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{}));
      }
    } catch (_) {
      // Corrupt cache — behave as empty.
    }
    return {};
  }

  static Future<void> removeLandRecordMeta(String docId) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await getAllLandRecordMeta();
    all.remove(docId);
    await prefs.setString(_keyLandRecordMeta, jsonEncode(all));
  }

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAccessToken);
    await prefs.remove(_keyRefreshToken);
    await prefs.remove(_keyUser);
    await prefs.remove(_keyLoginTime);
    await prefs.remove(_keyOwnLotsCache);
    await prefs.remove(_keyLandRecordMeta);
    // Record when this session ended (kept across logins by design)
    await prefs.setString(
        _keyLastLogoutTime, DateTime.now().toIso8601String());
  }
}
