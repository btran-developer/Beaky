import SwiftUI
import BeakyCore

private struct Padded<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { VStack(alignment: .leading, spacing: 11) { content }.padding(16) }
}

private struct Label2: View {
    let t: String
    init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.label).foregroundStyle(Color.soft) }
}

/// As tall as its content, up to a limit. Two in a row would otherwise share the height equally and cut the longer one.
private struct AtMost: Layout {
    let tall: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? size.width, height: min(size.height, tall))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Long copies scroll instead of pushing the buttons off the screen.
private struct Preview: View {
    let text: Text
    var edge = Color.rule
    var tall: CGFloat = 130
    var body: some View {
        Box(edge: edge) {
            AtMost(tall: tall) {
                ViewThatFits(in: .vertical) {
                    text.fixedSize(horizontal: false, vertical: true)
                    ScrollView { text.frame(maxWidth: .infinity, alignment: .leading) }
                }
            }
        }
    }
}

/// The first launch: the two things Beaky needs, one at a time, ending with a paste you can see.
struct SetupScreen: View {
    @EnvironmentObject var s: AppState
    @FocusState private var trying: Bool

    var body: some View {
        if s.misplaced { move } else { steps }
    }

    /// Opened from the download. Everything else waits until Beaky is where it can stay.
    @ViewBuilder private var move: some View {
        Head(title: "Put Beaky in Applications")
        Padded {
            words("You opened Beaky straight from its download. Move it first, so that macOS remembers what you allow and Beaky can update itself.")
            Bullets(items: ["Drag Beaky onto the Applications folder.", "Quit this one, then open Beaky from Applications."])
            HStack {
                Button("Quit Beaky") { NSApp.terminate(nil) }.big(.main).keyboardShortcut(.defaultAction)
                Button("Open Applications") { NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications")) }.big()
            }
        }
        Foot("Nothing is remembered yet.")
    }

    @ViewBuilder private var steps: some View {
        let step = s.setup ?? .tryIt
        Head(title: "Set up Beaky", note: step.place(historyAsked: s.historyAsked))
        Padded {
            switch step {
            case .history: history
            case .paste: paste
            case .tryIt: tryIt
            }
        }
        Foot(step == .tryIt ? "Everything else is optional and waits in Settings. The menu with three dots has a manual." : "Nothing you copy leaves this Mac.")
    }

    @ViewBuilder private var history: some View {
        Text("Keep your copies safe").font(.heading)
        words("Beaky encrypts your history and keeps the key in your Mac’s Keychain. If macOS asks, enter your Mac password and choose Always Allow.")
        switch s.safe {
        case .opening:
            HStack(spacing: 8) { ProgressView().controlSize(.small); words("Waiting for your answer to macOS. Its question may be behind another window.") }
        case .refused:
            words("macOS said no. Without the key, Beaky forgets everything when it quits.")
            HStack {
                Button("Try again") { s.openHistory() }.big(.main)
                Button("Go on without saving") { s.afterHistory() }.big()
            }
        default:
            Button("Keep my history") { s.openHistory() }.big(.main).keyboardShortcut(.defaultAction)
        }
    }

    @ViewBuilder private var paste: some View {
        Text("Let Beaky paste for you").font(.heading)
        if s.needsReopen {
            Label("Switched on", systemImage: "checkmark.circle.fill").font(.label).foregroundStyle(Color.teal)
            words("Beaky has to reopen once before macOS lets it paste. It comes straight back to the last step.")
            Button("Reopen Beaky") { s.reopen() }.big(.main)
        } else if s.sentToSettings {
            Bullets(items: s.pasteList.steps)
            if let comfort = s.pasteList.comfort { words(comfort) }
            HStack {
                Button("Reopen Beaky") { s.reopen() }.big(.main)
                Button("Open the list") { s.allowPasting() }.big()
            }
            skip
        } else {
            words("Beaky presses Command V in the app you were using. macOS asks you to allow this in System Settings, under \(s.pasteList.name).")
            Button("Allow pasting") { s.allowPasting() }.big(.main).keyboardShortcut(.defaultAction)
            skip
        }
    }

    @ViewBuilder private var tryIt: some View {
        if s.tryLanded == true {
            Label("Pasting works", systemImage: "checkmark.circle.fill").font(.heading).foregroundStyle(Color.teal)
        } else {
            Text("See it paste").font(.heading)
            words(s.tryLanded == false ? "That did not land. Try once more, or reopen Beaky." : "macOS allows it now. Click the button and watch Beaky fill in the box.")
        }
        TextField("Beaky will paste here", text: $s.tryText).textFieldStyle(.roundedBorder).focused($trying)
        if s.tryLanded == true {
            words("Open Beaky any time with \(s.shortcut.words).")
            Button("Start using Beaky") { s.finishSetup() }.big(.main).keyboardShortcut(.defaultAction)
        } else {
            HStack {
                Button("Paste a test") { trying = true; s.tryPaste() }.big(.main).keyboardShortcut(.defaultAction)
                if s.tryLanded == false { Button("Reopen Beaky") { s.reopen() }.big() }
            }
            if s.tryLanded == false { Button("Finish anyway") { s.finishSetup() }.buttonStyle(WordButton()) }
        }
    }

    private var skip: some View {
        Button("Skip, I will press Command V myself") { s.skipPasting() }.buttonStyle(WordButton())
    }

    private func words(_ t: String) -> some View { Text(t).font(.main).fixedSize(horizontal: false, vertical: true) }
}

struct CleanScreen: View {
    @EnvironmentObject var s: AppState
    let clip: Clip, result: Cleaned
    var body: some View {
        Head(title: "Clean", help: .clean, back: s.home)
        FirstTime(page: .clean, text: "Clean takes off what sticks to a copy. Use it three times in a row between the same two apps, and Beaky offers to always do it.")
        Padded {
            Label2("As copied")
            Preview(text: Text(clip.text.prefix(3_000)).font(.main))
            Label2("As it will paste")
            Preview(text: Text(result.text.prefix(3_000)).font(.main), edge: .teal)
            Bullets(items: result.changes)
            HStack {
                Button("\(s.pasteWord) it clean") { s.paste(plain: result.text, from: clip) }.big(.main).keyboardShortcut(.defaultAction)
                Button(s.canPaste ? "Paste as copied" : "Copy the original") { s.paste(clip, asCopied: true) }.big()
            }
        }
    }
}

struct GatherScreen: View {
    @EnvironmentObject var s: AppState
    var body: some View {
        let g = s.gathering ?? Gathering()
        Head(title: "Paste in order", note: "\(g.next) of \(g.items.count) pasted", help: .order) { s.endGathering() }
        if g.items.isEmpty {
            Padded { Text("Copy things in any app. Each one lands here, in order.").font(.main).foregroundStyle(Color.soft) }
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(g.items.enumerated()), id: \.element.id) { i, c in
                        HStack(spacing: 11) {
                            Text("\(i + 1)").font(.label).frame(width: 26, height: 26)
                                .background(i < g.next ? Color.white : .ink, in: Circle()).overlay(Circle().stroke(Color.ink))
                                .foregroundStyle(i < g.next ? Color.ink : .white)
                            Text(c.title).font(.main).lineLimit(1)
                            Spacer(minLength: 0)
                            Text(i < g.next ? "Pasted" : i == g.next ? "Next" : "").font(.label)
                                .foregroundStyle(i == g.next ? Color.teal : .soft)
                            Button { s.gathering?.remove(c.id) } label: { Image(systemName: "xmark").font(.system(size: 10)).frame(width: 24, height: 24) }
                                .buttonStyle(BareButton()).help("Remove").accessibilityLabel("Remove")
                        }
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }
                    }
                }
            }
            .frame(height: min(CGFloat(g.items.count) * 45, 260))
            Padded {
                HStack {
                    Button("\(s.pasteWord) next") { s.pasteNextGathered() }.big(.main).keyboardShortcut(.defaultAction).help("Control Command N").disabled(g.current == nil)
                    Button("\(s.pasteWord) as a list") { s.paste(plain: g.asList) }.big()
                }
                Button("\(s.pasteWord) as a table row") { s.paste(plain: g.asRow) }.big()
            }
        }
        Foot("Copy everything in one trip, then press ⌃⌘N in each field. After the first paste, \(s.shortcut.rawValue) pastes the next one too. Secrets are left out.")
    }
}

