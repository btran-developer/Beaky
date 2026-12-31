# Lessons learned

What surprised us, why it happens, and what now catches it. Newest at the end of each part.

## macOS

**The paste permission seems not to work after it is switched on.**
`CGPreflightPostEventAccess` repeats its first answer until the app restarts. `AXIsProcessTrusted` sees the change at once, so Beaky compares the two and offers to reopen.
Caught by: the Setup flow.

**The permission is forgotten after a rebuild.**
macOS ties it to the signature. An unsigned or ad hoc build is a new app each time. `build.sh` signs with "Beaky Local Signing" when it is there. The Keychain question can still come back once after a rebuild.
Caught by: nothing. `build.sh` prints a note.

**Clicking another app closes Beaky before a drag can finish.**
The click takes the keyboard away, and the window closes when it loses the keyboard. For a minute after that, the start of a drag brings it back.
Caught by: `--droptest`, started through `open -n` so that Beaky's own permission counts.

**⌘V arrives as ⌃⌘V.**
The shortcut's keys are still down when Beaky presses paste, so it waits until they are up. Key 9 is V only on some keyboards, so the key is looked up.
Caught by: nothing.

**A shortcut hears the key that Beaky presses itself.**
In "Paste in order", Beaky takes over Command V and then presses it for the app in front. Sent the usual way (`cghidEventTap`), that press comes back as the shortcut and nothing is pasted. Switching the shortcut off for a moment lets a key that is held down repeat into the app. Sent to `cgAnnotatedSessionEventTap`, it passes the shortcut by. Tried on macOS 26 with a small program and another app in front.
Caught by: nothing.

**Small icons turn to colored noise.**
PNG data in the `icp4` and `icp5` slots of an `.icns` shows as noise at 16 and 32 pixels inside an app. ARGB data in `ic04` and `ic05` is right.
Caught by: nothing. Look at the icon at 16 pixels.

**An empty SwiftUI `Group` never gets `onAppear`.**
It has no view to appear. Use a `VStack`.
Caught by: nothing.

**A tracking area can cover the whole window.**
Since macOS 14 an `NSView` doesn't clip by default, so an area with `.inVisibleRect` can reach far past its view. Set `clipsToBounds = true`.
Caught by: `--hovertest`.

**The pointing hand doesn't show over the manual, the paste bar or notes.**
macOS only shows Beaky's cursor over a window that has the keyboard, and those never take it. They can only show the hover tint.
Caught by: nothing.

**Beaky vanished halfway through leaving.**
The bubble's animation and the hiding of its window run on two timers, and macOS can start either one late. The window now waits half a second longer.
Caught by: nothing.

**A long note beside the pointer was cut off after one line.**
Inside `fixedSize`, a frame with a `maxWidth` keeps the height its words need on one line. `UpTo` asks for the height at the width they get.
Caught by: nothing. Look at `--picture quietnote`.

**Every option in a menu was gray and did nothing.**
Settings gives its on/off controls the switch style, and a `Toggle` inside a `Menu` takes that over. macOS turns a switch in a menu off. The menu needs `.toggleStyle(.automatic)`. `--picture` only shows menus closed.
Caught by: the Choosing what to be told flow, which opens the menu with `MenuReader`.

**The AI built into macOS drops facts and mixes up columns.**
Its text reads well and is wrong. `Grounding` lists what was left out. "Make a table" was removed because no check made it safe.
Caught by: `GroundingTests`. `--reshapetest` shows real answers.

**The paste permission has three names.**
It is Accessibility up to macOS 26, Device Control and Data Access from 27, and System & App Protection Override from 27.3. From 27.3, developers report that macOS no longer asks by itself, and one test found that the narrower "Choose Apps" lets no key presses through.
Caught by: `InstallTests` for the names. Nothing catches the next change.

**An app opened from its download forgets everything.**
macOS runs it from a read-only place that changes. It can't update itself or open at login there, so Beaky asks to be moved first.
Caught by: the Opened from the download flow.

