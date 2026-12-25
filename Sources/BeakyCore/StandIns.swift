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
        ("Secret", Pattern(#"\b(?:sk-[A-Za-z0-9_-]{20,}|gh[pousr]_\w{30,}|github_pat_\w{30,}|AKIA[0-9A-Z]{16}|AIza[\w-]{35}|xox[abeoprs]-[\w-]{10,}|eyJ[\w-]{8,}\.eyJ[\w-]{8,}\.[\w-]{8,})"#)),
        ("Email", Pattern(#"\b[\w.+-]+@[\w-]+(?:\.[\w-]+)+\b"#)),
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
        var found: [(Range<String.Index>, String)] = []
        let leave = Set(except.map(\.singleSpaced))
        func add(_ r: Range<String.Index>, _ kind: String) {
            if !leave.contains(String(text[r]).singleSpaced), !found.contains(where: { $0.0.overlaps(r) }) { found.append((r, kind)) }
        }
        // A name matches however it is spaced, since web pages often use non-breaking spaces.
        func anySpaces(_ word: String) -> String {
            word.split(whereSeparator: \.isWhitespace).map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: #"\s+"#)
        }
        func addWords(_ words: [String], _ kind: String) {
            for word in Set(words).sorted(by: { ($0.count, $0) > ($1.count, $1) }) where word.trimmed.count > 1 {
                let p = Pattern("(?<!\\w)" + anySpaces(word) + "(?!\\w)", kind == "Private" ? [.caseInsensitive] : [])
                for r in p.ranges(in: text) { add(r, kind) }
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

        var table = StandInTable(), counts: [String: Int] = [:]
        var out = "", at = text.startIndex
        for (r, kind) in found.sorted(by: { $0.0.lowerBound < $1.0.lowerBound }) {
            let original = String(text[r])
            let holder: String
            if let known = table.swaps.first(where: { $0.original.singleSpaced == original.singleSpaced }) {
                holder = known.placeholder
            } else {
                var n = counts[kind, default: 0] + 1
                while text.range(of: "\(kind) \(n)", options: .caseInsensitive) != nil { n += 1 }
                counts[kind] = n
                holder = "\(kind) \(n)"
                table.swaps.append(StandIn(placeholder: holder, original: original))
            }
            out += text[at..<r.lowerBound] + holder
            at = r.upperBound
        }
        return (out + text[at...], table)
    }

    /// What a note on screen may show. Money and identity numbers stay out of it, in case someone else can see the screen.
    public static func label(_ s: StandIn) -> String {
        ["Secret", "Card", "Account", "ID number", "Wallet"].contains { s.placeholder.hasPrefix($0 + " ") } ? s.placeholder : s.original
    }

    private func pattern(_ holder: String) -> Pattern {
        let words = holder.split(separator: " ").map { NSRegularExpression.escapedPattern(for: String($0)) }
        return Pattern(#"[\[{<]?(?<!\w)"# + words.joined(separator: #"[ _]"#) + #"(?!\w)[\]}>]?"#, [.caseInsensitive])
    }

    public func appears(in text: String) -> Bool { swaps.contains { pattern($0.placeholder).matches(text) } }

    /// The stand-ins that an answer uses, in the order they were made.
    public func found(in text: String) -> [StandIn] { swaps.filter { pattern($0.placeholder).matches(text) } }

    public func restore(_ text: String) -> String {
        // One pass over the answer, so a restored detail is never swapped again.
        var hits: [(Range<String.Index>, String)] = []
        for s in swaps { hits += pattern(s.placeholder).ranges(in: text).map { ($0, s.original) } }
        var out = "", at = text.startIndex
        for (r, original) in hits.sorted(by: { $0.0.lowerBound < $1.0.lowerBound }) where r.lowerBound >= at {
            out += text[at..<r.lowerBound] + original
            at = r.upperBound
        }
        return out + text[at...]
    }
}

extension String {
    /// Every run of spaces, non-breaking ones too, as one plain space.
    var singleSpaced: String { split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}
