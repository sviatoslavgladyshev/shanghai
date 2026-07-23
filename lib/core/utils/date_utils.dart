/// Human-friendly date formatting helpers.
class DateFormatUtils {
  DateFormatUtils._();

  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// Returns a display date like "Today", "Yesterday", or "April 30".
  static String relative(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diffDays = today.difference(day).inDays;

    if (diffDays == 0) return 'Today';
    if (diffDays == 1) return 'Yesterday';

    final month = _monthNames[(date.month - 1).clamp(0, 11)];
    if (date.year == now.year) {
      return '$month ${date.day}';
    }
    return '$month ${date.day}, ${date.year}';
  }
}
