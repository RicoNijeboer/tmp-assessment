import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../models/device.dart';
import '../models/hourly_reading.dart';

/// Reads the user's devices and their readings, and renames a device.
///
/// Extends [ChangeNotifier] so a screen that shows devices can listen for a
/// change to one of them (a new name) and load them again.
class DeviceService extends ChangeNotifier {
  DeviceService(this._api);

  final ApiClient _api;

  /// Every device of the signed-in user, in the order they were added.
  ///
  /// An empty list means the account has no devices yet. Throws an
  /// [ApiException] when the request fails, and an
  /// [UnauthenticatedException] when the session has expired.
  Future<List<Device>> fetchDevices() async {
    final json = await _api.get('/v1/devices');
    return (json!['data'] as List)
        .map((row) => Device.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// The energy device [deviceId] consumed per hour on [day], oldest hour
  /// first.
  ///
  /// [day] is a calendar day in the Netherlands; only its year, month and day
  /// are used. A day usually has 24 hours, but 23 or 25 when the clock
  /// changes, and today only has the hours that have ended. An empty list
  /// means there is nothing for that day (yet), e.g. because the device was
  /// installed later.
  ///
  /// Throws an [ApiException] when the request fails: with status 404 when
  /// the device does not exist or is not the user's, and a
  /// [ValidationException] when [day] is in the future. Throws an
  /// [UnauthenticatedException] when the session has expired.
  Future<List<HourlyReading>> fetchReadings(int deviceId, DateTime day) async {
    final json = await _api.get(
      '/v1/devices/$deviceId/readings',
      query: {'date': _apiDate(day)},
    );
    return (json!['data'] as List)
        .map((row) => HourlyReading.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// Gives device [deviceId] the name [name] and returns the device as it is
  /// now. Notifies the listeners of this service when that worked.
  ///
  /// The API ignores spaces around [name]. Throws a [ValidationException]
  /// with the message on `name` when the API does not accept the name, an
  /// [ApiException] when the request fails otherwise, and an
  /// [UnauthenticatedException] when the session has expired.
  Future<Device> renameDevice(int deviceId, String name) async {
    final json = await _api.patch(
      '/v1/devices/$deviceId',
      body: {'name': name},
    );
    final device = Device.fromJson(json!['data'] as Map<String, dynamic>);

    notifyListeners();
    return device;
  }

  /// [day] as the API expects it: `YYYY-MM-DD`.
  static String _apiDate(DateTime day) {
    final year = day.year.toString().padLeft(4, '0');
    final month = day.month.toString().padLeft(2, '0');
    final date = day.day.toString().padLeft(2, '0');
    return '$year-$month-$date';
  }
}
