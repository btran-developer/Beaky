import Foundation

/// What the list says when it has nothing to show. An empty filter is not a failed search, so each says what would go there.
public struct EmptyList: Equatable, Sendable {
    public let title: String, words: String

    /// `keys` is the chosen shortcut in words. `opening` is while macOS may be asking about the key to the history.
    public init(noCopies: Bool, filter: ClipFilter = .all, query: String = "", opening: Bool = false, paused: Bool = false, keys: String) {
        if noCopies, opening { (title, words) = ("Opening your history", "If macOS asks, choose Always Allow.") }
        else if noCopies, paused { (title, words) = ("Nothing here yet", "Click Resume above, then copy anything.") }
        else if noCopies { (title, words) = ("Nothing here yet", "Copy anything. \(keys) brings it back.") }
        else if !query.trimmed.isEmpty { (title, words) = ("Nothing like that in here", "Try an app, a day, or what it looked like.") }
        else {
            switch filter {
            case .all: (title, words) = ("Nothing here yet", "Copy anything. \(keys) brings it back.")
            case .links: (title, words) = ("No links yet", "Copy a web address and it shows up here.")
            case .images: (title, words) = ("No pictures yet", "Press Shift Command 5, click Options, and choose Clipboard. After that, Shift Command\u{00A0}4 sends screenshots here.")
            case .code: (title, words) = ("No code yet", "Copy a command or a few lines of code and they show up here.")
            case .pinned: (title, words) = ("Nothing is pinned yet", "Pick a copy and click Pin. It then stays in the nest until you take it out, and you can give it a name.")
            }
        }
    }
}

extension History {
    /// How many copies "Forget all but pinned copies" would forget.
    public var unpinned: Int { clips.filter { !$0.pinned }.count }

    /// Says exactly what goes, since this can't be undone.
    public var forgetQuestion: String { "This forgets \(unpinned == 1 ? "1 copy" : "\(unpinned) copies"). It can’t be undone." }
}

extension Clip {
    /// The small line under a copy. Under a name it is the copy itself, so you can see what you are about to paste.
    /// What matters most comes first, because a long app name can push the rest off the row.
    public func about(now: Date, secretLife: TimeInterval) -> String {
        if heading != title { return title }
        let age = now.timeIntervalSince(copiedAt)
        let first: String
        if kind == .secret { first = "Gone in \(max(0, Int(secretLife - age))) s" }
        else if pinned { first = "Pinned" }
        else if age < 60 { first = "Just now" }
        else if age < 3_600 { first = "\(Int(age / 60)) min ago" }
        else if age < 86_400 { first = "\(Int(age / 3_600)) hr ago" }
        else { first = copiedAt.formatted(.dateTime.weekday().day().month()) }
        return first + (source.map { ", from \($0)" } ?? "")
    }
}
