import Foundation

public struct StandIn: Equatable, Identifiable, Sendable {
    public var id: String { placeholder }
    public let placeholder: String
    public let original: String
}

/// Swaps private details for stand-ins before text goes to an AI, and swaps them back after.
public struct StandInTable: Equatable, Sendable {
    public private(set) var swaps: [StandIn] = []

    static let patterns: [(String, Pattern)] = [
        // First, since it takes the whole word: another secret in the same word is hidden with it.
        ("Secret", SecretDetector.signIn),
        ("Secret", Pattern(#"\b(?:sk-[A-Za-z0-9_-]{20,}|gh[pousr]_\w{30,}|github_pat_\w{30,}|AKIA[0-9A-Z]{16}|AIza[\w-]{35}|xox[abeoprs]-[\w-]{10,})"#)),
        ("Email", Pattern(#"\b[\w.+-]{1,64}@[\w-]+(?:\.[\w-]+)+\b"#)),
        ("Account", AccountDetector.iban),
        ("Account", AccountDetector.sortCode),
        ("Wallet", AccountDetector.wallets[0]),
        ("Wallet", AccountDetector.wallets[1]),
        ("ID number", Pattern(#"\b\d{3}-\d{2}-\d{4}\b"#)),
        ("Card", SecretDetector.card),
        ("Order", Pattern(#"\b(?:PO|INV|SO|RMA|Invoice|Order|Case|Ticket)[ #:-]{1,3}[A-Z]{0,4}-?\d{3,}\b"#)),
        ("Phone", Pattern(#"(?<![\w.])(?:\+\d{1,3}[ .-]?)?(?:\(\d{2,4}\)[ .-]?|\d{2,4}[ .-])\d{3,4}[ .-]?\d{3,4}(?![\w.]*\d)"#)),
        ("Phone", Pattern(#"(?<!\w)\+\d{8,15}\b"#)),
        ("IP address", Pattern(#"\b(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)\b"#)),
    ]

    public init() {}

    /// `names` come from the Mac's own language tools. `others` are words the person adds.
    public static func hide(in text: String, names: [String] = [], others: [String] = [],
                            except: Set<String> = []) -> (text: String, table: StandInTable) {
        var taken = Taken()
        let leave = Set(except.map(\.singleSpaced)), places = WordPlaces(text)
        func add(_ r: Range<String.Index>, _ kind: String) {
            if !leave.contains(String(text[r]).singleSpaced) { taken.add(r, kind) }
        }
        func addWords(_ words: [String], _ kind: String) {
            for word in Set(words).sorted(by: { ($0.count, $0) > ($1.count, $1) }) where word.trimmed.count > 1 {
                for r in places.ranges(of: word, anyCase: kind == "Private") { add(r, kind) }
            }
        }
        addWords(others, "Private")
        for (kind, p) in patterns {
            for r in p.ranges(in: text) {
                if kind == "Account", p.regex === AccountDetector.iban.regex,
                   !AccountDetector.validIBAN(text[r].filter { $0 != " " }) { continue }
                if kind == "Card", !SecretDetector.luhn(String(text[r])) { continue }
                add(r, kind)
            }
        }
        addWords(names, "Person")

        var table = StandInTable(), counts: [String: Int] = [:], known: [String: String] = [:], used: [String: Set<String>] = [:]
        var out = "", at = text.startIndex
        for (r, kind) in taken.parts {
            let original = String(text[r]), same = original.singleSpaced
            let holder: String
            if let before = known[same] {
                holder = before
            } else {
                let there = used[kind] ?? numbers(after: kind, in: text)
                used[kind] = there
                var n = counts[kind, default: 0] + 1
                while there.contains(String(n)) { n += 1 }
                counts[kind] = n
                holder = "\(kind) \(n)"
                known[same] = holder
                table.swaps.append(StandIn(placeholder: holder, original: original))
            }
            out += text[at..<r.lowerBound] + holder
            at = r.upperBound
        }
        return (out + text[at...], table)
    }

    /// The numbers that a stand-in can't have, because the text already says such a thing. "Person 12" also rules out 1.
    private static func numbers(after kind: String, in text: String) -> Set<String> {
        var all = Set<String>()
        for digits in Pattern(NSRegularExpression.escapedPattern(for: kind) + " ([0-9]{1,9})", [.caseInsensitive]).ranges(in: text, group: 1).map({ text[$0] }) {
            for length in 1...digits.count { all.insert(String(digits.prefix(length))) }
        }
        return all
    }

    /// What a note on screen may show. Money and identity numbers stay out of it, in case someone else can see the screen.
    public static func label(_ s: StandIn) -> String {
        ["Secret", "Card", "Account", "ID number", "Wallet"].contains { s.placeholder.hasPrefix($0 + " ") } ? s.placeholder : s.original
    }

    /// Where a text uses these stand-ins, also as "[Person 1]" or "person_1". One pattern for all of them, since a long list has hundreds.
    private func uses(in text: String) -> [(place: Range<String.Index>, swap: StandIn)] {
        guard !swaps.isEmpty else { return [] }
        let byName = Dictionary(swaps.map { ($0.placeholder.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        let kinds = Set(swaps.map { $0.placeholder.split(separator: " ").dropLast().joined(separator: "[ _]") }).sorted().joined(separator: "|")
        let pattern = Pattern(#"[\[{<]?(?<!\w)((?:"# + kinds + #")[ _][0-9]+)(?!\w)[\]}>]?"#, [.caseInsensitive])
        return pattern.regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { m in
            guard let place = Range(m.range, in: text), let name = Range(m.range(at: 1), in: text),
                  let swap = byName[text[name].lowercased().replacingOccurrences(of: "_", with: " ")] else { return nil }
            return (place, swap)
        }
    }

    public func appears(in text: String) -> Bool { !uses(in: text).isEmpty }

    /// The stand-ins that an answer uses, in the order they were made.
    public func found(in text: String) -> [StandIn] {
        let used = Set(uses(in: text).map(\.swap.placeholder))
        return swaps.filter { used.contains($0.placeholder) }
    }

    /// One pass over the answer, so a restored detail is never swapped again.
    public func restore(_ text: String) -> String {
        var out = "", at = text.startIndex
        for (place, swap) in uses(in: text) {
            out += text[at..<place.lowerBound] + swap.original
            at = place.upperBound
        }
        return out + text[at...]
    }
}

/// The parts of a text that get a stand-in, in order. The first to ask for a part has it.
private struct Taken {
    private(set) var parts: [(place: Range<String.Index>, kind: String)] = []

    mutating func add(_ r: Range<String.Index>, _ kind: String) {
        var low = 0, high = parts.count
        while low < high {
            let middle = (low + high) / 2
            if parts[middle].place.lowerBound < r.lowerBound { low = middle + 1 } else { high = middle }
        }
        if low > 0, parts[low - 1].place.upperBound > r.lowerBound { return }
        if low < parts.count, parts[low].place.lowerBound < r.upperBound { return }
        parts.insert((r, kind), at: low)
    }
}

/// Where each word of a text is, so that hundreds of names don't each need a search of all of it.
private struct WordPlaces {
    private static let word = Pattern(#"\w+"#)
    private let text: String
    private var starts: [String: [String.Index]] = [:]

    init(_ text: String) {
        self.text = text
        for r in Self.word.ranges(in: text) { starts[text[r].lowercased(), default: []].append(r.lowerBound) }
    }

    /// A name matches however it is spaced, since web pages often use non-breaking spaces. It must not be part of a longer word.
    func ranges(of name: String, anyCase: Bool) -> [Range<String.Index>] {
        let parts = name.split(whereSeparator: \.isWhitespace)
        let pattern = Pattern("(?<!\\w)" + parts.map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: #"\s+"#) + "(?!\\w)", anyCase ? [.caseInsensitive] : [])
        guard let first = parts.first.map(String.init), let start = Self.word.ranges(in: first).first, start.lowerBound == first.startIndex else { return pattern.ranges(in: text) }
        return (starts[first[start].lowercased()] ?? []).compactMap { at in
            // A little more than the name, for its spaces and the letter after it.
            let end = text.index(at, offsetBy: name.count + 20, limitedBy: text.endIndex) ?? text.endIndex
            let near = String(text[at..<end])
            guard let r = pattern.ranges(in: near).first, r.lowerBound == near.startIndex else { return nil }
            return at..<text.index(at, offsetBy: near.distance(from: near.startIndex, to: r.upperBound))
        }
    }
}

extension String {
    /// Every run of spaces, non-breaking ones too, as one plain space.
    var singleSpaced: String { split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}
