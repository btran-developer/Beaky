import Foundation

/// What Beaky brings up by itself, while you are busy in another app. Each can be switched off in Settings.
/// Replies to something you just did in Beaky, such as "Forgotten" with its Undo, are not news and stay beside the pointer.
public enum News: String, CaseIterable, Identifiable, Sendable {
    case secret, answer, habit, agent

    public var id: String { rawValue }

    /// Its name in Settings.
    public var name: String {
        switch self {
        case .secret: "Secrets taken off the clipboard"
        case .answer: "Real details put back"
        case .habit: "A new habit"
        case .agent: "Something from an agent"
        }
    }
}

/// The news you switched off. All of it is on at first.
public struct Silenced: Equatable, Sendable {
    public private(set) var news: Set<News>

    public init(_ news: Set<News> = []) { self.news = news }

    /// From the words kept in the settings. A name from another version is left out.
    public init(saved: String) { news = Set(saved.split(separator: ",").compactMap { News(rawValue: String($0)) }) }
    public var saved: String { News.allCases.filter(news.contains).map(\.rawValue).joined(separator: ",") }

    public subscript(_ n: News) -> Bool {
        get { news.contains(n) }
        set { if newValue { news.insert(n) } else { news.remove(n) } }
    }

    /// How much is still on, for Settings.
    public var summary: String {
        let on = News.allCases.count - news.count
        return on == 0 ? "Nothing" : news.isEmpty ? "Everything" : "\(on) of \(News.allCases.count)"
    }
}

/// What the speech bubble says: a short title, what to know or do, and at most one button.
public struct Message: Equatable, Sendable {
    public let news: News
    public let title: String, words: String
    public let button: String?
    /// Who handed things back and how many, so that messages about more of them can become one.
    private var agent = "", things = 0

    /// Long enough to look up and read it, and longer when there is something to click.
    public var stays: TimeInterval { button == nil ? 6 : 10 }

    /// What you just did comes first. An agent works by itself, so its message waits rather than take away an Undo.
    public func waits(for up: Message) -> Bool { news == .agent && up.news != .agent }

    /// This one with an earlier one that was not read yet. An agent can hand things back faster than anyone reads, so they become one message.
    public func after(_ earlier: Message?) -> Message {
        guard let earlier, news == .agent, earlier.news == .agent else { return self }
        return Self.handedBack(by: agent == earlier.agent ? agent : "Your agents", things + earlier.things, "")
    }

    private init(news: News, title: String, words: String, button: String?) {
        (self.news, self.title, self.words, self.button) = (news, title, words, button)
    }

    /// `keys` is the chosen shortcut in words, such as "Control Command V".
    public static func secretTakenOff(_ keys: String) -> Message {
        Message(news: .secret, title: "I’m holding your secret.",
                words: "Command V won’t paste it. Press \(keys) within \(span(History().secretLife)).", button: nil)
    }

    /// `secretKeys` is the shortcut when the answer holds a secret that was taken off the clipboard.
    public static func putBack(_ put: [StandIn], secretKeys: String? = nil) -> Message {
        Message(news: .answer, title: "The real details are back.",
                words: Answers.words(for: put) + (secretKeys.map { " It holds a secret, so paste it with \($0)." } ?? ""), button: "Undo")
    }

    public static func habit(_ route: Route) -> Message {
        Message(news: .habit, title: "Always clean these for you?",
                words: "Copies from \(route.from) that you paste into \(route.to). You cleaned the last\u{00A0}\(Habits.enough).", button: "Yes, always")
    }

    /// The agent chooses its name and title, so both are kept short.
    public static func handedBack(by agent: String, _ titles: [String]) -> Message { handedBack(by: agent, titles.count, titles.first ?? "") }

    private static func handedBack(by agent: String, _ things: Int, _ title: String) -> Message {
        func short(_ t: String, _ most: Int) -> String {
            let line = t.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return line.count > most ? line.prefix(most).trimmingCharacters(in: .whitespaces) + "…" : line
        }
        let what = things == 1 ? "“\(short(title, 60))”. It waits" : "\(things) things. They wait"
        var m = Message(news: .agent, title: "Your agent left something.", words: "\(short(agent, 30)) handed back \(what) on the agent tray.", button: nil)
        (m.agent, m.things) = (agent, things)
        return m
    }
}
