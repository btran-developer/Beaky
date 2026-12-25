import Foundation

/// Where a copy came from and where it is going, such as links from Mail into Notes. Never what it says.
public struct Route: Codable, Hashable, Sendable {
    public let from: String, to: String, kind: ClipKind
    public init(from: String, to: String, kind: ClipKind) { (self.from, self.to, self.kind) = (from, to, kind) }
}

public struct Habit: Codable, Equatable, Identifiable, Sendable {
    public var id: Route { route }
    public let route: Route
    public init(route: Route) { self.route = route }
    public var words: String { "Clean copies from \(route.from) when pasting into \(route.to)" }
}

/// Notices when you always clean the same kind of copy, and offers to do it for you.
public struct Habits: Codable, Equatable, Sendable {
    struct Seen: Codable, Equatable, Sendable { var cleaned = 0, asCopied = 0, last = Date.distantPast }

    var seen: [Route: Seen] = [:]
    /// Habits you said yes to.
    public private(set) var kept: [Habit] = []
    var declined: Set<Route> = []

    public init() {}

    /// Counts one paste. Returns a habit worth offering, once it has been cleaned often enough and almost never left alone.
    public mutating func saw(_ route: Route, cleaned: Bool, now: Date = Date()) -> Habit? {
        guard !does(route), !declined.contains(route) else { return nil }
        var s = seen[route] ?? Seen()
        if cleaned { s.cleaned += 1 } else { s.asCopied += 1 }
        s.last = now
        seen[route] = s
        if seen.count > 200, let oldest = seen.min(by: { $0.value.last < $1.value.last })?.key { seen[oldest] = nil }
        return cleaned && s.cleaned >= 3 && s.asCopied * 4 <= s.cleaned ? Habit(route: route) : nil
    }

    public func does(_ route: Route) -> Bool { kept.contains { $0.route == route } }
    public mutating func accept(_ h: Habit) { if !does(h.route) { kept.append(h) }; seen[h.route] = nil }
    public mutating func decline(_ h: Habit) { declined.insert(h.route); seen[h.route] = nil }
    /// Forgets a habit, and starts counting from nothing again.
    public mutating func forget(_ h: Habit) { kept.removeAll { $0 == h }; seen[h.route] = nil }
}
