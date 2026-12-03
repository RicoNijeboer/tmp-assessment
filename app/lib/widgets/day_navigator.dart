import 'package:flutter/material.dart';

import '../utils/dutch_format.dart';

/// Shows which day is selected, with buttons to the previous and the next
/// day. Tapping the day itself is for picking any day, e.g. from a calendar.
///
/// A callback that is null disables its button: that is how the screen says
/// there is no earlier or later day to go to.
class DayNavigator extends StatelessWidget {
  const DayNavigator({
    super.key,
    required this.day,
    required this.isToday,
    this.onPrevious,
    this.onNext,
    this.onPickDay,
  });

  /// The selected calendar day; only its year, month and day are used.
  final DateTime day;

  /// Whether [day] is today, which is then said above the date.
  final bool isToday;

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onPickDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        IconButton(
          tooltip: 'Vorige dag',
          icon: const Icon(Icons.chevron_left),
          onPressed: onPrevious,
        ),
        Expanded(
          child: Tooltip(
            message: 'Kies een dag',
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onPickDay,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    if (isToday)
                      Text(
                        'Vandaag',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    Text(
                      formatDutchDay(day),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Volgende dag',
          icon: const Icon(Icons.chevron_right),
          onPressed: onNext,
        ),
      ],
    );
  }
}