struct CarefulScreen: View {
    @EnvironmentObject var s: AppState
    let text: String, risk: Risk, source: String?
    var body: some View {
        Head(title: "Check this command", note: source.map { "Copied from \($0)" } ?? "", help: .guards)
        Padded {
            Preview(text: Text(text.prefix(3_000)).font(.mono), edge: .warn)
            Text("What it does").font(.system(size: 14, weight: .semibold))
            Bullets(items: risk.reasons)
            Button("Do not paste, clear it") { s.clearRisky(text) }.big(.ink).keyboardShortcut(.defaultAction)
            HStack {
                Button("\(s.pasteWord), don’t run") { s.paste(plain: PasteGuard.withoutRunning(text)) }.big()
                Button("I trust this") { s.trust(text) }.big(.danger)
            }
        }
        Foot("Checked on this Mac with built-in rules. The command is never sent anywhere.")
    }
}

struct SwapScreen: View {
    @EnvironmentObject var s: AppState
    let alarm: SwapAlarm
    var body: some View {
        let c = Comparison(alarm.original.map { "\($0) " }.joined(), alarm.replacement.map { "\($0) " }.joined())
        Head(title: "\(alarm.kind.rawValue) swapped", note: "\(max(1, Int(alarm.secondsApart))) s after you copied", help: .guards)
        Padded {
            Label2("You copied")
            Preview(text: Marked.text(c.first, .new, spaced: true).font(.mono), edge: .teal)
            Label2("On your clipboard now")
            Preview(text: Marked.text(c.second, .old, spaced: true).font(.mono), edge: .warn)
            Text(why).font(.main).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Put mine back") { s.putMineBack(alarm) }.big(.main).keyboardShortcut(.defaultAction)
                Button("Keep the new one") { s.keepNew(alarm) }.big(.danger)
            }
        }
        Foot("Beaky sees the change, but cannot always tell which app made it.")
    }
    private var why: String {
        switch alarm.reason {
        case .nobodyTouchedAnything: "It changed without a key press or a click, so it was probably not you."
        case .tooFast: "It changed faster than anyone copies twice."
        case .lookalike: "The new one looks a lot like yours, which is a common trick."
        }
    }
}

