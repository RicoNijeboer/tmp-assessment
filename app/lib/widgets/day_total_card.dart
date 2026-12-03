import 'package:flutter/material.dart';

import '../models/hourly_reading.dart';
import '../utils/amsterdam_time.dart';
import '../utils/dutch_format.dart';

/// The total consumption of one day, with a remark for everything that makes
/// the total less than a full day: hours without a measurement, and today not
/// being over yet.
///
/// The total is the sum of the hours that were measured. Hours in which the
/// device was offline are not estimated, but they are mentioned.
class DayTotalCard extends StatelessWidget {
  const DayTotalCard({
    super.key,
    required this.readings,
    required this.isToday,
  });

  /// The hours of the day, oldest first. Must not be empty.
  final List<HourlyReading> readings;

  /// Whether the day is today, so more hours will follow.
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final measured = readings.map((reading) => reading.energy).nonNulls;
    final missingHours = readings.length - measured.length;
    final total = measured.fold(0, (sum, energy) => sum + energy);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isToday ? 'Totaal tot nu toe' : 'Dagtotaal',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            Text(
              // Nothing measured is not the same as nothing consumed.
              measured.isEmpty ? 'Geen metingen' : formatEnergy(total),
              style: theme.textTheme.headlineMedium,
            ),
            if (isToday) ...[
              const SizedBox(height: 8),
              _Remark(
                icon: Icons.schedule,
                text:
                    'Vandaag is nog niet voorbij: dit is het verbruik tot '
                    '${formatTime(_endOf(readings.last))}.',
              ),
            ],
            if (missingHours > 0) ...[
              const SizedBox(height: 8),
              _Remark(
                icon: Icons.cloud_off,
                text: measured.isEmpty
                    ? 'Het apparaat was offline en heeft niets gemeten.'
                    : 'Het apparaat was $missingHours uur offline. Die uren '
                          'tellen niet mee, dus het echte verbruik kan hoger '
                          'zijn.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// When the hour of [reading] ended, on the clock in the Netherlands.
  static DateTime _endOf(HourlyReading reading) {
    return toAmsterdamTime(reading.hourStart.add(const Duration(hours: 1)));
  }
}

class _Remark extends StatelessWidget {
  const _Remark({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
