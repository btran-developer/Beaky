# Beaky

A Mac clipboard manager that remembers what you copy, tidies it, and guards anything sensitive.
No accounts and no cloud. Beaky itself has no network permission; a separate helper looks for updates once a week.

- Build: `scripts/build.sh`, then open `dist/Beaky.app`
- Try a version beside your own: `scripts/test-copy.sh <name> [branch]` puts it in `beaky-tests`. Without a name, it lists the ones you have
- Check it on this Mac: `scripts/selftest.sh`
- Check the code: `scripts/check.sh` runs the rules anywhere, and the tests with Xcode or Swift on Linux
- Release it: [how](docs/release.md)
- Changing Beaky: start with [how it is built](docs/architecture.md) and [what went wrong before](docs/lessons.md)

Open Beaky with Control Command V (⌃⌘V), or pick another shortcut in Settings. It opens at the pointer, or under its menu bar icon if you choose that in Settings.
Return pastes, ⇧Return cleans first, ⌘P pins, ⌘1 to ⌘9 paste by position, and ⌘⌫ forgets.
To paste without looking, keep ⌃⌘ held after opening, tap V to step down the list, and let go to paste.

`BeakyCore` holds the rules and has no Mac code. `Beaky` is the app.
Describe a copy in the search box, such as "the address from Mail last week", when you don't remember its words.
Drag a picture onto the window or the menu bar icon to add it. For a minute after you click away, starting a drag brings the window back. Right-click a copy to rework it with the AI built into macOS.

The manual is inside the app: the menu with three dots, or the question mark on a screen.

To share copies with a coding agent, right-click them and choose "Put on the agent tray". The agent talks to `Beaky.app/Contents/Helpers/beaky-tray` over MCP.
The helper is sandboxed with no network, and sees only the tray, which lives in memory and closes by itself.

The first launch asks for the permission to paste, and for the Keychain if there is already a key to your encrypted history.
macOS repeats its first answer about pasting until an app restarts, so Beaky reopens itself once.

To keep the paste permission between builds, sign with a certificate named "Beaky Local Signing" or set `BEAKY_SIGN`. Without one, macOS can forget that Beaky may paste,
and Beaky then copies instead and shows how to allow it again.
