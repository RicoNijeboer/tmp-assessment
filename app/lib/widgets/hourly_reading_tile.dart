import 'package:flutter/material.dart';

import '../models/hourly_reading.dart';
import '../theme/app_theme.dart';
import '../utils/dutch_format.dart';

/// One hour of a day: when it started, a bar for how much was consumed
/// compared to the busiest hour of that day, and the amount itself.
///
/// An hour in which the device was offline has no bar and no amount, so it
/// cannot be mistaken for an hour in which nothing was consumed (0 Wh).
class HourlyReadingTile extends StatelessWidget {
  const HourlyReadingTile({
    super.key,
    required this.reading,
    required this.startLabel,
    required this.maxEnergy,
    this.clockNote,
  });

  final HourlyReading reading;

  /// When the hour started on the clock in the Netherlands, e.g. "07:00".
  final String startLabel;

  /// The highest consumption of the day, which gets a full-width bar.
  final int maxEnergy;

  /// Tells two hours with the same [startLabel] apart on the day the clock
  /// goes back: "zomertijd" or "wintertijd". Null on every other hour.
  final String? clockNote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final energy = reading.energy;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(startLabel, style: theme.textTheme.bodyLarge),
                if (clockNote != null)
                  Text(
                    clockNote!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: energy == null
                ? const _Offline()
                : _Bar(fraction: maxEnergy > 0 ? energy / maxEnergy : 0),
          ),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 76),
            child: Text(
              energy == null ? '–' : formatEnergy(energy),
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.fraction});

  /// From 0 (an empty track) to 1 (a full one).
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: ColoredBox(
        color: colors.surfaceContainerHighest,
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: fraction.clamp(0, 1).toDouble(),
            child: ColoredBox(
              color: colors.primary,
              child: const SizedBox(height: 10),
            ),
          ),
        ),
      ),
    );
  }
}

class _Offline extends StatelessWidget {
  const _Offline();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        const Icon(Icons.cloud_off, size: 16, color: AppColors.offline),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Offline, niets gemeten',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
