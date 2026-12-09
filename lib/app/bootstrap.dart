import 'dart:async';

import 'package:dental_warehouse/app/app.dart';
import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/app/router.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/logic/singleton/statics.dart';
import 'package:dental_warehouse/core/network/network_providers.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Shared start-up for every entrypoint: ensureInitialized → setupDI →
/// runApp. [devRoutes] come from `main_dev.dart` only, so prod never
/// imports dev-only screens.
Future<void> bootstrap(
  Flavor flavor, {
  List<RouteBase> devRoutes = const [],
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment(flavor);
  await setupDI(
    config: config,
    cacheDirectory: (await getApplicationDocumentsDirectory()).path,
  );
  // The splash shows while the stored session is checked.
  unawaited(Statics.session.restore());
  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        devRoutesProvider.overrideWithValue(devRoutes),
        // One instance of each, shared with get_it (Riverpod bridge until
        // PR 14).
        tokenStoreProvider.overrideWithValue(sl<TokenService>()),
        sessionExpiryProvider.overrideWithValue(sl<SessionExpiry>()),
        dioProvider.overrideWithValue(sl<Dio>()),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: Statics.themeCubit),
          BlocProvider.value(value: Statics.session),
        ],
        child: const App(),
      ),
    ),
  );
}
