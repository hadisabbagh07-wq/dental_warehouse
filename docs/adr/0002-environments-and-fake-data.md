# ADR-0002: Flavours via entrypoints, configuration via `--dart-define`

- Status: accepted
- Date: 2026-12-08

## Decision

- Two entrypoints, `lib/main_dev.dart` and `lib/main_prod.dart`, both call
  `bootstrap(Flavor)`.
- `AppConfig.fromEnvironment` reads `API_BASE_URL` and `USE_FAKE_DATA` from
  `--dart-define`. No secrets live in the repository.
- `AppConfig.resolve` fails at start-up if real data is requested without a
  base URL, if the URL is not absolute http(s), or if prod is not https.
- `appConfigProvider` is overridden once in `bootstrap`. Each feature's
  `<feature>_providers.dart` reads it to choose `Fake...Repository` or
  `Api...Repository`. Tests override the repository providers directly.
- Dev-only routes (`/gallery`) are registered only when `config.isDev`.

## Consequences

The whole app runs without the backend, and the choice of fake or API is
made in one place per feature.
