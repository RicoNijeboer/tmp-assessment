/// The energy one device consumed in one hour, as
/// `GET /v1/devices/{id}/readings` returns it.
class HourlyReading {
  const HourlyReading({required this.hourStart, required this.energy});

  /// The start of the hour, in UTC.
  final DateTime hourStart;

  /// Watt-hours consumed in that hour. Null when the device was offline and
  /// nothing was measured, which is not the same as 0: then the device was
  /// online and consumed nothing.
  final int? energy;

  factory HourlyReading.fromJson(Map<String, dynamic> json) {
    return HourlyReading(
      hourStart: DateTime.parse(json['hour_start'] as String),
      energy: json['energy'] as int?,
    );
  }
}
