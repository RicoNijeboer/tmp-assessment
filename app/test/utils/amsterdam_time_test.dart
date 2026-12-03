import 'package:ardo_app/utils/amsterdam_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('amsterdamOffset', () {
    test('is one hour in winter and two in summer', () {
      expect(amsterdamOffset(DateTime.utc(2026, 1, 15, 12)).inHours, 1);
      expect(amsterdamOffset(DateTime.utc(2026, 7, 15, 12)).inHours, 2);
    });

    test('summer time starts on the last Sunday of March at 01:00 UTC', () {
      expect(amsterdamOffset(DateTime.utc(2026, 3, 29, 0, 59)).inHours, 1);
      expect(amsterdamOffset(DateTime.utc(2026, 3, 29, 1)).inHours, 2);
    });

    test('summer time ends on the last Sunday of October at 01:00 UTC', () {
      expect(amsterdamOffset(DateTime.utc(2026, 10, 25, 0, 59)).inHours, 2);
      expect(amsterdamOffset(DateTime.utc(2026, 10, 25, 1)).inHours, 1);
    });

    test('finds the last Sunday when the month ends on one', () {
      // 31 March 2024 and 31 October 2027 are Sundays.
      expect(amsterdamOffset(DateTime.utc(2024, 3, 31, 0, 59)).inHours, 1);
      expect(amsterdamOffset(DateTime.utc(2024, 3, 31, 1)).inHours, 2);
      expect(amsterdamOffset(DateTime.utc(2027, 10, 31, 0, 59)).inHours, 2);
      expect(amsterdamOffset(DateTime.utc(2027, 10, 31, 1)).inHours, 1);
    });
  });

  group('toAmsterdamTime', () {
    test('reads as the clock in the Netherlands', () {
      expect(
        toAmsterdamTime(DateTime.utc(2026, 12, 1, 13)),
        DateTime.utc(2026, 12, 1, 14),
      );
      expect(
        toAmsterdamTime(DateTime.utc(2026, 7, 1, 13)),
        DateTime.utc(2026, 7, 1, 15),
      );
    });

    test('02:00 comes by twice when the clock goes back', () {
      expect(toAmsterdamTime(DateTime.utc(2026, 10, 25, 0)).hour, 2);
      expect(toAmsterdamTime(DateTime.utc(2026, 10, 25, 1)).hour, 2);
    });

    test('02:00 is skipped when the clock goes forward', () {
      expect(toAmsterdamTime(DateTime.utc(2026, 3, 29, 0)).hour, 1);
      expect(toAmsterdamTime(DateTime.utc(2026, 3, 29, 1)).hour, 3);
    });
  });

  group('amsterdamDay', () {
    test('is the day in the Netherlands, not in UTC', () {
      // 00:30 on 2 December in Amsterdam, still 1 December in UTC.
      expect(
        amsterdamDay(DateTime.utc(2026, 12, 1, 23, 30)),
        DateTime.utc(2026, 12, 2),
      );
      expect(
        amsterdamDay(DateTime.utc(2026, 12, 1, 22, 59)),
        DateTime.utc(2026, 12, 1),
      );
    });

    test('does not depend on the time zone the instant is written in', () {
      final instant = DateTime.utc(2026, 7, 1, 22, 30);

      expect(amsterdamDay(instant.toLocal()), DateTime.utc(2026, 7, 2));
    });
  });
}
