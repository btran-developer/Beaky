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

    /// Long enough to look up and read it, and longer when there is something to click.
    public var stays: TimeInterval { button == nil ? 6 : 10 }

    /// What you just did comes first. An agent works by itself, so its message waits rather than take away an Undo.
    public func waits(for up: Message) -> Bool { news == .agent && up.news != .agent }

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
        Message(news: .habit, title: "Shall I always do that?",
                words: "You cleaned \(Habits.enough) in a row from \(route.from) into \(route.to).", button: "Yes")
    }

    /// The agent chooses its name and title, so both are kept short.
    public static func handedBack(by agent: String, _ titles: [String]) -> Message {
        func short(_ t: String, _ most: Int) -> String {
            let line = t.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return line.count > most ? line.prefix(most).trimmingCharacters(in: .whitespaces) + "…" : line
        }
        let one = titles.count == 1 ? titles.first : nil
        return Message(news: .agent, title: "Your agent left something.",
                       words: "\(short(agent, 30)) handed back " + (one.map { "“\(short($0, 60))”. It waits" } ?? "\(titles.count) things. They wait") + " on the agent tray.", button: nil)
    }
}
