import SwiftUI
import BeakyCore

/// What a coding agent can see, for how long, and what it did.
struct TrayScreen: View {
    @EnvironmentObject var s: AppState
    @State private var looking: UUID?
    @State private var connecting = false

    var body: some View {
        Head(title: "Agent tray", note: s.trayCloses.map { "Closes at \($0.formatted(date: .omitted, time: .shortened))" } ?? "Closed", help: .tray, back: s.home)
        // A full tray scrolls, so the window never grows past the screen.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxHeight: 540)
        Foot("Beaky shows an agent only the tray, never your clipboard or history. A cloud agent does send what it reads to its own provider.")
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 11) {
            // What you came for, so it comes before what you put there.
            ForEach(s.handedBack.suffix(3).reversed()) { e in back(e) }
            if s.trayCloses == nil {
                Text("Share a few copies with a coding agent such as Claude Code. It reads them itself, and sees only what you put here until the tray closes. For a chatbot you paste into, use For AI instead.")
                    .font(.main).fixedSize(horizontal: false, vertical: true)
                Button("Open the tray for an hour") { s.openTray() }.big(.main)
            } else {
                Text(s.onTray.isEmpty ? "Nothing on the tray yet. Right-click a copy in the list and choose “Put on the agent tray”." : "On the tray")
                    .font(.label).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
                ForEach(s.onTray.prefix(6)) { c in
                    HStack(spacing: 9) {
                        Image(systemName: c.kind.symbol).frame(width: 22)
                        Text(c.title).font(c.kind == .code ? .mono : .main).lineLimit(1)
                        Spacer(minLength: 0)
                        Button("Remove") { s.takeOffTray(c.id) }.buttonStyle(WordButton())
                    }
                }
                if s.onTray.count > 6 { Text("and \(s.onTray.count - 6) more").font(.small).foregroundStyle(Color.soft) }
                HStack {
                    Button("Close the tray") { s.closeTray() }.big(.danger)
                    Button("One more hour") { s.openTray() }.big()
                }
            }
            if !s.trayLog.isEmpty {
                Text("What happened").font(.label).foregroundStyle(Color.soft)
                ForEach(s.trayLog.suffix(4).reversed()) { e in Text(words(e)).font(.small).lineLimit(1) }
            }
            // You need it once, so it folds away after an agent has been here.
            if s.agentConnected {
                Button { connecting.toggle() } label: {
                    HStack(spacing: 4) { Text("Connect another agent"); Image(systemName: connecting ? "chevron.down" : "chevron.right").font(.system(size: 9, weight: .bold)) }
                }
                .buttonStyle(WordButton()).accessibilityValue(connecting ? "Open" : "Folded")
            } else {
                Text("Connect an agent, once").font(.label).foregroundStyle(Color.soft)
            }
            if connecting || !s.agentConnected {
                HStack(alignment: .top) {
                    connection("Copy setup line", "For Claude Code. Paste it in Terminal.") { s.copyTrayCommand(forClaude: true) }
                    connection("Copy settings", "For any other agent.") { s.copyTrayCommand(forClaude: false) }
                }
            }
        }
        .padding(16)
    }

    private func connection(_ name: String, _ what: String, _ copy: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button(name, action: copy).big()
            Text(what).font(.small).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func back(_ e: TrayEvent) -> some View {
        if case .gave(let title, let text) = e.what {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(e.agent) handed back: \(title)").font(.label).lineLimit(2)
                if looking == e.id {
                    ScrollView { Text(text.prefix(6_000)).font(.mono).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }.frame(height: 130)
                }
                HStack {
                    if looking == e.id { Button(s.pasteWord) { s.pasteBack(e) }.big(.main) } else { Button("Look at it") { looking = e.id }.big(.main) }
                    Button("Throw it away") { s.handedBack.removeAll { $0.id == e.id } }.big()
                }
            }
            .padding(12).background(Color.picked, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func words(_ e: TrayEvent) -> String {
        let time = e.at.formatted(date: .omitted, time: .shortened)
        switch e.what {
        case .read(let title): return "\(time)  \(e.agent) read “\(title)”"
        case .gave(let title, _): return "\(time)  \(e.agent) handed back “\(title)”"
        }
    }
}

/// The result of asking the Mac's own AI to rework a copy.
struct ReshapeScreen: View {
    @EnvironmentObject var s: AppState
    let clip: Clip, how: Reshape, result: String?
    private var stray: [String] { Grounding.strayNumbers(in: result ?? "", from: clip.text) }
    private var leftOut: [String] { Grounding.leftOut(of: result ?? "", from: clip.text, timesOnly: how == .dates) }
    var body: some View {
        Head(title: how.rawValue, note: clip.source ?? "", help: .rework, back: s.home)
        VStack(alignment: .leading, spacing: 11) {
            if let result {
                if result.isEmpty {
                    Text("That did not come out right, so I would rather not show it. Short, regular text works best.").font(.main).fixedSize(horizontal: false, vertical: true)
                    Button("Try again") { s.reshape(clip, how) }.big(.main)
                } else {
                    Box { Fitted(tall: 200) { Text(result).font(.main).textSelection(.enabled) } }
                    if let check = Grounding.warning(stray: stray) { warn(check) }
                    if !leftOut.isEmpty { warn("Left out: \(Grounding.listed(leftOut)).") }
                    Button("\(s.pasteWord) this") { s.paste(plain: result) }.big(.main).keyboardShortcut(.defaultAction)
                }
            } else {
                HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Working on it, on this Mac").font(.main) }.frame(height: 120).frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        Foot("Made by the AI built into macOS, without the internet. It can make mistakes, so check names and numbers.")
    }

    private func warn(_ words: String) -> some View {
        Text(words).font(.label).foregroundStyle(Color.warn)
            .fixedSize(horizontal: false, vertical: true)
    }
}
