import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

/// Default expense categories matching `src/lib/finance.js`.
const List<String> defaultExpenseCategories = [
  'Makanan',
  'Transportasi',
  'Belanja',
  'Jajan',
  'Minuman',
  'Hiburan',
  'Kesehatan',
  'Lainnya',
];

final NumberFormat _idrFormatter = NumberFormat('#,##0', 'id_ID');
final DateFormat _dateIdFormatter = DateFormat('d MMMM yyyy', 'id_ID');
final DateFormat _monthYearIdFormatter = DateFormat('MMMM yyyy', 'id_ID');
final DateFormat _apiDateFormatter = DateFormat('yyyy-MM-dd');

String formatRupiah(num amount, {bool withPrefix = true}) {
  final formatted = _idrFormatter.format(amount.round());
  return withPrefix ? 'Rp $formatted' : formatted;
}

int parseRupiahInput(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return int.tryParse(digits) ?? 0;
}

String formatDateId(DateTime date) {
  return _dateIdFormatter.format(date.toLocal());
}

String formatMonthYearId(DateTime date) {
  return _monthYearIdFormatter.format(date.toLocal());
}

String formatApiDate(DateTime date) {
  return _apiDateFormatter.format(date.toLocal());
}

/// Formats numeric text fields live with Indonesian thousand separators (e.g. `150.000`).
class ThousandSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue();
    }
    final number = int.tryParse(digits);
    if (number == null) {
      return oldValue;
    }
    final formatted = _idrFormatter.format(number);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

String formatCompactRupiah(num amount) {
  final absVal = amount.abs();
  final sign = amount < 0 ? '-' : '';
  if (absVal >= 1000000) {
    final jt = absVal / 1000000;
    final label = jt == jt.roundToDouble()
        ? jt.toStringAsFixed(0)
        : jt.toStringAsFixed(1).replaceAll('.', ',');
    return '$sign${label}jt';
  }
  if (absVal >= 1000) {
    final rb = absVal / 1000;
    final label = rb == rb.roundToDouble()
        ? rb.toStringAsFixed(0)
        : rb.toStringAsFixed(1).replaceAll('.', ',');
    return '$sign${label}rb';
  }
  return '$sign${absVal.round()}';
}

String formatRelativeDateHeader(DateTime date, [DateTime? referenceNow]) {
  final local = date.toLocal();
  final now = (referenceNow ?? DateTime.now()).toLocal();
  final dateOnly = DateTime(local.year, local.month, local.day);
  final todayOnly = DateTime(now.year, now.month, now.day);
  final diffDays = todayOnly.difference(dateOnly).inDays;
  if (diffDays == 0) return 'Hari Ini';
  if (diffDays == 1) return 'Kemarin';
  return formatDateId(local);
}

Color getCategoryColor(String category, {LedgerPalette? palette}) {
  return (palette ?? LedgerPalette.light).categoryColor(category);
}

IconData getCategoryIcon(String category) {
  return switch (category) {
    'Makanan' => Icons.restaurant_rounded,
    'Transportasi' => Icons.directions_car_rounded,
    'Belanja' => Icons.shopping_bag_rounded,
    'Jajan' => Icons.cookie_rounded,
    'Minuman' => Icons.local_cafe_rounded,
    'Hiburan' => Icons.movie_rounded,
    'Kesehatan' => Icons.medical_services_rounded,
    _ => Icons.receipt_long_rounded,
  };
}

final RegExp _csvFormulaPrefix = RegExp(r'^[=+\-@]');

String escapeCsvCell(Object? value) {
  final raw = (value ?? '').toString();
  final safe = _csvFormulaPrefix.hasMatch(raw) ? "'$raw" : raw;
  if (RegExp(r'[",\r\n]').hasMatch(safe)) {
    return '"${safe.replaceAll('"', '""')}"';
  }
  return safe;
}

String getExpenseCsvFilename(String monthKey) => 'transaksi-$monthKey.csv';

({String startDate, String endDate}) getMonthDateRangeStrings(String monthKey) {
  final parts = monthKey.split('-');
  final year = int.tryParse(parts[0]) ?? DateTime.now().year;
  final month = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
  final lastDay = DateTime.utc(year, month + 1, 0).day;
  final mm = month.toString().padLeft(2, '0');
  final dd = lastDay.toString().padLeft(2, '0');
  return (startDate: '$year-$mm-01', endDate: '$year-$mm-$dd');
}
