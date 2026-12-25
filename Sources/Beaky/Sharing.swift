import AppKit
import BeakyCore

/// The agent tray. Beaky puts the shared clips on a private clipboard in memory, and its helper reads them for the agent.
extension AppState {
    private var trayBoard: NSPasteboard { NSPasteboard(name: .init(Tray.board)) }
    private var backBoard: NSPasteboard { NSPasteboard(name: .init(Tray.backBoard)) }
    private var trayType: NSPasteboard.PasteboardType { .init(Tray.type) }

    var trayHelper: String { Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/beaky-tray").path }

    func putOnTray(_ clip: Clip) {
        guard clip.kind != .secret else { return say(.guarding, "Not that one. Secrets never go on the tray.") }
        if !trayClips.contains(clip.id) { trayClips.append(clip.id) }
        if trayCloses == nil { trayCloses = Date() + 3_600 }
        publishTray()
        screen = .tray
        say(.carry, "I only share what is on the tray.")
    }

    func takeOffTray(_ id: UUID) { trayClips.removeAll { $0 == id }; publishTray() }

    func openTray(forMinutes m: Int) { trayCloses = Date() + Double(m) * 60; publishTray() }

    func closeTray() {
        trayCloses = nil
        trayClips = []
        trayBoard.clearContents()
        say(.guarding, "The tray is closed.")
    }

    var onTray: [Clip] { trayClips.compactMap { id in history.clips.first { $0.id == id && $0.kind != .secret } } }

    func publishTray() {
        guard let closes = trayCloses else { trayBoard.clearContents(); return }
        let items = onTray.enumerated().map { i, c in
            Tray.Item(id: String(c.id.uuidString.prefix(8)), kind: c.kind, title: Tray.safe(c.title), text: Tray.safe(c.text), source: c.source,
                      png: c.imageFile.flatMap(vault.picture).flatMap { $0.count < 5_000_000 ? $0 : nil })
        }
        guard let data = try? JSONEncoder().encode(Tray(closes: closes, items: items)) else { return }
        trayBoard.clearContents()
        trayBoard.setData(data, forType: trayType)
    }

    /// Runs every second: closes the tray on time, drops clips you forgot, and picks up what an agent did.
    func watchTray() {
        if let closes = trayCloses {
            if closes <= Date() { closeTray() }
            else if onTray.count != trayClips.count { trayClips = onTray.map(\.id); publishTray() }
        }
        guard backBoard.changeCount != backSeen else { return }
        let events = backBoard.data(forType: trayType).flatMap { try? JSONDecoder().decode([TrayEvent].self, from: $0) } ?? []
        backSeen = backBoard.clearContents()
        // A closed tray takes nothing in.
        guard trayCloses != nil else { return }
        for e in events {
            if case .gave(let title, _) = e.what {
                handedBack = Array((handedBack + [e]).suffix(10))
                showToast?("\(e.agent) handed back: \(title)")
            }
            trayLog = Array((trayLog + [e]).suffix(30))
        }
    }

    func pasteBack(_ e: TrayEvent) {
        guard case .gave(_, let text) = e.what else { return }
        // An agent's text gets the same look as anything copied from the web.
        if !trusted.contains(text), let risk = PasteGuard.check(text) {
            screen = .careful(text, risk, source: e.agent)
            return say(.alarm, "Wait. Read it again.")
        }
        handedBack.removeAll { $0.id == e.id }
        paste(plain: text)
    }

    func copyTrayCommand(forClaude: Bool) {
        let path = trayHelper
        let quoted = "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let json = (try? JSONSerialization.data(withJSONObject: ["mcpServers": ["beaky": ["command": path]]], options: [.prettyPrinted, .withoutEscapingSlashes]))
            .map { String(decoding: $0, as: UTF8.self) } ?? path
        clipboard.write(text: forClaude ? "claude mcp add --scope user beaky -- \(quoted)" : json)
        say(.perched, forClaude ? "Copied. Paste it in Terminal once." : "Copied. Paste it in your agent's MCP settings.")
    }
}
