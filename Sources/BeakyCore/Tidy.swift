import Foundation

/// What Tidy today says about the rows as they are ticked now.
extension [History.TidyRow] {
    private var kept: Int { filter(\.keep).count }

    /// The big button, which says plainly what goes.
    public var button: String {
        let goes = count - kept
        if goes == 0 { return count == 1 ? "Keep it" : "Keep all \(count)" }
        if kept == 0 { return count == 1 ? "Forget it" : "Forget all \(count)" }
        return "Keep \(kept) and forget the other\(goes == 1 ? "" : " \(goes)")"
    }

    /// The note with the Undo.
    public var done: String {
        let goes = count - kept
        return [goes > 0 ? "\(goes) forgotten" : nil, kept > 0 ? "\(kept) pinned" : nil].compactMap { $0 }.joined(separator: ", ") + "."
    }
}

extension History {
    public mutating func tidy(_ rows: [TidyRow]) {
        for r in rows where r.keep { setPinned(r.id, true) }
        forget(Set(rows.filter { !$0.keep }.map(\.id)))
    }

    /// Puts everything back the way it was. What was copied since then stays.
    public mutating func undoTidy(_ rows: [TidyRow]) {
        for r in rows { if r.keep { setPinned(r.id, false) } else { restore(r.clip) } }
    }
}