**Pausing is not saved.**
A restart starts remembering again, so an update must not restart a paused Beaky.
Caught by: the Restarting to update flow.

**Beaky kept a processor core busy after a day.**
Each second it drew its list again, also with the window closed, and each row's menu asked macOS whether its AI is ready. Every question left something behind that the next drawing had to clear, so 2.5.0 was at 95% after 20 hours. `AppState` now asks once when the window opens, and `now` stands still while it is closed.
Caught by: the A closed window rests flow, and `check.sh` for a question from anywhere else. Nothing catches another slow climb: look at the processor time of a Beaky that ran for a day.

**The list did its hardest work at every drawing.**
It is drawn each second and at each key, and each time it searched the history three times and looked for private details in the selected copy. What the screens ask goes through `Remembered`, which works it out once. The history forgets an answer when it changes, so changing it without need, such as by calling `purge` on it each second, brings the work back.
Caught by: the flows called The list works things out once and A closed window rests.

## Building and testing

**An app signed with your own certificate can't load a framework.**
The hardened runtime only accepts one from the same Apple team, and your own certificate has no team. `build.sh` adds `disable-library-validation`, which a certificate from Apple would make unnecessary.
Caught by: the flows, which can't start without it.

**The app only compiles on a Mac.** Linux can check spelling with `swiftc -frontend -parse` and run the BeakyCore tests. The image `swift:6.1-noble` has all it needs. For the app, push the branch and open a pull request: GitHub builds it on a Mac and runs the flows.

**A Mac without Xcode can't run `swift test`.** Apple's Command Line Tools have no XCTest. That is why the flows are part of the app and not a test target.

**The Command Line Tools need help to build.** Their default build engine fails even on an empty package, and the 27 SDK lacks a SwiftUI plugin. `build.sh` uses the `native` engine with the 26 SDK. Swift warns that `native` will be removed, so a later Swift will need another way.
Caught by: nothing until then. The build will fail.

**`lipo -verify_arch arm64 x86_64` fails on a good app.** The `lipo` in newer Command Line Tools takes the second name for another file. `ship.sh` asks about one kind of Mac at a time.
Caught by: `scripts/ship.sh --trial`.

**macOS said "Support Ending for Intel-based Apps" about Beaky.** `ship.conf` runs the Intel half on purpose, to test it, and macOS 26.4 and later warn about that. Opened normally on Apple silicon, Beaky and every part of Sparkle run without Rosetta.
Caught by: nothing. `ship.sh` says so first.

**`python3 -m http.server` hangs, and macOS asks about the local network.** It looks up the Mac's name before it listens, even for `localhost`. `rehearse.sh` starts a small server on 127.0.0.1 instead.
Caught by: `rehearse.sh`, which waits for its feed to answer.

**Beaky 2.0 carried the Mac's user name.** The linker leaves debugging notes with full folder paths in a finished program. `build.sh` strips them.
Caught by: `build.sh`, which looks for your home folder in the app.

**A test or drawing used your real settings.** `--picture` ran with them, so drawing a screen could change them. `Preferences.store` now gives every test switch an empty store.
Caught by: `check.sh`, and the Test settings flow.

**Pictures of the screens came out blurry.** `--picture` drew at the scale of the Mac's display, so a plain external monitor gave half the pixels. A bigger bitmap alone only enlarges the text, because SwiftUI takes its scale from the window. `SharpWindow` says 2.
Caught by: nothing. Zoom in on the text.

**A test of the tray met the Beaky that was open.** The app and its helper find each other by a fixed name, so two copies share one tray. `scripts/build.sh --test` makes a copy with names of its own, and `--traytest` refuses to run in any other. The released app has no switch for this, since that would be a second way to a tray.
Caught by: `--traytest` itself.