enum Marked {
    /// Changed parts get a colored background.
    static func text(_ pieces: [Comparison.Piece], _ color: Color, spaced: Bool = false) -> Text {
        var out = AttributedString()
        for p in pieces {
            var a = AttributedString(spaced ? p.text.filterEveryOther() : p.text)
            if p.changed { a.backgroundColor = color; a.inlinePresentationIntent = .stronglyEmphasized }
            out += a
        }
        return Text(out)
    }
}

private extension String {
    /// Undoes the spaces added to compare character by character: a run of
    /// one space is a separator, while a real space arrives as three.
    func filterEveryOther() -> String {
        replacingOccurrences(of: "   ", with: "\u{1}").replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{1}", with: " ")
    }
}

struct CompareScreen: View {
    @EnvironmentObject var s: AppState
    let c: Comparison, a: Clip, b: Clip
    var body: some View {
        Head(title: "Spot the difference", note: c.changeCount == 1 ? "1 change" : "\(c.changeCount) changes", help: .compare, back: s.home)
        Padded {
            Label2("First copy" + (a.source.map { ", from \($0)" } ?? ""))
            Preview(text: Marked.text(c.first, .old).font(.main), tall: 170)
            Label2("Second copy" + (b.source.map { ", from \($0)" } ?? ""))
            Preview(text: Marked.text(c.second, .new).font(.main), tall: 170)
            HStack {
                Button("\(s.pasteWord) the changes") { s.paste(plain: c.summary.joined(separator: "\n")) }.big(.main).keyboardShortcut(.defaultAction).disabled(c.changeCount == 0)
                Button("Swap sides") { s.screen = .compare(Comparison(b.text, a.text), b, a) }.big()
            }
        }
        Foot("Copy one, copy the other, and Beaky lines them up.")
    }
}

