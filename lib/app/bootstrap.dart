import 'package:dental_warehouse/app/app.dart';
import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/app/env.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_mode_controller.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_mode_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared start-up for every entrypoint.
Future<void> bootstrap(Flavor flavor) async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment(flavor);
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        themeModeStoreProvider.overrideWithValue(
          SharedPreferencesThemeModeStore(prefs),
        ),
      ],
      child: const App(),
    ),
  );
}
