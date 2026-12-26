# Working on Beaky

Read `docs/architecture.md` before adding a feature and `docs/lessons.md` before touching anything it mentions.

- **Hard line:** no account, nothing stored on a server, no cloud.
- **Internet:** avoid it. The one agreed exception is the weekly update check, which can be turned off. Sparkle does it, reached only from `Updates.swift`, and Beaky itself has no network permission. `check.sh` and `build.sh` enforce that.
- **Where code goes:** a decision goes in `BeakyCore` with a test. Carrying it out goes in the `AppState+` file for its subject. Drawing goes in the view files. macOS is reached through `Mac`.
- **Each feature and each fixed bug gets a check that fails without it:** a test in `Tests/BeakyCoreTests` for a rule, or a flow in `Sources/Beaky/Flows.swift` for a journey.
- **Something surprised you?** Add it to `docs/lessons.md` in the same change, with the check that now catches it, or "nothing catches this".
- **Before you finish:** `scripts/check.sh` everywhere, and `scripts/build.sh` on a Mac, which also runs the flows.
- **Never edit** `Tests/BeakyCoreTests/Saved` to make a test pass. Those are files that people have.
