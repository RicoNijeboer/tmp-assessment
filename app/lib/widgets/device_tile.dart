import 'package:flutter/material.dart';

import '../models/device.dart';
import '../theme/app_theme.dart';
import '../utils/dutch_format.dart';

/// One row in "Mijn apparaten": the device's name, its kind, when it was
/// installed and whether it is online right now.
class DeviceTile extends StatelessWidget {
  const DeviceTile({super.key, required this.device, this.onTap});

  final Device device;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(iconFor(device.type)),
        title: Text(device.name),
        subtitle: Text(
          '${device.type.label} · geïnstalleerd op '
          '${formatDutchDate(device.installedAt)}',
        ),
        trailing: _OnlineStatus(online: device.online),
        onTap: onTap,
      ),
    );
  }

  /// The icon the app uses for a device of [type].
  static IconData iconFor(DeviceType type) => switch (type) {
    DeviceType.battery => Icons.battery_charging_full,
    DeviceType.evCharger => Icons.ev_station,
    DeviceType.heatPump => Icons.heat_pump,
    DeviceType.unknown => Icons.devices_other,
  };
}

class _OnlineStatus extends StatelessWidget {
  const _OnlineStatus({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    final color = online ? AppColors.online : AppColors.offline;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 10, color: color),
        const SizedBox(width: 6),
        Text(online ? 'Online' : 'Offline'),
      ],
    );
  }
}
