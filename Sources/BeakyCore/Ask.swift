import Foundation

/// Finds a copy from a loose description, such as "the address Dana sent last week".
/// It reads times, apps and kinds out of the words, and scores each copy on what is left.
public struct Ask: Equatable, Sendable {
    public private(set) var since: Date?
    public private(set) var until: Date?
    public private(set) var kind: ClipKind?
    public private(set) var app: String?
    public private(set) var words: [String] = []

    static let small: Set<String> = [
        "a", "an", "the", "that", "this", "those", "these", "it", "i", "my", "me", "we", "our", "he", "she", "they", "his", "her", "their",
        "of", "to", "in", "on", "at", "from", "for", "with", "about", "by", "and", "or", "was", "is", "were", "are", "had", "has", "have",
        "copy", "copied", "copies", "clip", "thing", "something", "one", "some", "what", "where", "when", "which", "who", "find", "show", "get",
        "got", "sent", "gave", "saw", "earlier", "ago", "please", "beaky",
    ]
    static let kinds: [String: ClipKind] = [
        "link": .link, "links": .link, "url": .link, "website": .link, "webpage": .link, "site": .link,
        "picture": .image, "pictures": .image, "image": .image, "images": .image, "photo": .image, "screenshot": .image, "screenshots": .image,
        "code": .code, "command": .code, "commands": .code, "snippet": .code,
    ]
    /// Words for what a copy looks like, which are rarely written in the copy itself.
    static let shapes: [String: Pattern] = [
        "email": Pattern(#"[\w.+-]+@[\w-]+\.\w+"#),
        "phone": Pattern(#"\+?\d[\d ().-]{7,}\d"#),
        "address": Pattern(#"\b\d{1,5}\s+(?:\p{Lu}[\p{L}'’.]+\s*){1,4}"#),
        "price": Pattern(#"[$€£¥]\s?\d"#), "amount": Pattern(#"[$€£¥]\s?\d"#), "total": Pattern(#"[$€£¥]\s?\d"#), "cost": Pattern(#"[$€£¥]\s?\d"#),
        "date": Pattern(#"\b\d{1,4}[/.-]\d{1,2}[/.-]\d{1,4}\b|\b(?i:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.? \d{1,2}\b|\b\d{1,2} (?i:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)"#),
        "number": Pattern(#"\d{2,}"#),
    ]

    /// `apps` are the names of apps that copies came from.
    public init(_ question: String, apps: [String] = [], now: Date = Date(), calendar: Calendar = .current) {
        var rest = question.lowercased().map { $0.isLetter || $0.isNumber || "@.-+$'’".contains($0) ? $0 : " " }
            .split(separator: " ").map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: ".-'’")) }.filter { !$0.isEmpty }
        let today = calendar.startOfDay(for: now)
        func day(_ n: Int) -> Date { calendar.date(byAdding: .day, value: n, to: today) ?? today }
        func take(_ phrase: String) -> Bool {
            let p = phrase.split(separator: " ").map(String.init)
            guard rest.count >= p.count, let i = (0...(rest.count - p.count)).first(where: { Array(rest[$0..<($0 + p.count)]) == p }) else { return false }
            rest.removeSubrange(i..<(i + p.count))
            return true
        }

        if take("just now") { since = now - 600 }
        else if take("this morning") { (since, until) = (today, today + 12 * 3_600) }
        else if take("last night") { (since, until) = (day(-1) + 17 * 3_600, today + 4 * 3_600) }
        else if take("yesterday") { (since, until) = (day(-1), today) }
        else if take("today") { since = today }
        else if take("last week") { (since, until) = (day(-14), day(-1)) } // people use it loosely
        else if take("this week") { since = day(-7) }
        else if take("last month") { (since, until) = (day(-62), day(-7)) }
        else if let i = rest.firstIndex(where: { ["days", "day", "hours", "hour", "weeks", "week"].contains($0) }), i > 0, i + 1 < rest.count, rest[i + 1] == "ago",
                let n = Int(rest[i - 1]) ?? ["a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5][rest[i - 1]], (1...90).contains(n) {
            let unit = rest[i]
            if unit.hasPrefix("hour") { (since, until) = (now - Double(n + 1) * 3_600, now - Double(n - 1) * 3_600) }
            else {
                let days = unit.hasPrefix("week") ? n * 7 : n, slack = unit.hasPrefix("week") ? 3 : 0
                (since, until) = (day(-days - slack), day(-days + slack + 1))
            }
            rest.removeSubrange((i - 1)...(i + 1))
        } else if let i = rest.firstIndex(where: { Self.weekdays.contains($0) }), let want = Self.weekdays.firstIndex(of: rest[i]) {
            let back = (calendar.component(.weekday, from: today) - 1 - want + 7) % 7
            (since, until) = (day(-back), day(-back + 1))
            rest.remove(at: i)
            _ = take("last")
        }

        for name in apps.sorted(by: { $0.count > $1.count }) where app == nil && take(name.lowercased()) { app = name }
        if let i = rest.firstIndex(where: { Self.kinds[$0] != nil }) { kind = Self.kinds[rest.remove(at: i)] }
        words = rest.filter { !Self.small.contains($0) && ($0.count > 1 || $0.first!.isNumber) }
    }

    static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    /// The best matches first. `near` gives words of similar meaning, from the Mac's own language tools.
    public func best(in clips: [Clip], near: (String) -> [String] = { _ in [] }, limit: Int = 20) -> [Clip] {
        guard !words.isEmpty || since != nil || kind != nil || app != nil else { return [] }
        let similar = Dictionary(uniqueKeysWithValues: Set(words).map { ($0, near($0).map { $0.lowercased() }) })
        var scored: [(Clip, Double)] = []
        for c in clips where c.kind != .secret {
            if let since, c.copiedAt < since { continue }
            if let until, c.copiedAt >= until { continue }
            if let kind, c.kind != kind { continue }
            if let app, c.source != app { continue }
            guard !words.isEmpty else { scored.append((c, 1)); continue }
            let text = "\(c.name ?? "") \(c.text.prefix(20_000))", low = text.lowercased()
            let has = Set(low.split { !$0.isLetter && !$0.isNumber }.map(String.init))
            var sum = 0.0
            for w in words {
                if has.contains(w) { sum += 1 }
                else if low.contains(w) || (w.count > 4 && has.contains { $0.count > 3 && w.hasPrefix($0) }) { sum += 0.9 }
                else if let shape = Self.shapes[w], shape.matches(text) { sum += 0.8 }
                else if similar[w]?.contains(where: has.contains) == true { sum += 0.6 }
            }
            let score = sum / Double(words.count)
            if score >= 0.34 { scored.append((c, score)) }
        }
        return scored.sorted { ($0.1, $0.0.copiedAt) > ($1.1, $1.0.copiedAt) }.prefix(limit).map(\.0)
    }
}
