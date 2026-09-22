#!/bin/bash
# Build, sign, install to a STABLE location, and launch InterviewAssist.
#
# Signing: if the "Stealth Local Signing" identity exists (run setup-signing.sh once),
# we sign with it so macOS keeps the Screen Recording grant across rebuilds.
# Otherwise we fall back to ad-hoc (grant will need re-approving after code changes).
set -euo pipefail
cd "$(dirname "$0")"

# Stamp a fresh build number (YYYYMMDD.HHMM) so the UI shows whether the
# running app reflects the latest code.
BUILD_NUMBER="$(date +%Y%m%d.%H%M)"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" Resources/Info.plist
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
echo "Build: v$VERSION ($BUILD_NUMBER)"

/opt/homebrew/bin/xcodegen generate >/dev/null

# Keep Xcode build products out of Spotlight/Launchpad. macOS treats directories
# ending in .noindex as non-indexable, which prevents the built InterviewAssist.app
# from appearing as a duplicate of the installed /Applications copy.
rm -rf build
mkdir -p build.noindex
touch build.noindex/.metadata_never_index

# Release config: links into a single binary. The Xcode target/scheme remains
# Stealth internally, while PRODUCT_NAME produces InterviewAssist.app/executable.
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release \
  -derivedDataPath build.noindex CODE_SIGNING_ALLOWED=NO build >/dev/null

BUILT="build.noindex/Build/Products/Release/InterviewAssist.app"
DEST="/Applications/InterviewAssist.app"
LEGACY_DEST="/Applications/Stealth.app"

# Pick a stable identity if available, else ad-hoc.
if security find-identity -v -p codesigning 2>/dev/null | grep -q "Stealth Local Signing"; then
  SIGN_ID="Stealth Local Signing"
  echo "Signing with stable identity: $SIGN_ID"
else
  SIGN_ID="-"
  echo "Signing ad-hoc (run 'sudo ./setup-signing.sh' once for a stable, permission-persisting identity)."
fi

# Stop any running current/legacy instance before replacing app bundles.
pkill -x InterviewAssist 2>/dev/null || true
pkill -x Stealth 2>/dev/null || true
sleep 1

# Clean up legacy Xcode DerivedData app bundles that may already be registered by
# Spotlight/LaunchServices as a second InterviewAssist. Keep intermediates intact; Xcode
# can recreate these product bundles on the next build, and the pre-build .metadata_never_index
# marker in project.yml prevents those future products from being indexed.
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
for stale_app in \
  "$HOME"/Library/Developer/Xcode/DerivedData/Stealth-*/Build/Products/*/InterviewAssist.app \
  "$HOME"/Library/Developer/Xcode/DerivedData/Stealth-*/Build/Products/*/Stealth.app; do
  [[ -d "$stale_app" ]] || continue
  echo "Removing stale Xcode product: $stale_app"
  if [[ -x "$LSREGISTER" ]]; then
    "$LSREGISTER" -u "$stale_app" 2>/dev/null || true
  fi
  rm -rf "$stale_app"
done

# Install to the stable public-facing /Applications path.
# Remove the legacy Stealth.app bundle so Finder shows only InterviewAssist.
echo "Installing to $DEST"
rm -rf "$DEST"
rm -rf "$LEGACY_DEST"
cp -R "$BUILT" "$DEST"

# Sign inside-out: any nested dylibs/frameworks first, then the app bundle.
find "$DEST/Contents" \( -name "*.dylib" -o -name "*.framework" \) -print0 2>/dev/null \
  | while IFS= read -r -d '' item; do
      codesign --force --sign "$SIGN_ID" "$item"
    done
codesign --force --sign "$SIGN_ID" \
  --entitlements Resources/Stealth.entitlements "$DEST"

echo "Launching $DEST"
open "$DEST"
echo "Look for the waveform icon in your menu bar (top-right). No dock icon by design."
