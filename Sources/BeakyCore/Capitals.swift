import Foundation

/// Ways to change the capitals in a copy. Web and email addresses stay as they are, since a changed capital can break a link.
public enum Capitals: String, CaseIterable, Sendable {
    case sentence = "Sentence case", title = "Title Case", upper = "UPPERCASE", lower = "lowercase"

    /// An address in the first group, or a word. A dot or an apostrophe inside a word belongs to it, as in “e.g.” and “don’t”.
    private static let piece = Pattern(#"(\b[a-z][a-z0-9+.-]{1,20}://\S+|\bwww\.\S+|[\w.+-]{1,64}@[\w-]+(?:\.[\w-]+)+)|[\p{L}\p{N}]+(?:['’.][\p{L}\p{N}]+)*"#, [.caseInsensitive])
    private static let sentenceEnd = Pattern(#"[.!?…]["'”’)\]]*\s"#)
    private static let small: Set<String> = ["a", "an", "the", "and", "but", "or", "nor", "for", "of", "on", "in", "to", "at", "by", "with", "from", "as"]

    public func apply(to text: String) -> String {
        let whole = NSRange(text.startIndex..., in: text)
        let found = Self.piece.regex.matches(in: text, range: whole).compactMap { m in
            Range(m.range, in: text).map { (range: $0, isAddress: m.range(at: 1).location != NSNotFound) }
        }
        // In a text without small letters, capitals say nothing about a word.
        let shouted = !found.contains { !$0.isAddress && text[$0.range].contains(where: \.isLowercase) }
        let lastWord = found.last { !$0.isAddress }?.range
        var out = "", at = text.startIndex, starts = true, before = ""
        for (range, isAddress) in found {
            let gap = text[at..<range.lowerBound]
            if Self.startsSentence(after: before, gap: gap, in: text) { starts = true }
            out += gap
            let word = String(text[range])
            if isAddress {
                out += word
                starts = word.last.map { ".!?".contains($0) } == true
            } else {
                out += changed(word, starts: starts, ends: range == lastWord, shouted: shouted)
                starts = false
            }
            (at, before) = (range.upperBound, word)
        }
        return out + text[at...]
    }

    private func changed(_ word: String, starts: Bool, ends: Bool, shouted: Bool) -> String {
        let low = word.lowercased()
        switch self {
        case .upper: return word.uppercased()
        case .lower: return low
        case .sentence, .title:
            if Self.isSpelledSo(word, shouted: shouted) { return word }
            let isI = low == "i" || low.hasPrefix("i'") || low.hasPrefix("i’")
            let capital = starts || isI || self == .title && (ends || !Self.small.contains(low))
            return capital ? low.prefix(1).uppercased() + low.dropFirst() : low
        }
    }

    /// A name such as NASA or iPhone keeps its capitals. “hELLO” is only Caps Lock.
    private static func isSpelledSo(_ word: String, shouted: Bool) -> Bool {
        let letters = Array(word.prefix { $0 != "'" && $0 != "’" }.filter(\.isLetter))
        guard letters.count > 1, !shouted else { return false }
        if letters.allSatisfy(\.isUppercase) { return true }
        if letters.count > 2, letters.last == "s", letters.dropLast().allSatisfy(\.isUppercase) { return true }
        if letters.count > 2, letters[0].isLowercase, letters.dropFirst().allSatisfy(\.isUppercase) { return false }
        return zip(letters, letters.dropFirst()).contains { $0.isLowercase && $1.isUppercase }
    }

    private static func startsSentence(after word: String, gap: Substring, in text: String) -> Bool {
        let lines = gap.filter(\.isNewline).count
        if lines > 1 { return true }
        if lines == 1, let end = gap.firstIndex(where: \.isNewline) {
            // A long line was most likely cut by a page's width, and its sentence goes on.
            let line = text[..<end].suffix(40)
            if line.count < 40 || line.contains(where: \.isNewline) { return true }
            if gap[end...].contains(where: { "-*•–".contains($0) }) { return true }
        }
        // The dot after “e.g” belongs to it.
        if word.contains("."), gap.first == "." { return false }
        return sentenceEnd.matches(String(gap))
    }
}
