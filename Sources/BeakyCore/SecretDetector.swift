import Foundation

/// Spots copies that should never be kept. Returns a plain label, or nil.
public enum SecretDetector {
    /// Reads a word with dashes once, from its start. Starting at each "eyJ" in it would read the rest of a long one again and again.
    static let signIn = Pattern(#"(?<![\w-])(?>[\w-]*?\beyJ)[\w-]{8,}+\.eyJ[\w-]{8,}+\.[\w-]{8,}"#)
    static let known: [(String, Pattern)] = [
        ("private key", Pattern(#"-----BEGIN [A-Z ]*PRIVATE KEY-----(?:[\s\S]*?-----END [A-Z ]*PRIVATE KEY-----|[\s\S]*)"#)),
        ("access key", Pattern(#"\b(sk-[A-Za-z0-9_-]{20,}|sk_live_\w{16,}|rk_live_\w{16,}|gh[pousr]_\w{30,}|github_pat_\w{30,}|glpat-[\w-]{18,}|npm_\w{30,}|xox[abeoprs]-[\w-]{10,}|AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|AIza[\w-]{35})"#)),
        ("sign-in token", signIn),
        // Starts at the "://" and looks back, or it would read ahead from every word of a long text.
        ("sign-in link", Pattern(#"(?<=\b[a-z][a-z0-9+.-]{0,30})://[^\s/:@]+:(?<secret>[^\s/@]+)@\S+"#, [.caseInsensitive])),
        // A name has an end, or one long word would be read again from every "password" in it.
        ("password", Pattern(#"(?m)^[^\S\r\n]*(export\s+)?[\w.-]{0,80}(password|passwd|secret|api_?key|access_?token)[\w.-]{0,80}\s*[:=]\s*['"]?(?<secret>[^\s'"<>{}$]{8,})['"]?\s*$"#, [.caseInsensitive])),
    ]
    static let card = Pattern(#"(?<![\w.])\d(?:[ -]?\d){12,18}(?!\w|\.\d)"#)
    static let hexOrID = Pattern(#"^[0-9a-fA-F-]+$"#)
    static let token = Pattern(#"^[A-Za-z0-9_\-+/=.!@#$%^&*~]{16,200}$"#)

    public static func label(for text: String) -> String? {
        let t = text.trimmed
        guard t.prefix(8).count == 8 else { return nil }
        for (label, pattern) in known where pattern.matches(t) { return label }
        // The rest is only for a copy that is nothing but the secret.
        guard t.utf8.count < 1_000 else { return nil }
        if t.count < 60, card.ranges(in: t).contains(where: { luhn(String(t[$0])) }) { return "card number" }
        return looksRandom(t) ? "access key" : nil
    }

    /// Where the secrets are in a text. Of a link or a line with a password, only the password, so the rest still says what it is for.
    static func places(in text: String) -> [Range<String.Index>] {
        known.flatMap { label, pattern in
            pattern.regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { m in
                Range(["sign-in link", "password"].contains(label) ? m.range(withName: "secret") : m.range, in: text)
            }
        }
    }

    /// The start of a command, to read before it runs. Its passwords and keys are dots, in case someone else can see the screen.
    /// A "password" that could itself do something stays readable, or a command could hide its worst part in one.
    public static func readable(_ command: String, most: Int = 3_000) -> String {
        // A little more than is shown, so a key at the cut is still known as one.
        let text = String(command.prefix(most + 500))
        var out = "", at = text.startIndex
        for r in places(in: text).sorted(by: { $0.lowerBound < $1.lowerBound }) where r.lowerBound >= at {
            if text[r].contains(where: { "$`|;&()<>".contains($0) }) || PasteGuard.check(String(text[r])) != nil { continue }
            out += text[at..<r.lowerBound] + "••••••"
            at = r.upperBound
        }
        return String((out + text[at...]).prefix(most))
    }

    /// One unbroken run of mixed characters with no pattern to it.
    static func looksRandom(_ t: String) -> Bool {
        guard token.matches(t), !hexOrID.matches(t), !Classifier.link.matches(t),
              !t.hasPrefix("/"), !t.hasPrefix("~"), !t.hasPrefix("./"),
              t.filter({ $0 == "/" }).count < 3, t.filter({ $0 == "." }).count < 2,
              t.filter({ $0 == "-" || $0 == "_" }).count < 4,
              AccountDetector.find(in: t) == nil else { return false }
        let digits = t.filter(\.isNumber).count
        guard digits >= 2, t.contains(where: \.isUppercase), t.contains(where: \.isLowercase) else { return false }
        // A capital followed by a small letter is how ordinary words start, so it does not count.
        let switches = zip(t, t.dropFirst()).filter {
            charClass($0) != charClass($1) && !($0.isUppercase && $1.isLowercase)
        }.count
        return Double(switches) / Double(t.count) > 0.3 && entropy(t) > 3.3
    }

    private static func charClass(_ c: Character) -> Int {
        c.isNumber ? 0 : c.isUppercase ? 1 : c.isLowercase ? 2 : 3
    }

    static func entropy(_ t: String) -> Double {
        var counts: [Character: Double] = [:]
        for c in t { counts[c, default: 0] += 1 }
        let n = Double(t.count)
        return counts.values.reduce(0) { $0 - ($1 / n) * log2($1 / n) }
    }

    static func luhn(_ s: String) -> Bool {
        let d = s.compactMap(\.wholeNumberValue)
        guard (13...19).contains(d.count), Set(d).count > 1, (2...6).contains(d[0]) else { return false }
        let sum = d.reversed().enumerated().reduce(0) { acc, e in
            guard e.offset % 2 == 1 else { return acc + e.element }
            let x = e.element * 2
            return acc + (x > 9 ? x - 9 : x)
        }
        return sum % 10 == 0
    }
}
