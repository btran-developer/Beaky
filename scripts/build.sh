#!/bin/bash
# Builds dist/Beaky.app, sandboxed and signed for this Mac. scripts/ship.sh uses it to make the one other people get.
# With --test it builds dist/test/Beaky.app instead, the copy that scenarios/ uses. That one has names of its own, so the Beaky you use can stay open.
set -euo pipefail
cd "$(dirname "$0")/.."
unset BEAKY_TEST
app=dist/Beaky.app work=.build tray=app.beaky.tray
case "${1:-}" in
"") ;;
--test)
  if [[ -n "${BEAKY_RELEASE:-}${BEAKY_FEED:-}" ]]; then echo "A copy for tests is not for release." >&2; exit 1; fi
  export BEAKY_TEST=1
  app=dist/test/Beaky.app work=.build-test tray=app.beaky.test.tray
  mkdir -p "$work"
  sed "s/>app\.beaky\.tray</>$tray</" scripts/Tray-Info.plist > "$work/Tray-Info.plist" ;;
*) echo "Use --test or nothing." >&2; exit 64 ;;
esac
scripts/check.sh --rules
scripts/test-copy.sh --check
flags=(-c release --scratch-path "$work")
# Apple's Command Line Tools alone lack the SwiftUI macros the 27 SDK needs, and their default build engine can fail to start.
if [[ "$(xcode-select -p)" == */CommandLineTools ]]; then
  flags+=(--build-system native)
  sdk=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
  if [[ -z "${SDKROOT:-}" && -d "$sdk" ]]; then export SDKROOT="$sdk"; fi
fi
# A release runs on Intel Macs too. Your own build only needs to run here.
chips=("$(uname -m)")
if [[ -n "${BEAKY_RELEASE:-}" ]]; then chips=(arm64 x86_64); fi
apps=() helpers=()
version="$(plutil -extract CFBundleShortVersionString raw scripts/Tray-Info.plist)"
for chip in "${chips[@]}"; do
  target=("${flags[@]}" --triple "$chip-apple-macosx14.0")
  swift build "${target[@]}" --product Beaky
  bin="$(swift build "${target[@]}" --show-bin-path)"
  # The linker puts Tray-Info.plist into the helper, and the build tool doesn't notice when only that file changed. So it always links anew.
  rm -f "$bin/BeakyTray"
  swift build "${target[@]}" --product BeakyTray
  grep -aqF "<string>$version</string>" "$bin/BeakyTray" || { echo "The $chip half of beaky-tray doesn't say $version. An old part was used again." >&2; exit 1; }
  apps+=("$bin/Beaky") helpers+=("$bin/BeakyTray")
done
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources" "$app/Contents/Frameworks"
lipo -create "${apps[@]}" -output "$app/Contents/MacOS/Beaky"
lipo -create "${helpers[@]}" -output "$app/Contents/Helpers/beaky-tray"
# Debugging notes name the folders this was built in, and with them the person who built it.
strip -S "$app/Contents/MacOS/Beaky" "$app/Contents/Helpers/beaky-tray"
cp scripts/Info.plist "$app/Contents/Info.plist"
if [[ -n "${BEAKY_TEST:-}" ]]; then plutil -replace CFBundleIdentifier -string app.beaky.test "$app/Contents/Info.plist"; fi
cp assets/Beaky.icns "$app/Contents/Resources/"
ditto "$work/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
cp "$work/checkouts/Sparkle/LICENSE" "$app/Contents/Resources/Sparkle-License.txt"
# Without an address for updates, the updater never starts, so your own build is not replaced by a released one.
if [[ -n "${BEAKY_FEED:-}" ]]; then
  plutil -insert SUFeedURL -string "$BEAKY_FEED" "$app/Contents/Info.plist"
  plutil -insert SUPublicEDKey -string "$BEAKY_PUBLIC_KEY" "$app/Contents/Info.plist"
fi

# A signing identity keeps your permissions between builds. Without one, macOS asks again each time.
# Uses BEAKY_SIGN if set, then a certificate named "Beaky Local Signing" in your Keychain if there is one.
identity="${BEAKY_SIGN:-$(security find-identity -p codesigning | awk '/"Beaky Local Signing"/ { print $2; exit }')}"
identity="${identity:--}"
if [[ "$identity" == "-" ]]; then
  echo "Note: there is no signing identity, so macOS may forget that Beaky can paste. Beaky will show how to allow it again." >&2
fi
sign=(codesign --force --options runtime --sign "$identity")
# macOS only loads the updater next to Beaky when Apple vouches for both. Beaky's own certificate needs this exception.
entitlements="$(dirname "$app")/Beaky.entitlements"
cp scripts/Beaky.entitlements "$entitlements"
/usr/libexec/PlistBuddy -c "Add :com.apple.security.cs.disable-library-validation bool true" "$entitlements"
helper="$app/Contents/Helpers/beaky-tray"
updater="$app/Contents/Frameworks/Sparkle.framework"
"${sign[@]}" "$updater/Versions/B/XPCServices/Installer.xpc"
"${sign[@]}" --preserve-metadata=entitlements "$updater/Versions/B/XPCServices/Downloader.xpc"
"${sign[@]}" "$updater/Versions/B/Autoupdate"
"${sign[@]}" "$updater/Versions/B/Updater.app"
"${sign[@]}" "$updater"
"${sign[@]}" --identifier "$tray" --entitlements scripts/Tray.entitlements "$helper"
"${sign[@]}" --entitlements "$entitlements" "$app"
codesign --verify --deep --strict "$app"
if grep -rqF "$HOME/" "$app"; then echo "The app names your home folder, which would tell everyone your user name:" >&2; grep -rlF "$HOME/" "$app" >&2; exit 1; fi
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
