import Foundation

/// A short message in Beaky's window or beside the pointer: a reply to what you just did in Beaky, or news that doesn't come in the speech bubble.
/// `MessagePlace` says which.
public struct Note {
    public let words: String
    /// The news it brings. Nil for a reply.
    public let message: Message?
    public let button: String?
    public let act: (() -> Void)?
    /// Whether it is still worth reading, asked again before it comes back.
    let still: () -> Bool

    public init(_ words: String, button: String? = nil, still: @escaping () -> Bool = { true }, act: (() -> Void)? = nil) {
        (self.words, self.message, self.button, self.act, self.still) = (words, nil, act == nil ? nil : button, act, still)
    }

    public init(_ message: Message, still: @escaping () -> Bool = { true }, act: (() -> Void)? = nil) {
        (self.words, self.message, self.button, self.act, self.still) = ("\(message.title) \(message.words)", message, act == nil ? nil : message.button, act, still)
    }

    public var stillTrue: Bool { still() }

    enum Kind: Equatable { case news(News), undo, words }
    var kind: Kind { message.map { .news($0.news) } ?? (button == nil ? .words : .undo) }

    /// A reply is a few words that you expect. News takes as long to read here as in the bubble.
    public var stays: TimeInterval { message?.stays ?? (button == nil ? 2.4 : 8) }

    /// As long as news with a button. A minute looked as if it stayed until the next message.
    public static let undoFor: TimeInterval = 10
    public var staysInWindow: TimeInterval { kind == .undo ? Self.undoFor : message?.stays ?? 5 }
}

/// Which note is up and which come after it. There is room for one, and none that you still need is lost to a newer one.
public struct NoteLine {
    public private(set) var up: Note?
    private var waiting: [Note] = []

    public init() {}

    /// The note to show now, or nil when the new one waits.
    public mutating func add(_ note: Note) -> Note? {
        guard let now = up else { up = note; return note }
        if let new = note.message, new.news == .agent {
            // An agent works by itself, so it waits for what you did. More from an agent becomes one note.
            guard let old = now.message, old.news == .agent else {
                let earlier = waiting.first { $0.message?.news == .agent }?.message
                waiting.removeAll { $0.message?.news == .agent }
                waiting.append(Note(new.after(earlier), still: note.still, act: note.act))
                return nil
            }
            up = Note(new.after(old), still: note.still, act: note.act)
            return up
        }
        // What you just did is answered at once. News or an Undo that it covers comes back, unless this is a newer one of the same kind.
        // A reply without a button does not: it was about something you did before this.
        waiting.removeAll { $0.kind == note.kind }
        if now.kind != .words, now.kind != note.kind { waiting.insert(now, at: 0) }
        up = note
        return note
    }

    /// The window opens again. An Undo is still there, but words about something you did before are not.
    public mutating func reopened() { while let now = up, now.button == nil { _ = next() } }

    /// The one that is up has had its time, or its button was clicked. Gives the next one that is still true.
    public mutating func next() -> Note? {
        up = nil
        while up == nil, !waiting.isEmpty {
            let note = waiting.removeFirst()
            if note.still() { up = note }
        }
        return up
    }
}
