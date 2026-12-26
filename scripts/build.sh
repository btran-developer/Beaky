#!/bin/bash
# Builds dist/Beaky.app, sandboxed and signed for this Mac.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/check.sh --rules
flags=(-c release)
# Apple's Command Line Tools alone lack the SwiftUI macros the 27 SDK needs, and their default build engine can fail to start.
if [[ "$(xcode-select -p)" == */CommandLineTools ]]; then
  flags+=(--build-system native)
  sdk=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
  if [[ -z "${SDKROOT:-}" && -d "$sdk" ]]; then export SDKROOT="$sdk"; fi
fi
swift build "${flags[@]}" --product Beaky
swift build "${flags[@]}" --product BeakyTray
app=dist/Beaky.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources"
cp "$(swift build "${flags[@]}" --show-bin-path)/Beaky" "$app/Contents/MacOS/"
cp "$(swift build "${flags[@]}" --show-bin-path)/BeakyTray" "$app/Contents/Helpers/beaky-tray"
cp scripts/Info.plist "$app/Contents/Info.plist"
cp assets/Beaky.icns "$app/Contents/Resources/"
# A signing identity keeps your permissions between builds. Without one, macOS asks again each time.
# Uses BEAKY_SIGN if set, then a certificate named "Beaky Local Signing" in your Keychain if there is one.
identity="${BEAKY_SIGN:-$(security find-identity -p codesigning | awk '/"Beaky Local Signing"/ { print $2; exit }')}"
identity="${identity:--}"
if [[ "$identity" == "-" ]]; then
  echo "Note: there is no signing identity, so macOS may forget that Beaky can paste. Beaky will show how to allow it again." >&2
fi
helper="$app/Contents/Helpers/beaky-tray"
codesign --force --options runtime --identifier app.beaky.tray --entitlements scripts/Beaky.entitlements --sign "$identity" "$helper"
codesign --force --options runtime --entitlements scripts/Beaky.entitlements --sign "$identity" "$app"
for part in "$app" "$helper"; do
  codesign --display --entitlements - "$part" 2>/dev/null | grep -q app-sandbox
  if codesign --display --entitlements - "$part" 2>/dev/null | grep -q network; then
    echo "$part must not have network permission" >&2; exit 1
  fi
done
# Whole journeys through the finished app, with a stand-in Mac. Your copies and settings are not touched.
if ! flows=$("$app/Contents/MacOS/Beaky" --flowtest); then
  grep -E "^—|^FAIL|FAILED" <<< "$flows" >&2 || true
  echo "The app was built, but do not use it: a flow failed." >&2; exit 1
fi
echo "Built $PWD/$app, and $(grep -c "^PASS" <<< "$flows") flow checks passed"
