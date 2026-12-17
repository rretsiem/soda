#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "1/4 swift test"
swift test --quiet

echo "2/4 shell syntax"
bash -n scripts/*.sh

echo "3/4 mechanical guardrails"
fail=0
check_absent() {
  local label="$1"
  local pattern="$2"
  shift 2
  if rg -n "$pattern" "$@" --glob '*.swift' >/tmp/soda-check-hit.txt 2>/dev/null; then
    echo "FAIL: $label" >&2
    cat /tmp/soda-check-hit.txt >&2
    fail=1
  fi
}

check_absent "private WKWebView drawsBackground KVC" 'setValue\([^)]*drawsBackground' Sources/
check_absent "availableFontFamilies used as default argument" '=\s*NSFontManager\.shared\.availableFontFamilies' Sources/
check_absent "AppKit imported inside pure SodaCore" '^\s*import AppKit\b' Sources/SodaCore/
if rg -n 'window\.__sodaRender\(' Sources/SodaUI/ --glob '*.swift' | grep -v 'void window\.__sodaRender(' >/tmp/soda-check-hit.txt 2>/dev/null; then
  echo "FAIL: async __sodaRender called without void" >&2
  cat /tmp/soda-check-hit.txt >&2
  fail=1
fi

rm -f /tmp/soda-check-hit.txt
if [ "$fail" -ne 0 ]; then
  exit 1
fi

if [ -d "$ROOT_DIR/dist/Soda.app" ]; then
  echo "4/4 codesign verify"
  codesign --verify --deep --strict "$ROOT_DIR/dist/Soda.app"
else
  echo "4/4 codesign verify (skipped: dist/Soda.app not built)"
fi

echo "All checks passed."
