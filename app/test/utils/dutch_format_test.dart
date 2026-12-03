import 'package:ardo_app/utils/dutch_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats a date with the Dutch month name', () {
    expect(formatDutchDate(DateTime(2026, 3, 12)), '12 maart 2026');
    expect(formatDutchDate(DateTime(2026, 10, 1)), '1 oktober 2026');
  });

  test('formats a day with its weekday, without changing the day', () {
    expect(
      formatDutchDay(DateTime.utc(2026, 12, 1)),
      'dinsdag 1 december 2026',
    );
    expect(
      formatDutchDay(DateTime.utc(2026, 10, 25)),
      'zondag 25 oktober 2026',
    );
    expect(formatDutchDay(DateTime(2026, 3, 12)), 'donderdag 12 maart 2026');
  });

  test('formats a time on a 24-hour clock', () {
    expect(formatTime(DateTime.utc(2026, 12, 1, 7)), '07:00');
    expect(formatTime(DateTime.utc(2026, 12, 1, 0)), '00:00');
    expect(formatTime(DateTime.utc(2026, 12, 1, 23, 5)), '23:05');
  });

  group('formatEnergy', () {
    test('writes less than a kilowatt-hour in watt-hours', () {
      expect(formatEnergy(0), '0 Wh');
      expect(formatEnergy(412), '412 Wh');
      expect(formatEnergy(999), '999 Wh');
    });

    test('writes more in kilowatt-hours with a decimal comma', () {
      expect(formatEnergy(1000), '1,00 kWh');
      expect(formatEnergy(1250), '1,25 kWh');
      expect(formatEnergy(7030), '7,03 kWh');
      expect(formatEnergy(23456), '23,46 kWh');
    });

    test('rounds half a hundredth up', () {
      expect(formatEnergy(1004), '1,00 kWh');
      expect(formatEnergy(1005), '1,01 kWh');
      expect(formatEnergy(9995), '10,00 kWh');
    });
  });
}
