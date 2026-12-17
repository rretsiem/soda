#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

swift build -c release
BIN_PATH="$(swift build -c release --show-bin-path)/Soda"

APP_DIR="$ROOT_DIR/dist/Soda.app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/Soda"

BUILD_DIR="$(swift build -c release --show-bin-path)"
if [ -d "$BUILD_DIR/Soda_Soda.bundle" ]; then
    cp -R "$BUILD_DIR/Soda_Soda.bundle" "$APP_DIR/Contents/Resources/"
    if [ -f "$BUILD_DIR/Soda_Soda.bundle/Contents/Resources/mermaid.min.js" ]; then
        cp "$BUILD_DIR/Soda_Soda.bundle/Contents/Resources/mermaid.min.js" "$APP_DIR/Contents/Resources/"
    fi
fi

cat > "$APP_DIR/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Soda</string>
    <key>CFBundleDisplayName</key>
    <string>Soda</string>
    <key>CFBundleIdentifier</key>
    <string>local.soda.markdown</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleExecutable</key>
    <string>Soda</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Markdown Document</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>net.daringfireball.markdown</string>
                <string>public.plain-text</string>
            </array>
            <key>CFBundleTypeExtensions</key>
            <array>
                <string>md</string>
                <string>markdown</string>
                <string>mkd</string>
                <string>mdown</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
EOF

echo "Built $APP_DIR"
