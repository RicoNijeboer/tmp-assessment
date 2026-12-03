import 'dart:convert';

import 'package:ardo_app/api/api_client.dart';
import 'package:ardo_app/api/api_exception.dart';
import 'package:ardo_app/models/device.dart';
import 'package:ardo_app/models/hourly_reading.dart';
import 'package:ardo_app/services/device_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A [DeviceService] on a fake HTTP client that answers every request with
/// [response]. [onRequest] sees the request that was sent.
DeviceService serviceReturning(
  http.Response response, {
  void Function(http.Request)? onRequest,
}) {
  return DeviceService(
    ApiClient(
      httpClient: MockClient((request) async {
        onRequest?.call(request);
        return response;
      }),
    ),
  );
}

/// One device as the API reports it.
Map<String, dynamic> deviceJson({
  int id = 1,
  String name = 'Thuisbatterij',
  String type = 'battery',
  bool online = true,
}) => {
  'id': id,
  'name': name,
  'type': type,
  'online': online,
  'installed_at': '2026-10-12T08:30:00Z',
};

void main() {
  group('DeviceService.fetchDevices', () {
    test('reads the list from GET /v1/devices', () async {
      late http.Request seen;
      final service = serviceReturning(
        http.Response(
          jsonEncode({
            'data': [
              deviceJson(),
              deviceJson(id: 2, name: 'Laadpaal', type: 'ev_charger'),
            ],
          }),
          200,
        ),
        onRequest: (request) => seen = request,
      );

      final devices = await service.fetchDevices();

      expect(seen.method, 'GET');
      expect(seen.url.path, '/api/v1/devices');
      expect(devices, hasLength(2));
      expect(devices.last.name, 'Laadpaal');
      expect(devices.last.type, DeviceType.evCharger);
    });

    test('parses every field', () async {
      final service = serviceReturning(
        http.Response(
          jsonEncode({
            'data': [deviceJson(online: false)],
          }),
          200,
        ),
      );

      final device = (await service.fetchDevices()).single;

      expect(device.id, 1);
      expect(device.type, DeviceType.battery);
      expect(device.online, isFalse);
      expect(device.installedAt, DateTime.utc(2026, 10, 12, 8, 30));
      expect(device.installedAt.isUtc, isTrue);
    });

    test('a type the app does not know yet does not break the list', () async {
      final service = serviceReturning(
        http.Response(
          jsonEncode({
            'data': [deviceJson(type: 'solar_inverter')],
          }),
          200,
        ),
      );

      final device = (await service.fetchDevices()).single;

      expect(device.type, DeviceType.unknown);
    });

    test('no devices is an empty list, not a failure', () async {
      final service = serviceReturning(
        http.Response(jsonEncode({'data': []}), 200),
      );

      expect(await service.fetchDevices(), isEmpty);
    });

    test('an expired session is an UnauthenticatedException', () async {
      final service = serviceReturning(
        http.Response(jsonEncode({'message': 'Unauthenticated.'}), 401),
      );

      expect(service.fetchDevices(), throwsA(isA<UnauthenticatedException>()));
    });
  });

  group('DeviceService.fetchReadings', () {
    test('asks GET /v1/devices/{id}/readings for the day', () async {
      late http.Request seen;
      final service = serviceReturning(
        http.Response(jsonEncode({'data': []}), 200),
        onRequest: (request) => seen = request,
      );

      await service.fetchReadings(7, DateTime.utc(2026, 3, 9));

      expect(seen.method, 'GET');
      expect(seen.url.path, '/api/v1/devices/7/readings');
      expect(seen.url.queryParameters, {'date': '2026-03-09'});
    });

    test('parses the hours in the order the API sends them', () async {
      final service = serviceReturning(
        http.Response(
          jsonEncode({
            'data': [
              {'hour_start': '2026-11-30T23:00:00Z', 'energy': 412},
              {'hour_start': '2026-12-01T00:00:00Z', 'energy': null},
              {'hour_start': '2026-12-01T01:00:00Z', 'energy': 0},
            ],
          }),
          200,
        ),
      );

      final readings = await service.fetchReadings(
        1,
        DateTime.utc(2026, 12, 1),
      );

      expect(readings, hasLength(3));
      expect(readings.first.hourStart, DateTime.utc(2026, 11, 30, 23));
      expect(readings.first.hourStart.isUtc, isTrue);
      expect(readings.first.energy, 412);
    });

    test('offline (null) is kept apart from nothing consumed (0)', () async {
      final service = serviceReturning(
        http.Response(
          jsonEncode({
            'data': [
              {'hour_start': '2026-12-01T00:00:00Z', 'energy': null},
              {'hour_start': '2026-12-01T01:00:00Z', 'energy': 0},
            ],
          }),
          200,
        ),
      );

      final List<HourlyReading> readings = await service.fetchReadings(
        1,
        DateTime.utc(2026, 12, 1),
      );

      expect(readings.first.energy, isNull);
      expect(readings.last.energy, 0);
    });

    test('a day without readings is an empty list, not a failure', () async {
      final service = serviceReturning(
        http.Response(jsonEncode({'data': []}), 200),
      );

      expect(
        await service.fetchReadings(1, DateTime.utc(2026, 3, 11)),
        isEmpty,
      );
    });

    test('a day in the future is a ValidationException on date', () async {
      final service = serviceReturning(
        http.Response(
          jsonEncode({
            'message':
                'The date field must be a date before or equal to today.',
            'errors': {
              'date': [
                'The date field must be a date before or equal to today.',
              ],
            },
          }),
          422,
        ),
      );

      await expectLater(
        service.fetchReadings(1, DateTime.utc(2030, 1, 1)),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.firstErrorFor('date'),
            'date error',
            isNotNull,
          ),
        ),
      );
    });

    test("someone else's device is an ApiException with status 404", () async {
      final service = serviceReturning(
        http.Response(jsonEncode({'message': 'Not Found'}), 404),
      );

      await expectLater(
        service.fetchReadings(99, DateTime.utc(2026, 12, 1)),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });

    test('an expired session is an UnauthenticatedException', () async {
      final service = serviceReturning(
        http.Response(jsonEncode({'message': 'Unauthenticated.'}), 401),
      );

      expect(
        service.fetchReadings(1, DateTime.utc(2026, 12, 1)),
        throwsA(isA<UnauthenticatedException>()),
      );
    });
  });

  group('DeviceService.renameDevice', () {
    test('sends the name to PATCH /v1/devices/{id}', () async {
      late http.Request seen;
      final service = serviceReturning(
        http.Response(
          jsonEncode({'data': deviceJson(id: 7, name: 'Batterij schuur')}),
          200,
        ),
        onRequest: (request) => seen = request,
      );

      await service.renameDevice(7, 'Batterij schuur');

      expect(seen.method, 'PATCH');
      expect(seen.url.path, '/api/v1/devices/7');
      expect(jsonDecode(seen.body), {'name': 'Batterij schuur'});
    });

    test('returns the device as the API has it now', () async {
      // The API trims the name, so its answer is leading, not what was sent.
      final service = serviceReturning(
        http.Response(
          jsonEncode({'data': deviceJson(id: 7, name: 'Batterij schuur')}),
          200,
        ),
      );

      final device = await service.renameDevice(7, '  Batterij schuur ');

      expect(device.id, 7);
      expect(device.name, 'Batterij schuur');
      expect(device.type, DeviceType.battery);
    });

    test('tells its listeners that a device has changed', () async {
      final service = serviceReturning(
        http.Response(jsonEncode({'data': deviceJson(name: 'Nieuw')}), 200),
      );
      var notifications = 0;
      service.addListener(() => notifications++);

      await service.renameDevice(1, 'Nieuw');

      expect(notifications, 1);
    });

    test('a refused name is a ValidationException on name', () async {
      final service = serviceReturning(
        http.Response(
          jsonEncode({
            'message': 'The name field is required.',
            'errors': {
              'name': ['The name field is required.'],
            },
          }),
          422,
        ),
      );
      var notifications = 0;
      service.addListener(() => notifications++);

      await expectLater(
        service.renameDevice(1, ' '),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.firstErrorFor('name'),
            'name error',
            'The name field is required.',
          ),
        ),
      );
      expect(notifications, 0);
    });

    test('an expired session is an UnauthenticatedException', () async {
      final service = serviceReturning(
        http.Response(jsonEncode({'message': 'Unauthenticated.'}), 401),
      );

      expect(
        service.renameDevice(1, 'Nieuw'),
        throwsA(isA<UnauthenticatedException>()),
      );
    });
  });
}
