/// Dates as the app writes them, in English, without a locale library.
class Dates {
  Dates._();

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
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

  /// Over a day in List: Today, Yesterday, or the date (with the year when
  /// it is not this one).
  static String heading(DateTime day, DateTime now) {
    final d = DateTime(day.year, day.month, day.day);
    final today = DateTime(now.year, now.month, now.day);
    if (d == today) return 'Today';
    if (d == DateTime(today.year, today.month, today.day - 1)) {
      return 'Yesterday';
    }
    final date = '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
    return d.year == today.year ? date : '$date ${d.year}';
  }

  /// In Detail: the whole date and the time of day.
  static String full(DateTime t) =>
      '${_days[t.weekday - 1]} ${t.day} ${_months[t.month - 1]} ${t.year}'
      ' · ${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';
}
