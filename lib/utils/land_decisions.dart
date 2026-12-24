// ==========================================================================
// LAND — device-local ACCEPT / DECLINE decisions (docs/02, docs/05)
// The requirement-response flow has NO server-side accept/decline endpoint
// (verified against /openapi.json and the website — `POST …/requirements/
// {id}/respond` is the only write). This store records each party's decision
// ON THE DEVICE so both sides can accept or decline after chatting:
//   farmer  → decision on a landlord RESPONSE  (key `resp_<responseId>`)
//   landlord→ decision on a farmer REQUIREMENT (key `req_<requirementId>`)
// Shown as ACCEPTED / DECLINED chips; the chat stays open either way.
// Backend request (gapmodule0): requirement-response accept/decline
// endpoints to make these server-enforced.
// ==========================================================================

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LandDecisions {
  static const _kKey = 'land_decisions';

  /// 'accepted' | 'declined' | null (undecided).
  static Future<String?> decisionFor(String key) async {
    final all = await load();
    final v = all[key];
    return v == 'accepted' || v == 'declined' ? v : null;
  }

  static Future<Map<String, String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
      }
    } catch (_) {}
    return {};
  }

  static Future<void> decide(String key, String value) async {
    final all = await load();
    all[key] = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kKey, jsonEncode(all));
  }

  static String responseKey(Map<String, dynamic> response) =>
      'resp_${(response['id'] ?? '').toString()}';

  static String requirementKey(Map<String, dynamic> requirement) =>
      'req_${((requirement['id'] ?? requirement['requirementId'] ?? '')).toString()}';
}
