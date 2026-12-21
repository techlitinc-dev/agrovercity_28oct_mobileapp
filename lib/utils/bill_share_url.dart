/// Pure URL / message builders for milk customer bill sharing.
///
/// Public backend lookup `GET /v1/public/milk-bills/{token}` ignores extra query
/// params (live-verified 2026-12-21 — identical response with and without
/// `?customer=…&date=…`), so appending `customer` (full name) and `date`
/// (`YYYY-MM-DD` today) to a real token URL keeps it resolvable while the URL
/// string contains customer full name and today's date.
library;

String appendCustomerAndDateToBillUrl(
  String baseUrl, {
  required String customerFullName,
  required String dateIso,
}) {
  final b = baseUrl.trim();
  if (b.isEmpty) return '';
  final sep = b.contains('?')
      ? (b.endsWith('?') || b.endsWith('&') ? '' : '&')
      : '?';
  return '$b${sep}customer=${Uri.encodeComponent(customerFullName.trim())}&date=${Uri.encodeComponent(dateIso.trim())}';
}

String milkSharePhoneDigits(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.length == 12 && digits.startsWith('91')) return digits;
  if (digits.length == 10) return '91$digits';
  return digits;
}

String buildMilkBillWhatsAppUrl({
  required String phone,
  required String message,
}) {
  final d = milkSharePhoneDigits(phone);
  final base = d.isEmpty ? 'https://wa.me/' : 'https://wa.me/$d';
  return '$base?text=${Uri.encodeComponent(message)}';
}

String buildMilkBillShareMessage({
  required String customerFullName,
  required String todayIso,
  required String billRef,
  required String monthText,
  required String periodText,
  required num total,
  required num paid,
  required num balance,
}) {
  String fmt(num v) => v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  return [
    'Milk Bill — $billRef',
    'Customer: $customerFullName',
    'Date: $todayIso',
    if (monthText.isNotEmpty) 'Month: $monthText',
    if (periodText.isNotEmpty) 'Period: $periodText',
    'Bill amount: Rs. ${fmt(total)}',
    'Paid: Rs. ${fmt(paid)}',
    'Balance: Rs. ${fmt(balance)}',
    'Agrovercity Milk Vendor',
  ].join('\n');
}
