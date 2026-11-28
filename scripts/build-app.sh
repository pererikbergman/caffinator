#!/usr/bin/env bash
# Builds Caffinator.app (universal: Apple Silicon + Intel) from the Swift package.
#   scripts/build-app.sh            build ./Caffinator.app
#   scripts/build-app.sh --install  also copy it to /Applications
#   scripts/build-app.sh --release  also zip it to dist/Caffinator-<version>.zip
set -euo pipefail

cd "$(dirname "$0")/.."

APP="Caffinator.app"
BUNDLE_ID="io.github.pererikbergman.caffinator"
VERSION="$(tr -d '[:space:]' < VERSION)"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
ARCHS=(--arch arm64 --arch x86_64)

swift build -c release "${ARCHS[@]}"
BIN_DIR="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN_DIR/Caffinator" "$APP/Contents/MacOS/Caffinator"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>Caffinator</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleName</key>
    <string>Caffinator</string>
    <key>CFBundleDisplayName</key>
    <string>Caffinator</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 Per-Erik Bergman. MIT License.</string>
</dict>
</plist>
PLIST

# Ad-hoc signature: required to run on Apple Silicon, but not notarised.
codesign --force --sign - "$APP"
echo "Built $(pwd)/$APP (version $VERSION, build $BUILD_NUMBER)"

case "${1:-}" in
--install)
    rm -rf "/Applications/$APP"
    cp -R "$APP" /Applications/
    echo "Installed to /Applications/$APP"
    ;;
--release)
    mkdir -p dist
    ZIP="dist/Caffinator-${VERSION}.zip"
    rm -f "$ZIP"
    ditto -c -k --keepParent "$APP" "$ZIP"
    (cd dist && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")
    echo "Packaged $(pwd)/$ZIP"
    cat "$ZIP.sha256"
    ;;
esac
