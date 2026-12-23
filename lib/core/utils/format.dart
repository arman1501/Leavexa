import 'package:intl/intl.dart';

import '../../models/leave_application_model.dart';

String formatDate(DateTime date) => DateFormat('d MMM yyyy').format(date);

String formatDateTime(DateTime date) =>
    DateFormat('d MMM yyyy, h:mm a').format(date);

/// '27 to 29 Dec 2026'
String formatRange(DateTime start, DateTime end) {
  if (start == end) return formatDate(start);
  final sameMonth = start.year == end.year && start.month == end.month;
  final pattern = sameMonth
      ? 'd'
      : start.year == end.year
      ? 'd MMM'
      : 'd MMM yyyy';
  return '${DateFormat(pattern).format(start)} to ${formatDate(end)}';
}

/// '27–29 Dec 2026', for the small cards on Home.
String formatShortRange(DateTime start, DateTime end) =>
    start.year == end.year && start.month == end.month
    ? formatRange(start, end).replaceFirst(' to ', '–')
    : formatRange(start, end).replaceFirst(' to ', ' – ');

String formatDays(int days, {bool isHalfDay = false}) =>
    isHalfDay ? 'Half day' : '$days ${days == 1 ? 'day' : 'days'}';

extension LeaveText on LeaveApplicationModel {
  String get days => isEstimate
      ? 'About ${formatDays(totalDays)}'
      : formatDays(totalDays, isHalfDay: isHalfDay);
  String get range => formatRange(startDate, endDate);

  /// '3 days, until 29 Dec'
  String get summary => startDate == endDate
      ? days
      : '$days, until ${DateFormat('d MMM').format(endDate)}';
}

String capitalize(String value) =>
    value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

String formatSize(int bytes) => bytes < 1024 * 1024
    ? '${(bytes / 1024).ceil()} KB'
    : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
