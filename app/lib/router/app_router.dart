import 'package:go_router/go_router.dart';

import '../models/device.dart';
import '../screens/device_detail_screen.dart';
import '../screens/devices_screen.dart';
import '../screens/login_screen.dart';
import '../services/auth_service.dart';
import '../services/device_service.dart';

/// Central place for all route paths and names.
///
/// Navigate by name where possible (`context.goNamed(AppRoutes.devicesName)`),
/// so no caller has to spell a path out.
abstract class AppRoutes {
  static const login = '/login';
  static const loginName = 'login';

  /// Every device of the signed-in user. The home of the app.
  static const devices = '/devices';
  static const devicesName = 'devices';

  /// One device and its consumption per hour. Takes a `deviceId` path
  /// parameter, and optionally the [Device] itself as `extra`.
  static const deviceDetail = '/devices/:deviceId';
  static const deviceDetailName = 'device-detail';
}

GoRouter createAppRouter(AuthService authService, DeviceService deviceService) {
  return GoRouter(
    initialLocation: AppRoutes.devices,

    // Re-evaluates the redirect below whenever the auth state changes, so
    // logging in or out navigates to the right screen by itself.
    refreshListenable: authService,

    redirect: (context, state) {
      final loggedIn = authService.isAuthenticated;
      final onLogin = state.matchedLocation == AppRoutes.login;

      if (!loggedIn && !onLogin) return AppRoutes.login;
      if (loggedIn && onLogin) return AppRoutes.devices;
      return null;
    },

    routes: [
      GoRoute(
        path: AppRoutes.login,
        name: AppRoutes.loginName,
        builder: (context, state) => LoginScreen(authService: authService),
      ),
      GoRoute(
        path: AppRoutes.devices,
        name: AppRoutes.devicesName,
        builder: (context, state) => DevicesScreen(
          authService: authService,
          deviceService: deviceService,
        ),
        routes: [
          GoRoute(
            // Relative to its parent; together they are
            // [AppRoutes.deviceDetail].
            path: ':deviceId',
            name: AppRoutes.deviceDetailName,
            // An id that is not a number cannot be a device.
            redirect: (context, state) =>
                int.tryParse(state.pathParameters['deviceId']!) == null
                ? AppRoutes.devices
                : null,
            builder: (context, state) {
              final extra = state.extra;

              return DeviceDetailScreen(
                authService: authService,
                deviceService: deviceService,
                deviceId: int.parse(state.pathParameters['deviceId']!),
                device: extra is Device ? extra : null,
              );
            },
          ),
        ],
      ),
    ],
  );
}
