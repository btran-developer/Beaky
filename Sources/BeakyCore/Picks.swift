import Foundation

/// Choosing several rows of a list, in the order they were clicked.
public enum Picks {
    /// ⌘-click adds or removes a row. ⇧-click (`range`) picks every row from the last one to this one.
    /// `current` is the highlighted row, which counts as the first pick.
    public static func after(clicking row: UUID, range: Bool, in rows: [UUID], picks: [UUID], current: UUID?) -> [UUID] {
        if range, let from = rows.firstIndex(where: { $0 == (picks.last ?? current) }), let to = rows.firstIndex(of: row) {
            let ids = from <= to ? Array(rows[from...to]) : Array(rows[to...from].reversed())
            return picks.filter { !ids.contains($0) } + ids
        }
        if picks.contains(row) { return picks.filter { $0 != row } }
        if picks.isEmpty, let current, current != row { return [current, row] }
        return picks + [row]
    }
}
