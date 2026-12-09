#!/usr/bin/env bash
# Golden visual contract. Compares the SHA-256 of every golden PNG under
# test/ with test/goldens.sha256 (content + file name, not folder, so a PNG
# may move with its test). Fails if a golden changed, went missing or is new
# and not in the manifest.
#
# Saleh's rule: a golden never changes silently. If one must change, stop,
# show before/after images for approval, then regenerate the manifest in the
# same commit with: tool/golden_hashes.sh --write
set -euo pipefail
cd "$(dirname "$0")/.."
manifest=test/goldens.sha256

current() {
  find test -name '*.png' -path '*/goldens/*' -not -path '*/failures/*' -print0 \
    | sort -z | xargs -0 sha256sum \
    | awk '{ n = split($2, p, "/"); print $1 "  " p[n] }' | sort -k2
}

if [[ "${1:-}" == "--write" ]]; then
  current >"$manifest"
  echo "Wrote $(wc -l <"$manifest") golden hashes to $manifest."
  exit 0
fi

dupes=$(current | awk '{ print $2 }' | uniq -d)
if [[ -n "$dupes" ]]; then
  echo "Golden file names must be unique: $dupes" >&2
  exit 1
fi

if diff_out=$(diff <(sort -k2 "$manifest") <(current)); then
  echo "All $(wc -l <"$manifest") goldens are byte-identical to $manifest."
else
  echo "Goldens differ from $manifest (< expected, > actual):" >&2
  echo "$diff_out" >&2
  exit 1
fi
