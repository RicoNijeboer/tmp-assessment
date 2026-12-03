import 'dart:async';

import 'package:ardo_app/api/api_client.dart';
import 'package:ardo_app/api/api_exception.dart';
import 'package:ardo_app/models/device.dart';
import 'package:ardo_app/screens/devices_screen.dart';
import 'package:ardo_app/services/auth_service.dart';
import 'package:ardo_app/services/device_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Device device({
  int id = 1,
  String name = 'Thuisbatterij',
  DeviceType type = DeviceType.battery,
  bool online = true,
}) => Device(
  id: id,
  name: name,
  type: type,
  online: online,
  installedAt: DateTime.utc(2026, 3, 12, 8, 30),
);

/// AuthService stand-in that never touches the network or secure storage.
class FakeAuthService extends AuthService {
  FakeAuthService() : super(ApiClient());

  int logoutCalls = 0;

  @override
  Future<void> logout() async => logoutCalls++;
}

/// DeviceService stand-in whose responses are completed by the test, so it
/// can look at the screen while a request is still in flight.
class FakeDeviceService extends DeviceService {
  FakeDeviceService() : super(ApiClient());

  final requests = <Completer<List<Device>>>[];

  @override
  Future<List<Device>> fetchDevices() {
    final completer = Completer<List<Device>>();
    requests.add(completer);
    return completer.future;
  }

  /// What a successful rename does: tell the listeners a device changed.
  void reportChange() => notifyListeners();
}

void main() {
  late FakeAuthService auth;
  late FakeDeviceService devices;

  setUp(() {
    auth = FakeAuthService();
    devices = FakeDeviceService();
  });

  Future<void> pumpScreen(WidgetTester tester) {
    return tester.pumpWidget(
      MaterialApp(
        home: DevicesScreen(authService: auth, deviceService: devices),
      ),
    );
  }

  testWidgets('shows a spinner while the devices load', (tester) async {
    await pumpScreen(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('lists every device with its kind and status', (tester) async {
    await pumpScreen(tester);

    devices.requests.single.complete([
      device(),
      device(
        id: 2,
        name: 'Laadpaal oprit',
        type: DeviceType.evCharger,
        online: false,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Thuisbatterij'), findsOneWidget);
    expect(find.text('Laadpaal oprit'), findsOneWidget);
    expect(
      find.text('Laadpaal · geïnstalleerd op 12 maart 2026'),
      findsOneWidget,
    );
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
  });

  testWidgets('says so when the user has no devices', (tester) async {
    await pumpScreen(tester);

    devices.requests.single.complete([]);
    await tester.pumpAndSettle();

    expect(find.text('Je hebt nog geen apparaten.'), findsOneWidget);
    expect(find.text('Opnieuw proberen'), findsNothing);
  });

  testWidgets('shows an error that can be retried', (tester) async {
    await pumpScreen(tester);

    devices.requests.single.completeError(ApiException('Er ging iets mis'));
    await tester.pumpAndSettle();

    expect(
      find.text('Het is niet gelukt om je apparaten op te halen.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Opnieuw proberen'));
    await tester.pump();

    expect(devices.requests, hasLength(2));

    devices.requests.last.complete([device()]);
    await tester.pumpAndSettle();

    expect(find.text('Thuisbatterij'), findsOneWidget);
    expect(
      find.text('Het is niet gelukt om je apparaten op te halen.'),
      findsNothing,
    );
  });

  testWidgets('loads the devices again when one of them has changed', (
    tester,
  ) async {
    await pumpScreen(tester);

    devices.requests.single.complete([device()]);
    await tester.pumpAndSettle();

    devices.reportChange();
    await tester.pump();

    expect(devices.requests, hasLength(2));
    // The list stays in sight while it loads again.
    expect(find.text('Thuisbatterij'), findsOneWidget);

    devices.requests.last.complete([device(name: 'Batterij schuur')]);
    await tester.pumpAndSettle();

    expect(find.text('Batterij schuur'), findsOneWidget);
    expect(find.text('Thuisbatterij'), findsNothing);
  });

  testWidgets('stops listening for changes once it is gone', (tester) async {
    await pumpScreen(tester);
    await tester.pumpWidget(const SizedBox());

    devices.reportChange();

    expect(devices.requests, hasLength(1));
  });

  testWidgets('logs out when the session has expired', (tester) async {
    await pumpScreen(tester);

    devices.requests.single.completeError(
      UnauthenticatedException('Unauthenticated.'),
    );
    // Not pumpAndSettle: the spinner keeps turning, because in the app it is
    // the router that takes this screen away once the user is logged out.
    await tester.pump();

    expect(auth.logoutCalls, 1);
  });
}
