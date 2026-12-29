#!/bin/bash
# Rules that hold for all of Beaky's code, then its tests where Swift can run them. Works on a Mac and on Linux.
# scripts/build.sh runs the rules first, so a build that breaks one never gets made. Use --rules for the rules alone.
set -uo pipefail
cd "$(dirname "$0")/.."
failed=0

# never <why> <pattern> <files allowed to have it, as a pattern> <where to look...>
never() {
  local why="$1" pattern="$2" allowed="$3"; shift 3
  local hits
  hits=$(grep -rnE --include='*.swift' "$pattern" "$@" | grep -vE "^[^:]*/($allowed)\.swift:" | grep -vE '^[^:]+:[0-9]+: *//' || true)
  if [[ -n "$hits" ]]; then failed=1; printf 'FAIL  %s\n%s\n' "$why" "$hits"; fi
}
none='-'

# The weekly update check is the one exception agreed. Sparkle does it, from one file, and Beaky's own code still has none.
never "Only Updates.swift reaches the updater." 'import Sparkle|SPU[A-Z]' 'Updates' Sources
never "Beaky does not use the internet." \
  'URLSession|URLRequest|NWConnection|NWPathMonitor|import (Network|WebKit|CloudKit|MultipeerConnectivity)|WKWebView|NSUbiquitous|CFStream|AsyncImage' "$none" Sources
never "Only the self test opens a socket, to prove that macOS refuses it." '[^a-zA-Z.]socket\(' 'SelfTest' Sources
never "BeakyCore holds the rules and must run anywhere, so nothing from macOS goes in." \
  'import (AppKit|SwiftUI|Combine|CryptoKit|Security|Vision|NaturalLanguage|Carbon|CoreGraphics|ServiceManagement)' "$none" Sources/BeakyCore
never "Settings go through Preferences.store, so tests and drawings can't change yours." 'UserDefaults\.standard' 'Mac|Flows' Sources
never "Settings go through Preferences.store: @AppStorage(\"name\", store: Preferences.store)." '@AppStorage\("[^"]*"\)' "$none" Sources
never "The real clipboard is only reached through Mac, so flows can use their own." 'NSPasteboard\.general|: *NSPasteboard *= *\.general' 'Mac|SelfTest' Sources
never "The Keychain is only reached through Mac." 'Keychain\.key\(|SecItem' 'Mac|Vault|SelfTest' Sources
never "Permission and key presses are only reached through Mac." 'Paster\.' 'Mac|SelfTest|DropTest|HoverTest' Sources
never "macOS is only asked about its AI through Mac, when the window opens. Asking while drawing makes Beaky slower by the hour." 'Reshape\.ready|SystemLanguageModel' 'Mac|Reshape|SelfTest' Sources
never "Copies must not end up in a log." '[^a-zA-Z.]print\(|NSLog|os_log|Logger\(|debugPrint|dump\(' 'SelfTest|DropTest|HoverTest|PopupTest|TrayTest|Flows[^/]*' Sources
never "A crash loses what was copied. Handle the missing case." 'try!|as!|fatalError\(' 'Regex|Flows[^/]*|Style' Sources

# Every switch in Main must be a test switch, so it never runs with your settings.
for switch in $(grep -oE 'arguments\.(contains\(|firstIndex\(of: )"--[a-z]+"' Sources/Beaky/App.swift | grep -oE -- '--[a-z]+'); do
  grep -q "testSwitches.*\"$switch\"" Sources/Beaky/Mac.swift || { failed=1; echo "FAIL  Add $switch to Preferences.testSwitches in Mac.swift, or it runs with your own settings."; }
done

# The sandbox is the only permission in Beaky's signature, plus the two names it needs to hand an update to its installer, and its own folder
# among the skills of a person's agents. A path without a slash at its end is only that folder itself, so Beaky can make it, and not what is in it.
keys() { grep -oE '<(key|string)>[^<]+' "$1" | sed 's/.*>//' | tr '\n' ' '; }
if [[ "$(keys scripts/Tray.entitlements)" != "com.apple.security.app-sandbox " ]]; then
  failed=1; echo "FAIL  scripts/Tray.entitlements must hold the app sandbox and nothing else."
fi
if [[ "$(keys scripts/Beaky.entitlements)" != "com.apple.security.app-sandbox com.apple.security.temporary-exception.files.home-relative-path.read-write /.claude/skills /.claude/skills/beaky/ /.agents /.agents/skills /.agents/skills/beaky/ com.apple.security.temporary-exception.mach-lookup.global-name app.beaky.Beaky-spks app.beaky.Beaky-spki " ]]; then
  failed=1; echo "FAIL  scripts/Beaky.entitlements must hold the app sandbox, the two update names and the folders for the agent skill, and nothing else."
fi

# People, the updater and agents all read the version, so there is only one.
versions=$(grep -hoE '<key>CFBundle(ShortVersionString|Version)</key><string>[^<]+' scripts/Info.plist scripts/Tray-Info.plist | sed 's/.*>//')
if [[ "$(wc -l <<< "$versions")" -ne 4 || "$(sort -u <<< "$versions" | wc -l)" -ne 1 ]]; then
  failed=1; echo "FAIL  scripts/Info.plist and scripts/Tray-Info.plist must all give the same version."
fi

# A file this long does several jobs. Split it by subject, the way AppState is.
while read -r lines file; do
  if [[ "$file" != total && "$lines" -gt 600 ]]; then failed=1; echo "FAIL  $file has $lines lines. The most is 600."; fi
done < <(wc -l Sources/*/*.swift)

if [[ $failed == 1 ]]; then echo "RULES BROKEN. docs/lessons.md says why they are there."; exit 1; fi
echo "Rules hold"
if [[ "${1:-}" == "--rules" ]]; then exit 0; fi

if ! said=$(scripts/ship-test.sh 2>&1); then echo "$said"; echo "FAIL  The release script no longer does what it should."; exit 1; fi
echo "The release script does what it should"

if [[ "$(uname)" == Darwin && "$(xcode-select -p)" == */CommandLineTools ]]; then
  echo "Skipped the BeakyCore tests: they need Xcode, or Swift on Linux."
  exit 0
fi
# The app needs AppKit, but its spelling can be checked anywhere.
for f in Sources/Beaky/*.swift Sources/BeakyTray/*.swift; do swiftc -frontend -parse "$f" || exit 1; done
echo "The app's files parse"
swift test
