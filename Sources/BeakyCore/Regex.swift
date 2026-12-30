import Foundation

/// A small wrapper so patterns are compiled once and read easily.
struct Pattern {
    let regex: NSRegularExpression

    init(_ pattern: String, _ options: NSRegularExpression.Options = []) {
        // Every pattern is a literal in this module and is covered by tests.
        regex = try! NSRegularExpression(pattern: pattern, options: options)
    }

    func ranges(in text: String, group: Int = 0) -> [Range<String.Index>] {
        regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap { Range($0.range(at: group), in: text) }
    }

    func matches(_ text: String) -> Bool {
        regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    func first(in text: String, group: Int = 0) -> String? {
        guard let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: group), in: text) else { return nil }
        return String(text[r])
    }

    /// Whether these come after each other, with none of `apart` in between. The same as `a[^\n]*b`, but that would search the rest
    /// of the line again from every `a`, which takes minutes on one long line. This goes through the text once for each pattern.
    static func follow(_ steps: [Pattern], without apart: String, in text: String) -> Bool {
        let units = Array(text.utf16), stops = Set(apart.utf16), whole = NSRange(location: 0, length: units.count)
        func places(_ p: Pattern) -> [NSRange] { p.regex.matches(in: text, range: whole).map(\.range) }
        guard let first = steps.first else { return false }
        var reached = places(first)
        for step in steps.dropFirst() where !reached.isEmpty {
            var next: [NSRange] = [], i = 0, stop = -1
            for place in places(step) {
                // The nearest one before it leaves the least in between.
                var from: Int?
                while i < reached.count, reached[i].upperBound <= place.location { from = reached[i].upperBound; i += 1 }
                if let from {
                    stop = max(stop, from)
                    while stop < units.count, !stops.contains(units[stop]) { stop += 1 }
                }
                if place.location <= stop { next.append(place) }
            }
            reached = next
        }
        return !reached.isEmpty
    }

    func replace(in text: String, with template: String) -> String {
        regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: template)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
