#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

if [ -f "$ROOT_DIR/.env.release" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$ROOT_DIR/.env.release"
  set +a
fi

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
cp -a "$APP_DIR" "$STAGE_DIR/"
ln -s /Applications "$STAGE_DIR/Applications"
hdiutil create -volname Soda -srcfolder "$STAGE_DIR" -ov -format UDZO "$DMG_PATH"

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
  echo "Next: generate site/appcast.xml with Sparkle's generate_appcast (using your Keychain EdDSA key)."
fi
