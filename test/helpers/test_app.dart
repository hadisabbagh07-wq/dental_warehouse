import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'fake_caching_services.dart';

AppConfig fakeConfig([Flavor flavor = Flavor.dev]) =>
    AppConfig.resolve(flavor: flavor, apiBaseUrl: '', useFakeData: true);

/// Root scope for widget tests, like `bootstrap`: the config (in get_it and
/// the Riverpod bridge), the app-wide cubits (a [ThemeCubit] starting at
/// [themeMode] over an in-memory cache, and the [SessionCubit] of [auth]),
/// and any extra Riverpod [overrides].
Widget testScope({
  required Widget child,
  AppConfig? config,
  AuthHarness? auth,
  List<Override> overrides = const [],
  ThemeMode themeMode = ThemeMode.system,
}) {
  final cfg = config ?? fakeConfig();
  sl.allowReassignment = true;
  addTearDown(sl.reset);
  sl.registerSingleton<AppConfig>(cfg);
  final session = auth?.install(cfg);
  return ProviderScope(
    overrides: [
      // This scope is the root of the test tree, like the one in bootstrap,
      // so the scoped-provider rule (meant for nested scopes) does not apply.
      // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
      appConfigProvider.overrideWithValue(cfg),
      ...?auth?.overrides,
      ...overrides,
    ],
    child: MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => ThemeCubit(
            FakeCachingServices({KKeys.themeMode: themeMode.name}),
          ),
        ),
        if (session != null) BlocProvider<SessionCubit>.value(value: session),
      ],
      child: child,
    ),
  );
}
