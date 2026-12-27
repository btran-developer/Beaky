import AppKit
import SwiftUI
import BeakyCore

/// Beaky's pose on each page. The words are in BeakyCore, where tests can compare them with the app.
extension ManualPage {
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
            words(p.what).font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 9) {
                ForEach(Array(p.steps(s.shortcut.words).enumerated()), id: \.offset) { i, step in
                    let parts = step.split(separator: "\n", maxSplits: 1).map(String.init)
                    if parts.count == 2 {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(parts[0]).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.teal).accessibilityAddTraits(.isHeader)
                            words(parts[1]).font(.main).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.bottom, 3)
                    } else { HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Text(p.inOrder ? "\(i + 1)." : "•").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.teal).frame(width: 18, alignment: .trailing)
                        words(step).font(.main).fixedSize(horizontal: false, vertical: true)
                    } }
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

    /// Names from the screen are marked with two stars, and show in bold.
    private func words(_ t: String) -> Text { Text((try? AttributedString(markdown: t)) ?? AttributedString(t)) }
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
