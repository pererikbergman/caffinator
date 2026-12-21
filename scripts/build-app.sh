#!/usr/bin/env bash
# Builds Caffinator.app (universal: Apple Silicon + Intel) from the Swift package.
#   scripts/build-app.sh            build ./Caffinator.app
#   scripts/build-app.sh --install  also copy it to /Applications
#   scripts/build-app.sh --release  also zip it to dist/Caffinator-<version>.zip
#
# Signing: with a "Developer ID Application" certificate in the keychain (or
# SIGN_IDENTITY set), the app is signed with it, the hardened runtime and a
# secure timestamp. Otherwise it is signed ad-hoc. A --release build signed
# with Developer ID is also notarised and stapled, using the notarytool
# keychain profile NOTARY_PROFILE (default caffinator-notary), or
# NOTARY_APPLE_ID + NOTARY_PASSWORD + NOTARY_TEAM_ID when those are set (CI).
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
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Caffinator" "$APP/Contents/MacOS/Caffinator"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/BuyMeACoffee.png "$APP/Contents/Resources/BuyMeACoffee.png"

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
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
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

# Drop local extended attributes so they don't end up in the release zip.
xattr -cr "$APP"

SIGN_IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null \
    | sed -n 's/.*"\(Developer ID Application: .*\)"/\1/p' | head -n 1)}"
if [ -n "$SIGN_IDENTITY" ]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
    echo "Signed with $SIGN_IDENTITY"
else
    # Ad-hoc: required to run on Apple Silicon, but Gatekeeper still warns.
    codesign --force --sign - "$APP"
    echo "Signed ad-hoc (no Developer ID certificate found)"
fi
echo "Built $(pwd)/$APP (version $VERSION, build $BUILD_NUMBER)"

zip_app() {
    rm -f "$1"
    # Leave out extended attributes (macOS re-adds com.apple.provenance) and
    # resource forks, so the zip has no ._ files.
    ditto -c -k --norsrc --noextattr --noacl --keepParent "$APP" "$1"
}

notarize() {
    local auth
    if [ -n "${NOTARY_APPLE_ID:-}" ]; then
        auth=(--apple-id "$NOTARY_APPLE_ID" --password "$NOTARY_PASSWORD" --team-id "$NOTARY_TEAM_ID")
    else
        auth=(--keychain-profile "${NOTARY_PROFILE:-caffinator-notary}")
    fi
    local upload
    upload="$(mktemp -d)/Caffinator.zip"
    zip_app "$upload"
    echo "Notarising (this usually takes a minute or two)..."
    local result
    result="$(xcrun notarytool submit "$upload" "${auth[@]}" --wait --output-format json)"
    echo "$result"
    if ! grep -q '"status" *: *"Accepted"' <<<"$result"; then
        local id
        id="$(sed -n 's/.*"id" *: *"\([^"]*\)".*/\1/p' <<<"$result" | head -n 1)"
        [ -n "$id" ] && xcrun notarytool log "$id" "${auth[@]}" || true
        echo "Notarisation failed" >&2
        exit 1
    fi
    xcrun stapler staple "$APP"
    spctl --assess --type execute --verbose=2 "$APP"
}

case "${1:-}" in
--install)
    rm -rf "/Applications/$APP"
    cp -R "$APP" /Applications/
    echo "Installed to /Applications/$APP"
    ;;
--release)
    mkdir -p dist
    ZIP="dist/Caffinator-${VERSION}.zip"
    if [ -n "$SIGN_IDENTITY" ]; then
        notarize
    else
        echo "Not notarised: needs a Developer ID Application certificate"
    fi
    zip_app "$ZIP"
    (cd dist && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")
    echo "Packaged $(pwd)/$ZIP"
    cat "$ZIP.sha256"
    ;;
esac
