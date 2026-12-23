import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/exchange_rate/exchange_rate_cubit.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:dental_warehouse/features/auth/data/models/demo_logins_model.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/fake_exchange_rate_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'fake_caching_services.dart';

AppConfig fakeConfig([Flavor flavor = Flavor.dev]) =>
    AppConfig.resolve(flavor: flavor, apiBaseUrl: '', useFakeData: true);

/// Root scope for widget tests, like `bootstrap`: the config in get_it and
/// the app-wide cubits (a [ThemeCubit] starting at [themeMode] over an
/// in-memory cache, the [SessionCubit] of [auth], a `CurrencyCubit` over
/// [currency] (cache values) and an `ExchangeRateCubit` over the registered
/// `ExchangeRateRepo`, or a fake at 13,000).
Widget testScope({
  required Widget child,
  AppConfig? config,
  AuthHarness? auth,
  ThemeMode themeMode = ThemeMode.system,
  Map<String, Object?> currency = const {},
}) {
  final cfg = config ?? fakeConfig();
  sl.allowReassignment = true;
  addTearDown(sl.reset);
  sl.registerSingleton<AppConfig>(cfg);
  // Like main_dev.dart's fake registrations: demo logins in fake dev builds.
  if (cfg.isDev && cfg.useFakeData) {
    sl.registerSingleton<DemoLoginsModel>(DemoAccounts.logins);
  }
  final session = auth?.install(cfg);
  if (session != null) {
    sl.registerLazySingleton<SaleDraftCubit>(() => buildSaleDraftCubit(sl));
  }
  return MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) =>
            ThemeCubit(FakeCachingServices({KKeys.themeMode: themeMode.name})),
      ),
      if (session != null) BlocProvider<SessionCubit>.value(value: session),
      // Lazy: only the screens with a sale read it.
      if (session != null) BlocProvider(create: (_) => sl<SaleDraftCubit>()),
      BlocProvider(create: (_) => CurrencyCubit(FakeCachingServices(currency))),
      BlocProvider(
        create: (_) => ExchangeRateCubit(
          sl.isRegistered<ExchangeRateRepo>()
              ? sl<ExchangeRateRepo>()
              : FakeExchangeRateRepo(latency: Duration.zero),
        ),
      ),
    ],
    child: child,
  );
}
