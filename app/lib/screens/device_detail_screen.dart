import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../models/device.dart';
import '../models/hourly_reading.dart';
import '../services/auth_service.dart';
import '../services/device_service.dart';
import '../utils/amsterdam_time.dart';
import '../utils/dutch_format.dart';
import '../widgets/day_navigator.dart';
import '../widgets/day_total_card.dart';
import '../widgets/device_tile.dart';
import '../widgets/hourly_reading_tile.dart';
import '../widgets/message_view.dart';
import '../widgets/rename_device_dialog.dart';

/// One device: its name and kind, and how much energy it consumed per hour
/// on one day, with the total of that day.
///
/// Opens on today. The user can go back day by day until the day the device
/// was installed, and forward until today; a day is always a day in the
/// Netherlands. Shows a spinner while loading, a message with "Opnieuw
/// proberen" when loading fails and a message of its own for a day without
/// readings. A 401 logs the user out, which sends them back to the login
/// screen.
///
/// The pencil in the app bar lets the user give the device a name of their
/// own.
class DeviceDetailScreen extends StatefulWidget {
  const DeviceDetailScreen({
    super.key,
    required this.authService,
    required this.deviceService,
    required this.deviceId,
    this.device,
    this.now,
  });

  final AuthService authService;
  final DeviceService deviceService;

  /// Which device to show.
  final int deviceId;

  /// The device itself, when the caller already has it. Without it the
  /// screen looks the device up in the user's devices, because the API has
  /// no endpoint for a single device.
  final Device? device;

  /// The current time; [DateTime.now] when null. Lets a test pick the day
  /// that is "today".
  final DateTime Function()? now;

  @override
  State<DeviceDetailScreen> createState() => _DeviceDetailScreenState();
}

class _DeviceDetailScreenState extends State<DeviceDetailScreen> {
  /// The device, or null while it has not loaded yet.
  Device? _device;

  /// Why loading the device failed, or null when it did not.
  Object? _deviceError;

  /// Whether the user has no device with this id (any more).
  bool _deviceNotFound = false;

  /// The day the readings are shown for.
  late DateTime _day;

  /// The readings of [_day], or null while they have not loaded yet.
  List<HourlyReading>? _readings;

  /// Why the last load of the readings failed, or null when it did not.
  Object? _readingsError;

  /// Counts the requests for readings, so that an answer that comes in after
  /// the user has moved on to another day is recognised and ignored.
  int _readingsRequest = 0;

  DateTime get _today => amsterdamDay((widget.now ?? DateTime.now)());

  @override
  void initState() {
    super.initState();
    _day = _today;

    final device = widget.device;
    if (device != null && device.id == widget.deviceId) {
      _device = device;
      _loadReadings();
    } else {
      _loadDevice();
    }
  }

  Future<void> _loadDevice() async {
    setState(() => _deviceError = null);

    final List<Device> devices;
    try {
      devices = await widget.deviceService.fetchDevices();
    } on UnauthenticatedException {
      await widget.authService.logout();
      return;
    } catch (error) {
      if (!mounted) return;
      setState(() => _deviceError = error);
      return;
    }
    if (!mounted) return;

    final device = devices
        .where((device) => device.id == widget.deviceId)
        .firstOrNull;
    if (device == null) {
      setState(() => _deviceNotFound = true);
      return;
    }

    setState(() => _device = device);
    await _loadReadings();
  }

  Future<void> _loadReadings() async {
    final request = ++_readingsRequest;
    setState(() => _readingsError = null);

    try {
      final readings = await widget.deviceService.fetchReadings(
        widget.deviceId,
        _day,
      );
      if (!mounted || request != _readingsRequest) return;
      setState(() => _readings = readings);
    } on UnauthenticatedException {
      await widget.authService.logout();
    } catch (error) {
      if (!mounted || request != _readingsRequest) return;
      setState(() => _readingsError = error);
    }
  }

  void _showDay(DateTime day) {
    setState(() {
      _day = day;
      _readings = null;
    });
    _loadReadings();
  }

