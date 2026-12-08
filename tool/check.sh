#!/usr/bin/env bash
# Runs every quality gate from CLAUDE.md section 7. Exits non-zero on the
# first failing gate. Usage: tool/check.sh [--skip-goldens]
set -uo pipefail
cd "$(dirname "$0")/.."

SKIP_GOLDENS=false
for arg in "$@"; do
  case "$arg" in
    --skip-goldens) SKIP_GOLDENS=true ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

DOMAIN_COVERAGE_MIN=90
summary=()
pass() { summary+=("PASS  $1"); echo "PASS  $1"; }
fail() {
  summary+=("FAIL  $1")
  echo "FAIL  $1" >&2
  echo
  echo "==== check.sh summary ===="
  printf '%s\n' "${summary[@]}"
  exit 1
}
step() { echo; echo "---- $1 ----"; }

step "Dependencies and code generation"
flutter pub get >/dev/null || fail "flutter pub get"
flutter gen-l10n >/dev/null 2>&1 || true
if grep -rqsE "^part '.+\.(g|freezed)\.dart';" lib test; then
  dart run build_runner build --delete-conflicting-outputs >/dev/null \
    || fail "build_runner"
fi
pass "pub get + codegen"

step "Dependencies and package:flutter/material.dart"
dart run tool/material_import_audit.dart || fail "material import audit"
pass "material import audit"

step "Format"
mapfile -t dart_files < <(find lib test tool -name '*.dart' \
  ! -name '*.g.dart' ! -name '*.freezed.dart' \
  ! -path 'lib/core/l10n/generated/*' 2>/dev/null)
if ((${#dart_files[@]})); then
  dart format --output=none --set-exit-if-changed "${dart_files[@]}" \
    || fail "dart format (run: dart format lib test tool)"
fi
pass "dart format"

step "Analyze"
flutter analyze --no-pub || fail "flutter analyze"
pass "flutter analyze (0 issues)"

step "No raw colours, magic sizes or left/right in features/"
raw_pattern='Color\(0x|#[0-9A-Fa-f]{6}\b|Colors\.|EdgeInsets\.(only|fromLTRB)|Alignment\.(center|top|bottom)(Left|Right)|\bPositioned\(|fontSize: *[0-9]|EdgeInsets\.(all|symmetric)\( *[0-9]'
if hits=$(grep -rnE "$raw_pattern" lib/features --include='*.dart'); then
  echo "$hits"
  fail "raw colours / magic numbers / non-directional layout in lib/features"
fi
pass "no raw design values in lib/features"

step "Domain layer purity"
domain_hits=$(grep -rnE "^import 'package:(flutter|material_ui|cupertino_ui|dio|flutter_riverpod|riverpod)|^import 'package:dental_warehouse/(features/[a-z_]+/(data|presentation)|app)/" \
  --include='*.dart' lib/features/*/domain lib/core/money lib/core/error 2>/dev/null || true)
if [[ -n "$domain_hits" ]]; then
  echo "$domain_hits"
  fail "domain imports Flutter, packages with side effects, data or presentation"
fi
pass "domain layer imports only pure Dart"

step "Tests"
test_args=(--coverage --no-pub)
if $SKIP_GOLDENS; then test_args+=(--exclude-tags golden); fi
if [[ -d test ]] && find test -name '*_test.dart' | grep -q .; then
  flutter test "${test_args[@]}" || fail "flutter test"
  pass "flutter test"
else
  pass "flutter test (no tests yet)"
fi

step "Domain coverage"
if [[ -f coverage/lcov.info ]]; then
  read -r hit found < <(awk -F: '
    /^SF:/ { keep = ($2 ~ /lib\/(core\/(money|error)|features\/[a-z_]+\/domain)\//) }
    keep && /^LH:/ { h += $2 }
    keep && /^LF:/ { f += $2 }
    END { print h+0, f+0 }' coverage/lcov.info)
  if ((found == 0)); then
    pass "domain coverage (no domain code yet)"
  else
    pct=$((hit * 100 / found))
    ((pct >= DOMAIN_COVERAGE_MIN)) \
      || fail "domain coverage ${pct}% < ${DOMAIN_COVERAGE_MIN}% (${hit}/${found} lines)"
    pass "domain coverage ${pct}% (${hit}/${found} lines)"
  fi
else
  pass "domain coverage (no coverage file)"
fi

echo
echo "==== check.sh summary ===="
printf '%s\n' "${summary[@]}"
