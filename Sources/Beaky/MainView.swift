import AppKit
import SwiftUI
import BeakyCore

struct RootView: View {
    @EnvironmentObject var s: AppState

    var body: some View {
        VStack(spacing: s.quiet ? 0 : -10) {
            if !s.quiet {
                HStack(alignment: .bottom, spacing: 10) {
                    Image(nsImage: Art.beaky(s.mood)).resizable().scaledToFit().frame(width: 84, height: 84)
                        .accessibilityLabel("Beaky the penguin")
                    Text(s.line).font(.title).foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true).padding(.bottom, 22)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10).zIndex(1)
            }
            VStack(spacing: 0) { content }
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: 0xA9BDC3)))
            // Below the rest, so nothing you may be about to click moves when it comes or goes.
            if let note = s.replies.up { ReplyBar(note: note).padding(.top, s.quiet ? 10 : 20) }
        }
        .overlay {
            if s.dropReady {
                Label("Drop a picture here", systemImage: "photo.badge.plus").font(.title).foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.sky.opacity(0.94), in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.teal, style: StrokeStyle(lineWidth: 2.5, dash: [8, 6])))
            }
        }
        .padding(14)
        .frame(width: 400)
        .background(Color.sky)
        .foregroundStyle(Color.ink)
        .tint(.teal)
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder private var content: some View {
        switch s.screen {
        case .list: ListScreen()
        case .setup: SetupScreen()
        case .tray: TrayScreen()
        case .reshape(let clip, let how, let result): ReshapeScreen(clip: clip, how: how, result: result)
        case .clean(let clip, let result): CleanScreen(clip: clip, result: result)
        case .gather: GatherScreen()
        case .careful(let text, let risk, let source): CarefulScreen(text: text, risk: risk, source: source)
        case .standIns(let clip): StandInScreen(clip: clip)
        case .swap(let alarm): SwapScreen(alarm: alarm)
        case .compare(let c, let a, let b): CompareScreen(c: c, a: a, b: b)
        case .tidy: TidyScreen()
        case .name(let clip): NameScreen(clip: clip)
        case .edit(let clip): EditScreen(clip: clip)
        case .settings: SettingsScreen()
        }
    }
}

/// Answers what you just did in Beaky, with an Undo when there is something to undo.
struct ReplyBar: View {
    @EnvironmentObject var s: AppState
    let note: Note

    var body: some View {
        HStack(spacing: 12) {
            Text(note.words).font(.system(size: 13, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let button = note.button, let act = note.act {
                Button(button) { s.nextReply(); act() }.buttonStyle(WordButton(color: .gold, font: .system(size: 13, weight: .bold)))
            }
        }
        .foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 40)
        .background(Color.ink, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
    }
}

struct ListScreen: View {
    @EnvironmentObject var s: AppState
    @FocusState private var searching: Bool

    var body: some View {
        let shown = s.shown, current = s.current
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("Search, or describe a copy", text: $s.query)
                    .textFieldStyle(.plain).font(.system(size: 15)).focused($searching)
                    .padding(.horizontal, 12).frame(height: 38)
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.edge))
                Menu {
                    Button("Spot the difference") { s.compareLastTwo() }
                    Button("Paste in order") { s.startGathering() }
                    Button("Tidy today") { s.openTidy() }
                    Button("Agent tray") { s.showTray() }
                    Divider()
                    Button(s.paused ? "Resume" : "Pause remembering") { s.paused.toggle() }
                    Button("Settings") { s.openSettings() }
                    Button("Manual") { s.openManual(.start) }
                    Divider()
                    Button("Quit Beaky") { NSApp.terminate(nil) }
                } label: { Image(systemName: "ellipsis.circle").font(.system(size: 18)) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width: 28, height: 28).hand().help("More").accessibilityLabel("More")
            }
            .padding(.horizontal, 16).padding(.top, 14)

