import 'package:intl/intl.dart';

String _cleanSpaces(String value) =>
    value.replaceAll('\u00A0', ' ').replaceAll('\u202F', ' ');

String formatMoney(num value, {String symbol = 'FC', int decimals = 0}) {
  final formatter = NumberFormat.currency(
    locale: 'fr_FR',
    symbol: symbol,
    decimalDigits: decimals,
  );
  return _cleanSpaces(formatter.format(value));
}

String formatNumber(num value, {int decimals = 0}) {
  final formatter = NumberFormat.decimalPatternDigits(
    locale: 'fr_FR',
    decimalDigits: decimals,
  );
  return _cleanSpaces(formatter.format(value));
}

String formatDate(DateTime? date) {
  if (date == null) return '—';
  return DateFormat('dd/MM/yyyy', 'fr_FR').format(date);
}

String formatLongDate(DateTime date) =>
    DateFormat('EEEE dd MMMM yyyy', 'fr_FR').format(date);

String formatDateTime(DateTime date) =>
    DateFormat('dd/MM/yyyy à HH:mm', 'fr_FR').format(date);

String formatTime(DateTime date) => DateFormat('HH:mm', 'fr_FR').format(date);

String formatMonth(DateTime date) =>
    DateFormat('MMMM yyyy', 'fr_FR').format(date);

String formatMonthShort(DateTime date) =>
    DateFormat('MMM yy', 'fr_FR').format(date);

String formatDayShort(DateTime date) =>
    DateFormat('EEE d', 'fr_FR').format(date);

String formatPeriod(DateTime start, DateTime end) {
  if (isSameDay(start, end)) return formatLongDate(start);
  return '${formatDate(start)} — ${formatDate(end)}';
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime startOfDay(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime endOfDay(DateTime date) =>
    DateTime(date.year, date.month, date.day, 23, 59, 59, 999);

DateTime startOfMonth(DateTime date) => DateTime(date.year, date.month);

DateTime endOfMonth(DateTime date) =>
    DateTime(date.year, date.month + 1, 0, 23, 59, 59, 999);

DateTime addMonths(DateTime date, int months) =>
    DateTime(date.year, date.month + months, date.day);

int daysUntil(DateTime? date) {
  if (date == null) return 9999;
  final today = startOfDay(DateTime.now());
  return startOfDay(date).difference(today).inDays;
}

String initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final value = parts.first;
    return (value.length >= 2 ? value.substring(0, 2) : value).toUpperCase();
  }
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
}

double? parseAmount(String raw) {
  var value = raw.trim().replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (value.isEmpty) return null;
  if (value.contains(',') && value.contains('.')) {
    value = value.replaceAll(',', '');
  } else if (value.contains(',')) {
    final parts = value.split(',');
    if (parts.length == 2 && parts[1].length == 3) {
      value = value.replaceAll(',', '');
    } else {
      value = value.replaceAll(',', '.');
    }
  }
  return double.tryParse(value);
}

int? parseIntValue(String raw) {
  final value = raw.trim().replaceAll(RegExp(r'[^0-9\-]'), '');
  if (value.isEmpty) return null;
  return int.tryParse(value);
}
