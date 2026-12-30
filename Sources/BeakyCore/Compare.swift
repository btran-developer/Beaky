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
        let (gone, new) = Differences.find(x, y)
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
        Pattern(#"\s+|[\w$€£%.,'’]{0,200}\w[\w%]*|[^\w\s]"#).ranges(in: s).map { String(s[$0]) }
    }

    static func lines(_ s: String) -> [String] {
        let parts = s.components(separatedBy: "\n")
        return parts.enumerated().map { $0.offset < parts.count - 1 ? $0.element + "\n" : $0.element }
    }
}

/// Finds what changed between two lists of words or lines.
///
/// Swift's own `difference` finds the fewest changes, and takes four times as long for twice as many of them. So whatever is only on one side
/// is set aside first, and a long text is cut at the lines that both sides have exactly once.
struct Differences {
    private(set) var gone = Set<Int>(), new = Set<Int>()
    private static let most = 6_000, deepest = 8

    static func find(_ x: [String], _ y: [String]) -> (gone: Set<Int>, new: Set<Int>) {
        var d = Differences()
        let inX = Set(x), inY = Set(y)
        let left = x.indices.filter { inY.contains(x[$0]) }, right = y.indices.filter { inX.contains(y[$0]) }
        d.gone = Set(x.indices).subtracting(left)
        d.new = Set(y.indices).subtracting(right)
        d.compare(left.map { ($0, x[$0]) }[...], right.map { ($0, y[$0]) }[...], depth: 0)
        return (d.gone, d.new)
    }

    /// Each part comes with its place in the whole.
    private typealias Parts = ArraySlice<(at: Int, text: String)>

    private mutating func compare(_ a: Parts, _ b: Parts, depth: Int) {
        guard a.count + b.count > Self.most else {
            for change in b.map(\.text).difference(from: a.map(\.text)) {
                switch change {
                case .remove(let i, _, _): gone.insert(a[a.startIndex + i].at)
                case .insert(let i, _, _): new.insert(b[b.startIndex + i].at)
                }
            }
            return
        }
        var a = a, b = b
        while let x = a.first, let y = b.first, x.text == y.text { a.removeFirst(); b.removeFirst() }
        while let x = a.last, let y = b.last, x.text == y.text { a.removeLast(); b.removeLast() }
        guard a.count + b.count > Self.most else { return compare(a, b, depth: depth) }
        let shared = depth < Self.deepest ? Self.shared(a, b) : []
        // Nothing to hold on to, so all of it counts as changed.
        guard !shared.isEmpty else {
            gone.formUnion(a.map(\.at)); new.formUnion(b.map(\.at))
            return
        }
        for (i, j) in shared {
            compare(a[a.startIndex..<i], b[b.startIndex..<j], depth: depth + 1)
            (a, b) = (a[(i + 1)...], b[(j + 1)...])
        }
        compare(a, b, depth: depth + 1)
    }

    /// The longest row of parts that both sides have exactly once and in the same order.
    private static func shared(_ a: Parts, _ b: Parts) -> [(Int, Int)] {
        func once(_ p: Parts) -> [String: Int] {
            Dictionary(p.indices.map { (p[$0].text, $0) }, uniquingKeysWith: { _, _ in -1 }).filter { $0.value >= 0 }
        }
        let inB = once(b)
        let pairs = once(a).compactMap { text, i in inB[text].map { (i, $0) } }.sorted { $0.0 < $1.0 }
        // `ends[n]` is the pair with the lowest place on the right that a row of n + 1 can end with.
        var ends: [Int] = [], before = [Int](repeating: -1, count: pairs.count)
        for (n, pair) in pairs.enumerated() {
            var low = 0, high = ends.count
            while low < high {
                let middle = (low + high) / 2
                if pairs[ends[middle]].1 < pair.1 { low = middle + 1 } else { high = middle }
            }
            if low > 0 { before[n] = ends[low - 1] }
            if low == ends.count { ends.append(n) } else { ends[low] = n }
        }
        var row: [(Int, Int)] = [], n = ends.last ?? -1
        while n >= 0 { row.append(pairs[n]); n = before[n] }
        return row.reversed()
    }
}
