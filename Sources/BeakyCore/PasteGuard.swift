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

    /// What gives a command away: one pattern, or a few that come after each other.
    struct Sign {
        let steps: [Pattern], apart: String

        /// Never write `a[^\n]*b` in one pattern. Give both here, and see `Pattern.follow`.
        init(_ steps: String..., without apart: String = "\n", options: NSRegularExpression.Options = [.caseInsensitive]) {
            (self.steps, self.apart) = (steps.map { Pattern($0, options) }, apart)
        }

        func isIn(_ text: String) -> Bool { steps.count == 1 ? steps[0].matches(text) : Pattern.follow(steps, without: apart, in: text) }
    }

    static let rules: [([Sign], (String) -> [String])] = [
        ([Sign(fetch, "\\|\\s*\(runner)", without: ";\n"),
          Sign("\(runner)|\\beval\\b", "(?:\\$\\(|`|<\\()\\s*\(fetch)"),
          Sign("\\bsource\\s*(?:\\$\\(|`|<\\()\\s*\(fetch)"),
          Sign(fetch, "&&|;", "chmod\\s+\\S*[x7]|\(runner)\\s+\\S")], fetchAndRun),
        ([Sign("base64\\s+(?:-d|-D|--decode)", "\\|\\s*\(runner)")],
         { _ in ["Unscrambles hidden text and runs it, so you cannot see what it does"] }),
        ([Sign(#"\b(?:powershell|pwsh)\b"#, #"-e(?:nc|ncodedcommand)?\s+[A-Za-z0-9+/=]{16,}|\biex\b|invoke-expression|downloadstring"#),
          Sign(#"\bmshta\s+https?:"#), Sign(#"\biwr\b"#, #"\|\s*iex\b"#)],
         { _ in ["Downloads or unscrambles a Windows script and runs it straight away"] }),
        ([Sign("osascript", "hidden answer|password")],
         { _ in ["Shows a fake box that asks for your password"] }),
        ([Sign(#"(?<![-\w])rm\s++(?=(?:-\S++\s++)*?-(?=[a-zA-Z]++\s)[a-zA-Z]*[rR])(?:-\S++\s++)++["']?(?:/|~|\$HOME)/?\*?["']?(?=\s|;|&|$)"#, options: [.anchorsMatchLines])],
         { _ in ["Deletes everything in your home folder or on the whole disk"] }),
        ([Sign(#"\bdd\b"#, #"\bof=/dev/r?(?:disk|sd|nvme)"#), Sign(#"\bdiskutil\s+erase|\bmkfs\b"#)],
         { _ in ["Erases a disk"] }),
        ([Sign(#"xattr\s+-(?=\S*[cd])\S++\s"#, #"quarantine|\.app|\.dmg|/tmp"#), Sign(#"spctl\s+--(?:master|global)-disable"#)],
         { _ in ["Turns off a macOS safety check"] }),
        ([Sign("/dev/tcp/", options: []), Sign(#"\bnc\b"#, #"\s-[a-z]*e\b"#, options: [])],
         { _ in ["Gives another computer control of this one"] }),
        ([Sign(#":\(\)\s*\{\s*:\|:&\s*\};:"#)], { _ in ["Freezes the computer"] }),
    ]
    static let trap = Pattern(#"captcha|not a robot|verif(?:y|ication)|human"#, [.caseInsensitive])
    static let hidden = Pattern("[\u{202A}-\u{202E}\u{2066}-\u{2069}\u{200B}\u{2060}]")

    static func fetchAndRun(_ t: String) -> [String] {
        let from = host.first(in: t, group: 1).map { " from \($0)" } ?? " from the internet"
        return ["Downloads a script\(from)", "Runs it straight away, before you can read it"]
    }

    public static func check(_ text: String) -> Risk? {
        guard text.utf8.count < Intake.longest else { return nil }
        // Join lines that end in a backslash, as a shell would.
        let t = text.replacingOccurrences(of: "\\\n", with: " ")
        var reasons: [String] = []
        for (signs, explain) in rules where signs.contains(where: { $0.isIn(t) }) {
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
