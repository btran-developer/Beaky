#!/bin/bash
# Updates a made-up old Beaky to the one in dist/Beaky.app, for real, with a feed on this Mac and a throwaway key.
# It then offers one made by a stranger, with another key and no certificate, which has to be refused. Run scripts/build.sh first. Takes a few minutes.
# Your own Beaky is not touched: the made-up one has another name and identifier, and never starts as Beaky.
set -euo pipefail
cd "$(dirname "$0")/.."
stop() { echo "FAIL  $1" >&2; exit 1; }
id=app.beaky.Rehearsal port=8766
[[ -d dist/Beaky.app ]] || stop "Run scripts/build.sh first."
if lsof -nP -iTCP:$port -sTCP:LISTEN >/dev/null 2>&1; then stop "Something else uses port $port."; fi
if [[ "$(xcode-select -p)" == */CommandLineTools ]]; then
  sdk=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
  if [[ -z "${SDKROOT:-}" && -d "$sdk" ]]; then export SDKROOT="$sdk"; fi
fi
identity="$(security find-identity -p codesigning | awk '/"Beaky Local Signing"/ { print $2; exit }')"
[[ -n "$identity" ]] || stop "There is no certificate named Beaky Local Signing."

work="$PWD/dist/rehearsal" server="" pid=""
rm -rf "$work"; mkdir -p "$work/keys"
finish() {
  if [[ -n "$server" ]]; then kill "$server" 2>/dev/null || true; fi
  for p in $(running); do kill "$p" 2>/dev/null || true; done
  rm -rf "$work/keys"
}
# Only ever the made-up one, by its full path.
running() { pgrep -f "^$work/[a-z]*/Beaky Rehearsal.app/Contents/MacOS/Beaky" || true; }
trap finish EXIT

# Two throwaway keys, never in the Keychain.
cat > "$work/keys/make.swift" <<'S'
import CryptoKit
let k = Curve25519.Signing.PrivateKey()
print(k.rawRepresentation.base64EncodedString(), k.publicKey.rawRepresentation.base64EncodedString())
S
read -r good public < <(swift "$work/keys/make.swift")
read -r bad stranger < <(swift "$work/keys/make.swift")
printf %s "$good" > "$work/keys/good"; printf %s "$bad" > "$work/keys/bad"

# Python's own http.server command first looks up this Mac's name. macOS then asks about the local network, and it hangs.
cat > "$work/serve.py" <<'S'
import functools, http.server, socketserver, sys
socketserver.TCPServer.allow_reuse_address = True
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=sys.argv[2])
socketserver.ThreadingTCPServer(("127.0.0.1", int(sys.argv[1])), handler).serve_forever()
S

sed "s/app\.beaky\.Beaky/$id/" scripts/Beaky.entitlements > "$work/app.entitlements"
/usr/libexec/PlistBuddy -c "Add :com.apple.security.cs.disable-library-validation bool true" "$work/app.entitlements"
# make <folder> <version> <old or new> <public key> <certificate>
make() {
  local app="$work/$1/Beaky Rehearsal.app" sign=(codesign --force --options runtime --sign "$5")
  mkdir -p "$work/$1"
  ditto dist/Beaky.app "$app"
  local plist="$app/Contents/Info.plist" down="$app/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices/Downloader.xpc"
  plutil -replace CFBundleIdentifier -string "$id" "$plist"
  plutil -replace CFBundleName -string "Beaky Rehearsal" "$plist"
  plutil -replace CFBundleVersion -string "$2" "$plist"
  plutil -replace CFBundleShortVersionString -string "$2" "$plist"
  plutil -replace SUFeedURL -string "http://localhost:$port/appcast.xml" "$plist"
  plutil -replace SUPublicEDKey -string "$4" "$plist"
  plutil -replace BeakyRehearsal -string "$3" "$plist"
  # The real feed is https. This one is not, and the downloader would refuse it.
  plutil -replace NSAppTransportSecurity -json '{"NSAllowsArbitraryLoads":true}' "$plist"
  plutil -replace NSAppTransportSecurity -json '{"NSAllowsArbitraryLoads":true}' "$down/Contents/Info.plist"
  "${sign[@]}" --preserve-metadata=entitlements "$down"
  "${sign[@]}" "$app/Contents/Frameworks/Sparkle.framework"
  "${sign[@]}" --entitlements "$work/app.entitlements" "$app"
}
version() { plutil -extract CFBundleVersion raw "$1/Contents/Info.plist"; }
# offer <folder> <key>: puts that app in the feed, signed with that key
offer() {
  rm -rf "$work/feed"; mkdir -p "$work/feed"
  hdiutil create -quiet -volname "Beaky Rehearsal" -srcfolder "$work/$1" -fs HFS+ -format UDZO "$work/feed/Beaky.dmg"
  .build/artifacts/sparkle/Sparkle/bin/generate_appcast --ed-key-file "$work/keys/$2" --download-url-prefix "http://localhost:$port/" "$work/feed"
  grep -q "sparkle:edSignature" "$work/feed/appcast.xml" || stop "The feed for $1 is not signed, so it proves nothing."
  : > "$work/server.log"
  python3 "$work/serve.py" $port "$work/feed" 2>> "$work/server.log" & server=$!
  for _ in $(seq 20); do nc -z 127.0.0.1 $port 2>/dev/null && return; sleep 0.5; done
  stop "The feed did not start."
}
close() { kill "$server"; wait "$server" 2>/dev/null || true; server=""; }

make new 9.0 new "$public" "$identity"
make old 0.1 old "$public" "$identity"
make guard 0.1 old "$public" "$identity"
make fake 9.0 new "$stranger" -

echo "An old Beaky looks for an update"
offer new good
open -n "$work/old/Beaky Rehearsal.app"
for _ in $(seq 90); do
  sleep 2
  if [[ "$(version "$work/old/Beaky Rehearsal.app" 2>/dev/null)" == 9.0 ]]; then break; fi
done
cat "$work/server.log"
[[ "$(version "$work/old/Beaky Rehearsal.app")" == 9.0 ]] || stop "The update was not installed in three minutes."
echo "PASS  It installed the new version by itself"
codesign --verify --deep --strict "$work/old/Beaky Rehearsal.app" || stop "The updated app's signature is broken."
sleep 10
pid=$(running)
[[ -n "$pid" ]] || stop "It did not come back by itself."
echo "PASS  It came back, knowing that nobody asked for it"
kill $pid
close

echo "Another old Beaky is offered one made by a stranger"
offer fake bad
open -n "$work/guard/Beaky Rehearsal.app"
sleep 75
cat "$work/server.log"
grep -q "appcast.xml" "$work/server.log" || stop "It never looked, so this proves nothing."
[[ "$(version "$work/guard/Beaky Rehearsal.app")" == 0.1 ]] || stop "It installed a stranger's update."
echo "PASS  It refused the stranger's update"
close
echo "ALL PASSED"
