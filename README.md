# Beaky

A Mac clipboard manager that remembers what you copy, tidies it, and guards anything sensitive.
No accounts, no cloud, and no network permission.

- Build: `scripts/build.sh`, then open `dist/Beaky.app`
- Check it on this Mac: `scripts/selftest.sh`
- Test the logic: `swift test` (needs Xcode, or Swift on Linux)

Open Beaky with Control Command V (⌃⌘V), or pick another shortcut in Settings. Return pastes, ⇧Return cleans first, ⌘P pins, ⌘1 to ⌘9 paste by position,
and ⌘⌫ forgets.

`BeakyCore` holds the rules and has no Mac code. `Beaky` is the app.
To keep macOS permissions between builds, set `BEAKY_SIGN` to a signing identity.
