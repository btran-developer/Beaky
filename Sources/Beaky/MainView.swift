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
        case .clean(let clip, let result): CleanScreen(clip: clip, result: result)
        case .gather: GatherScreen()
        case .careful(let text, let risk, let source): CarefulScreen(text: text, risk: risk, source: source)
        case .standIns(let clip): StandInScreen(clip: clip)
        case .swap(let alarm): SwapScreen(alarm: alarm)
        case .compare(let c, let a, let b): CompareScreen(c: c, a: a, b: b)
        case .tidy: TidyScreen()
        case .settings: SettingsScreen()
        }
    }
}

struct ListScreen: View {
    @EnvironmentObject var s: AppState
    @FocusState private var searching: Bool

    var body: some View {
        let shown = s.shown, current = s.current
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("Search words, apps or kinds", text: $s.query)
                    .textFieldStyle(.plain).font(.system(size: 15)).focused($searching)
                    .padding(.horizontal, 12).frame(height: 38)
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color(hex: 0x8FA2AA)))
                Menu {
                    Button("Compare the last two copies") { s.compareLastTwo() }
                    Button("Gather several copies") { s.startGathering() }
                    Button("Tidy today") { s.openTidy() }
                    Divider()
                    Button(s.paused ? "Resume" : "Pause remembering") { s.paused.toggle() }
                    Button("Settings") { s.screen = .settings }
                } label: { Image(systemName: "ellipsis.circle").font(.system(size: 18)) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width: 28).accessibilityLabel("More")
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
                    .buttonStyle(.plain).accessibilityAddTraits(s.filter == f ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }

            if shown.isEmpty {
                Text(s.history.clips.isEmpty ? "Copy something in any app and it will show up here."
                     : "Nothing like that in here. Try an app name, or part of a word.")
                    .font(.main).foregroundStyle(Color.soft).multilineTextAlignment(.center).padding(30).frame(height: 330)
            } else {
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(shown) { ClipRow(clip: $0, picked: $0.id == current?.id).id($0.id) }
                        }
                    }
                    .frame(height: 330)
                    .onChange(of: s.selected) { _, id in if let id { reader.scrollTo(id) } }
                }
            }

            VStack(spacing: 8) {
                if !s.canPaste {
                    Button("Let Beaky paste for you…") { Paster.ask() }.buttonStyle(.link).font(.small).foregroundStyle(Color.teal)
                }
                if let c = current, c.kind == .secret {
                    HStack(spacing: 8) {
                        Button("Paste once") { s.paste() }.big(.main)
                        Button("Forget it") { s.forget(c) }.big(.danger)
                        Button("Not a secret") { s.notSecret(c) }.big()
                    }
                } else {
                    HStack(spacing: 8) {
                        Button("Paste") { s.paste() }.big(.main)
                        Button("Clean") { s.clean() }.big()
                        Button("For AI") { s.openStandIns() }.big().disabled(current?.kind == .image)
                        Button(current?.pinned == true ? "Unpin" : "Pin") { s.togglePin() }.big()
                    }
                }
            }
            .disabled(current == nil)
            .padding(.horizontal, 16).padding(.vertical, 12).background(Color.pale)
        }
        .onAppear { searching = true }
    }
}

struct ClipRow: View {
    @EnvironmentObject var s: AppState
    let clip: Clip
    let picked: Bool

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: clip.kind.symbol).font(.system(size: 14, weight: .medium))
                .frame(width: 34, height: 34)
                .background(clip.kind == .secret ? Color.gold : .pale, in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(clip.title).font(clip.kind == .code ? .mono : .main).lineLimit(1)
                Text(meta).font(.small).foregroundStyle(Color.soft).lineLimit(1)
            }
            Spacer(minLength: 0)
            if clip.pinned {
                Ellipse().fill(Color.pebble).overlay(Ellipse().stroke(Color.ink, lineWidth: 1.3)).frame(width: 16, height: 11)
                    .accessibilityLabel("In the nest")
            }
        }
        .padding(.horizontal, 16).frame(minHeight: 54)
        .background(picked ? Color.picked : .white)
        .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }
        .contentShape(Rectangle())
        .gesture(TapGesture(count: 2).onEnded { s.paste(clip) })
        .simultaneousGesture(TapGesture().onEnded { s.selected = clip.id })
        .contextMenu {
            Button("Paste") { s.paste(clip) }
            Button("Forget") { s.forget(clip) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { s.selected = clip.id }
    }

    private var meta: String {
        let what = clip.kind.name + (clip.source.map { " from \($0)" } ?? "")
        if clip.kind == .secret {
            return "\(what), gone in \(max(0, Int(s.history.secretLife - s.now.timeIntervalSince(clip.copiedAt)))) s"
        }
        if s.restored(clip.text) != nil { return "Real names go back in when you paste" }
        let age = s.now.timeIntervalSince(clip.copiedAt)
        let when = age < 60 ? "just now" : age < 3600 ? "\(Int(age / 60)) min ago" : age < 86_400 ? "\(Int(age / 3600)) hr ago"
            : clip.copiedAt.formatted(.dateTime.weekday().day().month())
        return clip.pinned ? "\(what), kept in the nest" : "\(what), \(when)"
    }
}
