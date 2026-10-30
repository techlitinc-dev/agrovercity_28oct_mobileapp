import 'package:flutter/services.dart';

/// Formatter that formats a 12-digit ID as 'XXXX XXXX XXXX'
class AadhaarNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Keep only digits
    final digitsOnly = newValue.text.replaceAll(RegExp(r'\D'), '');

    // Max 12 digits for Aadhaar
    final truncated = digitsOnly.length > 12 ? digitsOnly.substring(0, 12) : digitsOnly;

    final buffer = StringBuffer();
    for (int i = 0; i < truncated.length; i++) {
      if (i > 0 && i % 4 == 0) {
        buffer.write(' ');
      }
      buffer.write(truncated[i]);
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  /// Helper to mask Aadhaar: 'XXXX XXXX 1234'
  static String maskAadhaar(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 4) {
      final last4 = digits.substring(digits.length - 4);
      return 'XXXX XXXX $last4';
    }
    return 'XXXX XXXX XXXX';
  }
}
