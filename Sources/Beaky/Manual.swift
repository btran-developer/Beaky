import AppKit
import SwiftUI

/// One page of the manual for each thing Beaky does. It ships inside the app, so it needs no internet.
enum ManualPage: String, CaseIterable, Identifiable {
    case start = "Start here", find = "Find a copy", clean = "Clean", habits = "Habits", forAI = "For AI", tray = "Agent tray"
    case pictures = "Pictures", order = "Paste in order", compare = "Spot the difference", rework = "Shorten and dates"
    case guards = "Warnings", nest = "Nest and tidy", privacy = "Privacy"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .start: "hand.wave"
        case .find: "magnifyingglass"
        case .clean: "sparkles"
        case .habits: "repeat"
        case .forAI: "bubble.left.and.text.bubble.right"
        case .tray: "tray"
        case .pictures: "photo"
        case .order: "list.number"
        case .compare: "arrow.left.arrow.right"
        case .rework: "text.badge.minus"
        case .guards: "exclamationmark.shield"
        case .nest: "pin"
        case .privacy: "lock"
        }
    }

    var mood: Mood {
        switch self {
        case .find, .compare, .habits: .curious
        case .tray, .order, .pictures, .rework: .carry
        case .guards: .alarm
        case .privacy: .guarding
        case .nest: .pebble
        default: .perched
        }
    }

    /// What it is for, in a sentence or two.
    var what: String {
        switch self {
        case .start: "Beaky remembers what you copy, so you can paste something from earlier without going back for it."
        case .find: "You don’t need the exact words. Type what you remember, such as where it came from or when."
        case .clean: "Pastes without the bits that stick to a copy: odd fonts, tracking codes in links and lines broken in the wrong places."
        case .habits: "When you keep cleaning copies between the same two apps, Beaky offers to do it for you every time."
        case .forAI: "For chatbots that you paste into, such as ChatGPT. Beaky swaps private details for stand-ins, and puts the real ones back when you copy the answer."
        case .tray: "For coding agents that run on your Mac, such as Claude Code. The agent reads the copies you put on the tray by itself. Beaky shares nothing else with it."
        case .pictures: "Beaky keeps pictures too, and reads the words in them so that you can search for them."
        case .order: "Copy several things in one trip, then paste them one after another. Handy for filling in a form."
        case .compare: "Shows what changed between your last two copies."
        case .rework: "Uses the AI built into macOS to shorten a copy or list the dates in it. It works without the internet, on Macs with Apple Intelligence switched on."
        case .guards: "Beaky speaks up when something you copied could hurt you."
        case .nest: "Pinned copies stay in the nest until you take them out. Everything else is forgotten after a while."
        case .privacy: "Beaky never sends your copies anywhere. There is no account and no cloud, and macOS blocks Beaky from the internet. The one exception is a separate helper that looks for a new version."
        }
    }

    func steps(_ keys: String) -> [String] {
        switch self {
        case .start: ["Copy something as usual, with Command C.", "Click where you want to paste, then press \(keys).", "Pick a copy with the arrow keys or the mouse, then press Return."]
        case .find: ["Press \(keys).", "Type a word from the copy, or describe it."]
        case .clean: ["Press \(keys) and pick a copy.", "Press Shift Return, or click Clean.", "If the words change, Beaky shows you first. If only the fonts go, it pastes right away."]
        case .habits: ["Copy something in one app, such as Safari.", "In another app, such as Notes, open Beaky and use Clean.",
                       "Do that three times in a row with the same two apps and the same kind of copy, such as text or links. Beaky then asks whether to always do it.",
                       "To stop a habit, open Settings and click Stop."]
        case .forAI: ["Press \(keys), pick a copy and click For AI.", "Look for anything private that is still there. Type it in the box to hide it too.",
                      "Click Copy for AI, and paste it into the chatbot.", "Copy the answer within an hour. The real details go back in by themselves."]
        case .tray: ["Open the menu with three dots, choose Agent tray, and connect your agent once.", "Right-click a copy and choose Put on the agent tray.",
                     "Ask your agent to look at your Beaky tray.", "The tray closes after an hour, or when you close it."]
        case .pictures: ["Copy a picture, or open Beaky and drag one onto it.", "To find it later, search for words that are in the picture.",
                         "To send screenshots here, press Shift Command 5, click Options and choose Clipboard."]
        case .order: ["Open the menu with three dots and choose Paste in order.", "Copy each thing, in order.", "Click in each field and press Control Command N."]
        case .compare: ["Copy the first text, then the second.", "Open the menu with three dots and choose Spot the difference."]
        case .rework: ["Right-click a copy and choose Shorten or List the dates.", "Check the result before you use it. The AI can leave things out, and Beaky’s warning does not catch everything."]
        case .guards: ["Swapped: an IBAN, a UK account number or a crypto wallet address changed right after you copied it. Other kinds of account number are not checked.", "Risky command: a command you copied could harm your Mac.",
                       "Secret: a password or key. Beaky keeps it for a minute, never saves it, and forgets it once pasted.",
                       "Missed one? A short password can look like ordinary text. Right-click it and choose This is a secret. Beaky then takes it off the clipboard and hides it.",
                       "Until a secret is pasted or its minute is up, Command V still pastes it and other apps could read it. To take secrets off the clipboard right away, open Settings and switch on Only Beaky can paste secrets."]
        case .nest: ["Pick a copy and press Command P to pin it.", "In Settings, choose how long to keep the rest. Beaky keeps up to 500 of them.", "To sort the day’s copies, open the menu with three dots and choose Tidy today."]
        case .privacy: ["Your history is encrypted. The key is in your Mac’s Keychain.",
                        "Once a week the helper asks GitHub for a new version. GitHub sees your internet address, as with any website, and nothing you copied. You can switch it off in Settings.", "Copies that password managers mark as private are never kept.",
                        "To leave an app alone, right-click a copy from it and choose Never keep copies from it, or add it in Settings. Beaky then doesn’t guard those copies either.",
                        "To stop for a while, right-click Beaky in the menu bar and choose Pause remembering. Secrets you copy meanwhile are not guarded.", "While the agent tray is open, other apps on this Mac could read what is on it. A cloud agent sends what it reads to its own provider."]
        }
    }

    /// Something to try it with, and what to do with it.
    var example: (text: String, then: String)? {
        switch self {
        case .find: ("The plumber comes on Thursday at 9, his number is 555 0142", "Copy this, open Beaky and type “plumber”.")
        case .clean: ("https://harbour.example/plan?utm_source=news&utm_id=88213", "Copy this and use Clean. The tracking part of the link goes.")
        case .forAI: ("Dana Okafor at dana@harbour.example was charged twice for order PO 20418. Write a short apology.", "Copy this and click For AI to see what gets hidden.")
        case .tray: ("TypeError: user.plan is undefined at line 4", "Put this on the tray, then ask your agent: “What is on my Beaky tray?”")
        case .compare: ("Payment is due within 45 days of the invoice date.", "Copy this, change 45 to 30 in Notes, copy that, and compare them.")
        case .rework: ("The review moved to Tuesday 5 January at 2:30 PM. Slides are due Monday 4 January by noon.", "Copy this, right-click it in Beaky and choose List the dates.")
        default: nil
        }
    }
}

