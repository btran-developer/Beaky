import AppKit
import BeakyCore

/// The agent tray. Beaky puts the shared clips on a private clipboard in memory, and its helper reads them for the agent.
extension AppState {
    private var trayBoard: NSPasteboard { mac.tray }
    private var backBoard: NSPasteboard { mac.trayBack }
    private var trayType: NSPasteboard.PasteboardType { .init(Tray.type) }

    var trayHelper: String { Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/beaky-tray").path }

    func putOnTray(_ clip: Clip) {
        guard clip.kind != .secret else { return reply(.guarding, "Not that one. Secrets never go on the tray.") }
        if !trayClips.contains(clip.id) { trayClips.append(clip.id) }
        if trayCloses == nil { trayCloses = Date() + Tray.openFor }
        publishTray()
        showTray()
    }

    func showTray() {
        screen = .tray
        trayCloses == nil ? say(.curious, "Something for your agent?") : say(.carry, handedBack.isEmpty ? "I only share what is on the tray." : "Your agent left something.")
    }

    func takeOffTray(_ id: UUID) { trayClips.removeAll { $0 == id }; publishTray() }

    func openTray() { trayCloses = Date() + Tray.openFor; publishTray(); showTray() }

    func closeTray() {
        trayCloses = nil
        trayClips = []
        trayBoard.clearContents()
        say(.guarding, "The tray is closed.")
    }

    var onTray: [Clip] { trayClips.compactMap { id in history.clips.first { $0.id == id && $0.kind != .secret } } }

    func publishTray() {
        guard let closes = trayCloses else { trayBoard.clearContents(); return }
        guard let data = try? JSONEncoder().encode(Tray(closes: closes, sharing: onTray, picture: vault.picture)) else { return }
        trayBoard.clearContents()
        trayBoard.setData(data, forType: trayType)
    }

    /// Runs every second: closes the tray on time, drops clips you forgot, and picks up what an agent did.
    func watchTray(at now: Date = Date()) {
        if let closes = trayCloses {
            if closes <= now { closeTray() }
            else if onTray.count != trayClips.count { trayClips = onTray.map(\.id); publishTray() }
        }
        guard backBoard.changeCount != backSeen else { return }
        let events = backBoard.data(forType: trayType).flatMap { try? JSONDecoder().decode([TrayEvent].self, from: $0) } ?? []
        backSeen = backBoard.clearContents()
        // A closed tray takes nothing in.
        guard trayCloses != nil else { return }
        if !events.isEmpty { agentConnected = true }
        var titles: [String] = []
        for e in events {
            if case .gave(let title, _) = e.what {
                handedBack = Array((handedBack + [e]).suffix(10))
                titles.append(title)
            }
            trayLog = Array((trayLog + [e]).suffix(30))
        }
        if let agent = events.last?.agent, !titles.isEmpty { tell(.handedBack(by: agent, titles), still: { [weak self] in self?.handedBack.isEmpty == false }) }
    }

    func pasteBack(_ e: TrayEvent) {
        guard case .gave(_, let text) = e.what else { return }
        // An agent's text gets the same look as anything copied from the web.
        guard !asksFirst(text, from: e.agent) else { return }
        handedBack.removeAll { $0.id == e.id }
        paste(plain: text)
    }

    func copyTrayCommand(forClaude: Bool) {
        let path = trayHelper
        let quoted = "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let json = (try? JSONSerialization.data(withJSONObject: ["mcpServers": ["beaky": ["command": path]]], options: [.prettyPrinted, .withoutEscapingSlashes]))
            .map { String(decoding: $0, as: UTF8.self) } ?? path
        clipboard.write(text: forClaude ? "claude mcp add --scope user beaky -- \(quoted)" : json)
        reply(.perched, forClaude ? "Copied. Paste it in Terminal once." : "Copied. Paste it in your agent's MCP settings.")
    }
}
