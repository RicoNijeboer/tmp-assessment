import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/api_exception.dart';
import '../models/device.dart';
import '../router/app_router.dart';
import '../services/auth_service.dart';
import '../services/device_service.dart';
import '../widgets/device_tile.dart';
import '../widgets/message_view.dart';

/// "Mijn apparaten": every device of the signed-in user.
///
/// Shows a spinner while loading, a message with "Opnieuw proberen" when
/// loading fails, and a message of its own when the user has no devices yet.
/// A 401 logs the user out, which sends them back to the login screen.
/// Tapping a device opens its detail screen. The list loads again when
/// [DeviceService] reports that a device has changed, e.g. was renamed.
class DevicesScreen extends StatefulWidget {
  const DevicesScreen({
    super.key,
    required this.authService,
    required this.deviceService,
  });

  final AuthService authService;
  final DeviceService deviceService;

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  /// The loaded devices, or null while nothing has loaded yet.
  List<Device>? _devices;

  /// Why the last load failed, or null when it did not.
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.deviceService.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.deviceService.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);

    try {
      final devices = await widget.deviceService.fetchDevices();
      if (!mounted) return;
      setState(() => _devices = devices);
    } on UnauthenticatedException {
      await widget.authService.logout();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  void _open(Device device) {
    context.goNamed(
      AppRoutes.deviceDetailName,
      pathParameters: {'deviceId': '${device.id}'},
      // Saves the detail screen a request; it loads the device itself when
      // it is opened without one, e.g. after a page refresh on web.
      extra: device,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mijn apparaten'),
        actions: [
          IconButton(
            tooltip: 'Uitloggen',
            icon: const Icon(Icons.logout),
            onPressed: widget.authService.logout,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final devices = _devices;

    if (_error != null) {
      return MessageView(
        icon: Icons.cloud_off,
        message: 'Het is niet gelukt om je apparaten op te halen.',
        onRetry: _load,
      );
    }

    if (devices == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (devices.isEmpty) {
      return const MessageView(
        icon: Icons.devices_other,
        message: 'Je hebt nog geen apparaten.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: devices.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final device = devices[index];
          return DeviceTile(device: device, onTap: () => _open(device));
        },
      ),
    );
  }
}