struct StandInScreen: View {
    @EnvironmentObject var s: AppState
    let clip: Clip
    @State private var extra = ""
    var body: some View {
        let n = s.aiTable.swaps.count
        Head(title: "For AI", note: n == 1 ? "1 detail swapped" : "\(n) details swapped", help: .forAI, back: s.home)
        FirstTime(page: .forAI, text: "Paste this into a chatbot such as ChatGPT. When you copy its answer, Beaky puts the real details back.")
        Padded {
            Label2("What the AI sees. Yellow words are stand-ins, so anything private in plain text was missed.")
            Preview(text: Text(marked).font(.main), tall: 150)
            if n > 0 {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(s.aiTable.swaps) { w in
                            HStack {
                                Text(w.placeholder).font(.label).padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Color.gold, in: RoundedRectangle(cornerRadius: 5))
                                Text(w.original).font(.main).lineLimit(1)
                                Spacer(minLength: 0)
                                Button("Leave in") { s.leaveAlone.insert(w.original); s.redoStandIns(clip) }.buttonStyle(WordButton())
                            }
                        }
                    }
                }
                .frame(height: min(CGFloat(n) * 27, 110))
            }
            Label2("Did I miss something private, such as a company or project name?")
            HStack {
                TextField("Type a word to hide too", text: $extra).textFieldStyle(.roundedBorder).onSubmit(add)
                Button("Hide this too", action: add).little().disabled(extra.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Button("Copy for AI") { s.copyForAI() }.big(.main)
                // While a word is typed, Return hides that word instead.
                .keyboardShortcut(extra.isEmpty ? .defaultAction : nil)
        }
        Foot("The list of who is who never leaves this Mac. When you copy the AI's answer, the real details go back in by themselves.")
    }
    /// The stand-ins stand out, so a name left in plain text is easy to spot.
    private var marked: AttributedString {
        var a = AttributedString(String(s.aiText.prefix(6_000)))
        for w in s.aiTable.swaps {
            var from = a.startIndex
            while from < a.endIndex, let r = a[from...].range(of: w.placeholder) {
                a[r].backgroundColor = .gold
                from = r.upperBound
            }
        }
        return a
    }
    private func add() {
        let w = extra.trimmingCharacters(in: .whitespaces)
        guard !w.isEmpty else { return }
        s.leaveAlone.remove(w); s.alsoHide.append(w); extra = ""
        s.redoStandIns(clip)
    }
}

