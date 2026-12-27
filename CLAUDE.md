# Working on Beaky

Read `docs/architecture.md` before adding a feature and `docs/lessons.md` before touching anything it mentions.

- **Hard line:** no account, nothing stored on a server, no cloud.
- **Internet:** avoid it. The one agreed exception is the weekly update check, which can be turned off. Sparkle does it, reached only from `Updates.swift`, and Beaky itself has no network permission. `check.sh` and `build.sh` enforce that.
- **Where code goes:** a decision goes in `BeakyCore` with a test. Carrying it out goes in the `AppState+` file for its subject. Drawing goes in the view files. macOS is reached through `Mac`.
- **Each feature and each fixed bug gets a check that fails without it:** a test in `Tests/BeakyCoreTests` for a rule, or a flow in `Sources/Beaky/Flows.swift` for a journey.
- **The manual is part of the feature.** Whatever changes for the person goes in `Sources/BeakyCore/Manual.swift` in the same change. `ManualTests` fails when a button, setting, key, screen or flow is missing there, or when the manual names something that is gone. It can't tell whether a sentence is still true, so read the page of anything you changed.
- **Something surprised you?** Add it to `docs/lessons.md` in the same change, with the check that now catches it, or "nothing catches this".
- **Test versions on the Mac go in one folder:** `beaky-tests`, beside the main clone, one folder inside it per version. On Bill's Mac that is `/Users/btran/dev/beaky-tests`. `scripts/test-copy.sh <name> [branch]` makes one, and without a name it lists them. Pictures, trial builds and notes go in there too, never beside it. `build.sh` refuses to build in a `beaky-…` folder anywhere else. Ask before you delete one, and never move or delete one while its Beaky is running.
- **Before you finish:** `scripts/check.sh` everywhere, and `scripts/build.sh` on a Mac, which also runs the flows.
- **Never edit** `Tests/BeakyCoreTests/Saved` to make a test pass. Those are files that people have.

## Commits and pull requests

New ones follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/). Older commits stay as they are, and nobody rewrites a branch for this.

    fix(settings): keep each note with the setting it is about

    Why, and what a reader of the change should know.

- **First line:** `type(scope): what it does`, in small letters except for names, as an order ("add", not "added"), without a full stop, 72 characters at most. Everything else goes in the body.
- **Types:** `feat` something new for the person, `fix` a fault that a person could meet, `perf` faster, `refactor` nothing changes for the person, `test` only checks, `docs` only the manual or notes, `build` scripts and packaging, `ci` GitHub's checks, `chore` the rest. A feature with its manual page and its checks is one `feat`.
- **Scope** is optional: one word for the part, such as `list`, `paste`, `secrets`, `standins`, `gather`, `messages`, `tray`, `settings`, `setup`, `manual`, `updates`.
- **`!` before the colon** marks a change that takes something away or changes a habit, such as another shortcut. The body says what people do instead.
- **A pull request's title** has the same form, and so does the first line of the commit that merges it. Bringing main or another branch into yours keeps git's own "Merge …".
- **A new version** is `chore(release): 2.3`.
