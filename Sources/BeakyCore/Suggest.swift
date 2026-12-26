import Foundation

/// A tidy-up that fits a copy well enough to offer it on the first look.
public enum Suggested: Equatable, Sendable {
    case cleanLink, fixLines, forAI
}

/// A one-time pointer to a feature, shown when it would help with what you just copied.
public enum Tip: String, Sendable { case compare, gather }

/// Picks what to offer, so people find the right feature without hunting for it.
public enum Suggest {
    static let privateKinds = ["Email", "Phone", "Card", "Account", "ID number", "Order", "Wallet"]

    public static func action(for text: String, kind: ClipKind) -> Suggested? {
        guard kind != .secret, kind != .image, text.count < 20_000 else { return nil }
        if CleanPaste.removeTrackers(text).1 > 0 { return .cleanLink }
        if kind != .code, CleanPaste.joinBrokenLines(text).1 > 0 { return .fixLines }
        let swaps = StandInTable.hide(in: text).table.swaps
        if kind == .text, swaps.contains(where: { s in privateKinds.contains { s.placeholder.hasPrefix($0 + " ") } }) { return .forAI }
        return nil
    }

    /// `clips` begins with the newest copy. A tip in `shown` is never offered again.
    public static func tip(for clips: [Clip], shown: Set<Tip> = []) -> Tip? {
        guard let clip = clips.first else { return nil }
        if !shown.contains(.compare), let before = clips.dropFirst().first(where: { $0.kind != .secret && $0.kind != .image }),
           alike(before.text, clip.text) { return .compare }
        // Three short copies in a minute, none pasted yet, look like a form being filled in.
        let quick = Array(clips.prefix(3))
        if !shown.contains(.gather), quick.count == 3,
           quick.allSatisfy({ ($0.kind == .text || $0.kind == .link) && $0.pasteCount == 0 && $0.text.count < 200 }),
           clip.copiedAt.timeIntervalSince(quick[2].copiedAt) < 60 { return .gather }
        return nil
    }

    /// Two copies that are mostly the same with a few changes, such as two versions of a clause.
    public static func alike(_ a: String, _ b: String) -> Bool {
        guard a != b, min(a.count, b.count) >= 30, max(a.count, b.count) < 5_000 else { return false }
        let c = Comparison(a, b)
        guard (1...6).contains(c.changeCount) else { return false }
        let same = c.second.filter { !$0.changed }.reduce(0) { $0 + $1.text.count }
        return Double(same) >= Double(b.count) * 0.6
    }
}
