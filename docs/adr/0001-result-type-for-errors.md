# ADR-0001: Repositories return `Result<T>`, they do not throw

- Status: superseded by ADR-0004 (`ApiResult` / `ApiError` replaced `Result` / `Failure` in Phase 2.5)
- Date: 2026-12-08

## Context

CLAUDE.md section 5 asks for one error-handling approach used everywhere:
either repositories return a sealed `Result<T>`, or they throw typed
exceptions mapped at the boundary.

## Decision

Every repository and use case returns `Future<Result<T>>`:

```dart
sealed class Result<T> { ... }
final class Success<T> extends Result<T> { final T value; }
final class Err<T> extends Result<T> { final Failure failure; }
```

`Failure` is a sealed hierarchy (`NetworkFailure`, `UnauthorizedFailure`,
`ValidationFailure(fieldErrors)`, `NotFoundFailure`, `PermissionFailure`,
`UnknownFailure`). The data layer catches `DioException` / `ApiException` and
malformed payloads and converts them to a `Failure`; nothing above the data
layer sees an exception for an expected error.

Programmer errors (for example adding USD to SYP `Money`) still throw
`ArgumentError` / `StateError`: they are bugs, not outcomes to handle.

## Consequences

- The compiler forces callers to handle failure with an exhaustive `switch`.
- Fake and API repositories can be checked by the same contract tests,
  including their errors.
- Slightly more verbose call sites than `try/catch`; helpers such as
  `when`, `map` and `valueOrNull` keep them short.