struct TidyScreen: View {
    @EnvironmentObject var s: AppState
    var body: some View {
        let keep = s.tidyRows.filter(\.keep).count
        Head(title: "Tidy today", note: "\(s.tidyRows.count) today", help: .nest, back: s.home)
        if !s.tidyRows.isEmpty {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach($s.tidyRows) { $r in
                        Button { r.keep.toggle() } label: {
                            HStack(spacing: 11) {
                                Ellipse().fill(r.keep ? Color.pebble : .white)
                                    .overlay(Ellipse().stroke(Color.ink, style: StrokeStyle(lineWidth: 1.6, dash: r.keep ? [] : [4, 3])))
                                    .frame(width: 27, height: 19)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.clip.title).font(.main).lineLimit(1)
                                    Text(r.clip.pasteCount == 0 ? "Never pasted" : r.clip.pasteCount == 1 ? "Pasted once" : "Pasted \(r.clip.pasteCount) times")
                                        .font(.small).foregroundStyle(Color.soft)
                                }
                                Spacer(minLength: 0)
                                Text(r.keep ? "Keep" : "Forget").font(.label).foregroundStyle(Color.teal)
                            }
                            .padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
                            .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }
                        }
                        .buttonStyle(BareButton(corner: 0))
                    }
                }
            }
            .frame(height: min(CGFloat(s.tidyRows.count) * 53, 270))
            Padded {
                Button("Keep \(keep), forget \(s.tidyRows.count - keep)") { s.finishTidy() }.big(.main)
                Button("Keep everything") { s.finishTidy(keepAll: true) }.big()
            }
        } else {
            Padded { Text("Everything from today is already sorted.").font(.main).foregroundStyle(Color.soft) }
        }
        Foot("Only today’s copies are listed. Kept things go in the nest. Beaky never tidies without asking.")
    }
}

