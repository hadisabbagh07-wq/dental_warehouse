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

BUSINESS_COVERAGE_MIN=90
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

step "No Riverpod, Provider or GetX (CLAUDE.md v2: Cubit only)"
# State management is flutter_bloc Cubits only (ADR-0004). flutter_bloc
# uses package:provider internally; our own code must never import it.
state_pattern="^(import|export) 'package:(flutter_riverpod|riverpod|riverpod_annotation|hooks_riverpod|provider|get)/"
state_hits=$(grep -rnE "$state_pattern" --include='*.dart' lib test tool || true)
dep_hits=$(grep -nE "^  (flutter_riverpod|riverpod|riverpod_annotation|riverpod_generator|riverpod_lint|hooks_riverpod|provider|get):" pubspec.yaml || true)
lock_hits=$(grep -nE "^  (flutter_riverpod|riverpod|riverpod_annotation|hooks_riverpod|get):" pubspec.lock || true)
if [[ -n "$state_hits$dep_hits$lock_hits" ]]; then
  printf '%s\n' "$state_hits" "$dep_hits" "$lock_hits"
  fail "Riverpod / Provider / GetX is back (use a Cubit)"
fi
pass "no Riverpod, Provider or GetX"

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
# Demo credentials may only live in the fake auth repo. DemoAccounts may be
# read only by fake_* files (dev-only: the audit above keeps them out of prod),
# which hand them to the login screen as a DemoLoginsModel.
demo_hits=$(grep -rnE "demo\.local|Worker123!|Admin123!" --include='*.dart' lib \
  | grep -vE "^lib/features/auth/repo/fake_auth_repo[a-z_]*\.dart:" || true)
demo_refs=$(grep -rln "DemoAccounts\." --include='*.dart' lib \
  | grep -vE "(^|/)fake_[a-z_]*\.dart$" || true)
if [[ -n "$demo_hits$demo_refs" ]]; then
  printf '%s\n' "$demo_hits" "$demo_refs"
  fail "demo credentials outside the fake auth repo / dev-only login widget"
fi
flutter test --no-pub \
  test/features/auth/ui/screens/login_prod_build_test.dart \
  test/tool/prod_import_audit_test.dart >/dev/null \
  || fail "prod build tests (login_prod_build_test, prod_import_audit_test)"
pass "prod build has no gallery code and no demo-account UI"

step "No golden failure artifacts tracked"
# flutter test writes diff images to goldens/failures/ when a golden fails.
# They are local debugging output and must never be committed.
if tracked=$(git ls-files | grep -E '(^|/)failures/'); then
  echo "$tracked"
  fail "golden failure artifacts are tracked: git rm them (.gitignore has **/failures/)"
fi
pass "no failures/ files tracked"

step "Every EndPoints path is in docs/api_contract.md"
dart run tool/endpoints_contract_audit.dart \
  || fail "add the missing paths to docs/api_contract.md (CLAUDE.md section 10)"
pass "every EndPoints path is in docs/api_contract.md"

step "Goldens byte-identical (visual contract)"
tool/golden_hashes.sh || fail "a golden changed: stop and show Saleh before/after images"
pass "goldens match test/goldens.sha256"

step "Tests"
test_report=build/test_report.json
rm -f "$test_report"
test_args=(--coverage --no-pub --file-reporter "json:$test_report")
if $SKIP_GOLDENS; then test_args+=(--exclude-tags golden); fi
# -print -quit, not `| grep -q`: under pipefail, grep -q closing the pipe
# early can fail `find` with SIGPIPE and silently skip every test.
if [[ ! -d test || -z "$(find test -name '*_test.dart' -print -quit)" ]]; then
  fail "flutter test: no test files found under test/"
fi
flutter test "${test_args[@]}" || fail "flutter test"
pass "flutter test"

step "Test count floor (every test really ran)"
# Fails below tool/test_count_floor.txt (tests skipped or lost) and above it
# (raise the floor in the same commit that adds tests).
if $SKIP_GOLDENS; then
  pass "test count floor (not checked with --skip-goldens)"
else
  count_line=$(dart run tool/test_count_gate.dart "$test_report" \
    tool/test_count_floor.txt) || fail "test count floor"
  pass "test count floor: $count_line"
fi

step "Business coverage (core/logic/business)"
if [[ -f coverage/lcov.info ]]; then
  read -r hit found < <(awk -F: '
    /^SF:/ { keep = ($2 ~ /lib\/core\/logic\/business\//) }
    keep && /^LH:/ { h += $2 }
    keep && /^LF:/ { f += $2 }
    END { print h+0, f+0 }' coverage/lcov.info)
  if ((found == 0)); then
    pass "business coverage (no business code yet)"
  else
    pct=$((hit * 100 / found))
    ((pct >= BUSINESS_COVERAGE_MIN)) \
      || fail "business coverage ${pct}% < ${BUSINESS_COVERAGE_MIN}% (${hit}/${found} lines)"
    pass "business coverage ${pct}% (${hit}/${found} lines)"
  fi
else
  pass "business coverage (no coverage file)"
fi

echo
echo "==== check.sh summary ===="
printf '%s\n' "${summary[@]}"