            HStack(spacing: 6) {
                ForEach(ClipFilter.allCases, id: \.self) { f in
                    Button { s.filter = f } label: {
                        Text(f.rawValue).font(.system(size: 12.5, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .background(s.filter == f ? Color.ink : .pale, in: RoundedRectangle(cornerRadius: 8))
                            .foregroundStyle(s.filter == f ? Color.white : .ink).contentShape(Rectangle())
                    }
                    .buttonStyle(BareButton(corner: 8)).accessibilityAddTraits(s.filter == f ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }

            if s.paused {
                Notice {
                    Text("\(Text("Paused.").bold()) New copies are not remembered, and secrets are not guarded.").fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("Resume") { s.paused = false }.buttonStyle(WordButton())
                }
            }

            if s.unsaved {
                Notice {
                    Text("\(Text("History is not being saved.").bold()) Your Mac may be out of room. New copies are lost when Beaky quits.").fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("Try again") { s.trySaving() }.buttonStyle(WordButton())
                }
            }

            if s.startedOver {
                Notice {
                    Text("\(Text("Your earlier copies could not be opened.").bold()) Beaky kept their file and started a new list.").fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("OK") { s.startedOver = false }.buttonStyle(WordButton())
                }
            }

            if let h = s.habitOffer {
                Notice {
                    // Both names in full, however long, since they are what you say yes to.
                    Text("Always clean copies from \(Text(h.route.from).bold()) when pasting into \(Text(h.route.to).bold())?").fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("Yes") { s.answerHabit(true) }.buttonStyle(WordButton())
                    Button("No") { s.answerHabit(false) }.buttonStyle(WordButton(color: .ink))
                }
            }

            if s.guessing {
                Text("Nothing has those exact words. These are the closest.").font(.small).foregroundStyle(Color.soft)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 7).background(Color.pale)
            }

            if let tip = s.tip {
                Notice {
                    switch tip { case .compare: Text("Your last two copies look alike.") }
                    Spacer(minLength: 0)
                    Button("Spot the difference") { s.useTip() }
                        .buttonStyle(WordButton())
                    Button { s.dismissTip() } label: { Image(systemName: "xmark").font(.system(size: 10)).frame(width: 24, height: 24) }
                        .buttonStyle(BareButton()).help("Not now").accessibilityLabel("Not now")
                }
            }

            if shown.isEmpty {
                let empty = EmptyList(noCopies: s.history.clips.isEmpty, filter: s.filter, query: s.query, opening: s.safe == .opening, paused: s.paused, keys: s.shortcut.words)
                VStack(spacing: 6) {
                    Text(empty.title).font(.heading)
                    Text(empty.words).font(.main).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center).padding(.horizontal, 36).frame(maxWidth: .infinity).frame(height: 330)
            } else {
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(shown.enumerated()), id: \.element.id) { i, c in
                                ClipRow(clip: c, picked: c.id == current?.id, number: i < 9 ? i + 1 : nil).id(c.id)
                            }
                        }
                    }
                    .frame(height: 330)
                    // Back from another screen, such as naming, the copy you were at is in sight.
                    .onAppear { if let id = s.selected { reader.scrollTo(id) } }
                    .onChange(of: s.selected) { _, id in if let id { reader.scrollTo(id) } }
                }
            }

            if !s.canPaste && !s.pasteSkipped || s.justAllowed {
                PasteSetup().padding(.horizontal, 16).padding(.vertical, 12)
            }

            VStack(spacing: 8) {
                if current != nil { GoesTo() }
                if s.picks.count > 1 {
                    Text("\(s.picks.count) picked.\(s.canPaste ? " In order, Command V pastes each of the others." : "")")
                        .font(.small).foregroundStyle(Color.soft)
                    HStack(spacing: 8) {
                        Button("\(s.pasteWord) \(s.picks.count) in order") { s.pastePickedInOrder() }.big(.main)
                        Button("As a list") { s.pastePicked(asRow: false) }.big()
                        Button("As a row") { s.pastePicked(asRow: true) }.big()
                    }
                } else if let c = current, c.kind == .secret {
                    HStack(spacing: 8) {
                        Button(s.canPaste ? "Paste and forget" : "Copy for 10 s") { s.paste() }.big(.main)
                        Button("Forget it") { s.forget(c) }.big(.danger)
                        Button("Not a secret") { s.notSecret(c) }.big()
                    }
                } else {
                    let fits = current.flatMap { s.suggested(for: $0) }
                    HStack(spacing: 8) {
                        Button { s.paste() } label: { keyed(s.pasteWord, "↩") }.big(.main).help("As you copied it, unless you set a habit for this app")
                        // The key is left off a longer label so it fits.
                        Button { s.clean() } label: {
                            switch fits {
                            case .cleanLink: Text("Clean link")
                            case .fixLines: Text("Fix lines")
                            default: keyed("Clean", "⇧↩")
                            }
                        }
                        .big(fits == .cleanLink || fits == .fixLines ? .hint : .quiet).disabled(current?.kind == .image).help("Without odd fonts, tracking codes or broken lines")
                        Button("For AI") { s.openStandIns() }.big(fits == .forAI ? .hint : .quiet).disabled(current?.kind == .image).help("Hide private details before you paste into a chatbot")
                        Button { s.togglePin() } label: { keyed(current?.pinned == true ? "Unpin" : "Pin", "⌘P") }.big().help("Pinned copies stay until you unpin them")
                    }
                }
            }
            .disabled(current == nil)
            .padding(.horizontal, 16).padding(.vertical, 12).background(Color.pale)
        }
        .onAppear { searching = true }
        .onChange(of: s.finding) { searching = true }
    }

}

