import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class RupiahInputFormatter extends TextInputFormatter {
  static final NumberFormat _fmt = NumberFormat('#,###', 'id_ID');
  static const int _maxDigits = 12;

  /// 3000000 -> "Rp 3,000,000"
  static String format(num value) => 'Rp ${_fmt.format(value.round())}';

  /// "3000000" or "3000000.0" (from the API) -> "Rp 3,000,000"
  static String formatRaw(String raw) => format(num.tryParse(raw) ?? 0);

  /// "Rp 3,000,000" -> 3000000 (null if there are no digits)
  static int? tryParse(String text) {
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? null : int.tryParse(digits);
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }
    if (digits.length > _maxDigits) return oldValue;

    final formatted = format(int.parse(digits));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}