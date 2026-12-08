import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/app/env.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

AppConfig fakeConfig([Flavor flavor = Flavor.dev]) =>
    AppConfig.resolve(flavor: flavor, apiBaseUrl: '', useFakeData: true);

/// Root [ProviderScope] for widget tests, with the app config injected.
Widget testScope({
  required Widget child,
  AppConfig? config,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: [
      // This scope is the root of the test tree, like the one in bootstrap,
      // so the scoped-provider rule (meant for nested scopes) does not apply.
      // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
      appConfigProvider.overrideWithValue(config ?? fakeConfig()),
      ...overrides,
    ],
    child: child,
  );
}
