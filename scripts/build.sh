#!/bin/bash
# Builds dist/Beaky.app, sandboxed and signed for this Mac.
set -euo pipefail
cd "$(dirname "$0")/.."
flags=(-c release)
# Apple's Command Line Tools alone lack the SwiftUI macros the 27 SDK needs, and their default build engine can fail to start.
if [[ "$(xcode-select -p)" == */CommandLineTools ]]; then
  flags+=(--build-system native)
  sdk=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
  if [[ -z "${SDKROOT:-}" && -d "$sdk" ]]; then export SDKROOT="$sdk"; fi
fi
swift build "${flags[@]}" --product Beaky
app=dist/Beaky.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build "${flags[@]}" --show-bin-path)/Beaky" "$app/Contents/MacOS/"
cp scripts/Info.plist "$app/Contents/Info.plist"
cp assets/Beaky.icns "$app/Contents/Resources/"
# A signing identity keeps your permissions between builds. Without one, macOS asks again each time.
# Uses BEAKY_SIGN if set, then a certificate named "Beaky Local Signing" in your Keychain if there is one.
identity="${BEAKY_SIGN:-$(security find-identity -p codesigning | awk '/"Beaky Local Signing"/ { print $2; exit }')}"
identity="${identity:--}"
if [[ "$identity" == "-" ]]; then
  echo "Note: there is no signing identity, so macOS may forget that Beaky can paste. Beaky will show how to allow it again." >&2
fi
codesign --force --options runtime --entitlements scripts/Beaky.entitlements --sign "$identity" "$app"
codesign --display --entitlements - "$app" 2>/dev/null | grep -q app-sandbox
if codesign --display --entitlements - "$app" 2>/dev/null | grep -q network; then
  echo "Beaky must not have network permission" >&2; exit 1
fi
echo "Built $PWD/$app"
