import Foundation

public struct Comparison: Equatable, Sendable {
    public struct Piece: Equatable, Sendable {
        public let text: String
        public let changed: Bool
    }
    public let first: [Piece]
    public let second: [Piece]
    public let changeCount: Int
    /// One line per change, such as "30 → 45".
    public let summary: [String]

    public init(_ a: String, _ b: String) {
        var x = Self.words(a), y = Self.words(b)
        // Long texts are compared line by line to stay quick.
        if x.count + y.count > 6_000 { x = Self.lines(a); y = Self.lines(b) }
        var gone = Set<Int>(), new = Set<Int>()
        for change in y.difference(from: x) {
            switch change {
            case .remove(let i, _, _): gone.insert(i)
            case .insert(let i, _, _): new.insert(i)
            }
        }
        var first: [Piece] = [], second: [Piece] = [], summary: [String] = []
        func add(_ s: String, _ changed: Bool, _ to: inout [Piece]) {
            guard !s.isEmpty else { return }
            if let l = to.last, l.changed == changed {
                to[to.count - 1] = Piece(text: l.text + s, changed: changed)
            } else { to.append(Piece(text: s, changed: changed)) }
        }
        var i = 0, j = 0
        while i < x.count || j < y.count {
            if gone.contains(i) || new.contains(j) {
                var from = "", to = ""
                while true {
                    if gone.contains(i) { from += x[i]; i += 1 }
                    else if new.contains(j) { to += y[j]; j += 1 }
                    // A single unchanged space between two changes belongs to the change.
                    else if i < x.count, j < y.count, x[i] == y[j], x[i].allSatisfy(\.isWhitespace),
                            gone.contains(i + 1) || new.contains(j + 1) { from += x[i]; to += y[j]; i += 1; j += 1 }
                    else { break }
                }
                add(from, true, &first); add(to, true, &second)
                let f = from.trimmed, t = to.trimmed
                if !(f.isEmpty && t.isEmpty) {
                    summary.append(f.isEmpty ? "Added: \(t)" : t.isEmpty ? "Removed: \(f)" : "\(f) → \(t)")
                }
            } else {
                add(x[i], false, &first); add(y[j], false, &second)
                i += 1; j += 1
            }
        }
        self.first = first
        self.second = second
        self.summary = summary
        changeCount = summary.count
    }

    static func words(_ s: String) -> [String] {
        Pattern(#"\s+|[\w$€£%.,'’]*\w[\w%]*|[^\w\s]"#).ranges(in: s).map { String(s[$0]) }
    }

    static func lines(_ s: String) -> [String] {
        let parts = s.components(separatedBy: "\n")
        return parts.enumerated().map { $0.offset < parts.count - 1 ? $0.element + "\n" : $0.element }
    }
}