**The agent's command dies with "Abort trap" inside an agent's own sandbox.**
macOS can't start a sandboxed program inside another sandbox, and Claude Code and Codex may run commands in one. The private clipboard is out of reach there too, so a command without a sandbox of its own would not help. The skill tells the agent to run it outside. Claude Code can also leave out a command by name (`sandbox.excludedCommands`), but not one that takes its text from `<<`, which `give` does. In the scenario, `doorway` passes the calls on to the real command outside.
Caught by: nothing.

**A sandboxed app can write in the real home folder, but only in the places its signature names.** A path with a slash at its end is a folder and all in it. Without one it is only that folder itself, which is enough to make it. So Beaky can make `~/.agents/skills` and not see what else is there.
Caught by: `check.sh`, for the list. `--selftest` tries it.

**A log with a key in it counts as a secret, all of it.** So it can't go on the tray until you press "Not a secret". The tray still takes the key out then.
Caught by: the scenario `tray-fix`.

**A version without its tag would be released a second time.** `ship.sh` knows what is out only from the tags. Of the versions published by hand, only 2.2 and 2.2.1 have one, so it would have made another 2.4, which no copy of 2.4 takes for an update. It now sets the tag itself.
Caught by: nothing for versions published by hand. Compare `git tag` with the releases on GitHub.

**A release could put a private email address on a public page.** The script commits with whatever address this Mac's git has.
Caught by: `ship.conf`, which stops before the first commit.

**An old tray helper was built into a new version.** Its version number is inside it, put there by the linker, and the build tool doesn't notice when only `Tray-Info.plist` changed. After `build.sh`, `ship.sh` raised the number to 2.6.0 and got one half with 2.5.0. `codesign` then said "invalid Info.plist". `build.sh` now links the helper anew each time.
Caught by: `build.sh`, which looks for the number in each half.

## Saved data

**A new field can make the whole history unreadable.**
Swift's generated decoder ignores default values, so `var pinned = false` still fails on a file without `pinned`. One failure sets the whole history aside. `Clip` reads its fields itself, and new ones need a fallback.
Caught by: `SavedDataTests`, with files written by version 0.5.

**A copy you said was not a secret vanished.**
Copying it again made it a secret again, and it was gone a minute later, even from the nest. Your answer is now saved with the copy.
Caught by: `SecretPromiseTests`, and the Not a secret flow.

**Forgetting only happened in memory.**
A copy past its time stayed in the encrypted file until the next change. Whatever forgets a copy must also call `changed()`.
Caught by: nothing.

**A save that failed said nothing, and could take pictures with it.**
`try?` in `Vault` hid a full disk. Beaky then also deleted the pictures that only the old file on disk still named. `Vault.save` now says whether it worked, deletes only after that, and Beaky tries again each minute.
Caught by: the flows called A history that can't be saved and Pictures and a failed save.

**Going back to an older Beaky drops what it doesn't know.**
It opens a newer history and keeps every copy, but saves it without the new fields. After 2.3 has saved, the names are gone. So a new field must never be the only thing that keeps a copy: naming one also pins it, which old versions understand.
Caught by: `NameTests`, for the pin. Reading a new file with old code was tried by hand, with 2.3.

## Behavior

**A secret was safe in Beaky and plain on the clipboard.**
Every app can read the Mac's own clipboard, whatever Beaky does with its copy. Beaky marks a secret private there, or takes it off in strict mode. Anything that writes the clipboard while a secret is on it, such as a test paste, must put it back guarded, or it is never wiped.
Caught by: the Secrets on the clipboard, Strict mode and Quitting flows. Nothing stops an app that reads the clipboard in the quarter second before Beaky looks.

**Marking a copy meant writing it again.**
macOS can only limit a copy to this Mac when it is written, so Beaky writes back everything that was there, in the same order. Pictures of it are left out, since fetching them can be slow.
Caught by: the Secrets on the clipboard flow, for styled text.

**In full screen, Beaky spoke on the wrong display.**
There the title bar is a window of its own, parked above the display, and it comes first in the list. macOS also still leaves room for the menu bar that is hidden.
Caught by: `PlacementTests`, for the title bar. For the room, only `--popuptest` in full screen, by reading where the bubble was.

