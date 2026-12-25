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

/// Notices when you clean the same kind of copy several times in a row, and offers to do it for you.
public struct Habits: Codable, Equatable, Sendable {
    struct Seen: Codable, Equatable, Sendable { var cleaned = 0, last = Date.distantPast }

    /// Clean pastes in a row before Beaky offers.
    public static let enough = 3

    var seen: [Route: Seen] = [:]
    /// Habits you said yes to.
    public private(set) var kept: [Habit] = []
    var declined: Set<Route> = []

    public init() {}

    /// Counts one paste. Returns a habit worth offering, once it was cleaned enough times in a row. Leaving one as copied starts the count again.
    public mutating func saw(_ route: Route, cleaned: Bool, now: Date = Date()) -> Habit? {
        guard !does(route), !declined.contains(route) else { return nil }
        var s = seen[route] ?? Seen()
        s.cleaned = cleaned ? s.cleaned + 1 : 0
        s.last = now
        seen[route] = s
        if seen.count > 200, let oldest = seen.min(by: { $0.value.last < $1.value.last })?.key { seen[oldest] = nil }
        return s.cleaned >= Self.enough ? Habit(route: route) : nil
    }

    public func does(_ route: Route) -> Bool { kept.contains { $0.route == route } }
    public mutating func accept(_ h: Habit) { if !does(h.route) { kept.append(h) }; seen[h.route] = nil }
    public mutating func decline(_ h: Habit) { declined.insert(h.route); seen[h.route] = nil }
    /// Forgets a habit, and starts counting from nothing again.
    public mutating func forget(_ h: Habit) { kept.removeAll { $0 == h }; seen[h.route] = nil }
}
