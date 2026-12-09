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
pass "material import audit (bridge rule)"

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

step "Business logic purity (core/logic/business)"
# Only pure Dart: dart: core libraries, meta/collection/freezed annotations,
# and other business files. No Flutter, dio, hive, get_it or bloc.
business_hits=$(grep -rnE "^(import|export) '" --include='*.dart' \
  lib/core/logic/business 2>/dev/null \
  | grep -vE "'dart:(core|async|collection|convert|math|typed_data)'" \
  | grep -vE "'package:(meta|collection|freezed_annotation)/" \
  | grep -vE "'package:dental_warehouse/core/logic/business/" || true)
if [[ -n "$business_hits" ]]; then
  echo "$business_hits"
  fail "core/logic/business imports something that is not pure Dart"
fi
pass "core/logic/business imports only pure Dart"

step "Domain layer purity (until PRs 12-13 retire domain/)"
domain_hits=$(grep -rnE "^import 'package:(flutter|material_ui|cupertino_ui|dio|flutter_riverpod|riverpod|hive_ce|get_it|flutter_bloc|bloc)|^import 'package:dental_warehouse/(features/[a-z_]+/(data|presentation|ui|providers)|app)/" \
  --include='*.dart' lib/features/*/domain lib/core/error 2>/dev/null || true)
if [[ -n "$domain_hits" ]]; then
  echo "$domain_hits"
  fail "domain imports Flutter, packages with side effects, data or presentation"
fi
pass "domain layer imports only pure Dart"

step "Features never import another feature's ui/ or providers/"
cross_hits=""
for dir in lib/features/*/; do
  feature=$(basename "$dir")
  hits=$(grep -rnE "^(import|export) 'package:dental_warehouse/features/[a-z_]+/(ui|providers)/" \
    --include='*.dart' "$dir" \
    | grep -vE ":(import|export) 'package:dental_warehouse/features/$feature/" || true)
  cross_hits+="$hits"
done
if [[ -n "$cross_hits" ]]; then
  echo "$cross_hits"
  fail "a feature imports another feature's ui/ or providers/ (move it to core/)"
fi
pass "no cross-feature ui/ or providers/ imports"

step "Prod build: no dev-only code, no demo-account UI"
dart run tool/prod_import_audit.dart || fail "main_prod.dart reaches dev-only code"
# Demo credentials may only live in the fake auth repo; the login screen may
# only read them through DemoAccounts inside its dev-only widget.
demo_hits=$(grep -rnE "demo\.local|Worker123!|Admin123!" --include='*.dart' lib \
  | grep -vE "^lib/features/auth/(data|repo)/fake_auth_repo[a-z_]*\.dart:" || true)
demo_refs=$(grep -rln "DemoAccounts\." --include='*.dart' lib \
  | grep -vE "^lib/features/auth/(data|repo)/fake_auth_repo[a-z_]*\.dart$" \
  | grep -vE "^lib/features/auth/(presentation/login|ui/(screens|widgets))/login_[a-z_]+\.dart$" || true)
if [[ -n "$demo_hits$demo_refs" ]]; then
  printf '%s\n' "$demo_hits" "$demo_refs"
  fail "demo credentials outside the fake auth repo / dev-only login widget"
fi
flutter test --no-pub \
  test/features/auth/presentation/login_prod_build_test.dart \
  test/tool/prod_import_audit_test.dart >/dev/null \
  || fail "prod build tests (login_prod_build_test, prod_import_audit_test)"
pass "prod build has no gallery code and no demo-account UI"

step "Goldens byte-identical (visual contract)"
tool/golden_hashes.sh || fail "a golden changed: stop and show Saleh before/after images"
pass "goldens match test/goldens.sha256"

step "Tests"
test_args=(--coverage --no-pub)
if $SKIP_GOLDENS; then test_args+=(--exclude-tags golden); fi
if [[ -d test ]] && find test -name '*_test.dart' | grep -q .; then
  flutter test "${test_args[@]}" || fail "flutter test"
  pass "flutter test"
else
  pass "flutter test (no tests yet)"
fi

step "Business + domain coverage"
if [[ -f coverage/lcov.info ]]; then
  read -r hit found < <(awk -F: '
    /^SF:/ { keep = ($2 ~ /lib\/(core\/(logic\/business|error)|features\/[a-z_]+\/domain)\//) }
    keep && /^LH:/ { h += $2 }
    keep && /^LF:/ { f += $2 }
    END { print h+0, f+0 }' coverage/lcov.info)
  if ((found == 0)); then
    pass "business coverage (no business code yet)"
  else
    pct=$((hit * 100 / found))
    ((pct >= DOMAIN_COVERAGE_MIN)) \
      || fail "business coverage ${pct}% < ${DOMAIN_COVERAGE_MIN}% (${hit}/${found} lines)"
    pass "business coverage ${pct}% (${hit}/${found} lines)"
  fi
else
  pass "domain coverage (no coverage file)"
fi

echo
echo "==== check.sh summary ===="
printf '%s\n' "${summary[@]}"