  Future<void> _pickDay(DateTime firstDay, DateTime today) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: firstDay,
      lastDate: today,
    );
    if (picked == null || !mounted) return;

    // The picker answers in local time; only the calendar day matters.
    final day = DateTime.utc(picked.year, picked.month, picked.day);
    if (day != _day) _showDay(day);
  }

  Future<void> _rename(Device device) async {
    final renamed = await RenameDeviceDialog.show(
      context,
      device: device,
      authService: widget.authService,
      deviceService: widget.deviceService,
    );
    if (renamed == null || !mounted) return;

    setState(() => _device = renamed);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('De naam is gewijzigd.')));
  }

  @override
  Widget build(BuildContext context) {
    final device = _device;

    return Scaffold(
      appBar: AppBar(
        title: Text(device?.name ?? 'Apparaat'),
        actions: [
          if (device != null)
            IconButton(
              tooltip: 'Naam wijzigen',
              icon: const Icon(Icons.edit),
              onPressed: () => _rename(device),
            ),
        ],
      ),
      body: _buildBody(device),
    );
  }

  Widget _buildBody(Device? device) {
    if (_deviceNotFound) {
      return const MessageView(
        icon: Icons.search_off,
        message: 'Dit apparaat is niet gevonden.',
      );
    }

    if (_deviceError != null) {
      return MessageView(
        icon: Icons.cloud_off,
        message: 'Het is niet gelukt om het apparaat op te halen.',
        onRetry: _loadDevice,
      );
    }

    if (device == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final today = _today;

    // There is nothing to see before the day the device was installed. The
    // second check keeps the range valid if a device were to be installed
    // "in the future", e.g. because the clock of the phone is behind.
    final installedOn = amsterdamDay(device.installedAt);
    final firstDay = installedOn.isAfter(today) ? today : installedOn;

    return Column(
      children: [
        ListTile(
          leading: Icon(DeviceTile.iconFor(device.type)),
          title: Text(device.type.label),
          subtitle: Text('Geïnstalleerd op ${formatDutchDay(installedOn)}'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: DayNavigator(
            day: _day,
            isToday: _day == today,
            onPrevious: _day.isAfter(firstDay)
                ? () => _showDay(_day.subtract(const Duration(days: 1)))
                : null,
            onNext: _day.isBefore(today)
                ? () => _showDay(_day.add(const Duration(days: 1)))
                : null,
            onPickDay: () => _pickDay(firstDay, today),
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _buildReadings(isToday: _day == today)),
      ],
    );
  }

  Widget _buildReadings({required bool isToday}) {
    final readings = _readings;
    final error = _readingsError;

    if (error != null) {
      // The device was removed, or is not this user's: trying again will
      // not help.
      if (error is ApiException && error.statusCode == 404) {
        return const MessageView(
          icon: Icons.search_off,
          message: 'Dit apparaat is niet gevonden.',
        );
      }

      return MessageView(
        icon: Icons.cloud_off,
        message: 'Het is niet gelukt om het verbruik op te halen.',
        onRetry: _loadReadings,
      );
    }

    if (readings == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (readings.isEmpty) {
      return MessageView(
        icon: Icons.bar_chart,
        message: isToday
            ? 'Er zijn vandaag nog geen metingen. Een uur verschijnt zodra '
                  'het voorbij is.'
            : 'Er zijn geen metingen voor deze dag.',
      );
    }

    final maxEnergy = readings
        .map((reading) => reading.energy ?? 0)
        .reduce((a, b) => a > b ? a : b);
    final startLabels = [
      for (final reading in readings)
        formatTime(toAmsterdamTime(reading.hourStart)),
    ];

    return RefreshIndicator(
      onRefresh: _loadReadings,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        // The total, then one row per hour.
        itemCount: readings.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DayTotalCard(readings: readings, isToday: isToday),
            );
          }

          final reading = readings[index - 1];
          final startLabel = startLabels[index - 1];
          // When the clock goes back, the same hour comes by twice.
          final isRepeated =
              startLabels.where((label) => label == startLabel).length > 1;

          return HourlyReadingTile(
            reading: reading,
            startLabel: startLabel,
            maxEnergy: maxEnergy,
            clockNote: !isRepeated
                ? null
                : amsterdamOffset(reading.hourStart).inHours == 2
                ? 'zomertijd'
                : 'wintertijd',
          );
        },
      ),
    );
  }
}
