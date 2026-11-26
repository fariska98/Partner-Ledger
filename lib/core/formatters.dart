import 'package:intl/intl.dart';

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inrPaise = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹', decimalDigits: 1);

/// ₹4,52,300 (Indian digit grouping). Paise shown only when present.
String inr(num value) {
  final hasPaise = (value * 100).round() % 100 != 0;
  return hasPaise ? _inrPaise.format(value) : _inr.format(value);
}

/// ₹4.5L style for tight spaces.
String inrCompact(num value) => value.abs() < 100000 ? inr(value) : _compact.format(value);

String fmtDate(DateTime d) => DateFormat('d MMM yyyy').format(d);
String fmtDateShort(DateTime d) => DateFormat('d MMM').format(d);
String fmtDay(DateTime d) => DateFormat('EEE, d MMM yyyy').format(d);
String fmtTime(DateTime d) => DateFormat('h:mm a').format(d);
String fmtDateTime(DateTime d) => DateFormat('d MMM yyyy, h:mm a').format(d);
String fmtMonth(DateTime d) => DateFormat('MMM yy').format(d);

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String relativeDay(DateTime d) {
  final today = dayOnly(DateTime.now());
  final diff = today.difference(dayOnly(d)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff == -1) return 'Tomorrow';
  return fmtDay(d);
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

String firstName(String name) => name.trim().split(RegExp(r'\s+')).first;
