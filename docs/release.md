# Releasing Beaky

One command, and a yes:

    scripts/ship.sh

It raises the version by what the commits say, checks that GitHub's tests passed, builds for both kinds of Mac, runs the flows, makes `Beaky.dmg` and the signed feed, and saves all of it as a draft on GitHub that only you can see.
It downloads the draft again to compare it, shows what people will read, and asks. After a yes it brings the version to `main` with its tag, publishes, looks whether the feed is the new one, and tells Homebrew.

`scripts/ship.sh --trial` makes everything with a throwaway key, sends nothing and changes nothing.

**What people read** comes from the titles of the commits, which are written for developers. To put it in plain words, answer `no`, edit the draft on GitHub, and run `scripts/ship.sh --publish`. That goes on from the draft, and refuses when anything was committed since.

If what is saved changed, first add a file to `Tests/BeakyCoreTests/Saved`. If `Updates.swift`, the signing or Sparkle's version changed, first run `scripts/build.sh` and then `scripts/rehearse.sh`: it updates a made-up old Beaky for real, from this Mac, and offers one made by a stranger.
Look over the front page, `README.md`, too. Nothing ties it to the app.

## Why it works this way

- **Not the Mac App Store.** It needs a paid membership, and Apple has turned down clipboard managers for pressing Command V.
- **No Apple check.** Without the membership, macOS warns once, at the first install. `scripts/first-open.txt` goes in the download and says what to do. Updates don't bring the warning back.
- **Homebrew** takes off the mark that causes the warning, and says so. It drops the block that does this on 11 December 2027.
- **The scripts are FXer's.** `ship.sh`, `ship-test.sh` and `first-open.txt` are the same in both. What is Beaky's own is in `scripts/ship.conf`.

## What a Mac needs for it

1. `gh auth login`.
2. The private key for updates and the certificate "Beaky Local Signing", both in the Keychain, and both backed up outside this repository. Losing either can't be repaired for people who already have Beaky.
   - The key: `.build/artifacts/sparkle/Sparkle/bin/generate_keys --account beaky -x <file>`. Without it, no copy can be updated again.
   - The certificate: exported from Keychain Access with its private key. With another one, everyone has to allow pasting again.
3. In the clone, `git config user.email` set to the address that GitHub made for you, ending in `users.noreply.github.com`. The script refuses any other, because these commits are public.

## The move from beaky-downloads

Up to 2.4, Beaky looked for updates in `beaky-downloads`. On 28 December 2026 an installed 2.4 updated from there to 2.5.0, the first version that looks here.
The latest release there holds only the feed of 2.5.0. A feed may point anywhere, because Beaky trusts the signature and not the place.

While `beaky-downloads` is up, a copy of 2.4 or older still finds its way here. Without it, such a copy never hears of a new version and has to be installed again by hand.

## How an update arrives

Once a week Sparkle's downloader reads `appcast.xml` from the latest release. The feed and the download must both carry the maker's signature.
`UpdateMoment` then waits for a quiet moment: two minutes without a key or click, and nothing in memory that a restart would lose.
Beaky restarts without opening its window.
A real one worked on 26 December 2026: a copy relabelled 1.9, in Applications, fetched 2.0 from GitHub and could still paste.

## What has not been checked

- A changed download behind a genuine feed. The rehearsal's stranger is already refused at the feed.
- The setup steps on macOS 27.3, which moved the paste permission. They follow other apps' published instructions.
- Installing with Homebrew, and an update from one version here to the next.
