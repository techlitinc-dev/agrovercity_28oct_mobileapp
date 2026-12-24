// ==========================================================================
// LAND — ACCEPT / DECLINE decisions (docs/02, docs/05)
// The requirement-response flow has NO server-side accept/decline endpoint
// (verified against /openapi.json and the website — `POST …/requirements/
// {id}/respond` is the only write). The two parties therefore sync the
// decision through the requirement's 1:1 chat room: tapping Accept or
// Decline sends a hidden token message (`agro:decision|ACCEPTED`) that the
// other party's app parses back into a chip. LandDecisions is the offline
// cache of the merged (local + token-derived) state:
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

  // ---------------- chat-room decision tokens (cross-device sync) ---------

  static const String tokenPrefix = 'agro:decision|';

  /// Hidden marker message posted into the requirement's 1:1 chat room so
  /// the OTHER party's device learns the decision. `decision` is
  /// 'accepted' | 'declined'.
  static String token(String decision) =>
      '$tokenPrefix${decision.toLowerCase() == 'accepted' ? 'ACCEPTED' : 'DECLINED'}';

  /// Parses a chat message's text back into 'accepted' | 'declined', or null
  /// when it is a regular message.
  static String? parseToken(dynamic text) {
    final t = (text ?? '').toString().trim();
    if (!t.startsWith(tokenPrefix)) return null;
    final d = t.substring(tokenPrefix.length).trim().toLowerCase();
    return d == 'accepted' || d == 'declined' ? d : null;
  }

  /// Scans a room's message list (oldest→newest as returned by the API) and
  /// yields the LATEST decision token found — the most recent Accept or
  /// Decline wins, so changing one's mind overwrites the previous choice.
  static String? latestDecisionFromMessages(List<Map<String, dynamic>> messages) {
    String? found;
    for (final m in messages) {
      final d = parseToken(m['text']);
      if (d != null) found = d;
    }
    return found;
  }
}
