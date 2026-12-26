import Foundation

/// What a piece of copied text turned out to be.
public enum Arrival: Equatable, Sendable {
    /// Something replaced the account you copied. The replacement is not to be remembered.
    case swapped(SwapAlarm)
    /// An AI's answer that uses stand-ins, with the real details put back.
    case answer(String, put: [StandIn])
    case secret(label: String)
    case ordinary(ClipKind)
}

/// Looks at each copy as it arrives. The order of the questions matters: a swapped account is never remembered,
/// and a secret is never treated as an ordinary copy.
public struct Intake: Sendable {
    /// Longer copies are left alone, so a huge one cannot slow the Mac down.
    public static let longest = 2_000_000

    public var watcher = SwapWatcher()
    public var answers = Answers()

    public init() {}

    /// Nil when the copy is too long to look at.
    public mutating func read(_ text: String, inputCount: UInt64, fromOtherDevice: Bool = false, at now: Date = Date()) -> Arrival? {
        guard text.utf8.count < Self.longest else { return nil }
        if let alarm = watcher.observe(text, inputCount: inputCount, at: now, fromOtherDevice: fromOtherDevice) { return .swapped(alarm) }
        if let (real, put) = answers.putBack(in: text, at: now) { return .answer(real, put: put) }
        if let label = SecretDetector.label(for: text) { return .secret(label: label) }
        return .ordinary(Classifier.kind(of: text))
    }
}
