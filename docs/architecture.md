# How Beaky is built

| Part | Holds | May use |
| --- | --- | --- |
| `Sources/BeakyCore` | Every decision: what a copy is, whether to warn, what to paste, what to say | Foundation only |
| `Sources/Beaky/AppState*.swift` | What Beaky knows now, and carrying the decisions out, one file per subject | BeakyCore, `Mac` |
| `Sources/Beaky/Mac.swift` | The one door to macOS: clipboard, permission, key presses, Keychain, delays | Everything |
| `Sources/Beaky/Updates.swift` | The one door to Sparkle, which updates Beaky | Sparkle |
| Screens and `App.swift` | Drawing, windows and keys. They call `AppState` and decide nothing | AppState |
| `Sources/BeakyTray` | The command a coding agent runs. It sees only the tray, and prints the manual (`ManualText`). `AgentSkill` in BeakyCore tells agents about it | BeakyCore |

A copy travels like this: `Clipboard` sees it, `Intake` says what it is, `AppState+Copying` acts on that, and the screen redraws.
A paste: `PastePlan` says what to do, `AppState+Pasting` writes the clipboard, and `Mac` presses the keys.

## Where a message shows

A message belongs where the person is. `MessagePlace` decides, and `AppState+Speaking` is the only way there.

| What happened | Where |
| --- | --- |
| They did something in Beaky, and its window is open | In the window: Beaky's line, and a bar at the bottom when there is an Undo or Beaky is hidden. `reply` and `offerUndo` |
| They did something in Beaky that closed its window, such as a paste | A note beside the pointer |
| Something happened by itself | The speech bubble, or a note beside the pointer in Quiet. In the window while they are in it. `tell` |
| They have to decide before a paste goes on | Beaky's window opens |

## Adding a feature

1. Write its decision in `BeakyCore` as a value or function that takes the time and everything else it needs. No clock, no settings and no macOS inside.
2. Test it, with the case where it must stay quiet as well as the case where it acts.
3. Carry it out in the `AppState+` file for its subject, or in a new one.
4. Add a flow to `Flows.swift`, or to the `Flows+` file for its subject, that goes from what the person does to what they get.
5. Write it in the manual, `BeakyCore/Manual.swift`: names from the screen between `**two stars**`, and numbers taken from the rules. Give the new flow its page and words from that page.
6. If it saves something, make new fields optional and add a file from the release to `Tests/BeakyCoreTests/Saved`.

## What checks what

| Check | Runs | Catches |
| --- | --- | --- |
| `scripts/check.sh --rules` | Everywhere, and before each build | Network code, a second door to macOS, logging, files that grew too long |
| `scripts/ship-test.sh` | In `scripts/check.sh` | A release script that publishes without a yes, half of a version, or one that changed on the way |
| `swift test` | Linux, Xcode, and GitHub on every pull request and on `main`, both on Linux and on a Mac | A wrong decision, a leaked secret, a history that no longer opens, plain buttons, low contrast, a manual that is missing something or names something that is gone |
| `Beaky --flowtest` | At the end of each build, and so on a GitHub Mac on every pull request and on `main` | Parts that are each right but wired together wrongly |
| `scenarios/` | By hand on a Mac, after a change to the tray or the skill, and before a release | An agent that doesn't understand the skill, misses a shared copy, gets something you did not share, hands back something that is no use, or answers a question about Beaky without its manual |
| `scripts/rehearse.sh` | By hand on a Mac, before a release | An update that is not found, not installed, or accepted from a stranger |
| `Beaky --selftest` | By hand on a Mac | The sandbox, encryption and the real Keychain |
| `Beaky --popuptest` | By hand on a Mac, also in full screen and on another display | A message that is hidden, cut off, in the wrong place, left behind or lost in a rush |
| `--droptest`, `--hovertest` | By hand, with the Mac idle | Dragging and the pointing hand, with the real pointer |

Nothing here knows whether a sentence in the manual is still true. Read the page of anything you change.
Nothing here judges how a screen looks. Draw it with `--picture <screen>` and look at it.

## Testing with a real agent

Each folder in `scenarios/` gives a real Claude Code a request, and then asks a test copy of Beaky what came of it. The agent test runner, a separate tool, runs them:

    scripts/build.sh --test
    node ../agent-test-runner/run.ts scenarios/tray-fix
    node ../agent-test-runner/run.ts scenarios/ask-manual

The test copy is `dist/test/Beaky.app`. It has its own tray, clipboard and settings, draws nothing, and only knows the copies in `copies.cjs`, which are made up. Your Beaky can stay open. The skill goes into the project of the test, not into your home folder. One run costs about $0.10 at list price.
