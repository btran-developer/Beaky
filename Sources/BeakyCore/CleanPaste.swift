import Foundation

public struct Cleaned: Equatable, Sendable {
    public let text: String
    /// Plain descriptions of what was tidied, for showing to the person.
    public let changes: [String]
}

public enum CleanPaste {
    static let url = Pattern(#"https?://[^\s<>"']+"#, [.caseInsensitive])
    static let tracker = Pattern(#"^(utm_\w+|fbclid|gclid|gbraid|wbraid|dclid|msclkid|yclid|igshid|igsh|mc_cid|mc_eid|_hsenc|_hsmi|mkt_tok|ref_src|vero_id|oly_\w+_id)$"#, [.caseInsensitive])
    static let invisible = Pattern("[\u{200B}\u{2060}\u{FEFF}\u{00AD}\u{202A}-\u{202E}\u{2066}-\u{2069}]")
    static let listItem = Pattern(#"^\s*([-*•‣◦–]|\d{1,3}[.)]|[a-zA-Z][.)])\s"#)

    public static func clean(_ text: String) -> Cleaned {
        var t = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var changes: [String] = []

        let visible = invisible.replace(in: t, with: "").replacingOccurrences(of: "\u{00A0}", with: " ")
        if visible != t { t = visible; changes.append("Removed invisible characters") }

        let (untracked, trackers) = removeTrackers(t)
        if trackers > 0 {
            t = untracked
            changes.append("Removed \(trackers) \(trackers == 1 ? "tracker" : "trackers") from the link")
        }
        if Classifier.kind(of: t) != .code {
            let (joined, count) = joinBrokenLines(t)
            if count > 0 { t = joined; changes.append("Joined \(count) broken \(count == 1 ? "line" : "lines")") }
        }
        // Without the first part, it would start over at each space of a long row of them.
        let tidy = Pattern(#"(?<![ \t])[ \t]+$"#, [.anchorsMatchLines]).replace(in: t, with: "")
        let spaced = Pattern(#"\n{3,}"#).replace(in: tidy, with: "\n\n").trimmingCharacters(in: .newlines)
        if spaced != t { t = spaced; changes.append("Trimmed extra space") }
        return Cleaned(text: t, changes: changes)
    }

    static func removeTrackers(_ text: String) -> (String, Int) {
        var out = "", at = text.startIndex, removed = 0
        for r in url.ranges(in: text) {
            let link = String(text[r])
            guard let q = link.firstIndex(of: "?") else { continue }
            let hash = link[q...].firstIndex(of: "#") ?? link.endIndex
            let parts = link[link.index(after: q)..<hash].split(separator: "&", omittingEmptySubsequences: false)
            let keep = parts.filter { !tracker.matches(String($0.prefix { $0 != "=" })) }
            guard keep.count < parts.count else { continue }
            removed += parts.count - keep.count
            let query = keep.isEmpty ? "" : "?" + keep.joined(separator: "&")
            out += text[at..<r.lowerBound] + link[..<q] + query + link[hash...]
            at = r.upperBound
        }
        return (out + text[at...], removed)
    }

    /// Joins lines that were cut by a page's width, and leaves lists, addresses and poems alone.
    static func joinBrokenLines(_ text: String) -> (String, Int) {
        let lines = text.components(separatedBy: "\n")
        guard lines.count > 1 else { return (text, 0) }
        let longest = lines.map(\.count).max() ?? 0
        guard longest >= 40 else { return (text, 0) }
        var out = [lines[0]], joins = 0
        for (prev, line) in zip(lines, lines.dropFirst()) {
            let p = prev.trimmed, l = line.trimmed
            let wasFull = Double(prev.count) >= Double(longest) * 0.7
            let continues = l.first.map { $0.isLowercase || $0.isNumber || "(\"“‘'".contains($0) } ?? false
            let ended = p.last.map { ".!?:;".contains($0) } ?? true
            let join = !p.isEmpty && !l.isEmpty && wasFull && !listItem.matches(line)
                && !line.hasPrefix("  ") && !line.hasPrefix("\t") && !line.hasPrefix(">")
                && (l.first!.isLowercase || (!ended && (continues || l.first!.isUppercase)))
            guard join else { out.append(line); continue }
            joins += 1
            // Changed in place, since a copy of a growing paragraph for each of its lines adds up.
            let i = out.count - 1
            while out[i].last == " " { out[i].removeLast() }
            if out[i].last == "-", out[i].dropLast().last?.isLetter == true, l.first!.isLowercase { out[i].removeLast() } else { out[i] += " " }
            out[i] += l
        }
        return (out.joined(separator: "\n"), joins)
    }
}
