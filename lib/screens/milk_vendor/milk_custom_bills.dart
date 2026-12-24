// ==========================================================================
// MILK VENDOR — device-local CUSTOM BILLS (docs/09, gapmodule0 #58)
// The server's BillGenerateIn is calendar-month-only, so a bill for a
// custom from-to period (e.g. 5–20 of a month, or a range spanning two
// months) cannot be stored server-side. This store creates REAL custom
// bills ON THE DEVICE: the full snapshot (line items copied from the real
// deliveries of the selected range), payments recorded locally, PDF export
// and WhatsApp sharing through the same shared builders as server bills.
// Each client+period pair is one bill (regenerating overwrites the
// snapshot but KEEPS recorded payments); different periods coexist — so
// custom bills can be created "many times".
// ids look like `local_<clientId>_<from>_<to>` and are marked
// `status: 'custom'` so every surface can branch honestly.
// Backend request (gapmodule0 #58): extend BillGenerateIn with
// periodStart/periodEnd + multi-bill support to make these server bills.
// ==========================================================================

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class MilkCustomBills {
  static const _kKey = 'milk_custom_bills';
  static const int _cap = 50;

  static bool isCustomBillId(String id) => id.startsWith('local_');

  static String _strOf(Map<String, dynamic> m, String key) => (m[key] ?? '').toString();

  static num _numOf(Map<String, dynamic> m, String key) {
    final v = m[key];
    return v is num ? v : 0;
  }

  static Future<List<Map<String, dynamic>>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> _save(List<Map<String, dynamic>> bills) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kKey, jsonEncode(bills.take(_cap).toList()));
  }

  /// Create (or regenerate) the custom bill for a client + exact period.
  /// Regenerating the SAME period replaces the snapshot but preserves any
  /// payments already recorded against it.
  static Future<Map<String, dynamic>> upsert({
    required String clientId,
    required String clientName,
    required String phone,
    required String periodStart,
    required String periodEnd,
    required List<Map<String, dynamic>> lineItems,
    required num adjustmentsRupees,
    String note = '',
  }) async {
    final id = 'local_${clientId}_${periodStart}_$periodEnd';
    final bills = await load();
    final existingIdx = bills.indexWhere((b) => _strOf(b, 'id') == id);

    num subtotal = 0;
    num liters = 0;
    for (final it in lineItems) {
      subtotal += _numOf(it, 'amountRupees');
      liters += _numOf(it, 'quantityLiters');
    }
    final total = subtotal + adjustmentsRupees;

    final now = DateTime.now().toUtc().toIso8601String();
    final existing = existingIdx >= 0 ? bills[existingIdx] : const <String, dynamic>{};
    final existingBillNo = _strOf(existing, 'billNumber');
    final bill = <String, dynamic>{
      'id': id,
      'billNumber': existingBillNo.isNotEmpty
          ? existingBillNo
          : 'CB-${now.substring(2, 10).replaceAll('-', '')}-${id.hashCode.abs() % 10000}',
      'clientId': clientId,
      'clientName': clientName,
      'clientPhone': phone,
      'month': '',
      'periodStart': periodStart,
      'periodEnd': periodEnd,
      'status': 'custom',
      'custom': true,
      'lineItems': lineItems,
      'summary': {
        'totalRupees': total,
        'subtotalRupees': subtotal,
        'adjustmentsRupees': adjustmentsRupees,
        'previousBalanceRupees': 0,
        'totalLiters': liters,
        'billedDays': lineItems.length,
      },
      'adjustmentsRupees': adjustmentsRupees,
      'note': note,
      'paidAmountRupees': _numOf(existing, 'paidAmountRupees'),
      'payments': existing['payments'] is List
          ? List<Map<String, dynamic>>.from((existing['payments'] as List).whereType<Map>())
          : <Map<String, dynamic>>[],
      'createdAt': _strOf(existing, 'createdAt').isNotEmpty ? _strOf(existing, 'createdAt') : now,
      'generatedAt': now,
    };

    if (existingIdx >= 0) {
      bills[existingIdx] = bill;
    } else {
      bills.insert(0, bill);
    }
    await _save(bills);
    return bill;
  }

  /// Record a payment against a custom bill (device-local ledger).
  static Future<Map<String, dynamic>?> recordPayment(
    String billId, {
    required num amount,
    required String method,
    String note = '',
  }) async {
    final bills = await load();
    final idx = bills.indexWhere((b) => _strOf(b, 'id') == billId);
    if (idx < 0) return null;
    final bill = bills[idx];
    final payments = bill['payments'] is List
        ? List<Map<String, dynamic>>.from((bill['payments'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    payments.add({
      'amount': amount,
      'method': method,
      'note': note,
      'paidAt': DateTime.now().toUtc().toIso8601String(),
    });
    bill['payments'] = payments;
    bill['paidAmountRupees'] = _numOf(bill, 'paidAmountRupees') + amount;
    bills[idx] = bill;
    await _save(bills);
    return bill;
  }
}
