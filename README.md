# Beaky

A Mac clipboard manager that remembers what you copy, tidies it, and guards anything sensitive.
No accounts, no cloud, and no network permission.

- Build: `scripts/build.sh`, then open `dist/Beaky.app`
- Check it on this Mac: `scripts/selftest.sh`
- Test the logic: `swift test` (needs Xcode, or Swift on Linux)

Open Beaky with Control Command V (⌃⌘V), or pick another shortcut in Settings. It opens at the pointer, or under its menu bar icon if you choose that in Settings.
Return pastes, ⇧Return cleans first, ⌘P pins, ⌘1 to ⌘9 paste by position, and ⌘⌫ forgets.
To paste without looking, keep ⌃⌘ held after opening, tap V to step down the list, and let go to paste.

`BeakyCore` holds the rules and has no Mac code. `Beaky` is the app.
The first launch asks for what Beaky needs: the Keychain, for the key to your encrypted history, and Accessibility, for pasting.
macOS repeats its first answer about Accessibility until an app restarts, so Beaky reopens itself once.

To keep the paste permission between builds, sign with a certificate named "Beaky Local Signing" or set `BEAKY_SIGN`. Without one, macOS can forget that Beaky may paste,
and Beaky then copies instead and shows how to allow it again.
