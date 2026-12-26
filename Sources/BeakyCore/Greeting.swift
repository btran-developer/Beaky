import Foundation

/// Beaky's line when the list opens.
public struct Greeting: Equatable, Sendable {
    public let words: String
    /// There are secrets to guard.
    public let guarding: Bool

    public init(for clips: [Clip], now: Date = Date(), calendar: Calendar = .current) {
        let today = clips.filter { calendar.isDate($0.copiedAt, inSameDayAs: now) }.count
        let secrets = clips.filter { $0.kind == .secret }.count
        guarding = secrets > 0
        if clips.isEmpty { words = "Nothing yet. Copy something." }
        else if today == 0 { words = "New day. Your copies are here." }
        else {
            let f = NumberFormatter()
            f.locale = Locale(identifier: "en_US") // the rest of the line is English
            f.numberStyle = today < 100 ? .spellOut : .decimal
            let n = f.string(from: today as NSNumber) ?? "\(today)"
            words = "\(n.prefix(1).uppercased() + n.dropFirst()) \(today == 1 ? "thing" : "things") today."
                + (secrets == 1 ? " One is a secret." : secrets > 1 ? " Some are secrets." : "")
        }
    }
}
