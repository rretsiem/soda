#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

xcodegen generate --quiet
mkdir -p Soda.xcodeproj/project.xcworkspace/xcshareddata/swiftpm
cp Package.resolved Soda.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved

xcodebuild -project Soda.xcodeproj -scheme Soda -configuration Release \
  -derivedDataPath .build/xcode -disableAutomaticPackageResolution build

APP_DIR="$ROOT_DIR/dist/Soda.app"
rm -rf "$APP_DIR"
mkdir -p "$ROOT_DIR/dist"
cp -R .build/xcode/Build/Products/Release/Soda.app "$APP_DIR"

echo "Built $APP_DIR"
