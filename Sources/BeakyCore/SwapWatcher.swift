import Foundation

public struct Account: Equatable, Sendable {
    public enum Kind: String, Sendable { case bank = "Bank account", wallet = "Wallet address" }
    public let kind: Kind
    /// The exact characters, without spaces, for comparing.
    public let value: String
}

public enum AccountDetector {
    static let iban = Pattern(#"\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]{4}){2,7}(?: ?[A-Z0-9]{1,3})?\b"#)
    static let sortCode = Pattern(#"\b\d{2}-\d{2}-\d{2}[ ,/]+\d{8}\b"#)
    static let wallets = [
        Pattern(#"\b0x[0-9a-fA-F]{40}\b"#),
        Pattern(#"\b(?:bc1|ltc1)[02-9ac-hj-np-z]{25,87}\b"#),
        Pattern(#"\b[13][1-9A-HJ-NP-Za-km-z]{25,34}\b"#),
        Pattern(#"\bT[1-9A-HJ-NP-Za-km-z]{33}\b"#),
    ]

    public static func find(in text: String) -> Account? {
        guard text.count <= 2_000 else { return nil }
        for r in iban.ranges(in: text) {
            let v = text[r].filter { $0 != " " }
            if validIBAN(v) { return Account(kind: .bank, value: v) }
        }
        if let v = sortCode.first(in: text) { return Account(kind: .bank, value: v.filter(\.isNumber)) }
        for p in wallets {
            if let v = p.first(in: text) { return Account(kind: .wallet, value: v) }
        }
        return nil
    }

    static func validIBAN(_ s: String) -> Bool {
        guard (15...34).contains(s.count) else { return false }
        var rem = 0
        for c in s.dropFirst(4) + s.prefix(4) {
            guard let a = c.asciiValue else { return false }
            rem = c.isNumber ? (rem * 10 + Int(a) - 48) % 97 : (rem * 100 + Int(a) - 55) % 97
        }
        return rem == 1
    }
}

public struct SwapAlarm: Equatable, Sendable {
    public enum Reason: Sendable {
        /// The clipboard changed with no key press or click in between.
        case nobodyTouchedAnything
        /// The new one arrived faster than a person copies twice.
        case tooFast
        /// The new one is made to look like the old one.
        case lookalike
    }
    public let kind: Account.Kind
    public let original: String
    public let replacement: String
    public let reason: Reason
    public let secondsApart: TimeInterval

    public init(kind: Account.Kind, original: String, replacement: String, reason: Reason, secondsApart: TimeInterval) {
        self.kind = kind
        self.original = original
        self.replacement = replacement
        self.reason = reason
        self.secondsApart = secondsApart
    }
}

/// Tells a swapped account from an ordinary second copy.
///
/// `inputCount` is the system's running total of key presses and clicks. It needs no
/// permission and says nothing about which keys. If the total has not moved, no person
/// made the second copy.
public struct SwapWatcher: Sendable {
    private struct Seen: Sendable { let account: Account; let text: String; let inputs: UInt64; let at: Date }
    private var last: Seen?
    public var window: TimeInterval = 300

    public init() {}

    public mutating func observe(_ text: String, inputCount: UInt64, at now: Date = Date(),
                                 fromOtherDevice: Bool = false) -> SwapAlarm? {
        guard !fromOtherDevice, let account = AccountDetector.find(in: text) else { last = nil; return nil }
        let before = last
        last = Seen(account: account, text: text, inputs: inputCount, at: now)
        guard let before, before.account.kind == account.kind,
              before.account.value != account.value else { return nil }
        let gap = now.timeIntervalSince(before.at)
        guard gap <= window else { return nil }
        let reason: SwapAlarm.Reason
        if before.inputs == inputCount { reason = .nobodyTouchedAnything }
        else if gap < 1 { reason = .tooFast }
        else if Self.lookalike(before.account.value, account.value) { reason = .lookalike }
        else { return nil }
        last = before // keep guarding the original until the person decides
        return SwapAlarm(kind: account.kind, original: before.text, replacement: text, reason: reason, secondsApart: gap)
    }

    /// Call after the person chooses, or when Beaky itself writes the clipboard.
    public mutating func accept(_ text: String, inputCount: UInt64, at now: Date = Date()) {
        last = AccountDetector.find(in: text).map { Seen(account: $0, text: text, inputs: inputCount, at: now) }
    }

    static func lookalike(_ a: String, _ b: String) -> Bool {
        let skip = a.hasPrefix("0x") ? 2 : a.hasPrefix("bc1") ? 4 : a.first == "T" || a.first == "1" || a.first == "3" ? 1 : 4
        let x = a.dropFirst(skip).lowercased(), y = b.dropFirst(skip).lowercased()
        return x.prefix(4) == y.prefix(4) || x.suffix(4) == y.suffix(4)
    }
}
