#!/usr/bin/env bash
# Replaces the zip on a GitHub release with a notarised build made on this Mac.
#
#   scripts/notarise-release.sh          the release for the VERSION file (v<VERSION>)
#
# Run it after the Release workflow has published v<VERSION>. It checks that the
# checkout matches the tag, builds with build-app.sh --release (Developer ID
# signing, notarisation, stapling), uploads the zip and its .sha256 over the
# CI-built ones and updates the SHA-256 in the release notes.
#
# Needs: a "Developer ID Application" certificate in the keychain, the notarytool
# keychain profile (see docs/signing-and-notarisation.md) and gh signed in.
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="$(tr -d '[:space:]' < VERSION)"
TAG="v$VERSION"
ZIP="dist/Caffinator-$VERSION.zip"

fail() { echo "error: $*" >&2; exit 1; }

security find-identity -v -p codesigning | grep -q '"Developer ID Application: ' \
    || fail "no Developer ID Application certificate in the keychain"
gh release view "$TAG" >/dev/null 2>&1 \
    || fail "release $TAG not found on GitHub; push the tag and let the Release workflow finish first"

# The notarised app must be built from exactly what the tag points at.
git fetch --quiet --tags origin
[ "$(git rev-parse HEAD)" = "$(git rev-parse "$TAG^{commit}")" ] \
    || fail "HEAD is not at $TAG; run: git checkout $TAG"
git diff --quiet HEAD -- Sources Resources Package.swift VERSION \
    || fail "uncommitted changes in the app's sources; stash them first"

scripts/build-app.sh --release

# build-app.sh only notarises Developer ID builds; make sure this one is.
spctl --assess --type execute Caffinator.app 2>&1 \
    || fail "Gatekeeper does not accept Caffinator.app"
xcrun stapler validate Caffinator.app >/dev/null \
    || fail "Caffinator.app has no stapled ticket"

old_sha="$(gh release download "$TAG" --pattern "Caffinator-$VERSION.zip.sha256" --output - | cut -d ' ' -f 1)"
new_sha="$(cut -d ' ' -f 1 "$ZIP.sha256")"

gh release upload "$TAG" "$ZIP" "$ZIP.sha256" --clobber

notes="$(mktemp)"
gh release view "$TAG" --json body --jq .body > "$notes"
if [ -n "$old_sha" ] && grep -q "$old_sha" "$notes"; then
    sed -i '' "s/$old_sha/$new_sha/g" "$notes"
    gh release edit "$TAG" --notes-file "$notes"
fi
rm -f "$notes"

echo "Release $TAG now has the notarised zip (SHA-256 $new_sha)"
echo "https://github.com/pererikbergman/caffinator/releases/tag/$TAG"