struct ManualView: View {
    @EnvironmentObject var s: AppState
    @State private var copied = false

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(ManualPage.allCases) { p in
                        Button { s.manualPage = p } label: {
                            HStack(spacing: 7) { Image(systemName: p.symbol).frame(width: 20); Text(p.rawValue).lineLimit(1) }
                                .font(.system(size: 13, weight: s.manualPage == p ? .semibold : .regular))
                                .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading).padding(.horizontal, 9)
                                .background(s.manualPage == p ? Color.picked : .clear, in: RoundedRectangle(cornerRadius: 7)).contentShape(Rectangle())
                        }
                        .buttonStyle(BareButton(corner: 7)).accessibilityAddTraits(s.manualPage == p ? .isSelected : [])
                    }
                }
                .padding(10)
            }
            .frame(width: 194).background(Color.pale)
            Color.rule.frame(width: 1)
            ScrollView { page(s.manualPage).padding(24).frame(maxWidth: .infinity, alignment: .leading) }.id(s.manualPage)
        }
        .frame(width: 660, height: 480)
        .background(.white).foregroundStyle(Color.ink).tint(.teal).environment(\.colorScheme, .light)
        .onChange(of: s.manualPage) { copied = false }
    }

    private func page(_ p: ManualPage) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                if !s.quiet { Image(nsImage: Art.beaky(p.mood)).resizable().scaledToFit().frame(width: 58, height: 58).accessibilityHidden(true) }
                Text(p.rawValue).font(.system(size: 23, weight: .bold, design: .rounded))
            }
            Text(p.what).font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 9) {
                ForEach(Array(p.steps(s.shortcut.words).enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        // Warnings and privacy are facts, not steps to follow in order.
                        Text(p == .guards || p == .privacy ? "•" : "\(i + 1).").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.teal).frame(width: 18, alignment: .trailing)
                        Text(step).font(.main).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let e = p.example {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Try it").font(.label).foregroundStyle(Color.soft)
                    Text(e.text).font(.mono).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Button(copied ? "Copied" : "Copy this") { copied = true; s.copyExample(e.text) }.big(.main, fill: false)
                        Text(e.then).font(.small).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Color.pale, in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}

extension AppState {
    /// Goes onto the clipboard like a copy from any other app, so the example behaves as a real one would.
    func copyExample(_ text: String) {
        clipboard.board.clearContents()
        clipboard.board.setString(text, forType: .string)
    }
}

/// A line of explanation the first time you open a screen. It is gone the next time.
struct FirstTime: View {
    @EnvironmentObject var s: AppState
    let page: ManualPage, text: String
    @State private var show = false
    var body: some View {
        // Not a Group: while that is empty, it never appears, so the line would never show.
        VStack(spacing: 0) {
            if show {
                Text(text).font(.small).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 9).background(Color.gold.opacity(0.18))
            }
        }
        .onAppear {
            if s.drawing { show = true; return }
            guard !s.seen.contains(page.rawValue + ",") else { return }
            show = true
            s.seen += page.rawValue + ","
        }
    }
}
