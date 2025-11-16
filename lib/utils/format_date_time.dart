import 'package:intl/intl.dart';

/// Format match date with "Today" for current day
/// Example: "Today" or "Wed, 19 Jun 2025"
String formatMatchDate(String dateString) {
  final DateTime dateTime = DateTime.parse(dateString).toLocal();
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime matchDate = DateTime(
    dateTime.year,
    dateTime.month,
    dateTime.day,
  );

  if (matchDate == today) {
    return 'Today';
  } else {
    return DateFormat('E, d MMM y').format(dateTime);
  }
}

/// Format match date with ordinal suffix (1st, 2nd, 3rd, etc.)
/// Example: "Today" or "19th Jun 2025"
String formatMatchDateWithOrdinal(String dateString) {
  final DateTime dateTime = DateTime.parse(dateString).toLocal();
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime matchDate = DateTime(
    dateTime.year,
    dateTime.month,
    dateTime.day,
  );

  if (matchDate == today) {
    return 'Today';
  } else {
    final String day = DateFormat('d').format(dateTime);
    final String month = DateFormat('MMM').format(dateTime);
    final String year = DateFormat('y').format(dateTime);
    final String suffix = _getOrdinalSuffix(int.parse(day));

    return '$day$suffix $month $year';
  }
}

/// Format full date and time for detailed display
/// Example: "Sunday, 3 February 2025 at 21:00"
String formatFullDateTime(String dateString) {
  final DateTime dateTime = DateTime.parse(dateString).toLocal();
  return DateFormat('EEEE, d MMMM y \'at\' HH:mm').format(dateTime);
}

/// Format time only in 24-hour format
/// Example: "21:00"
String formatTime(String dateString) {
  final DateTime dateTime = DateTime.parse(dateString).toLocal();
  return DateFormat('HH:mm').format(dateTime);
}

/// Format date for API calls (YYYY-MM-DD)
/// Example: "2025-02-03"
String formatDateForApi(DateTime date) {
  return DateFormat('yyyy-MM-dd').format(date);
}

/// Format date for display in short form (MMM d)
/// Example: "Feb 3"
String formatShortDate(String dateString) {
  final DateTime dateTime = DateTime.parse(dateString).toLocal();
  return DateFormat('MMM d').format(dateTime);
}

/// Format date and time for compact display
/// Example: "Feb 3, 21:00"
String formatCompactDateTime(String dateString) {
  final DateTime dateTime = DateTime.parse(dateString).toLocal();
  return DateFormat('MMM d, HH:mm').format(dateTime);
}

/// Get elapsed time for live matches
/// Example: "45'" or "45+2'"
String formatElapsedTime(int? elapsed, int? extraTime) {
  if (elapsed == null) return '';

  if (extraTime != null && extraTime > 0) {
    return '${elapsed}+${extraTime}\'';
  } else {
    return '${elapsed}\'';
  }
}

/// Helper function to get ordinal suffix (1st, 2nd, 3rd, 4th, etc.)
String _getOrdinalSuffix(int day) {
  if (day % 10 == 1 && day != 11) return 'st';
  if (day % 10 == 2 && day != 12) return 'nd';
  if (day % 10 == 3 && day != 13) return 'rd';
  return 'th';
}

/// Check if a date string represents today
bool isToday(String dateString) {
  final DateTime dateTime = DateTime.parse(dateString).toLocal();
  final DateTime now = DateTime.now();

  return dateTime.year == now.year &&
      dateTime.month == now.month &&
      dateTime.day == now.day;
}

/// Check if a date string represents a future date
bool isFutureDate(String dateString) {
  final DateTime dateTime = DateTime.parse(dateString).toLocal();
  return dateTime.isAfter(DateTime.now());
}

/// Get relative time description (Today, Tomorrow, Yesterday, or formatted date)
String getRelativeTime(String dateString) {
  final DateTime dateTime = DateTime.parse(dateString).toLocal();
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime tomorrow = today.add(const Duration(days: 1));
  final DateTime yesterday = today.subtract(const Duration(days: 1));

  final DateTime matchDate = DateTime(
    dateTime.year,
    dateTime.month,
    dateTime.day,
  );

  if (matchDate == today) return 'Today';
  if (matchDate == tomorrow) return 'Tomorrow';
  if (matchDate == yesterday) return 'Yesterday';

  return DateFormat('E, d MMM').format(dateTime);
}
