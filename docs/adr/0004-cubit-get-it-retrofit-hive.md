# ADR-0004: Cubit + get_it + Retrofit + Hive (CLAUDE.md v2)

- Status: accepted (Saleh, 2026-12-09)
- Date: 2026-12-09
- Supersedes: the Riverpod stack of CLAUDE.md v1. ADR-0001 (`Result`) is
  superseded by `ApiResult` once PR 11 lands.

## Context

Saleh moved the project to CLAUDE.md v2: `flutter_bloc` (Cubit only) with
freezed states, `get_it` for DI, `retrofit` on top of `dio`, `hive_ce` for
the local cache, and a fixed folder layout (v2 section 3). Phases 0 to 2 were
built on Riverpod and must move over without any behaviour or pixel change.

## Decision

Migrate in five stacked PRs, each with `tool/check.sh` green:

| PR | Scope |
|---|---|
| 10 `chore(arch)` | v2 CLAUDE.md, packages, design constants / theme / components / business logic in v2 folders, gallery as a dev-only feature, check.sh gates |
| 11 `refactor(network)` | EndPoints, RequestConfiguration (GET-only retry), Interceptor, `ApiResult` / `ApiError`, CachingServices (Hive), ThemeCubit, `setupDI()` |
| 12 `refactor(auth)` | Retrofit AuthWebServices, AuthRepo (Impl + Fake), SessionCubit, LoginCubit |
| 13 `refactor(customers)` | Customer models / requests, CustomersWebServices, CustomersRepo + CustomerAdminRepo |
| 14 `refactor(app)` | router / routes, shell, settings, `MultiBlocProvider`, Riverpod removed |

What replaces what:

| v1 | v2 |
|---|---|
| `Notifier` / `AsyncNotifier` | `Cubit` + freezed sealed state |
| Riverpod providers as DI | `get_it` in `setupDI()`; constructor injection |
| hand-written Dio data sources | Retrofit `*WebServices` |
| `Result<T>` / `Failure` | `ApiResult<T>` = `Success` / `Failure(ApiError)` with a typed `ApiErrorType` |
| `shared_preferences` (theme mode) | `hive_ce` box via `CachingServices` |
| `core/design_system/tokens` `AppPalette`, `AppSpacing`, `AppRadii`, `AppShadows`, `AppFonts` | `core/constants/design` `KColors`, `KSpacing`, `KRadii`, `KShadows`, `KFonts` (same values) |

Package choices (pub.dev, 2026-12-09): flutter_bloc 9.1.3, get_it 9.3.0,
retrofit 4.10.0, hive_ce 2.24.0, connectivity_plus 7.3.2, path_provider
2.1.6; dev bloc_test 10.0.2, retrofit_generator 10.3.3. Approved deviations
from the v2 text:

- **No `responsive_sizer`**: last release March 2024, so it fails the
  "actively maintained" rule. `core/utils/responsive.dart` (size classes,
  percent of width, grid columns, max width) covers layout proportions.
- **`hive_ce` without `hive_ce_flutter`**: the latter imports
  `package:flutter/material.dart` (its `TimeOfDay` adapter) and only adds
  `Hive.initFlutter()`, which is `Hive.init(documentsDir)` with
  `path_provider`.
- **No `shared_preferences`**: theme mode moves into the Hive box, so the
  device has one local store (PR 11).
- **Unlisted places**: `core/l10n/` (gen-l10n needs one folder),
  `core/app.dart` (root widget), `core/constants/server/app_config.dart`
  (flavour + `USE_FAKE_DATA`), and `features/gallery/` as a **dev-only**
  feature: only `main_dev.dart` registers its route, so `main_prod.dart`
  never imports its code (`tool/prod_import_audit.dart` + tests).

### Material compatibility bridge

`flutter_bloc` depends on `provider`, which depends on `nested` 1.0.0, and
`nested` imports `package:flutter/material.dart`. Per Saleh's rule, the app
wraps `MaterialApp.router`'s `builder` in the official
`MaterialUiCompatibilityBridge` (material_ui 1.13.0). `nested` only uses
widgets, and the golden hash gate proves the bridge changes no pixel.
Remove the bridge when `tool/material_import_audit.dart` reports no shipped
package importing Material. (Until PR 14 the audit also listed
`leak_tracker_flutter_testing`, because `flutter_riverpod` declared
`flutter_test` as a regular dependency; it went away with Riverpod.)

While checking these packages we found that the audit from PR 6 resolved
package folders without a trailing slash and therefore scanned nothing. PR 10
fixes it, scans only packages that ship (the non-dev dependency closure),
fails if it scans zero packages, and has unit tests for each of these.

## Proof nothing changed

- `test/goldens.sha256` records the SHA-256 of all 68 golden PNGs as they
  were on main (a514533). `tool/golden_hashes.sh` (in check.sh) fails if a
  golden's bytes change, one goes missing or an unrecorded one appears. A
  PNG may move folder with its test; the manifest keys on file name.
- `--update-goldens` is never run during the migration. If a golden must
  change legitimately, work stops and Saleh sees before/after images first.
- Riverpod controller tests become `bloc_test` with the same cases. The
  only tests deleted without a new copy are those of the v1 `Result` /
  `Failure` / `runApiCall` / `mapDioException` code removed in PR 14; their
  cases already exist in `api_result_test` and `error_handler_test` (PR 11).

## Consequences

- PRs 11 to 13 ran Riverpod and Cubit side by side, joined by one small
  adapter (router listens to `SessionCubit`), deleted in PR 14. From PR 14
  the router listens to `SessionCubit` directly (`AppRouter`).
- check.sh gains: business purity (`core/logic/business` imports only pure
  Dart), no cross-feature `ui/` / `providers/` imports, prod build has no
  dev-only code and no demo-account UI, goldens byte-identical, coverage on
  `core/logic/business`, and (PR 14) no Riverpod / Provider / GetX imports
  or dependencies.
