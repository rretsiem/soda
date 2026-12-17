#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

for env_file in "$ROOT_DIR/.env" "$ROOT_DIR/.env.release"; do
  if [ -f "$env_file" ]; then
    set -a
    # shellcheck disable=SC1090
    . "$env_file"
    set +a
  fi
done

missing=0
for var in SODA_SIGN_IDENTITY SODA_NOTARY_PROFILE; do
  if [ -z "${!var:-}" ]; then
    echo "Error: $var is not set." >&2
    missing=1
  fi
done
if [ "$missing" -ne 0 ]; then
  exit 1
fi

"$ROOT_DIR/scripts/bundle.sh"

APP_DIR="dist/Soda.app"
DMG_PATH="dist/Soda.dmg"

for appex in "$APP_DIR"/Contents/PlugIns/*.appex; do
  [ -d "$appex" ] || continue
  codesign --force --options runtime --timestamp \
    --entitlements "$ROOT_DIR/App/SodaQuickLook.entitlements" \
    --sign "$SODA_SIGN_IDENTITY" "$appex"
done

SPARKLE_FW="$APP_DIR/Contents/Frameworks/Sparkle.framework"
if [ -d "$SPARKLE_FW" ]; then
  for xpc in "$SPARKLE_FW"/Versions/B/XPCServices/*.xpc; do
    [ -d "$xpc" ] || continue
    codesign --force --options runtime --timestamp --sign "$SODA_SIGN_IDENTITY" "$xpc"
  done
  [ -d "$SPARKLE_FW/Versions/B/Updater.app" ] && \
    codesign --force --options runtime --timestamp --sign "$SODA_SIGN_IDENTITY" "$SPARKLE_FW/Versions/B/Updater.app"
  [ -f "$SPARKLE_FW/Versions/B/Autoupdate" ] && \
    codesign --force --options runtime --timestamp --sign "$SODA_SIGN_IDENTITY" "$SPARKLE_FW/Versions/B/Autoupdate"
  codesign --force --options runtime --timestamp --sign "$SODA_SIGN_IDENTITY" "$SPARKLE_FW"
fi

codesign --force --options runtime --timestamp \
  --sign "$SODA_SIGN_IDENTITY" "$APP_DIR"

codesign --verify --deep --strict "$APP_DIR"

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT
if ! command -v uvx >/dev/null 2>&1; then
  echo "Error: uvx is required to build the styled DMG (install uv)." >&2
  exit 1
fi
swift "$ROOT_DIR/scripts/render-dmg-bg.swift" "$STAGE_DIR"
tiffutil -cathidpicheck "$STAGE_DIR/dmg-bg-1x.png" "$STAGE_DIR/dmg-bg-2x.png" \
  -out "$STAGE_DIR/dmg-background.tiff"
rm -f "$DMG_PATH"
uvx --from 'dmgbuild[badge_icons]' dmgbuild \
  -s "$ROOT_DIR/scripts/dmg-settings.py" \
  -D "app=$ROOT_DIR/$APP_DIR" \
  -D "icon=$ROOT_DIR/$APP_DIR/Contents/Resources/AppIcon.icns" \
  -D "background=$STAGE_DIR/dmg-background.tiff" \
  "Soda" "$DMG_PATH"

codesign --force --timestamp --sign "$SODA_SIGN_IDENTITY" "$DMG_PATH"

# shortcut: single-pass notarization staples the DMG only (app verifies online on first launch); switch to zip-notarize-staple-then-DMG if offline first launch is needed.
xcrun notarytool submit "$DMG_PATH" --keychain-profile "$SODA_NOTARY_PROFILE" --wait
xcrun stapler staple "$DMG_PATH"

spctl --assess --type execute --verbose "$APP_DIR"
spctl --assess --type open --context context:primary-signature --verbose "$DMG_PATH"

shasum -a 256 "$DMG_PATH" > "$DMG_PATH.sha256"

echo "Release ready: $DMG_PATH and $DMG_PATH.sha256"
if [ -z "${SODA_SPARKLE_PUBLIC_KEY:-}" ]; then
  echo "Note: SODA_SPARKLE_PUBLIC_KEY was empty; auto-updates are disabled in this build." >&2
else
  echo "Next: generate site/appcast.xml with: .build/artifacts/sparkle/Sparkle/bin/generate_appcast --account soda --download-url-prefix https://github.com/rretsiem/soda/releases/download/v\$(tr -d '[:space:]' < VERSION)/ -o site/appcast.xml dist"
fi
