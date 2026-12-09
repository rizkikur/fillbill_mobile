import 'package:flutter/services.dart';

/// Formats Indonesian mobile phone numbers with hyphens (`4-4-rest`), e.g. `0812-3456-7890`,
/// and normalizes pasted `+62` / `62` / `0062` prefixes into `0...`.
class IndonesianPhoneDashInputFormatter extends TextInputFormatter {
  final int maxDigits;

  const IndonesianPhoneDashInputFormatter({this.maxDigits = 14});

  /// Extracts clean digits, converts `0062` / `62` prefix to `0`, and caps at [maxDigits].
  static String normalizeDigits(String raw, {int maxDigits = 14}) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0062')) {
      digits = '0${digits.substring(4)}';
    } else if (digits.startsWith('62')) {
      digits = '0${digits.substring(2)}';
    }
    if (digits.length > maxDigits) {
      digits = digits.substring(0, maxDigits);
    }
    return digits;
  }

  /// Formats any raw phone string into `0812-3456-7890` (4-4-rest).
  static String formatDisplay(String raw, {int maxDigits = 14}) {
    final digits = normalizeDigits(raw, maxDigits: maxDigits);
    return _formatNormalizedDigits(digits);
  }

  static String _formatNormalizedDigits(String digits) {
    if (digits.length <= 4) return digits;
    if (digits.length <= 8) {
      return '${digits.substring(0, 4)}-${digits.substring(4)}';
    }
    return '${digits.substring(0, 4)}-${digits.substring(4, 8)}-${digits.substring(8)}';
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
        composing: TextRange.empty,
      );
    }

    final rawCursor = newValue.selection.baseOffset.clamp(0, newValue.text.length);
    final digitsBeforeCursorRaw =
        newValue.text.substring(0, rawCursor).replaceAll(RegExp(r'\D'), '');

    var digits = normalizeDigits(newValue.text, maxDigits: maxDigits);
    final oldDigits = normalizeDigits(oldValue.text, maxDigits: maxDigits);

    int targetDigitIndex;
    final rawDigits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (rawDigits.startsWith('0062') && digitsBeforeCursorRaw.length >= 4) {
      targetDigitIndex = digitsBeforeCursorRaw.length - 3;
    } else if (rawDigits.startsWith('62') && digitsBeforeCursorRaw.length >= 2) {
      targetDigitIndex = digitsBeforeCursorRaw.length - 1;
    } else {
      targetDigitIndex = digitsBeforeCursorRaw.length;
    }

    // If the user pressed backspace directly on a hyphen, remove the preceding digit.
    if (digits == oldDigits &&
        oldValue.text.length == newValue.text.length + 1 &&
        rawCursor < oldValue.text.length &&
        oldValue.text[rawCursor] == '-' &&
        targetDigitIndex > 0) {
      digits = digits.substring(0, targetDigitIndex - 1) +
          digits.substring(targetDigitIndex);
      targetDigitIndex -= 1;
    }

    targetDigitIndex = targetDigitIndex.clamp(0, digits.length);
    final formatted = _formatNormalizedDigits(digits);

    int cursorOffset = 0;
    int seenDigits = 0;
    while (cursorOffset < formatted.length && seenDigits < targetDigitIndex) {
      if (formatted[cursorOffset] != '-') {
        seenDigits++;
      }
      cursorOffset++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursorOffset),
      composing: TextRange.empty,
    );
  }
}
