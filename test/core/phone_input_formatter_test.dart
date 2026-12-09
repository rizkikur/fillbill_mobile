import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fillbill_mobile/core/utils/phone_input_formatter.dart';

void main() {
  const formatter = IndonesianPhoneDashInputFormatter(maxDigits: 14);

  group('IndonesianPhoneDashInputFormatter', () {
    test('formats digits into 4-4-rest pattern', () {
      expect(IndonesianPhoneDashInputFormatter.formatDisplay('0812'), '0812');
      expect(
        IndonesianPhoneDashInputFormatter.formatDisplay('08123456'),
        '0812-3456',
      );
      expect(
        IndonesianPhoneDashInputFormatter.formatDisplay('081234567890'),
        '0812-3456-7890',
      );
      expect(
        IndonesianPhoneDashInputFormatter.formatDisplay('0812345678901'),
        '0812-3456-78901',
      );
    });

    test('normalizes +62, 62, and 0062 prefixes to 0...', () {
      expect(
        IndonesianPhoneDashInputFormatter.formatDisplay('+62 812-3456-7890'),
        '0812-3456-7890',
      );
      expect(
        IndonesianPhoneDashInputFormatter.formatDisplay('6281234567890'),
        '0812-3456-7890',
      );
      expect(
        IndonesianPhoneDashInputFormatter.formatDisplay('006281234567890'),
        '0812-3456-7890',
      );
      expect(
        IndonesianPhoneDashInputFormatter.normalizeDigits('0812-3456-7890'),
        '081234567890',
      );
    });

    test('preserves cursor and removes preceding digit when backspacing hyphen', () {
      const oldValue = TextEditingValue(
        text: '0812-3456',
        selection: TextSelection.collapsed(offset: 5),
      );
      const newValue = TextEditingValue(
        text: '08123456',
        selection: TextSelection.collapsed(offset: 4),
      );

      final result = formatter.formatEditUpdate(oldValue, newValue);
      expect(result.text, '0813-456');
      expect(result.selection.baseOffset, 3);
    });

    test('caps digits at maxDigits', () {
      expect(
        IndonesianPhoneDashInputFormatter.normalizeDigits('081234567890123456'),
        '08123456789012',
      );
    });
  });
}
