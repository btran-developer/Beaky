# Releasing Beaky

People get Beaky as a free download from GitHub, and it updates itself from there. Nothing costs money, and nothing here publishes by itself.

## Why it works this way

- **Not the Mac App Store.** It needs the same paid membership, and Apple has turned down clipboard managers for pressing Command V.
- **No Apple check.** Without the paid membership, macOS warns once, at the first install. `docs/first-open.txt` goes in the download and says what to do. Updates don't bring the warning back.
- **Downloads can sit in a repository of their own**, so the code can stay private.

## Once, before the first release

1. The downloads and the install page are in [beaky-downloads](https://github.com/btran-developer/beaky-downloads). It has to be public before anyone can download or update.
2. Run `scripts/release.sh --make-key` and put the public key in `scripts/release.conf`, with the repository's name.
3. Back up two things from this Mac's Keychain. Losing either can't be repaired for people who already have Beaky.
   - The private key for updates: `.build/artifacts/sparkle/Sparkle/bin/generate_keys --account beaky -x <file>`. Without it, no copy can be updated again.
   - The certificate "Beaky Local Signing", exported from Keychain Access with its private key. With another one, everyone has to allow pasting again.

   Keep both out of the repository.

## Each release

1. Raise the version in `scripts/Info.plist` and `scripts/Tray-Info.plist`. If what is saved changed, add a file to `Tests/BeakyCoreTests/Saved`.
2. If `Updates.swift`, the signing or Sparkle's version changed, run `scripts/build.sh` and then `scripts/rehearse.sh`. It updates a made-up old Beaky for real, from this Mac, and offers one made by a stranger.
3. Run `scripts/release.sh`. It builds for both kinds of Mac, runs the flows, and makes `Beaky.dmg` and the signed feed.
4. Follow the steps the script prints: save the three files as a draft release on GitHub, and install `Beaky.dmg` from there on a Mac or a user account that never had Beaky. A browser download is what makes macOS show its warning.
5. Publish the draft, and tag the code.

`scripts/release.sh --trial` does the building without a key, to see that it works.

## How an update arrives

Once a week Sparkle's downloader reads `appcast.xml` from the latest release. The feed and the download must both carry the maker's signature.
`UpdateMoment` then waits for a quiet moment: two minutes without a key or click, and nothing in memory that a restart would lose.
Beaky restarts without opening its window.

## What has not been checked

- An update fetched from GitHub, or installed over a Beaky in Applications. The rehearsal fetches it from this Mac and runs in the build folder.
- A changed download behind a genuine feed. The rehearsal's stranger is already refused at the feed.
- The setup steps on macOS 27.3, which moved the paste permission. They follow other apps' published instructions.
