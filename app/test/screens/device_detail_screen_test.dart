import 'dart:async';

import 'package:ardo_app/api/api_client.dart';
import 'package:ardo_app/api/api_exception.dart';
import 'package:ardo_app/models/device.dart';
import 'package:ardo_app/models/hourly_reading.dart';
import 'package:ardo_app/router/app_router.dart';
import 'package:ardo_app/screens/device_detail_screen.dart';
import 'package:ardo_app/services/auth_service.dart';
import 'package:ardo_app/services/device_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Device device({
  int id = 7,
  String name = 'Laadpaal oprit',
  DeviceType type = DeviceType.evCharger,
  DateTime? installedAt,
}) => Device(
  id: id,
  name: name,
  type: type,
  online: true,
  installedAt: installedAt ?? DateTime.utc(2026, 3, 12, 8, 30),
);

/// One reading per entry of [energies], for the hours from [firstHour] on.
List<HourlyReading> hoursFrom(DateTime firstHour, List<int?> energies) => [
  for (final (index, energy) in energies.indexed)
    HourlyReading(
      hourStart: firstHour.add(Duration(hours: index)),
      energy: energy,
    ),
];

/// AuthService stand-in that never touches the network or secure storage.
class FakeAuthService extends AuthService {
  FakeAuthService() : super(ApiClient());

  int logoutCalls = 0;

  @override
  bool get isAuthenticated => true;

  @override
  Future<void> logout() async => logoutCalls++;
}

/// A request for the readings of one day that the test still has to answer.
class ReadingsRequest {
  ReadingsRequest(this.deviceId, this.day);

  final int deviceId;
  final DateTime day;
  final completer = Completer<List<HourlyReading>>();
}

/// A request to rename a device that the test still has to answer.
class RenameRequest {
  RenameRequest(this.deviceId, this.name);

  final int deviceId;
  final String name;
  final completer = Completer<Device>();
}

/// DeviceService stand-in whose responses are completed by the test, so it
/// can look at the screen while a request is still in flight.
class FakeDeviceService extends DeviceService {
  FakeDeviceService() : super(ApiClient());

  final deviceRequests = <Completer<List<Device>>>[];
  final readingsRequests = <ReadingsRequest>[];
  final renameRequests = <RenameRequest>[];

  @override
  Future<List<Device>> fetchDevices() {
    final completer = Completer<List<Device>>();
    deviceRequests.add(completer);
    return completer.future;
  }

  @override
  Future<List<HourlyReading>> fetchReadings(int deviceId, DateTime day) {
    final request = ReadingsRequest(deviceId, day);
    readingsRequests.add(request);
    return request.completer.future;
  }

  @override
  Future<Device> renameDevice(int deviceId, String name) {
    final request = RenameRequest(deviceId, name);
    renameRequests.add(request);
    return request.completer.future;
  }
}

