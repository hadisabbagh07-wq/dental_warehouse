import 'dart:async';

import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/logic/singleton/statics.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:dental_warehouse/core/utils/routes/router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Shared start-up for every entrypoint: ensureInitialized → setupDI →
/// runApp, with the app-wide cubits provided at the top. [devRoutes] come
/// and [registerFakeRepos] come from `main_dev.dart` only, so prod never
/// imports dev-only screens or fake repos.
Future<void> bootstrap(
  Flavor flavor, {
  List<RouteBase> devRoutes = const [],
  FakeRepoRegistrar? registerFakeRepos,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment(flavor);
  await setupDI(
    config: config,
    cacheDirectory: (await getApplicationDocumentsDirectory()).path,
    registerFakeRepos: registerFakeRepos,
  );
  // The splash shows while the stored session is checked.
  unawaited(Statics.session.restore());
  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: Statics.themeCubit),
        BlocProvider.value(value: Statics.session),
        BlocProvider.value(value: Statics.currency),
        BlocProvider.value(value: Statics.exchangeRate),
        BlocProvider.value(value: Statics.saleDraft),
      ],
      child: App(devRoutes: devRoutes),
    ),
  );
}

/// The root widget. Needs [ThemeCubit], [SessionCubit], `CurrencyCubit`,
/// `ExchangeRateCubit` and `SaleDraftCubit` above it
/// (`bootstrap` provides them with `MultiBlocProvider`) and `AppConfig` in
/// get_it. Builds the router once and disposes it with the app.
class App extends StatefulWidget {
  const new({super.key, this.devRoutes = const []});

  /// Dev-only routes from `main_dev.dart` (the component gallery).
  final List<RouteBase> devRoutes;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final AppRouter _router = AppRouter(
    config: Statics.config,
    session: context.read<SessionCubit>(),
    devRoutes: widget.devRoutes,
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      routerConfig: _router.router,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: context.watch<ThemeCubit>().state,
      locale: appLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        // Material, Cupertino and widgets delegates (material_ui package).
        ...GlobalMaterialLocalizations.delegates,
      ],
      // `nested` (via flutter_bloc) still imports package:flutter/material.dart,
      // so legacy Material lookups need the official bridge (ADR-0004). Remove
      // it once tool/material_import_audit.dart reports no such package.
      builder: (context, child) =>
          // ignore: deprecated_member_use, temporary bridge by design.
          MaterialUiCompatibilityBridge(child: child!),
    );
  }
}
