# ADR-0003: `material_ui` package and generated code not committed

- Status: accepted
- Date: 2026-12-08

## Context

Since Flutter 3.50, Material widgets ship as the `material_ui` package
(`package:material_ui/material_ui.dart`) instead of
`package:flutter/material.dart`; `flutter create` uses it by default.

## Decision

- Import Material from `package:material_ui/material_ui.dart` (1.13.0).
- Generated Dart files (`*.g.dart`, `*.freezed.dart`, l10n output) are not
  committed. `tool/check.sh` and CI run `build_runner` and `gen-l10n` first.

## Consequences

Contributors run the setup commands in the README after cloning. Diffs stay
free of generated noise.
