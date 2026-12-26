#!/bin/bash
# Makes the download that other people install: dist/release/Beaky.dmg, and the feed that tells older copies about it.
# It never publishes anything. It prints how to, for when you decide to. docs/release.md has the whole story.
#
#   scripts/release.sh --make-key   once, before the first release
#   scripts/release.sh --trial      builds everything except what needs the key, to see that it works
#   scripts/release.sh              the real one
set -euo pipefail
cd "$(dirname "$0")/.."
stop() { echo "$1" >&2; exit 1; }
source scripts/release.conf
tools=.build/artifacts/sparkle/Sparkle/bin
mode="${1:-}"
case "$mode" in ""|--trial|--make-key) ;; *) stop "Use --make-key, --trial or nothing." ;; esac

if [[ "$mode" == --make-key ]]; then
  swift package resolve
  "$tools/generate_keys" --account "$KEY_NAME"
  echo "Put the public key in scripts/release.conf. Keep a copy of the private one somewhere safe: without it, nobody who has Beaky can be updated."
  exit 0
fi

version=$(plutil -extract CFBundleShortVersionString raw scripts/Info.plist)
export BEAKY_RELEASE=1
if [[ "$mode" == --trial ]]; then
  out=dist/trial
else
  out=dist/release
  [[ -n "$DOWNLOADS" && -n "$PUBLIC_KEY" ]] || stop "Fill in scripts/release.conf first. docs/release.md says how."
  [[ -z "$(git status --porcelain)" ]] || stop "There are changes that are not committed. A release must match a commit."
  if git rev-parse -q --verify "refs/tags/v$version" >/dev/null; then stop "Version $version was already released. Raise it in scripts/Info.plist and scripts/Tray-Info.plist."; fi
  export BEAKY_FEED="https://github.com/$DOWNLOADS/releases/latest/download/appcast.xml" BEAKY_PUBLIC_KEY="$PUBLIC_KEY"
  security find-identity -p codesigning | grep -q '"Beaky Local Signing"' || stop "The certificate named Beaky Local Signing is not in this Mac's Keychain. Without it, everyone's permission to paste would be lost at this update."
fi

scripts/build.sh
# One at a time: the lipo in newer Command Line Tools takes a second name for a file.
for chip in arm64 x86_64; do
  lipo dist/Beaky.app/Contents/MacOS/Beaky -verify_arch "$chip" || stop "The app does not hold both kinds of Mac."
done
if arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo "Running the Intel half on purpose. macOS may say that support for Intel-based apps is ending. Close that message."
  arch -x86_64 dist/Beaky.app/Contents/MacOS/Beaky --flowtest | grep -q "ALL FLOWS PASSED" || stop "A flow failed in the Intel half."
  echo "The Intel half passes the flows too"
else
  echo "Note: this Mac has no Rosetta, so the Intel half was built but not run." >&2
fi

rm -rf "$out"
mkdir -p "$out"
# The window's title says what to do in it.
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto dist/Beaky.app "$stage/Beaky.app"
ln -s /Applications "$stage/Applications"
cp docs/first-open.txt "$stage/If macOS stops Beaky.txt"
hdiutil create -quiet -volname "Drag Beaky to Applications" -srcfolder "$stage" -fs HFS+ -format UDZO "$out/Beaky.dmg"
hdiutil verify -quiet "$out/Beaky.dmg"
if [[ "$mode" == --trial ]]; then echo "Trial build of $version: $PWD/$out/Beaky.dmg. Do not share this one."; exit 0; fi

"$tools/generate_appcast" --account "$KEY_NAME" --download-url-prefix "https://github.com/$DOWNLOADS/releases/download/v$version/" "$out"
grep -q "sparkle:edSignature" "$out/appcast.xml" || stop "The feed is not signed, so Beaky would refuse it. Is the private key in this Mac's Keychain?"
(cd "$out" && shasum -a 256 Beaky.dmg > Beaky.dmg.sha256)
cat <<DONE

Beaky $version is ready in $PWD/$out. Nothing has been published.
To try it as a new person would, and then to publish it:

  1. Open https://github.com/$DOWNLOADS/releases/new?tag=v$version&title=Beaky%20$version
  2. Drag in Beaky.dmg, appcast.xml and Beaky.dmg.sha256 from the folder above, and choose Save draft.
  3. Download Beaky.dmg from the draft and install it.
  4. When it is good, edit the draft and choose Publish release. Then: git tag v$version && git push origin v$version
DONE
