import 'package:flutter/services.dart';

/// Formatter for US phone numbers
class USPhoneNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;

    if (text.isEmpty) {
      return newValue;
    }

    // Remove all non-digit characters
    String digits = text.replaceAll(RegExp(r'\D'), '');

    // Limit to 10 digits
    if (digits.length > 10) {
      digits = digits.substring(0, 10);
    }

    String formatted = '';
    if (digits.isNotEmpty) {
      if (digits.length <= 3) {
        formatted = '($digits';
      } else if (digits.length <= 6) {
        formatted = '(${digits.substring(0, 3)}) ${digits.substring(3)}';
      } else {
        formatted =
            '(${digits.substring(0, 3)}) ${digits.substring(3, 6)}-${digits.substring(6)}';
      }
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Utilities for US phone number operations
class USPhoneNumberUtils {
  /// Check if a phone number is a valid US phone number
  static bool isValidUSPhoneNumber(String phoneNumber) {
    // Remove all non-digit characters
    final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');

    // Check if it's exactly 10 digits
    return digits.length == 10;
  }

  /// Get the full phone number with country code
  static String getFullPhoneNumber(String phoneNumber) {
    // Remove all non-digit characters
    final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');

    // Add country code if not present
    if (digits.length == 10) {
      return '+1$digits';
    } else if (digits.length == 11 && digits.startsWith('1')) {
      return '+$digits';
    }

    // Return as-is if already formatted or invalid
    return phoneNumber;
  }

  /// Format phone number for display
  static String formatForDisplay(String phoneNumber) {
    // Remove all non-digit characters
    final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');

    if (digits.length == 10) {
      return '(${digits.substring(0, 3)}) ${digits.substring(3, 6)}-${digits.substring(6)}';
    } else if (digits.length == 11 && digits.startsWith('1')) {
      final mainDigits = digits.substring(1);
      return '(${mainDigits.substring(0, 3)}) ${mainDigits.substring(3, 6)}-${mainDigits.substring(6)}';
    }

    return phoneNumber;
  }
}
