import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import 'fake_caching_services.dart';

AppConfig fakeConfig([Flavor flavor = Flavor.dev]) =>
    AppConfig.resolve(flavor: flavor, apiBaseUrl: '', useFakeData: true);

/// Root scope for widget tests: [ProviderScope] with the app config
/// injected, and the app-wide cubits (a [ThemeCubit] starting at
/// [themeMode], over an in-memory cache) like `bootstrap` provides them.
Widget testScope({
  required Widget child,
  AppConfig? config,
  List<Override> overrides = const [],
  ThemeMode themeMode = ThemeMode.system,
}) {
  return ProviderScope(
    overrides: [
      // This scope is the root of the test tree, like the one in bootstrap,
      // so the scoped-provider rule (meant for nested scopes) does not apply.
      // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
      appConfigProvider.overrideWithValue(config ?? fakeConfig()),
      ...overrides,
    ],
    child: BlocProvider(
      create: (_) =>
          ThemeCubit(FakeCachingServices({KKeys.themeMode: themeMode.name})),
      child: child,
    ),
  );
}
