// ==========================================================================
// TRANSPORTER / TRANSPORT — device-local stores (docs/02, docs/06)
// Three server-gap workarounds, all SharedPreferences-backed:
//
// 1. TransportLocalTemplates — POST /v1/transport/load-templates is broken
//    server-side: its preferredVehicleType validator rejects EVERY value
//    (incl. "Any", all casings, and the field omitted — live-probed
//    2026-12-24), so template creation always 400s UNKNOWN_VEHICLE_TYPE.
//    Templates save here instead; re-post creates a fresh LOAD (which the
//    server accepts with preferredVehicleType "Any"/""). Syncs to the cloud
//    automatically once the backend fixes the validator.
//
// 2. DriverLicenceStore — driver records carry licenceNo server-side, but
//    the transporter cannot edit a driver (PATCH/PUT/DELETE
//    /v1/transport/drivers/{id} → 404; admin-only). The licence photo and
//    number are therefore kept per driver id on the device and surfaced in
//    the driver's View-details sheet; assigning the driver also copies them
//    onto the vehicle's driverLicense field (writable via vehicle PUT).
//
// 3. LoadVehiclePrefStore — POST /v1/transport/loads accepts ONLY "Any" or
//    "" as preferredVehicleType (its known-type registry is empty — the
//    server 400s UNKNOWN_VEHICLE_TYPE for every real type, live-probed).
//    The farmer's real choice is stored here keyed by the created load id
//    so the card still shows the true preference.
// ==========================================================================

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class TransportLocalTemplates {
  static const _kKey = 'transport_local_templates';

  static Future<List<Map<String, dynamic>>> load() async => _readList(_kKey);

  static Future<void> save(List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kKey, jsonEncode(list));
  }

  /// Adds a template; returns the minted local id (`local_tmp_…`).
  static Future<String> add(Map<String, dynamic> template) async {
    final list = await load();
    final id = 'local_tmp_${DateTime.now().millisecondsSinceEpoch}';
    list.insert(0, {...template, 'id': id, 'createdAt': DateTime.now().toIso8601String()});
    await save(list);
    return id;
  }

  static Future<void> remove(String id) async {
    final list = await load();
    list.removeWhere((t) => strId(t) == id);
    await save(list);
  }

  static String strId(Map<String, dynamic> t) => (t['id'] ?? '').toString();
}

class DriverLicenceStore {
  static const _kKey = 'transport_driver_licences';

  /// driverId → {url, number, savedAt}.
  static Future<Map<String, Map<String, dynamic>>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(
            k.toString(),
            v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{}));
      }
    } catch (_) {}
    return {};
  }

  static Future<void> put(String driverId, {String? url, String? number}) async {
    if (driverId.isEmpty) return;
    final all = await load();
    all[driverId] = {
      'url': url ?? all[driverId]?['url'] ?? '',
      'number': number ?? all[driverId]?['number'] ?? '',
      'savedAt': DateTime.now().toIso8601String(),
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kKey, jsonEncode(all));
  }
}

class LoadVehiclePrefStore {
  static const _kKey = 'transport_load_vehicle_prefs';

  /// loadId → the vehicle type the farmer actually chose.
  static Future<Map<String, String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
      }
    } catch (_) {}
    return {};
  }

  static Future<void> put(String loadId, String vehicleType) async {
    if (loadId.isEmpty || vehicleType.isEmpty || vehicleType == 'Any') return;
    final all = await load();
    all[loadId] = vehicleType;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kKey, jsonEncode(all));
  }
}

Future<List<Map<String, dynamic>>> _readList(String key) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(key);
  if (raw == null || raw.isEmpty) return [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
  } catch (_) {}
  return [];
}
