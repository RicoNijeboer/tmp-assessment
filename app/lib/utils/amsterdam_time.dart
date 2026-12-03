/// Calendar days and wall-clock times in the Netherlands.
///
/// The API works with instants in UTC, but a "day" of readings is always a
/// day in `Europe/Amsterdam` (see docs/api.md), also when the phone is set to
/// another time zone. So the app does not use [DateTime.toLocal] for
/// readings, but the helpers below.
///
/// Two conventions, to keep [DateTime] usable without a time zone package:
///
/// - a calendar day is a [DateTime] at midnight UTC, of which only the year,
///   month and day mean something;
/// - a wall-clock time is a UTC [DateTime] whose fields read as the clock in
///   the Netherlands does.
library;

/// How far the clock in the Netherlands is ahead of UTC at [instant]: two
/// hours during summer time, otherwise one.
///
/// Follows the EU rule: summer time runs from the last Sunday of March until
/// the last Sunday of October, and the clock changes at 01:00 UTC.
Duration amsterdamOffset(DateTime instant) {
  final utc = instant.toUtc();
  final summerTimeStart = _lastSundayAtOneUtc(utc.year, DateTime.march);
  final summerTimeEnd = _lastSundayAtOneUtc(utc.year, DateTime.october);

  final isSummerTime =
      !utc.isBefore(summerTimeStart) && utc.isBefore(summerTimeEnd);
  return Duration(hours: isSummerTime ? 2 : 1);
}

/// The wall-clock time in the Netherlands at [instant].
DateTime toAmsterdamTime(DateTime instant) {
  return instant.toUtc().add(amsterdamOffset(instant));
}

/// The calendar day [instant] falls on in the Netherlands.
DateTime amsterdamDay(DateTime instant) {
  final wallTime = toAmsterdamTime(instant);
  return DateTime.utc(wallTime.year, wallTime.month, wallTime.day);
}

DateTime _lastSundayAtOneUtc(int year, int month) {
  // Day 0 of the next month is the last day of this one.
  final lastDay = DateTime.utc(year, month + 1, 0);
  // weekday is 1 (Monday) to 7 (Sunday), so this steps back to the Sunday.
  final lastSunday = lastDay.day - lastDay.weekday % 7;
  return DateTime.utc(year, month, lastSunday, 1);
}
