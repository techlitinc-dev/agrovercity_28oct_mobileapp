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

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAccessToken);
    await prefs.remove(_keyRefreshToken);
    await prefs.remove(_keyUser);
    await prefs.remove(_keyLoginTime);
    // Record when this session ended (kept across logins by design)
    await prefs.setString(
        _keyLastLogoutTime, DateTime.now().toIso8601String());
  }
}
