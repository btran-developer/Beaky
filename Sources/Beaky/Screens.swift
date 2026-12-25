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

struct CleanScreen: View {
    @EnvironmentObject var s: AppState
    let clip: Clip, result: Cleaned
    var body: some View {
        Head(title: "Clean paste", back: s.home)
        Padded {
            Label2("As copied")
            Preview(text: Text(clip.text.prefix(3_000)).font(.main))
            Label2("As it will paste")
            Preview(text: Text(result.text.prefix(3_000)).font(.main), edge: .teal)
            Bullets(items: result.changes)
            HStack {
                Button("\(s.pasteWord) it clean") { s.paste(plain: result.text, from: clip) }.big(.main)
                Button(s.canPaste ? "Paste as copied" : "Copy the original") { s.paste(clip) }.big()
            }
        }
    }
}

struct GatherScreen: View {
    @EnvironmentObject var s: AppState
    var body: some View {
        let g = s.gathering ?? Gathering()
        Head(title: "Gathering", note: "\(g.next) of \(g.items.count) pasted") { s.endGathering() }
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
                            Button { s.gathering?.remove(c.id) } label: { Image(systemName: "xmark").font(.system(size: 10)) }
                                .buttonStyle(.plain).accessibilityLabel("Remove")
                        }
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }
                    }
                }
            }
            .frame(height: min(CGFloat(g.items.count) * 45, 260))
            Padded {
                HStack {
                    Button("\(s.pasteWord) next") { s.pasteNextGathered() }.big(.main).help("Control Command N").disabled(g.current == nil)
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
        Head(title: "Check this command", note: source.map { "Copied from \($0)" } ?? "")
        Padded {
            Preview(text: Text(text.prefix(3_000)).font(.mono), edge: .warn)
            Text("What it does").font(.system(size: 14, weight: .semibold))
            Bullets(items: risk.reasons)
            Button("Do not paste, clear it") { s.clearRisky(text) }.big(.ink)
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
        Head(title: "\(alarm.kind.rawValue) swapped", note: "\(max(1, Int(alarm.secondsApart))) s after you copied")
        Padded {
            Label2("You copied")
            Preview(text: Marked.text(c.first, .new, spaced: true).font(.mono), edge: .teal)
            Label2("On your clipboard now")
            Preview(text: Marked.text(c.second, .old, spaced: true).font(.mono), edge: .warn)
            Text(why).font(.main).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Put mine back") { s.putMineBack(alarm) }.big(.main)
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
        Head(title: "Spot the difference", note: c.changeCount == 1 ? "1 change" : "\(c.changeCount) changes", back: s.home)
        Padded {
            Label2("First copy" + (a.source.map { ", from \($0)" } ?? ""))
            Preview(text: Marked.text(c.first, .old).font(.main), tall: 170)
            Label2("Second copy" + (b.source.map { ", from \($0)" } ?? ""))
            Preview(text: Marked.text(c.second, .new).font(.main), tall: 170)
            HStack {
                Button("\(s.pasteWord) the changes") { s.paste(plain: c.summary.joined(separator: "\n")) }.big(.main).disabled(c.changeCount == 0)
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
        Head(title: "Copy for AI", note: n == 1 ? "1 detail swapped" : "\(n) details swapped", back: s.home)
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
                                Button("Leave in") { s.leaveAlone.insert(w.original); s.redoStandIns(clip) }.buttonStyle(.link).font(.small).foregroundStyle(Color.teal)
                            }
                        }
                    }
                }
                .frame(height: min(CGFloat(n) * 27, 110))
            }
            Label2("Did I miss something private, such as a company or project name?")
            HStack {
                TextField("Type a word to hide too", text: $extra).textFieldStyle(.roundedBorder).onSubmit(add)
                Button("Hide this too", action: add).disabled(extra.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Button("Copy for AI") { s.copyForAI() }.big(.main)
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
        Head(title: "Evening tidy", note: "\(s.tidyRows.count) today", back: s.home)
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
                        .buttonStyle(.plain)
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
        Head(title: "Settings", back: s.home)
        Padded {
            row("Open Beaky with") {
                Picker($0, selection: $s.shortcut) { ForEach(Shortcut.allCases, id: \.self) { Text("\($0.words)  \($0.rawValue)") } }.fixedSize()
            }
            Text(s.shortcutHeard ? "Heard it. The shortcut works." : s.shortcutTaken ? "Another app is using this one. Pick a different shortcut."
                 : "Press it now to test it.")
                .font(.small).foregroundStyle(s.shortcutHeard ? Color.teal : s.shortcutTaken ? .warn : .soft)
            row("Open Beaky") {
                Picker($0, selection: $s.openAt) { ForEach(OpenAt.allCases, id: \.self) { Text($0.words) } }.fixedSize()
            }
            row("Quiet: hide Beaky and its lines") { Toggle($0, isOn: $s.quiet) }
            row("Offer an evening tidy after 6 PM") { Toggle($0, isOn: $s.eveningTidy) }
            row("Open Beaky when you log in") { Toggle($0, isOn: Binding(get: { s.opensAtLogin }, set: { s.opensAtLogin = $0 })) }
            row("Forget copies after") {
                Picker($0, selection: $s.keepDays) {
                    Text("1 day").tag(1); Text("7 days").tag(7); Text("30 days").tag(30); Text("90 days").tag(90)
                }
                .fixedSize()
            }
            Divider()
            HStack {
                Text("Pasting for you"); Spacer()
                if s.canPaste { Text("Allowed").foregroundStyle(Color.teal) } else if s.needsReopen || s.sentToSettings { Button("Reopen Beaky") { s.reopen() } }
                else { Button("Allow…") { s.allowPasting() } }
            }
            HStack {
                Text("Saved history"); Spacer()
                Text(s.vault.canSave ? "Encrypted" : "Off, no Keychain access").foregroundStyle(s.vault.canSave ? Color.teal : .warn)
            }
            HStack { Text("Internet"); Spacer(); Text("Blocked by macOS").foregroundStyle(Color.teal) }
            Divider()
            if sure {
                HStack {
                    Button("Forget all but the nest") { s.forgetEverything() }.big(.danger)
                    Button("Cancel") { sure = false }.big()
                }
            } else {
                Button("Forget everything…") { sure = true }.big()
            }
        }
        .font(.main).toggleStyle(.switch).controlSize(.small)
        Foot("The weekly update check is not in this test build, so it makes no connections at all.")
    }
    /// The label on the left and its control at the right edge, like the rows below.
    private func row(_ t: String, @ViewBuilder _ control: (String) -> some View) -> some View {
        HStack { Text(t).accessibilityHidden(true); Spacer(); control(t).labelsHidden() }
    }
}
