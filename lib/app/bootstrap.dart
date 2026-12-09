import 'package:dental_warehouse/app/app.dart';
import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/app/env.dart';
import 'package:dental_warehouse/app/router.dart';
import 'package:dental_warehouse/core/theme/theme_mode_controller.dart';
import 'package:dental_warehouse/core/theme/theme_mode_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared start-up for every entrypoint. [devRoutes] come from
/// `main_dev.dart` only, so prod never imports dev-only screens.
Future<void> bootstrap(
  Flavor flavor, {
  List<RouteBase> devRoutes = const [],
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment(flavor);
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        devRoutesProvider.overrideWithValue(devRoutes),
        themeModeStoreProvider.overrideWithValue(
          SharedPreferencesThemeModeStore(prefs),
        ),
      ],
      child: const App(),
    ),
  );
}
