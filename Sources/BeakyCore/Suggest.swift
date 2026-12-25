import Foundation

/// A tidy-up that fits a copy well enough to offer it on the first look.
public enum Suggested: Equatable, Sendable {
    case cleanLink, fixLines, forAI
}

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

    /// Two copies that are mostly the same with a few changes, such as two versions of a clause.
    public static func alike(_ a: String, _ b: String) -> Bool {
        guard a != b, min(a.count, b.count) >= 30, max(a.count, b.count) < 5_000 else { return false }
        let c = Comparison(a, b)
        guard (1...6).contains(c.changeCount) else { return false }
        let same = c.second.filter { !$0.changed }.reduce(0) { $0 + $1.text.count }
        return Double(same) >= Double(b.count) * 0.6
    }
}
