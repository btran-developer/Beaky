import Foundation

/// The clips you chose to share with a coding agent. Nothing else in Beaky can be reached from here.
public struct Tray: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable, Identifiable {
        public let id: String, kind: ClipKind, title: String, text: String, source: String?, png: Data?
        public init(id: String, kind: ClipKind, title: String, text: String, source: String?, png: Data? = nil) {
            (self.id, self.kind, self.title, self.text, self.source, self.png) = (id, kind, title, text, source, png)
        }
    }
    /// How long it stays open before it closes by itself.
    public static let openFor: TimeInterval = 3_600
    public var closes: Date
    public var items: [Item]
    public init(closes: Date, items: [Item]) { (self.closes, self.items) = (closes, items) }

    /// What an agent may see of the clips you chose. Secrets are dropped, even if one got into the list.
    public init(closes: Date, sharing clips: [Clip], picture: (String) -> Data? = { _ in nil }) {
        self.init(closes: closes, items: clips.filter { $0.kind != .secret }.map { c in
            Item(id: String(c.id.uuidString.prefix(8)), kind: c.kind, title: Self.safe(c.title), text: Self.safe(c.text), source: c.source,
                 png: c.imageFile.flatMap(picture).flatMap { $0.count < 5_000_000 ? $0 : nil })
        })
    }

    /// Names of the private clipboards that Beaky and its helper pass this through. It is never written to disk.
    #if BEAKY_TEST
    public static let board = "app.beaky.test.tray", backBoard = "app.beaky.test.tray.back"
    #else
    public static let board = "app.beaky.tray", backBoard = "app.beaky.tray.back"
    #endif
    public static let type = "app.beaky.json"

    /// Keys and card numbers inside a longer copy are taken out before it is shared.
    public static func safe(_ text: String) -> String {
        var out = text
        for s in StandInTable.hide(in: text).table.swaps where s.placeholder.hasPrefix("Secret ") || s.placeholder.hasPrefix("Card ") {
            out = out.replacingOccurrences(of: s.original, with: "[hidden by Beaky]")
        }
        return SecretDetector.label(for: out) == nil ? out : "[hidden by Beaky]"
    }
}

/// Something an agent did: read a clip, or handed something back.
public struct TrayEvent: Codable, Equatable, Sendable, Identifiable {
    public enum What: Codable, Equatable, Sendable { case read(title: String), gave(title: String, text: String) }
    public var id = UUID()
    public let at: Date, agent: String, what: What
    public init(at: Date, agent: String, what: What) { (self.at, self.agent, self.what) = (at, agent, what) }
}
