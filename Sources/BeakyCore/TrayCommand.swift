import Foundation

/// The command `beaky-tray`, which a coding agent runs to use the tray. `AgentSkill` tells the agent how.
public struct TrayCommand {
    public struct Answer: Equatable, Sendable {
        /// For the agent, and what went wrong.
        public var out = Data(), problem = ""
        public var code: Int32 { problem.isEmpty ? 0 : 1 }
    }
    static let longest = 200_000
    static let usage = """
        Use: beaky-tray list                      the copies on the tray, with an id for each
             beaky-tray read <id>                 one of them
             beaky-tray picture <id> > <file>     the picture itself, as a PNG
             beaky-tray give <title> < <file>     leaves text in Beaky for the person
             beaky-tray manual                    how to use Beaky, and what it can do
        """
    /// Until version 2.5 an agent's settings started this without any words, and spoke MCP with it.
    static let moved = "Beaky’s tray is a command now. In Beaky’s Settings, click Connect. Then take the old connection out of your agent’s settings, for Claude Code with: claude mcp remove --scope user beaky\n"

    private let tray: () -> Tray?, report: (TrayEvent) -> Void, now: () -> Date, agent: String

    public init(agent: String, tray: @escaping () -> Tray?, report: @escaping (TrayEvent) -> Void, now: @escaping () -> Date = { Date() }) {
        (self.agent, self.tray, self.report, self.now) = (agent, tray, report, now)
    }

    /// The agents that say who they are to the commands they run.
    public static func agent(in environment: [String: String]) -> String {
        for (key, name) in [("CLAUDECODE", "Claude Code"), ("CURSOR_AGENT", "Cursor"), ("GEMINI_CLI", "Gemini")] where environment[key]?.isEmpty == false { return name }
        return "An agent"
    }

    /// `input` is only read for `give`, since it can wait for a person to type.
    public func run(_ words: [String], input: () -> Data) -> Answer {
        guard let command = words.first else { return no(Self.moved + Self.usage) }
        let rest = Array(words.dropFirst())
        switch (command, rest.count) {
        // Nothing in it is the person's, so it needs no open tray and leaves no note.
        case ("manual", 0): return Answer(out: Data(ManualText.all.utf8))
        case ("list", 0), ("read", 1), ("picture", 1), ("give", 1...): break
        default: return no(Self.usage)
        }
        guard let open = tray(), open.closes > now() else { return no("Beaky’s tray is closed. Ask the person to open it in Beaky.") }

        if command == "list" {
            guard !open.items.isEmpty else { return say("The tray is open but empty.") }
            return say(open.items.map { "\($0.id): \($0.kind.rawValue), \($0.title)\($0.source.map { ", from \($0)" } ?? "")" }.joined(separator: "\n"))
        }
        if command == "give" {
            let title = Self.plain(rest.joined(separator: " "), 80), data = input()
            guard data.count <= Self.longest else { return no("That is too long for the tray. Keep it under 200 KB.") }
            guard let text = String(data: data, encoding: .utf8), !text.trimmed.isEmpty, !title.isEmpty else { return no("Give a title, and the text on standard input.") }
            // A shell ends what it passes on with a new line, which nobody wants to paste.
            report(TrayEvent(at: now(), agent: agent, what: .gave(title: title, text: text.hasSuffix("\n") ? String(text.dropLast()) : text)))
            return say("It is waiting in Beaky for the person to look over.")
        }
        guard let item = open.items.first(where: { $0.id == rest[0] }) else { return no("No copy with that id is on the tray.") }
        if command == "picture" {
            guard let png = item.png else { return no("That copy is not a picture, or it is too large. Use read.") }
            report(TrayEvent(at: now(), agent: agent, what: .read(title: item.title)))
            return Answer(out: png)
        }
        report(TrayEvent(at: now(), agent: agent, what: .read(title: item.title)))
        guard item.kind == .image else { return say(item.text) }
        return say("This is a picture. To see it: beaky-tray picture \(item.id) > picture.png" + (item.text.isEmpty ? "" : "\nThe words in it:\n\(item.text)"))
    }

    private func say(_ words: String) -> Answer { Answer(out: Data((words + "\n").utf8)) }
    private func no(_ why: String) -> Answer { Answer(problem: why) }

    /// One short line, since an agent chose the words and a person will read them in Beaky's window.
    static func plain(_ s: String, _ most: Int) -> String {
        String(String(s.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }).singleSpaced.prefix(most))
    }
}