/// Shows that pasting works, or gets it working, right where you would notice it doesn't.
struct PasteSetup: View {
    @EnvironmentObject var s: AppState
    @FocusState private var trying: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if s.canPaste {
                if s.tryLanded == false {
                    Text("That did not land. Try once more, or reopen Beaky.").font(.label)
                } else {
                    Label(s.tryLanded == true ? "Pasting works" : "macOS allows pasting now", systemImage: "checkmark.circle.fill")
                        .font(.label).foregroundStyle(Color.teal)
                }
                HStack(spacing: 8) {
                    TextField("Beaky will paste here", text: $s.tryText).textFieldStyle(.roundedBorder).focused($trying)
                    Button("Try it") { trying = true; s.tryPaste() }.big(fill: false)
                    Button("Done") { s.justAllowed = false }.big(.main, fill: false)
                }
            } else if s.needsReopen {
                Text("Switched on. One step left").font(.label)
                Text("macOS only tells Beaky about it when Beaky starts.").font(.small).foregroundStyle(Color.soft)
                Button("Reopen Beaky") { s.reopen() }.big(.main, fill: false)
            } else {
                Text(s.pasteWasAllowed ? "macOS forgot that Beaky may paste" : "Let Beaky paste for you").font(.label)
                Text(s.sentToSettings
                     ? "In System Settings, add Beaky to \(s.pasteList.name) and allow it. If it is already there, remove it with the minus button first. Then reopen Beaky here."
                     : s.pasteWasAllowed
                     ? "This can happen after an update. In the list, select Beaky, click the minus button, then add it and switch it on again."
                     : "Beaky presses Command V in the app you were using. Until you allow it, Beaky copies and you press Command V yourself.")
                    .font(.small).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(s.sentToSettings || s.pasteAsked ? "Open System Settings" : "Allow pasting") { s.allowPasting() }
                        .big(s.sentToSettings ? .quiet : .main, fill: false)
                    if s.sentToSettings { Button("Reopen Beaky") { s.reopen() }.big(.main, fill: false) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        .background(.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(s.canPaste ? Color.teal : .gold, lineWidth: 1.5))
    }
}

struct ClipRow: View {
    @EnvironmentObject var s: AppState
    let clip: Clip
    let picked: Bool
    var number: Int?
    @State private var over = false

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: clip.kind.symbol).font(.system(size: 14, weight: .medium))
                .frame(width: 34, height: 34)
                .background(clip.kind == .secret ? Color.gold : .pale, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel(clip.kind.name)
            VStack(alignment: .leading, spacing: 2) {
                if clip.heading == clip.title { Text(clip.title).font(clip.kind == .code ? .mono : .main).lineLimit(1) }
                // You chose the name to know the copy by, so all of it shows.
                else { Text(clip.heading).font(.main.weight(.semibold)).fixedSize(horizontal: false, vertical: true) }
                Text(meta).font(.small).foregroundStyle(Color.soft).lineLimit(1)
            }
            Spacer(minLength: 0)
            if picked, s.picks.isEmpty, Draft.refusal(for: clip) == nil {
                Button { s.openEdit(clip) } label: { Image(systemName: "pencil").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.teal).frame(width: 26, height: 26) }
                    .buttonStyle(BareButton()).help("Edit…").accessibilityLabel("Edit…")
            }
            // What a right-click has, for those who never try one.
            if picked, s.picks.isEmpty {
                Menu { CopyMenu(clip: clip) } label: { Image(systemName: "ellipsis").font(.system(size: 13, weight: .semibold)) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width: 26, height: 26).hand().help("More for this copy").accessibilityLabel("More for this copy")
            }
            if let order = s.picks.firstIndex(of: clip.id) {
                Text("\(order + 1)").font(.label).foregroundStyle(.white).frame(width: 22, height: 22).background(Color.teal, in: Circle())
                    .accessibilityLabel("Picked \(order + 1)")
            } else if let number {
                Text("⌘\(number)").font(.small).foregroundStyle(Color.soft).accessibilityHidden(true)
            }
            if clip.pinned {
                // The line under the copy says so in words, except under a name.
                Image(systemName: "pin.fill").font(.system(size: 12)).foregroundStyle(Color.teal)
                    .accessibilityLabel("Pinned").accessibilityHidden(clip.heading == clip.title)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, clip.heading == clip.title ? 0 : 8).frame(minHeight: 54)
        .background(picked || s.picks.contains(clip.id) ? Color.picked : over ? .pale : .white)
        .background(HoverSensor { over = $0 })
        .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }
        .contentShape(Rectangle())
        .gesture(TapGesture(count: 2).onEnded { s.paste(clip) })
        .simultaneousGesture(TapGesture().onEnded {
            // ⌘-click and ⇧-click pick several rows to paste together.
            let keys = NSEvent.modifierFlags
            if keys.contains(.command) || keys.contains(.shift) { s.pick(clip, range: keys.contains(.shift)) }
            else { s.picks = []; s.selected = clip.id }
        })
        .contextMenu { CopyMenu(clip: clip) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { s.selected = clip.id }
        .help(s.canPaste ? "Double-click to paste, right-click for more" : "Double-click to copy, right-click for more")
    }

    private var meta: String {
        s.isAnswer(clip) ? "Real names go back in when you paste" : clip.about(now: s.now, secretLife: s.history.secretLife)
    }
}