**A rule must cover every way out.**
Pasting one risky command asked first, but pasting it with others or from a stack did not. All of them now go through `asksFirst`.
Caught by: the Risky command flow.

**Steps we gave for habits did not work.**
Only clean pastes count, so pasting the same thing three times offers nothing. Try the steps before giving them to someone.
Caught by: the Habits flow, for the feature. Nothing catches wrong instructions.

**The manual left out things that Beaky does.**
Nobody decided to skip them: the keys, most settings, the filters and "Not a secret" were each added without a thought for the manual. Nothing in it was tied to the app. Its words are now in BeakyCore, and tests compare them with the screens' source.
Caught by: `ManualTests`, for whatever has a name, a key or a flow. Nothing catches a sentence that is no longer true.

**Settings promised a weekly check that was switched off.**
The line about updates only knew whether this Beaky can update itself, not whether you want it to. Words about a setting must come from the setting.
Caught by: `NeedTests`, and the Updates switched off flow.

**Lines that said all was well looked like settings.**
"Encrypted" and "Allowed" could not be changed, and sat between things that could. Settings now shows such a thing only when it needs you.
Caught by: the What needs you flow. Nothing catches a new line like that.

**A note in Settings seemed to belong to the setting below it.**
Every line was the same distance apart, so nothing said which setting a note was about. Each setting is now one cell between two lines, with its note right under it.
Caught by: `InterfaceRulesTests`, for a note outside a cell.

**⌃ was read as Shift.** Not every keyboard shows the symbols. Write "Control Command V", or "Ctrl Cmd V" where space is tight. Symbols are only for the hint on a button, such as ⌘P.
Caught by: `ManualTests` in the manual, and `InterfaceRulesTests` on the screens.

**Beaky could be paused without the window saying so.**
Its line said it once, and the next thing it said took the place of that. In Quiet there is no line. Anything that stays true for a while needs a place of its own on the screen, not a line.
Caught by: `InterfaceRulesTests`, for the bar while paused. Nothing catches the next such thing.

**A calm line was shown when there was nothing to be calm about.**
For AI said "not the names" also when it had found none, just when a missed name matters most. Words about a result must come from the result.
Caught by: the For AI and back flow.

**The Undo at the bottom of the window seemed to stay for good.**
It had a minute, to leave time to notice a mistake. Nobody waits that long to see it go. It now has as long as news with a button.
Caught by: `NoteLineTests`, for anything that stays longer than 10 seconds.

**An empty filter answered as if a search had failed.**
One sentence covered every empty list. `EmptyList` now gets the reason.
Caught by: `EmptyListTests`.

**An Undo popped up beside the pointer while you were in Beaky's window.**
Every reply went to the pointer, because the first ones were about pastes, which close the window. A message belongs where the person is.
Caught by: the Answers in the window flow, and `InterfaceRulesTests` for a message that skips the rule.

**A text box from SwiftUI turned straight quotes curly.**
It follows the Mac's typing settings, which breaks JSON and commands. A button that changes its text also can't be taken back with Command Z. `PlainTextView` switches the typing help off, and `Editor` makes each change the way typing would.
Caught by: the flow called The box you edit in.

**The right-click menu of a text box can send words to the internet.**
macOS adds a web search, Look Up and more, and Writing Tools can use Apple's servers. That breaks what the Privacy page says. `PlainTextView` keeps only the usual editing and the spelling.
Caught by: the flow called The box you edit in. The older one-line fields still have the whole menu.

**A long copy opened with its first line against the edge of the box.**
When the scroll bar appears, the lines break anew and macOS scrolls to the cursor, but only as far as the words and not to the margin above them. `PlainTextView` takes the margin along. It shows on a Mac whose scroll bars are always there.
Caught by: the flow called The box you edit in.

