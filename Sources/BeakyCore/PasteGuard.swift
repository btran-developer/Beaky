import Foundation

public struct Risk: Equatable, Sendable {
    public let reasons: [String]
}

/// Reads a command before you run it. Built-in rules only, nothing is looked up.
public enum PasteGuard {
    static let shell = #"(?:sudo\s+)?(?:/(?:usr/)?bin/)?(?:env\s+)?(?:ba|z|da|k)?sh\b"#
    static let runner = "(?:\(shell)|(?:sudo\\s+)?(?:python3?|perl|ruby|node|osascript)\\b)"
    static let fetch = #"\b(?:curl|wget)\b"#
    static let host = Pattern(#"https?://(?:[^\s/@]+@)?([^\s/"'`:?#)]+)"#, [.caseInsensitive])

    static let rules: [(Pattern, (String) -> [String])] = [
        (Pattern("\(fetch)[^|;\\n]*\\|(?:[^|;\\n]*\\|)*\\s*\(runner)", [.caseInsensitive]), fetchAndRun),
        (Pattern("(?:\(runner)[^\\n]*|\\beval\\b[^\\n]*|\\bsource\\s*)(?:\\$\\(|`|<\\()\\s*\(fetch)", [.caseInsensitive]), fetchAndRun),
        (Pattern("\(fetch)[^\\n]*(?:&&|;)[^\\n]*(?:chmod\\s+\\S*[x7]\\S*|\(runner)\\s+\\S)", [.caseInsensitive]), fetchAndRun),
        (Pattern("base64\\s+(?:-d|-D|--decode)[^\\n]*\\|\\s*\(runner)", [.caseInsensitive]),
         { _ in ["Unscrambles hidden text and runs it, so you cannot see what it does"] }),
        (Pattern(#"\b(?:powershell|pwsh)\b[^\n]*(?:-e(?:nc|ncodedcommand)?\s+[A-Za-z0-9+/=]{16,}|\biex\b|invoke-expression|downloadstring)|\bmshta\s+https?:|\biwr\b[^\n]*\|\s*iex\b"#, [.caseInsensitive]),
         { _ in ["Downloads or unscrambles a Windows script and runs it straight away"] }),
        (Pattern(#"osascript[^\n]*(?:hidden answer|password)"#, [.caseInsensitive]),
         { _ in ["Shows a fake box that asks for your password"] }),
        (Pattern(#"\brm\s+(?:-[a-zA-Z]+\s+|--\S+\s+)*-(?:[a-zA-Z]*[rR][a-zA-Z]*)\s+(?:-\S+\s+)*["']?(?:/|~|\$HOME)/?\*?["']?(?=\s|;|&|$)"#, [.anchorsMatchLines]),
         { _ in ["Deletes everything in your home folder or on the whole disk"] }),
        (Pattern(#"\bdd\b[^\n]*\bof=/dev/r?(?:disk|sd|nvme)|\bdiskutil\s+erase|\bmkfs\b"#, [.caseInsensitive]),
         { _ in ["Erases a disk"] }),
        (Pattern(#"xattr\s+-\S*[cd]\S*\s[^\n]*(?:quarantine|\.app|\.dmg|/tmp)|spctl\s+--(?:master|global)-disable"#, [.caseInsensitive]),
         { _ in ["Turns off a macOS safety check"] }),
        (Pattern(#"/dev/tcp/|\bnc\b[^\n]*\s-[a-z]*e\b"#),
         { _ in ["Gives another computer control of this one"] }),
        (Pattern(#":\(\)\s*\{\s*:\|:&\s*\};:"#), { _ in ["Freezes the computer"] }),
    ]
    static let trap = Pattern(#"captcha|not a robot|verif(?:y|ication)|human"#, [.caseInsensitive])
    static let hidden = Pattern("[\u{202A}-\u{202E}\u{2066}-\u{2069}\u{200B}\u{2060}]")

    static func fetchAndRun(_ t: String) -> [String] {
        let from = host.first(in: t, group: 1).map { " from \($0)" } ?? " from the internet"
        return ["Downloads a script\(from)", "Runs it straight away, before you can read it"]
    }

    public static func check(_ text: String) -> Risk? {
        guard text.count < 100_000 else { return nil }
        // Join lines that end in a backslash, as a shell would.
        let t = text.replacingOccurrences(of: "\\\n", with: " ")
        var reasons: [String] = []
        for (pattern, explain) in rules where pattern.matches(t) {
            for r in explain(t) where !reasons.contains(r) { reasons.append(r) }
        }
        let isCommand = !reasons.isEmpty
        if isCommand, trap.matches(t) { reasons.append("Mentions proving you are human, which real sites never do in Terminal") }
        if hidden.matches(t), isCommand || Classifier.kind(of: t) == .code {
            reasons.append("Contains invisible characters that hide part of it")
        }
        return reasons.isEmpty ? nil : Risk(reasons: reasons)
    }

    /// Where people write their own commands, so a warning on copying would only nag. Pasting one still asks.
    public static let writesCommands: Set<String> = [
        "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "com.mitchellh.ghostty", "net.kovidgoyal.kitty",
        "com.microsoft.VSCode", "com.apple.dt.Xcode", "dev.zed.Zed", "com.todesktop.230313mzl4w4u92",
    ]

    /// The same command without its final line breaks, so pasting cannot run it.
    public static func withoutRunning(_ text: String) -> String { text.trimmed }
}