/// All that can be done with one copy: use it, change it, and at the end what takes it away.
struct CopyMenu: View {
    @EnvironmentObject var s: AppState
    let clip: Clip
    private var words: Bool { clip.kind != .secret && clip.kind != .image }

    var body: some View {
        Button(s.pasteWord) { s.paste(clip) }
        if words {
            Button("Clean") { s.clean(clip) }
            Button("For AI") { s.openStandIns(clip) }
        }
        if clip.kind != .secret {
            Button("Put on the agent tray") { s.putOnTray(clip) }
            Divider()
            Button(clip.pinned ? "Unpin" : "Pin") { s.togglePin(clip) }
            if words { Button("Edit…") { s.openEdit(clip) } }
            Button(clip.name == nil ? "Give it a name…" : "Change the name…") { s.openName(clip) }
            if !clip.text.isEmpty, s.canReshape {
                ForEach(Reshape.allCases, id: \.self) { how in Button(how.rawValue) { s.reshape(clip, how) } }
            }
        }
        Divider()
        if words { Button("This is a secret") { s.thisIsASecret(clip) } }
        if clip.kind == .secret { Button("Not a secret") { s.notSecret(clip) } }
        if let app = clip.source, !s.ignored.ignores(name: app) { Button("Never keep copies from \(app)") { s.ignore(app) } }
        Button("Forget") { s.forget(clip) }
    }
}

/// Stands in for the window while you gather, near the menu bar icon.
struct GatherPill: View {
    @EnvironmentObject var s: AppState
    let open: () -> Void

    var body: some View {
        let g = s.gathering ?? Gathering()
        HStack(spacing: 14) {
            Text(words(g)).lineLimit(1)
            if g.current != nil {
                Button("\(s.pasteWord) next") { s.pasteNextGathered() }.buttonStyle(WordButton(color: .gold))
            }
            Button("Open", action: open).buttonStyle(WordButton(color: .white))
            Button("Done") { s.endGathering() }.buttonStyle(WordButton(color: .white))
        }
        .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.white)
        .padding(.horizontal, 14).padding(.vertical, 8).background(Color.ink, in: Capsule())
        .frame(maxWidth: .infinity, alignment: .trailing).padding(4)
    }

    private func words(_ g: Gathering) -> String {
        if g.items.isEmpty { return "Gathering. Copy away." }
        let count = s.stackLoaded ? "\(g.next) of \(g.items.count) pasted" : "\(g.items.count) gathered"
        return s.takesCommandV ? "\(count) · Cmd V for next" : count
    }
}

/// A short note beside the pointer, with an Undo button when there is something to undo.
struct PointerNote: View {
    let text: String
    var button = "Undo", beaky = true, undo: (() -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            if beaky { Image(nsImage: Art.beaky(.perched)).resizable().scaledToFit().frame(height: 26).accessibilityHidden(true) }
            // As wide as its words, up to a limit, and then on more lines.
            UpTo(width: 320) { Text(text).font(.system(size: 13, weight: .semibold)).lineLimit(4) }
            if let undo {
                Button(button, action: undo).buttonStyle(WordButton(font: .system(size: 13, weight: .bold)))
            }
        }
        .foregroundStyle(Color.ink).padding(.horizontal, 12).padding(.vertical, 6)
        .background(.white, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.ink, lineWidth: 1.5))
        .shadow(color: .black.opacity(0.25), radius: 5, y: 2)
        .padding(10).fixedSize()
    }
}

/// Gives words their own width up to a limit, and past it the height for more lines. A frame with a `maxWidth` keeps the height of one line
/// inside `fixedSize`, which cuts them off.
private struct UpTo: Layout {
    let width: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let words = subviews.first else { return .zero }
        return words.sizeThatFits(ProposedViewSize(width: min(words.sizeThatFits(.unspecified).width, width), height: nil))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