**A spreadsheet column with empty rows froze Beaky for more than a second.**
A pattern such as `^\s*x` also matches line breaks and starts over at each empty line, and `a[^\n]*b` searches the rest of a line again from every `a`. Twice the text then takes four times as long, or eight. Use `[^\S\r\n]*` for the space at the start of a line, and `Pattern.follow` for things that come after each other.
The same goes for a loop that looks through everything found so far. For AI needed 28 seconds for 4,000 addresses.
Caught by: `SpeedTests`, for the checks that every copy goes through. Give a new check to it as well.

**A text check was quick enough on Linux and took 5 seconds on a Mac.**
Every `eyJ` in a word with dashes read the rest of the word again. The pattern was left out of one speed test instead of fixed, and only the Mac was slow enough to fail the other. A pattern that may start in the middle of what it reads now starts at the beginning of the word, once.
Caught by: `SpeedTests`, on both, with a text long enough to fail on Linux too.

**A risky command got past the warning when the copy was long enough.**
The check gave up at 100,000 letters, to stay quick, and didn't say so. It now reads whatever Beaky keeps.
Caught by: `GuardTests`.



**Clean made one line of a list.**
Links, rows of a spreadsheet and lines of a log are as long as each other, just like a paragraph cut by a page's width. A habit did it without showing you. Lines are now only joined when a sentence visibly goes on in small letters, and never when they look like entries of a list. When in doubt, leave them: a break too many is easy to see, and a lost one is not.
Caught by: `CleanTests`, with a list of each kind.

**A key in a risky command kept the warning away.**
A copy is either a secret or an ordinary one, and only ordinary ones were checked for risk. So a password in the link, real or not, was enough. Whatever a copy is, ask `PasteGuard` too. The warning shows it through `SecretDetector.readable`, which leaves out the key.
Caught by: `PastePlanTests`, and the Risky command with a password flow.

**A list of keys was kept in two places.**
For AI and the tray had a shorter one than `SecretDetector`, and that one gave up at 20,000 letters. So an agent could read a key in a long log. All of them now go through `SecretDetector.places`.
Caught by: `SecretPromiseTests`.

**A password stayed on the clipboard after "Forget all but pinned copies".**
It was only wiped while another secret was still in the list. Whatever forgets a copy now goes through `wipeForgotten`, at the latest a second later.
Caught by: the Pause and forget flow.

**The reminder to tidy up could take the place of a warning.**
It opened its screen whatever was there. Something that comes up by itself has to ask first whether Beaky's window is closed and the list is what it would show.
Caught by: the Reminder to tidy up flow.

**A key did something to a copy while you were typing.**
Beaky sees every key before the search box does, and the search box always has the keyboard. So Command Delete forgot a copy when you wanted to clear the words. A key that also means something in a text box asks `KeyRules` first, and one that removes something ignores being held down.
Caught by: `UndoTests`, and the Keys while you search flow. A new key that forgets to ask is caught by nothing.

**An Undo that was replaced by the next one could not be reached any more.**
There is room for one message, so of two copies forgotten quickly only the second came back. `offerUndo` now also puts every way back in `WaysBack`, for Command Z. Whatever makes a copy secret has to clear it, or an old way back returns the words as an ordinary copy.
Caught by: the Undoing with a key flow.

**Comparing two shortcuts crashed.**
Swift compares a `RawRepresentable` by its `rawValue`, even when it is a struct with fields of its own. The shortcut's `rawValue` compares shortcuts, so it never ended. Such a type needs its own `==` and `hash`.
Caught by: `ShortcutTests`.

**A warning offered to paste before there was a place to paste.**
It comes up when you copy, and you are then still in the app you copied from. So "Paste" pasted there or nowhere, and a secret was wiped all the same. A warning about a copy now only asks whether to keep it. What a button does depends on how the person got to it.
Caught by: the A warning when you copy flow. Nothing catches the next screen that comes by itself with a paste on it.

**"Gone" was said about a command that was still there.**
Copies pasted together are one text, and no copy in the list is equal to it. `asksFirst` now gets the parts.
Caught by: the A warning when you copy flow.
