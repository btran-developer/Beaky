import SwiftUI
import BeakyCore

/// What a coding agent can see, for how long, and what it did.
struct TrayScreen: View {
    @EnvironmentObject var s: AppState
    @State private var looking: UUID?

    var body: some View {
        Head(title: "Agent tray", note: s.trayCloses.map { "Closes at \($0.formatted(date: .omitted, time: .shortened))" } ?? "Closed", help: .tray, back: s.home)
        // A full tray scrolls, so the window never grows past the screen.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxHeight: 540)
        Foot("An agent can’t see your clipboard or history, and can’t paste for you. A cloud agent does send what it reads to its own provider.")
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 11) {
            if s.trayCloses == nil {
                Text("Share a few copies with a coding agent such as Claude Code. It reads them itself, and sees only what you put here until the tray closes. For a chatbot you paste into, use For AI instead.")
                    .font(.main).fixedSize(horizontal: false, vertical: true)
                Button("Open the tray for an hour") { s.openTray(forMinutes: 60) }.big(.main)
            } else {
                Text(s.onTray.isEmpty ? "Nothing on the tray yet. Right-click a copy in the list and choose “Put on the agent tray”." : "On the tray")
                    .font(.label).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
                ForEach(s.onTray.prefix(6)) { c in
                    HStack(spacing: 9) {
                        Image(systemName: c.kind.symbol).frame(width: 22)
                        Text(c.title).font(c.kind == .code ? .mono : .main).lineLimit(1)
                        Spacer(minLength: 0)
                        Button("Remove") { s.takeOffTray(c.id) }.buttonStyle(.link).font(.small).foregroundStyle(Color.teal)
                    }
                }
                if s.onTray.count > 6 { Text("and \(s.onTray.count - 6) more").font(.small).foregroundStyle(Color.soft) }
                HStack {
                    Button("Close the tray") { s.closeTray() }.big(.danger)
                    Button("One more hour") { s.openTray(forMinutes: 60) }.big()
                }
            }
            ForEach(s.handedBack.suffix(3)) { e in back(e) }
            if !s.trayLog.isEmpty {
                Text("What happened").font(.label).foregroundStyle(Color.soft)
                ForEach(s.trayLog.suffix(4).reversed()) { e in Text(words(e)).font(.small).lineLimit(1) }
            }
            Text("Connect an agent, once").font(.label).foregroundStyle(Color.soft)
            HStack {
                Button("Copy for Claude Code") { s.copyTrayCommand(forClaude: true) }.big()
                Button("Copy for others") { s.copyTrayCommand(forClaude: false) }.big()
            }
        }
        .padding(16)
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
                    ScrollView { Text(result).font(.main).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(12) }
                        .frame(height: 220).overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.rule))
                    if !stray.isEmpty { warn("Not in your copy", stray) }
                    if !leftOut.isEmpty { warn("Left out", leftOut) }
                    Button("\(s.pasteWord) this") { s.paste(plain: result) }.big(.main)
                }
            } else {
                HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Working on it, on this Mac").font(.main) }.frame(height: 120).frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        Foot("Made by the AI built into macOS, without the internet. It can make mistakes, so check names and numbers.")
    }

    private func warn(_ title: String, _ facts: [String]) -> some View {
        Text("\(title): \(facts.prefix(6).joined(separator: ", "))\(facts.count > 6 ? " and \(facts.count - 6) more" : "")").font(.label).foregroundStyle(Color.warn)
            .fixedSize(horizontal: false, vertical: true)
    }
}
