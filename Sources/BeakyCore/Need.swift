/// Something in Beaky that only you can fix. Settings shows these at the top, and nothing while all is well.
public enum Need: Hashable, Sendable {
    /// macOS does not let Beaky paste.
    case allowPasting
    /// You went to switch pasting on, and macOS only tells Beaky when it starts.
    case reopen
    /// macOS may be asking whether Beaky may have its key.
    case answerKeychain
    /// Without the key, copies are kept only until Beaky quits.
    case allowHistory
    /// Beaky has its key, and still could not write the history, most likely for lack of space.
    case saveAgain

    public enum Key: Sendable { case open, asking, missing }

    public static func all(canPaste: Bool, wentToAllow: Bool, key: Key, unsaved: Bool = false) -> [Need] {
        var needs: [Need] = canPaste ? [] : [wentToAllow ? .reopen : .allowPasting]
        switch key {
        case .open: if unsaved { needs.append(.saveAgain) }
        case .asking: needs.append(.answerKeychain)
        case .missing: needs.append(.allowHistory)
        }
        return needs
    }
}

/// What Settings says under the switch for updates, so it never promises a check that is off, or hides one that is on.
public enum UpdateNote {
    public static func words(weekly: Bool) -> String {
        weekly ? "Once a week, a separate helper asks GitHub for a new version. Nothing you copy is sent."
            : "Beaky looks for a new version only when you click Check now."
    }
}
