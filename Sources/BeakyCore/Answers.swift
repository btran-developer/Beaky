import Foundation

/// Remembers who is who after "Copy for AI", so the answer that comes back gets its real details. In memory only.
public struct Answers: Sendable {
    /// Everyday text can say "Order 1" too, so copies are only changed by themselves for this long after "Copy for AI".
    public static let putBackFor: TimeInterval = 3_600
    static let most = 5

    private struct Sent: Sendable { let table: StandInTable, text: String, at: Date }
    private var sent: [Sent] = []
    /// Answers you chose to keep with their stand-ins.
    private var kept: Set<String> = []

    public init() {}

    public mutating func sent(_ text: String, with table: StandInTable, at now: Date = Date()) {
        sent = (sent + [Sent(table: table, text: text, at: now)]).suffix(Self.most)
    }

    public mutating func keepStandIns(in answer: String) { kept.insert(answer) }

    /// Someone may still copy an answer that needs its real details.
    public func due(at now: Date = Date()) -> Bool { sent.contains { $0.at > now - Self.putBackFor } }

    /// The answer with its real details, or nil when there is nothing to put back.
    public func restored(_ answer: String) -> String? { restoring(answer, since: .distantPast)?.text }

    /// The same, but only while "Copy for AI" is recent, for changing a copy without being asked.
    public func putBack(in answer: String, at now: Date = Date()) -> (text: String, put: [StandIn])? {
        restoring(answer, since: now - Self.putBackFor)
    }

    private func restoring(_ text: String, since: Date) -> (text: String, put: [StandIn])? {
        guard !kept.contains(text),
              let s = sent.last(where: { $0.at > since && $0.text != text && $0.table.appears(in: text) }) else { return nil }
        return (s.table.restore(text), s.table.found(in: text))
    }

    /// Says what was put back, such as "Put back Priya, PO 20418 and 2 more."
    public static func words(for put: [StandIn]) -> String {
        let names = put.prefix(2).map(StandInTable.label).joined(separator: put.count == 2 ? " and " : ", ")
        return "Put back " + (put.count > 2 ? "\(names) and \(put.count - 2) more" : names) + "."
    }
}
