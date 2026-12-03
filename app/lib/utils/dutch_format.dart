const _months = [
  'januari',
  'februari',
  'maart',
  'april',
  'mei',
  'juni',
  'juli',
  'augustus',
  'september',
  'oktober',
  'november',
  'december',
];

const _weekdays = [
  'maandag',
  'dinsdag',
  'woensdag',
  'donderdag',
  'vrijdag',
  'zaterdag',
  'zondag',
];

/// A date as Dutch people write it, e.g. "12 maart 2026", for the day [date]
/// falls on in the device's local time zone.
String formatDutchDate(DateTime date) {
  final local = date.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

/// A calendar day with its weekday, e.g. "donderdag 12 maart 2026".
///
/// Unlike [formatDutchDate] this does not convert [day] to another time
/// zone: it writes the year, month and day exactly as they are.
String formatDutchDay(DateTime day) {
  return '${_weekdays[day.weekday - 1]} '
      '${day.day} ${_months[day.month - 1]} ${day.year}';
}

/// The time of day of [time] on a 24-hour clock, e.g. "07:00". Does not
/// convert [time] to another time zone.
String formatTime(DateTime time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

/// An amount of energy in watt-hours, e.g. "412 Wh". From 1000 Wh it is
/// written in kilowatt-hours with a decimal comma, e.g. "1,25 kWh".
String formatEnergy(int wattHours) {
  if (wattHours < 1000) return '$wattHours Wh';

  // Whole numbers only, so the rounding does not depend on how a double
  // happens to represent the value.
  final hundredths = (wattHours + 5) ~/ 10;
  final whole = hundredths ~/ 100;
  final fraction = (hundredths % 100).toString().padLeft(2, '0');
  return '$whole,$fraction kWh';
}