struct SettingsScreen: View {
    @EnvironmentObject var s: AppState
    @State private var sure = false
    var body: some View {
        Head(title: "Settings", help: .settings, back: s.home)
        // It scrolls so that the window fits a small screen. A drawing shows all of it.
        if s.drawing { rows } else { ScrollView { rows }.frame(height: 540) }
        Foot("Beaky never sends your copies anywhere, and what it saves is encrypted.") {
            Button("How privacy works") { s.openManual(.privacy) }.buttonStyle(WordButton())
        }
    }
    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            needs
            row("Open Beaky with", note: s.shortcutHeard ? "Heard it. The shortcut works." : s.shortcutTaken ? "Another app is using this one. Pick a different shortcut."
                : "Press it now to test it.", color: s.shortcutHeard ? .teal : s.shortcutTaken ? .warn : .soft) {
                Picker($0, selection: $s.shortcut) { ForEach(Shortcut.allCases, id: \.self) { Text("\($0.words)  \($0.rawValue)") } }.fixedSize()
            }
            row("Open Beaky") {
                Picker($0, selection: $s.openAt) { ForEach(OpenAt.allCases, id: \.self) { Text($0.words) } }.fixedSize()
            }
            row("Quiet: hide Beaky and its lines") { Toggle($0, isOn: $s.quiet) }
            cell(note: "What Beaky may bring up while you work in another app.") {
                HStack {
                    Text("Tell me about"); Spacer()
                    Menu(s.silenced.summary) {
                        ForEach(News.allCases) { n in Toggle(n.name, isOn: Binding(get: { !s.silenced[n] }, set: { s.silenced[n] = !$0 })) }
                    }
                    // The switches below would come out gray inside a menu, and do nothing.
                    .toggleStyle(.automatic)
                    .fixedSize().hand().accessibilityLabel("Tell me about")
                }
            }
            row("Offer to tidy the day after 6 PM") { Toggle($0, isOn: $s.eveningTidy) }
            row("Open Beaky when you log in") { Toggle($0, isOn: Binding(get: { s.opensAtLogin }, set: { s.opensAtLogin = $0 })) }
            row("Forget copies after") {
                Picker($0, selection: $s.keepDays) {
                    Text("1 day").tag(1); Text("7 days").tag(7); Text("30 days").tag(30); Text("90 days").tag(90)
                }
                .fixedSize()
            }
            row("Only Beaky can paste secrets", note: "Takes a secret off the clipboard right after you copy it. Command\u{00A0}V alone won’t paste it.") { Toggle($0, isOn: $s.strict) }
            cell {
                HStack {
                    Text("Never keep copies from"); Spacer()
                    Menu("Add an app") {
                        ForEach(s.appsToIgnore) { a in Button(a.name) { s.ignore(a) } }
                        Text("Not listed? Open the app first.")
                    }
                    .fixedSize().hand()
                }
                leftAlone
            }
            kept
            updates
            HStack {
                if sure {
                    Button("Forget all but the nest") { s.forgetEverything() }.big(.danger)
                    Button("Cancel") { sure = false }.big()
                } else {
                    Button("Forget everything…") { sure = true }.big()
                }
            }
            .padding(.top, 14)
        }
        .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 16)
        .font(.main).toggleStyle(.switch).controlSize(.small)
    }
    @ViewBuilder private var updates: some View {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        if let u = s.updater {
            row("Keep Beaky up to date", note: s.updateNote) { Toggle($0, isOn: Binding(get: { u.isOn }, set: { u.isOn = $0; s.objectWillChange.send() })) }
            cell { HStack { Text("Version \(version)"); Spacer(); Button("Check now") { u.checkNow() }.little() } }
        } else {
            cell { HStack { Text("Version"); Spacer(); Text(version).foregroundStyle(Color.soft) } }
        }
    }
    @ViewBuilder private var leftAlone: some View {
        if !s.ignored.apps.isEmpty {
            boxed(s.ignored.apps) { a in
                Text(a.name).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("Remove") { s.stopIgnoring(a) }.buttonStyle(WordButton()).accessibilityLabel("Remove \(a.name)")
            }
        }
    }
    /// In a box, so the rows read as one list that belongs to the line above. Long words go on, on the next line.
    private func boxed<Item: Identifiable>(_ items: [Item], @ViewBuilder _ line: @escaping (Item) -> some View) -> some View {
        VStack(spacing: 0) {
            ForEach(items) { i in
                if i.id != items.first?.id { Color.rule.frame(height: 1) }
                HStack { line(i) }.padding(.horizontal, 12).padding(.vertical, 7)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.rule))
    }
    /// What only you can fix. While all is well there is nothing to show, since a line that never changes looks like a setting.
    @ViewBuilder private var needs: some View {
        let needs = s.needs
        if !needs.isEmpty {
            VStack(alignment: .leading, spacing: 9) {
                ForEach(needs, id: \.self) { n in
                    if n != needs.first { Divider() }
                    switch n {
                    case .allowPasting: need("Pasting for you is off", "Until you allow it, you press Command\u{00A0}V yourself.") { Button("Allow…") { s.allowPasting() }.little() }
                    case .reopen: need("Pasting for you is off", "Once you have switched it on, reopen Beaky.") { Button("Reopen Beaky") { s.reopen() }.little() }
                    case .answerKeychain: need("Waiting for the Keychain", "If macOS asks, choose Always Allow.") { EmptyView() }
                    case .allowHistory: need("History is not being saved", "Beaky can’t reach its key in the Keychain.") { Button("Allow…") { s.openHistory() }.little() }
                    }
                }
            }
            .padding(12).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.gold, lineWidth: 1.5))
            .padding(.top, 10).padding(.bottom, 4)
        }
    }
    private func need(_ what: String, _ why: String, @ViewBuilder _ fix: () -> some View) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(what)
                Text(why).font(.small).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            fix()
        }
    }
    @ViewBuilder private var kept: some View {
        if !s.habits.kept.isEmpty {
            cell {
                Text("Habits")
                boxed(s.habits.kept) { h in
                    Text(h.words).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Stop") { s.forgetHabit(h) }.buttonStyle(WordButton()).accessibilityLabel("Stop: \(h.words)")
                }
            }
        }
    }
    /// The label on the left and its control at the right edge.
    private func row(_ t: String, note: String? = nil, color: Color = .soft, @ViewBuilder _ control: (String) -> some View) -> some View {
        cell(note: note, color: color) { HStack { Text(t).accessibilityHidden(true); Spacer(); control(t).labelsHidden().hand() } }
    }
    /// One setting with all that belongs to it, between two lines, so its note can't be taken for the next one's.
    private func cell(note: String? = nil, color: Color = .soft, @ViewBuilder _ setting: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            VStack(alignment: .leading, spacing: 8) { setting() }
            if let note { Text(note).font(.small).foregroundStyle(color).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
        .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }
    }
}
