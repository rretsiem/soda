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
  MARKETING_VERSION="$APP_VERSION" \
  SODA_SPARKLE_PUBLIC_KEY="${SODA_SPARKLE_PUBLIC_KEY:-}" build

APP_DIR="$ROOT_DIR/dist/Soda.app"
rm -rf "$APP_DIR"
mkdir -p "$ROOT_DIR/dist"
cp -R .build/xcode/Build/Products/Release/Soda.app "$APP_DIR"

echo "Built $APP_DIR"
