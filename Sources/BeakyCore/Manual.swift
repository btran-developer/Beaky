import Foundation

/// The words of the manual, one page for each thing Beaky does. They ship inside the app, so it needs no internet.
///
/// `**Two stars**` mark a name that can be seen on screen, spelled just as it is there. `ManualTests` compares these names with
/// the app's screens in both directions, so a new button without a page fails, and so does a page about a button that is gone.
/// A line break ends a short lead, such as the kind of warning. It shows in bold above the rest, so a page of facts is easy to scan.
/// Numbers come from the rules themselves, so they can't drift.
public enum ManualPage: String, CaseIterable, Identifiable, Sendable {
    case start = "Start here", find = "Find a copy", clean = "Clean", edit = "Edit a copy", habits = "Habits", forAI = "For AI", tray = "Agent tray"
    case pictures = "Pictures", order = "Paste in order", compare = "Spot the difference", rework = "Shorten and dates"
    case guards = "Warnings", nest = "Pin and tidy", keys = "Keyboard", settings = "Settings", privacy = "Privacy"

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .start: "hand.wave"
        case .find: "magnifyingglass"
        case .clean: "sparkles"
        case .edit: "pencil"
        case .habits: "repeat"
        case .forAI: "bubble.left.and.text.bubble.right"
        case .tray: "tray"
        case .pictures: "photo"
        case .order: "list.number"
        case .compare: "arrow.left.arrow.right"
        case .rework: "text.badge.minus"
        case .guards: "exclamationmark.shield"
        case .nest: "pin"
        case .keys: "keyboard"
        case .settings: "gearshape"
        case .privacy: "lock"
        }
    }

    /// True when the page is steps to follow, and false when it is a list of facts.
    public var inOrder: Bool {
        switch self {
        case .guards, .keys, .settings, .privacy: false
        default: true
        }
    }

    /// What it is for, in a sentence or two.
    public var what: String {
        switch self {
        case .start: "Beaky remembers what you copy, so you can paste something from earlier without going back for it."
        case .find: "You don’t need the exact words. Type what you remember, such as where it came from or when."
        case .clean: "Pastes without the bits that stick to a copy: odd fonts, tracking codes in links and lines broken in the wrong places."
        case .edit: "Fix a typo, change the capitals or tidy up JSON before you paste, instead of pasting first and fixing it there."
        case .habits: "When you keep cleaning copies between the same two apps, Beaky offers to do it for you every time."
        case .forAI: "For chatbots that you paste into, such as ChatGPT. Beaky swaps private details for stand-ins, and puts the real ones back when you copy the answer."
        case .tray: "For coding agents that run on your Mac, such as Claude Code. The agent reads the copies you put on the tray by itself, and can answer questions about Beaky from this manual. Beaky shares nothing else with it."
        case .pictures: "Beaky keeps pictures too, and reads the words in them so that you can search for them."
        case .order: "Copy several things in one trip, then paste them one after another. Handy for filling in a form."
        case .compare: "Shows what changed between your last two copies."
        case .rework: "Uses the AI built into macOS to shorten a copy or list the dates in it. It works without the internet, on Macs with macOS 26 or later and Apple Intelligence switched on."
        case .guards: "Beaky speaks up when something you copied could hurt you."
        case .nest: "Pinned copies stay in the nest until you take them out. Everything else is forgotten after a while."
        case .keys: "What the keys do while Beaky’s window is open."
        case .settings: "Everything in here is optional. Open the menu with three dots and choose **Settings**, or press Command with the comma key. Right-clicking Beaky in the menu bar has it too."
        case .privacy: "Beaky never sends your copies anywhere. There is no account and no cloud, and macOS blocks Beaky from the internet. The one exception is a separate helper that looks for a new version."
        }
    }

    /// `keys` is the chosen shortcut in words, such as "Control Command V".
    public func steps(_ keys: String) -> [String] {
        switch self {
        case .start: ["Copy something as usual, with Command C.", "Click where you want to paste, then press \(keys) or click Beaky in the menu bar.",
                      "Pick a copy with the arrow keys or the mouse, then press Return. A double-click pastes too. It goes where your cursor is, and a line above the buttons names the app.",
                      "To do more with a copy, right-click it, or pick it and click its three dots, **More for this copy**. The question mark on a screen opens its page in this manual.",
                      "Rather ask? A coding agent such as Claude Code can look things up in this manual for you. The page “\(ManualPage.tray.rawValue)” says how."]
        case .find: ["Press \(keys).", "Type a word from the copy, or describe it, such as “the address from Mail last week”.",
                     "A copy that you gave a name comes first when you type that name.",
                     "To see only some copies, click **Links**, **Images**, **Code** or **Pinned**. **All** brings the rest back."]
        case .clean: ["Press \(keys) and pick a copy.", "Press Shift Return, or click **Clean**. The button says **Clean link** or **Fix lines** when Beaky has spotted what to clean.",
                      "If the words change, Beaky shows you first, and **Paste as copied** leaves them alone. If only the fonts go, it pastes right away."]
        case .edit: ["Pick a copy and press Command E, or click the pencil on it. Right-clicking it and choosing **Edit…** does the same.",
                     "Change the text. A red line marks a word that may be misspelled, and a right-click on it suggests others.",
                     "For the capitals, open **Capitals** and choose **\(Capitals.sentence.rawValue)**, **\(Capitals.title.rawValue)**, **\(Capitals.upper.rawValue)** or **\(Capitals.lower.rawValue)**. Select a part first to change only that. Web and email addresses stay as they are.",
                     "When the text starts like JSON, **Tidy JSON** puts each thing on a line of its own. Names, numbers and their order don’t change. If something is wrong in it, Beaky says what, and selects the place.",
                     "Click **Paste**, or press Command Return. The first copy stays as it was, and the edited one is added to your list. To change the copy itself, click **Save**, or press Command S. For \(span(Note.undoFor)), **Undo** brings the old one back.",
                     "Command Z takes back a change while you type. Escape leaves without saving. Secrets and pictures can’t be edited."]
        case .habits: ["Copy something in one app, such as Safari.", "In another app, such as Notes, open Beaky and use **Clean**.",
                       "Do that \(Habits.enough) times in a row with the same two apps and the same kind of copy, such as text or links. Beaky then asks whether to always do it.",
                       "To stop a habit, open **Settings** and click **Stop**. Command Z takes that back."]
        case .forAI: ["Press \(keys), pick a copy and click **For AI**.", "Look for anything private that is still there. Type it in the box and click **Hide**. When Beaky finds nothing at all, read the whole copy once, since it can miss names. For a detail the AI may see, click **Leave in**.",
                      "Click **Copy for AI**, and paste it into the chatbot.",
                      "Copy the answer within \(span(Answers.putBackFor)). The real details go back in by themselves. To keep the stand-ins, click **Undo** when Beaky says so."]
        case .tray: ["Open the menu with three dots and choose **Agent tray**. Click **Connect** there once. From their next session on, agents such as Claude Code and Codex know how to use it.",
                     "Right-click a copy and choose **Put on the agent tray**.", "Ask your agent to look at your Beaky tray. You can also ask it to hand something back through Beaky.",
                     "If it hands something back, that is at the top of **Agent tray**. Click **Look at it** before you paste it.",
                     "The tray closes after \(span(Tray.openFor)), or when you click **Close the tray**.",
                     "If an agent says that it can’t reach Beaky, it may run its commands in a sandbox. Let it run this one outside of that. AI apps that can’t run commands on your Mac can’t use the tray.",
                     "You can also ask your agent about Beaky, such as “How do I fill in a form with Beaky?” or “Can Beaky clean up links?”. It looks that up in this manual. The tray can stay closed for that."]
        case .pictures: ["Copy a picture, or drag one onto Beaky’s window or its icon in the menu bar.", "To find it later, search for words that are in the picture.",
                         "To send screenshots here, press Shift Command 5, click **Options** and choose **Clipboard**."]
        case .order: ["Open the menu with three dots and choose **Paste in order**.", "Copy each thing, in order. Secrets and pictures are left out.", "Click in each field and press Command V. It pastes the next copy each time, until the last one or until you click **Done**. Without the paste permission, the button for the next one only copies it.",
                      "Already copied them? In the list, hold Command and click each one, then press Return for the first and Command V for each of the others.",
                      "The Back arrow and Escape keep your list, so you can look something up and choose **Paste in order** again to go on. Only **Done** ends it.",
                      "To paste them all at once, click **As a list** or **As a row**. A row fills cells next to each other in a spreadsheet."]
        case .compare: ["Copy the first text, then the second.", "Open the menu with three dots and choose **Spot the difference**."]
        case .rework: ["Right-click a copy and choose **Shorten** or **List the dates**.", "Check the result before you use it. The AI can leave things out, and Beaky’s warning does not catch everything."]
        case .guards: ["Swapped account\nAn IBAN, a UK account number or a crypto wallet address changed right after you copied it. Other kinds of account number are not checked. **Put mine back** returns the one you copied.",
                       "Risky command\nSomething in a command you copied could harm your Mac. When you copy one, you choose whether to keep it. Command V then still pastes it without asking, but Beaky asks again when you paste it from its window. There, **Paste, don’t run** pastes it so that you can read it before you press Return. If the command holds a password or key, the warning shows dots in its place. **Stop warning me** is for that one command, until Beaky quits.",
                       "Secret\nA password or key. Beaky keeps it for \(span(History().secretLife)), never saves it, and forgets it once pasted. If it is none, click **Not a secret**.",
                       "A secret that Beaky missed\nA short password can look like ordinary text. Right-click it and choose **This is a secret**. Beaky then takes it off the clipboard and hides it.",
                       "Secrets and other apps\nUntil a secret is pasted or its time is up, Command V still pastes it and other apps could read it. To take secrets off the clipboard right away, open **Settings** and switch on **Only Beaky can paste secrets**.",
                       "When a secret is taken off\nBeaky comes out from under the menu bar each time, and says how to paste it. To stop that, open **Settings** and switch off **Secrets taken off the clipboard** under **Tell me about**. Command V still won’t paste the secret."]
        case .nest: ["Pick a copy and press Command P, or click **Pin**. **Unpin** takes it out again.",
                     "To give a copy a name, such as “Home address”, press Command R, or right-click it and choose **Give it a name…**. Then click **Save the name**. That pins it too. The name shows above the copy in the list, and only the copy itself is pasted.",
                     "To call it something else, press Command R again, or right-click it and choose **Change the name…**. To go without, clear the box and click **Remove the name**. The copy stays.",
                     "In **Settings**, choose how long to keep the rest under **Forget copies after**. Beaky keeps up to \(History().limit) of them.",
                     "To sort the day’s copies, open the menu with three dots and choose **Tidy today**. Tick what to keep, and the big button says what goes. For \(span(Note.undoFor)), **Undo** brings it all back.",
                     "To be reminded of that, switch on **Reminder to tidy up** in **Settings**, and choose the time beside **Remind me from**. It comes once a day, at that time or as soon as there are \(History.worthTidying) copies to sort. It waits while Beaky’s window is open.",
                     "To clear out the rest at once, click **Forget all but pinned copies…** in **Settings**. Beaky says how many copies go, since this can’t be undone."]
        case .keys: ["Return pastes, and Shift Return cleans first.", "Command 1 to Command 9 paste by place in the list.", "Command P pins a copy, or takes it out of the nest.", "Command R gives a copy a name, or changes it.", "Command E opens a copy to edit. There, Command Return pastes it and Command S saves it.",
                     "Command Delete forgets a copy, one for each press. While there are words in the search box, it takes those away instead.",
                     "Command Z undoes the last thing you did with a copy, such as forgetting it, and pressed again the one before that. It goes back up to \(WaysBack.most) things and \(span(WaysBack.lasts)). **Undo** at the bottom of the window does the same, for \(span(Note.undoFor)). A forgotten secret never comes back.",
                     "Command and a click pick several copies, and Shift and a click pick all of them in between. Return then pastes them in order.",
                     "To paste without looking, press \(keys) and let go of only the last key. Tap that key to step down the list, and let go of the others to paste.",
                     "Escape goes back, and closes Beaky from the list. Command W closes it from anywhere.",
                     "Command F goes to the search box, and Command with the comma key opens Settings."]
        case .settings: ["Opening Beaky\nTo open it with other keys, click **Change…** beside **Shortcut** and press the keys you want: two or more, such as Control and Command, and a letter. Press them once more to test them. **Window opens** sets whether it comes up at the pointer or under the menu bar icon. **Start when you log in** saves you from starting it yourself. Settings stays open when you click in another app, until you go back or press Escape.",
                         "What Beaky says\nWhat you do in Beaky’s window is answered there. If you close it, an **Undo** still waits in it until its time is up. When there is something to tell you while you work, Beaky comes out from under the menu bar, on the display with the window you are using.",
                         "Choosing what it tells you\n**Tell me about** has **Secrets taken off the clipboard**, **Real details put back**, **A new habit** and **Something from an agent**. A tick means that it is on, and a click changes it. Without the second, there is no **Undo** when an AI’s answer gets its real details.",
                         "Without the penguin\n**Hide the penguin** is quiet mode. Everything else stays. Answers show at the bottom of the window, and the rest comes in a small note beside the pointer. One that is covered by another comes back after it.",
                         "Coding agents\n**Let them use the tray** has one button. **Connect** writes a small file named beaky among the skills in your home folder, which tells your agents about the tray and this manual. After an update, Beaky may ask you to click it once more. **Disconnect** takes it away again. If you change that file yourself, Beaky leaves it alone.",
                         "What needs you\nAnything that needs you is at the top of Settings until it is fixed. **Pasting for you is off** means that Beaky only copies and you have to press Command V. **History is not being saved** means that Beaky can’t reach its key in the Keychain, and forgets your copies when it quits. Click **Allow…** beside either one. When your Mac has no room left for it, the list says so too. Beaky then tries again each minute, and **Try again** does it right away.",
                         "New versions\n**Keep Beaky up to date** installs new versions by itself. **Check now** looks for one right away. Switched off, Beaky looks only when you click **Check now**."]
        case .privacy: ["Your history is encrypted. The key is in your Mac’s Keychain.",
                        "If your earlier copies can’t be opened, such as after the key was lost, the list says so. Beaky keeps their file and starts a new list. **OK** takes the message away.",
                        "Once a week the helper asks GitHub for a new version. GitHub sees your internet address, as with any website, and nothing you copied. To stop it, switch off **Keep Beaky up to date** in **Settings**.",
                        "Copies that password managers mark as private are never kept.",
                        "To leave an app alone, right-click a copy from it and choose **Never keep copies from** that app, or click **Add an app** in **Settings**. Beaky then doesn’t guard those copies either.",
                        "To stop for a while, right-click Beaky in the menu bar and choose **Pause remembering**. Secrets you copy meanwhile are not guarded. The list says so until you click **Resume**.",
                        "Agents reach only the tray, with a small command inside Beaky that has no internet access. In your home folder, macOS lets Beaky write only the file that tells them about it.",
                        "While the agent tray is open, other apps on this Mac could read what is on it. A cloud agent sends what it reads to its own provider."]
        }
    }

    /// Something to try it with, and what to do with it.
    public var example: (text: String, then: String)? {
        switch self {
        case .find: ("The plumber comes on Thursday at 9, his number is 555 0142", "Copy this, open Beaky and type “plumber”.")
        case .clean: ("https://harbour.example/plan?utm_source=news&utm_id=88213", "Copy this and use Clean. The tracking part of the link goes.")
        case .edit: (#"{"order":20418,"paid":true,"items":["lamp","desk"]}"#, "Copy this, open Beaky, press Command E and click Tidy JSON.")
        case .forAI: ("Dana Okafor at dana@harbour.example was charged twice for order PO 20418. Write a short apology.", "Copy this and click For AI to see what gets hidden.")
        case .tray: ("TypeError: user.plan is undefined at line 4", "Put this on the tray, then ask your agent: “What is on my Beaky tray?”")
        case .nest: ("14 Harbour Lane, Unit 3, Leeds", "Copy this, open Beaky and press Command R. Call it “Home address”, then type “home” in the list.")
        case .compare: ("Payment is due within 45 days of the invoice date.", "Copy this, change 45 to 30 in Notes, copy that, and compare them.")
        case .rework: ("The review moved to Tuesday 5 January at 2:30 PM. Slides are due Monday 4 January by noon.", "Copy this, right-click it in Beaky and choose List the dates.")
        default: nil
        }
    }
}

/// A length of time the way a person says it, such as "an hour".
public func span(_ seconds: TimeInterval) -> String {
    if seconds < 60 { return "\(Int(seconds)) seconds" }
    let minutes = Int((seconds / 60).rounded())
    if minutes == 1 { return "a minute" }
    if minutes == 60 { return "an hour" }
    return minutes % 60 == 0 ? "\(minutes / 60) hours" : "\(minutes) minutes"
}
