import Foundation

/// What you did that can still be undone, the latest first. The message with **Undo** goes after a few seconds, and Command Z works for a while longer.
/// Only in memory, and not for long, since you may have forgotten a copy because it was private.
public struct WaysBack {
    /// How many things in a row can be undone, and for how long.
    public static let most = 10, lasts: TimeInterval = 600

    private struct Way { let id: UUID, until: Date, act: () -> Void }
    private var ways: [Way] = []

    public init() {}

    @discardableResult
    public mutating func add(now: Date = Date(), _ act: @escaping () -> Void) -> UUID {
        drop(now)
        let way = Way(id: UUID(), until: now + Self.lasts, act: act)
        ways = Array((ways + [way]).suffix(Self.most))
        return way.id
    }

    /// Gives the way back for one thing, once.
    public mutating func take(_ id: UUID) -> (() -> Void)? {
        guard let i = ways.firstIndex(where: { $0.id == id }) else { return nil }
        return ways.remove(at: i).act
    }

    public mutating func takeLast(now: Date = Date()) -> (() -> Void)? {
        drop(now)
        return ways.popLast()?.act
    }

    public func has(_ id: UUID) -> Bool { ways.contains { $0.id == id } }

    /// Lets go of what is too old, so that nothing you forgot stays in memory.
    public mutating func drop(_ now: Date) { if ways.contains(where: { $0.until <= now }) { ways.removeAll { $0.until <= now } } }

    public mutating func clear() { ways = [] }
}
