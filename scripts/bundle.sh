#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

if [ ! -f "$ROOT_DIR/VERSION" ]; then
  echo "Error: VERSION file not found at $ROOT_DIR/VERSION" >&2
  exit 1
fi
APP_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")"
if [ -z "$APP_VERSION" ]; then
  echo "Error: VERSION file is empty" >&2
  exit 1
fi

xcodegen generate --quiet
mkdir -p Soda.xcodeproj/project.xcworkspace/xcshareddata/swiftpm
cp Package.resolved Soda.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved

xcodebuild -project Soda.xcodeproj -scheme Soda -configuration Release \
  -derivedDataPath .build/xcode -disableAutomaticPackageResolution \
  -quiet \
  MARKETING_VERSION="$APP_VERSION" \
  SODA_SPARKLE_PUBLIC_KEY="${SODA_SPARKLE_PUBLIC_KEY:-}" build

APP_DIR="$ROOT_DIR/dist/Soda.app"
rm -rf "$APP_DIR"
mkdir -p "$ROOT_DIR/dist"
cp -a .build/xcode/Build/Products/Release/Soda.app "$APP_DIR"

# Re-sign Sparkle and the app ad-hoc for local runs so Hardened Runtime does not reject
# Sparkle's upstream Team ID against an ad-hoc-signed Soda binary. release.sh overwrites these.
if [ -z "${SODA_SIGN_IDENTITY:-}" ]; then
  SPARKLE_FW="$APP_DIR/Contents/Frameworks/Sparkle.framework"
  if [ -d "$SPARKLE_FW" ]; then
    codesign --force --deep --sign - "$SPARKLE_FW" >/dev/null 2>&1
  fi
  codesign --force --sign - "$APP_DIR" >/dev/null 2>&1
fi

echo "Built $APP_DIR"
