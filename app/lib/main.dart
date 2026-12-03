import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';

import 'api/api_client.dart';
import 'router/app_router.dart';
import 'services/auth_service.dart';
import 'services/device_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Clean path-based URLs on web (/devices instead of /#/devices). No-op on
  // mobile.
  usePathUrlStrategy();

  final apiClient = ApiClient();
  final authService = AuthService(apiClient);
  final deviceService = DeviceService(apiClient);

  await authService.restoreSession();

  runApp(ArdoApp(router: createAppRouter(authService, deviceService)));
}

class ArdoApp extends StatelessWidget {
  const ArdoApp({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Ardo',
      theme: buildAppTheme(),
      // The app is Dutch only, so Flutter's own widgets (the date picker,
      // tooltips such as "Terug") are too, whatever language the phone has.
      locale: const Locale('nl'),
      supportedLocales: const [Locale('nl')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