void main() {
  // 1 December 2026, 15:30 in Amsterdam (winter time, UTC+1).
  final now = DateTime.utc(2026, 12, 1, 14, 30);

  // Midnight in Amsterdam at the start of 1 December and of 30 November.
  final todayStart = DateTime.utc(2026, 11, 30, 23);
  final yesterdayStart = DateTime.utc(2026, 11, 29, 23);

  late FakeAuthService auth;
  late FakeDeviceService devices;

  setUp(() {
    auth = FakeAuthService();
    devices = FakeDeviceService();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    Device? withDevice,
    bool lookUpDevice = false,
    DateTime? at,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: DeviceDetailScreen(
          authService: auth,
          deviceService: devices,
          deviceId: 7,
          device: lookUpDevice ? null : withDevice ?? device(),
          now: () => at ?? now,
        ),
      ),
    );
  }

  IconButton button(WidgetTester tester, String tooltip) {
    return tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
  }

  group('the device', () {
    testWidgets('shows its name and kind while the readings load', (
      tester,
    ) async {
      await pumpScreen(tester);

      expect(find.text('Laadpaal oprit'), findsOneWidget);
      expect(find.text('Laadpaal'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(devices.deviceRequests, isEmpty);
    });

    testWidgets('is looked up in the list when it was not passed along', (
      tester,
    ) async {
      await pumpScreen(tester, lookUpDevice: true);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(devices.readingsRequests, isEmpty);

      devices.deviceRequests.single.complete([
        device(id: 1, name: 'Thuisbatterij', type: DeviceType.battery),
        device(),
      ]);
      await tester.pump();

      expect(find.text('Laadpaal oprit'), findsOneWidget);
      expect(find.text('Laadpaal'), findsOneWidget);
      expect(devices.readingsRequests.single.deviceId, 7);
    });

    testWidgets('says so when the user has no such device', (tester) async {
      await pumpScreen(tester, lookUpDevice: true);

      devices.deviceRequests.single.complete([device(id: 1)]);
      await tester.pumpAndSettle();

      expect(find.text('Dit apparaat is niet gevonden.'), findsOneWidget);
      expect(find.text('Opnieuw proberen'), findsNothing);
      expect(devices.readingsRequests, isEmpty);
    });

    testWidgets('shows an error that can be retried when the lookup fails', (
      tester,
    ) async {
      await pumpScreen(tester, lookUpDevice: true);

      devices.deviceRequests.single.completeError(
        ApiException('Er ging iets mis'),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Het is niet gelukt om het apparaat op te halen.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Opnieuw proberen'));
      await tester.pump();
      devices.deviceRequests.last.complete([device()]);
      await tester.pump();

      expect(devices.deviceRequests, hasLength(2));
      expect(find.text('Laadpaal oprit'), findsOneWidget);
    });
  });

  group('the readings of a day', () {
    testWidgets('are asked for today, as the day is in the Netherlands', (
      tester,
    ) async {
      // 00:30 on 2 December in Amsterdam, still 1 December in UTC.
      await pumpScreen(tester, at: DateTime.utc(2026, 12, 1, 23, 30));

      expect(devices.readingsRequests.single.deviceId, 7);
      expect(devices.readingsRequests.single.day, DateTime.utc(2026, 12, 2));
      expect(find.text('woensdag 2 december 2026'), findsOneWidget);
    });

    testWidgets('are listed per hour, on the clock in the Netherlands', (
      tester,
    ) async {
      await pumpScreen(tester);

      devices.readingsRequests.single.completer.complete(
        hoursFrom(todayStart, [412, 0, 1250]),
      );
      await tester.pumpAndSettle();

      expect(find.text('00:00'), findsOneWidget);
      expect(find.text('01:00'), findsOneWidget);
      expect(find.text('02:00'), findsOneWidget);
      expect(find.text('412 Wh'), findsOneWidget);
      expect(find.text('0 Wh'), findsOneWidget);
      expect(find.text('1,25 kWh'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('add up to the total of the day', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byTooltip('Vorige dag'));
      await tester.pump();

      devices.readingsRequests.last.completer.complete(
        hoursFrom(yesterdayStart, List.filled(24, 500)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dagtotaal'), findsOneWidget);
      expect(find.text('12,00 kWh'), findsOneWidget);
      // A complete day in the past needs no remarks.
      expect(find.textContaining('offline'), findsNothing);
      expect(find.textContaining('nog niet voorbij'), findsNothing);
    });

    testWidgets('show an offline hour as offline, not as 0 Wh', (tester) async {
      await pumpScreen(tester);

      devices.readingsRequests.single.completer.complete(
        hoursFrom(todayStart, [100, null, 200]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Offline, niets gemeten'), findsOneWidget);
      expect(find.text('0 Wh'), findsNothing);
    });

    testWidgets('leave offline hours out of the total and say so', (
      tester,
    ) async {
      await pumpScreen(tester);

      devices.readingsRequests.single.completer.complete(
        hoursFrom(todayStart, [100, null, 200, null]),
      );
      await tester.pumpAndSettle();

      expect(find.text('300 Wh'), findsOneWidget);
      expect(
        find.textContaining('Het apparaat was 2 uur offline.'),
        findsOneWidget,
      );
    });

    testWidgets('have no total when every hour was offline', (tester) async {
      await pumpScreen(tester);

      devices.readingsRequests.single.completer.complete(
        hoursFrom(todayStart, [null, null]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Geen metingen'), findsOneWidget);
      expect(
        find.text('Het apparaat was offline en heeft niets gemeten.'),
        findsOneWidget,
      );
      expect(find.textContaining('Wh'), findsNothing);
    });

    testWidgets('say until when today has been measured', (tester) async {
      await pumpScreen(tester);

      // 00:00 to 15:00 have ended at 15:30.
      devices.readingsRequests.single.completer.complete(
        hoursFrom(todayStart, List.filled(15, 100)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Vandaag'), findsOneWidget);
      expect(find.text('Totaal tot nu toe'), findsOneWidget);
      expect(find.text('1,50 kWh'), findsOneWidget);
      expect(
        find.text(
          'Vandaag is nog niet voorbij: dit is het verbruik tot 15:00.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('tell the two hours apart when the clock goes back', (
      tester,
    ) async {
      await pumpScreen(tester, at: DateTime.utc(2026, 10, 26, 10));
      await tester.tap(find.byTooltip('Vorige dag'));
      await tester.pump();

      expect(devices.readingsRequests.last.day, DateTime.utc(2026, 10, 25));

      // 25 hours, from midnight in summer time (UTC+2).
      devices.readingsRequests.last.completer.complete(
        hoursFrom(DateTime.utc(2026, 10, 24, 22), List.filled(25, 100)),
      );
      await tester.pumpAndSettle();

      expect(find.text('02:00'), findsNWidgets(2));
      expect(find.text('zomertijd'), findsOneWidget);
      expect(find.text('wintertijd'), findsOneWidget);
      expect(find.text('2,50 kWh'), findsOneWidget);
    });
  });

  group('a day without readings', () {
    testWidgets('says there is nothing yet when it is today', (tester) async {
      await pumpScreen(tester);

      devices.readingsRequests.single.completer.complete([]);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Er zijn vandaag nog geen metingen.'),
        findsOneWidget,
      );
      expect(find.text('Opnieuw proberen'), findsNothing);
    });

    testWidgets('says there is nothing when it is a day in the past', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.byTooltip('Vorige dag'));
      await tester.pump();

      devices.readingsRequests.last.completer.complete([]);
      await tester.pumpAndSettle();

      expect(find.text('Er zijn geen metingen voor deze dag.'), findsOneWidget);
    });
  });

  group('when loading the readings fails', () {
    testWidgets('shows an error that can be retried', (tester) async {
      await pumpScreen(tester);

      devices.readingsRequests.single.completer.completeError(
        ApiException('Er ging iets mis'),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Het is niet gelukt om het verbruik op te halen.'),
        findsOneWidget,
      );
      // The device and the day stay in sight.
      expect(find.text('Laadpaal oprit'), findsOneWidget);
      expect(find.text('dinsdag 1 december 2026'), findsOneWidget);

      await tester.tap(find.text('Opnieuw proberen'));
      await tester.pump();

      expect(devices.readingsRequests, hasLength(2));
      expect(devices.readingsRequests.last.day, DateTime.utc(2026, 12, 1));

      devices.readingsRequests.last.completer.complete(
        hoursFrom(todayStart, [412]),
      );
      await tester.pumpAndSettle();

      expect(find.text('412 Wh'), findsWidgets);
      expect(
        find.text('Het is niet gelukt om het verbruik op te halen.'),
        findsNothing,
      );
    });

    testWidgets('does not offer a retry for a device that is gone', (
      tester,
    ) async {
      await pumpScreen(tester);

      devices.readingsRequests.single.completer.completeError(
        ApiException('Not Found', statusCode: 404),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dit apparaat is niet gevonden.'), findsOneWidget);
      expect(find.text('Opnieuw proberen'), findsNothing);
    });

    testWidgets('logs out when the session has expired', (tester) async {
      await pumpScreen(tester);

      devices.readingsRequests.single.completer.completeError(
        UnauthenticatedException('Unauthenticated.'),
      );
      // Not pumpAndSettle: the spinner keeps turning, because in the app it
      // is the router that takes this screen away once the user is logged
      // out.
      await tester.pump();

      expect(auth.logoutCalls, 1);
    });
  });

  group('moving between days', () {
    testWidgets('cannot go past today', (tester) async {
      await pumpScreen(tester);

      expect(button(tester, 'Volgende dag').onPressed, isNull);
      expect(button(tester, 'Vorige dag').onPressed, isNotNull);
    });

    testWidgets('goes to the previous day and back', (tester) async {
      await pumpScreen(tester);

      await tester.tap(find.byTooltip('Vorige dag'));
      await tester.pump();

      expect(find.text('maandag 30 november 2026'), findsOneWidget);
      expect(find.text('Vandaag'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(devices.readingsRequests.last.day, DateTime.utc(2026, 11, 30));

      await tester.tap(find.byTooltip('Volgende dag'));
      await tester.pump();

      expect(find.text('dinsdag 1 december 2026'), findsOneWidget);
      expect(find.text('Vandaag'), findsOneWidget);
      expect(devices.readingsRequests.last.day, DateTime.utc(2026, 12, 1));
      expect(button(tester, 'Volgende dag').onPressed, isNull);
    });

    testWidgets('cannot go to before the device was installed', (tester) async {
      // Installed at 08:30 UTC on the day it is in this test.
      await pumpScreen(
        tester,
        withDevice: device(installedAt: DateTime.utc(2026, 11, 30, 8, 30)),
      );

      await tester.tap(find.byTooltip('Vorige dag'));
      await tester.pump();

      expect(find.text('maandag 30 november 2026'), findsOneWidget);
      expect(button(tester, 'Vorige dag').onPressed, isNull);
    });

    testWidgets('ignores an answer for a day the user has left', (
      tester,
    ) async {
      await pumpScreen(tester);

      await tester.tap(find.byTooltip('Vorige dag'));
      await tester.pump();

      final [forToday, forYesterday] = devices.readingsRequests;

      forYesterday.completer.complete(hoursFrom(yesterdayStart, [111]));
      await tester.pump();
      // The slow answer for today arrives last, but is for another day.
      forToday.completer.complete(hoursFrom(todayStart, [999]));
      await tester.pump();

      expect(find.text('111 Wh'), findsWidgets);
      expect(find.text('999 Wh'), findsNothing);
    });

    testWidgets('picks a day from the calendar', (tester) async {
      await pumpScreen(tester, at: DateTime.utc(2026, 12, 20, 12));
      devices.readingsRequests.single.completer.complete([]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('zondag 20 december 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      // Not pumpAndSettle: the readings of the picked day are still loading.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('dinsdag 15 december 2026'), findsOneWidget);
      expect(devices.readingsRequests.last.day, DateTime.utc(2026, 12, 15));
    });
  });

  group('renaming the device', () {
    Future<void> openDialog(WidgetTester tester) async {
      await pumpScreen(tester);
      devices.readingsRequests.single.completer.complete(
        hoursFrom(todayStart, [412]),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Naam wijzigen'));
      await tester.pumpAndSettle();
    }

    String typedName(WidgetTester tester) {
      return tester
          .widget<EditableText>(find.byType(EditableText))
          .controller
          .text;
    }

    testWidgets('starts from the current name', (tester) async {
      await openDialog(tester);

      expect(find.text('Naam wijzigen'), findsOneWidget);
      expect(typedName(tester), 'Laadpaal oprit');
    });

    testWidgets('shows the new name once it is saved', (tester) async {
      await openDialog(tester);

      await tester.enterText(find.byType(TextFormField), 'Laadpaal garage');
      await tester.tap(find.text('Opslaan'));
      await tester.pump();

      final request = devices.renameRequests.single;
      expect(request.deviceId, 7);
      expect(request.name, 'Laadpaal garage');
      // Still open, and busy, until the API has answered.
      expect(find.text('Naam wijzigen'), findsOneWidget);
      expect(find.text('Opslaan'), findsNothing);

      request.completer.complete(device(name: 'Laadpaal garage'));
      await tester.pumpAndSettle();

      expect(find.text('Naam wijzigen'), findsNothing);
      expect(find.text('Laadpaal garage'), findsOneWidget);
      expect(find.text('Laadpaal oprit'), findsNothing);
      expect(find.text('De naam is gewijzigd.'), findsOneWidget);
    });

    testWidgets('does not count spaces around the name', (tester) async {
      await openDialog(tester);

      // 40 characters, plus spaces that would take it over the limit.
      final name = 'a' * 40;
      await tester.enterText(find.byType(TextFormField), '  $name  ');
      await tester.tap(find.text('Opslaan'));
      await tester.pump();

      expect(devices.renameRequests.single.name, name);
    });

    testWidgets('requires a name', (tester) async {
      await openDialog(tester);

      await tester.enterText(find.byType(TextFormField), '   ');
      await tester.tap(find.text('Opslaan'));
      await tester.pump();

      expect(find.text('Vul een naam in.'), findsOneWidget);
      expect(devices.renameRequests, isEmpty);
    });

    testWidgets('refuses a name of more than 40 characters', (tester) async {
      await openDialog(tester);

      await tester.enterText(find.byType(TextFormField), 'a' * 41);
      await tester.tap(find.text('Opslaan'));
      await tester.pump();

      expect(
        find.text('Een naam mag maximaal 40 tekens hebben.'),
        findsOneWidget,
      );
      expect(devices.renameRequests, isEmpty);
    });

    testWidgets('says why saving failed and keeps what was typed', (
      tester,
    ) async {
      await openDialog(tester);

      await tester.enterText(find.byType(TextFormField), 'Laadpaal garage');
      await tester.tap(find.text('Opslaan'));
      await tester.pump();

      devices.renameRequests.single.completer.completeError(
        ApiException(
          'Kan geen verbinding maken met de server. Controleer je verbinding '
          'en probeer het opnieuw.',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Kan geen verbinding maken'), findsOneWidget);
      expect(typedName(tester), 'Laadpaal garage');
      // Nothing was saved, so the screen behind still has the old name.
      expect(find.text('Laadpaal oprit'), findsOneWidget);

      // And it can simply be tried again.
      await tester.tap(find.text('Opslaan'));
      await tester.pump();
      devices.renameRequests.last.completer.complete(
        device(name: 'Laadpaal garage'),
      );
      await tester.pumpAndSettle();

      expect(devices.renameRequests, hasLength(2));
      expect(find.text('Naam wijzigen'), findsNothing);
      expect(find.text('Laadpaal garage'), findsOneWidget);
    });

    testWidgets('says so in Dutch when the server fails', (tester) async {
      await openDialog(tester);

      await tester.enterText(find.byType(TextFormField), 'Laadpaal garage');
      await tester.tap(find.text('Opslaan'));
      await tester.pump();

      devices.renameRequests.single.completer.completeError(
        ApiException('Server Error', statusCode: 500),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Het is niet gelukt om de naam op te slaan.'),
        findsOneWidget,
      );
      expect(find.text('Server Error'), findsNothing);
      expect(typedName(tester), 'Laadpaal garage');
    });

    testWidgets('shows what the API says about the name on the field', (
      tester,
    ) async {
      await openDialog(tester);

      await tester.enterText(find.byType(TextFormField), 'Laadpaal garage');
      await tester.tap(find.text('Opslaan'));
      await tester.pump();

      devices.renameRequests.single.completer.completeError(
        ValidationException('The name is not allowed.', {
          'name': ['The name is not allowed.'],
        }),
      );
      await tester.pumpAndSettle();

      expect(find.text('The name is not allowed.'), findsOneWidget);
      expect(typedName(tester), 'Laadpaal garage');

      // It was about that name, so it goes away once the name changes.
      await tester.enterText(find.byType(TextFormField), 'Laadpaal schuur');
      await tester.pumpAndSettle();

      expect(find.text('The name is not allowed.'), findsNothing);
    });

    testWidgets('saves nothing when the name is unchanged or cancelled', (
      tester,
    ) async {
      await openDialog(tester);

      await tester.tap(find.text('Opslaan'));
      await tester.pumpAndSettle();

      expect(find.text('Naam wijzigen'), findsNothing);

      await tester.tap(find.byTooltip('Naam wijzigen'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Iets anders');
      await tester.tap(find.text('Annuleren'));
      await tester.pumpAndSettle();

      expect(devices.renameRequests, isEmpty);
      expect(find.text('Laadpaal oprit'), findsOneWidget);
      expect(find.text('De naam is gewijzigd.'), findsNothing);
    });

    testWidgets('logs out when the session has expired', (tester) async {
      await openDialog(tester);

      await tester.enterText(find.byType(TextFormField), 'Laadpaal garage');
      await tester.tap(find.text('Opslaan'));
      await tester.pump();

      devices.renameRequests.single.completer.completeError(
        UnauthenticatedException('Unauthenticated.'),
      );
      await tester.pumpAndSettle();

      expect(auth.logoutCalls, 1);
    });
  });

  group('from "Mijn apparaten"', () {
    testWidgets('tapping a device opens its detail screen', (tester) async {
      await tester.pumpWidget(
        MaterialApp.router(routerConfig: createAppRouter(auth, devices)),
      );

      devices.deviceRequests.single.complete([
        device(id: 1, name: 'Thuisbatterij', type: DeviceType.battery),
        device(),
      ]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Laadpaal oprit'));
      // Not pumpAndSettle: the readings are still loading.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(DeviceDetailScreen), findsOneWidget);
      expect(devices.readingsRequests.single.deviceId, 7);
      // The list handed the device over, so it is not fetched again.
      expect(devices.deviceRequests, hasLength(1));
    });
  });
}
