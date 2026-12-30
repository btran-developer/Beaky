import Foundation

/// The keys that open Beaky from any app. A person can choose their own.
public struct Shortcut: Hashable, Sendable, RawRepresentable {
    /// The key by its place, as macOS counts them, so it stays the same key when the keyboard's layout changes.
    public let key: Int
    /// What is on that key, such as "V".
    public let cap: String
    public let control: Bool, option: Bool, shift: Bool, command: Bool

    public init(key: Int, cap: String, control: Bool = false, option: Bool = false, shift: Bool = false, command: Bool = false) {
        (self.key, self.cap, self.control, self.option, self.shift, self.command) = (key, Self.name(of: cap), control, option, shift, command)
    }

    /// A big ß would be two letters.
    private static func name(of cap: String) -> String { cap == " " || cap == "Space" ? "Space" : cap.uppercased().count == cap.count ? cap.uppercased() : cap }

    // Swift would compare and hash by `rawValue`, which itself has to compare.
    public static func == (a: Shortcut, b: Shortcut) -> Bool {
        (a.key, a.cap) == (b.key, b.cap) && (a.control, a.option, a.shift, a.command) == (b.control, b.option, b.shift, b.command)
    }
    public func hash(into h: inout Hasher) { h.combine(key); h.combine(cap); h.combine([control, option, shift, command]) }

    public static let usual = Shortcut(key: 9, cap: "V", control: true, command: true)
    /// The five there were to choose from up to 2.7. They were saved without the key's place.
    public static let earlier = [usual, Shortcut(key: 9, cap: "V", shift: true, command: true), Shortcut(key: 9, cap: "V", option: true, command: true),
                                 Shortcut(key: 9, cap: "V", control: true, option: true), Shortcut(key: 11, cap: "B", control: true, command: true)]

    // MARK: How it is written

    public var symbols: String { (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "") + (command ? "⌘" : "") + cap }

    /// Spelled out, because ⌃ is easy to mistake for Shift.
    public var words: String { said("Control", "Option", "Shift", "Command") }

    /// For where space is tight. Not every keyboard shows the symbols.
    public var short: String { said("Ctrl", "Opt", "Shift", "Cmd") }

    private func said(_ c: String, _ o: String, _ s: String, _ m: String) -> String {
        [control ? c : nil, option ? o : nil, shift ? s : nil, command ? m : nil, cap].compactMap { $0 }.joined(separator: " ")
    }

    /// As it is saved: the symbols, and the key's place after a space.
    public var rawValue: String { Self.earlier.contains(self) ? symbols : "\(symbols) \(key)" }

    public init?(rawValue: String) {
        if let old = Self.earlier.first(where: { $0.symbols == rawValue }) { self = old; return }
        let parts = rawValue.components(separatedBy: " ")
        guard parts.count == 2, let key = Int(parts[1]), (0...127).contains(key) else { return nil }
        let signs = parts[0].prefix { "⌃⌥⇧⌘".contains($0) }, cap = String(parts[0].dropFirst(signs.count))
        self.init(key: key, cap: cap, control: signs.contains("⌃"), option: signs.contains("⌥"), shift: signs.contains("⇧"), command: signs.contains("⌘"))
        if refusal != nil { return nil }
    }

    // MARK: Whether it will do

    /// Why Beaky can't open with it. Nil when it can.
    public var refusal: String? {
        guard cap == "Space" || cap.count == 1 && cap.unicodeScalars.allSatisfy({ $0.value > 32 && $0.value != 127 && !(0xF700...0xF8FF).contains($0.value) }) else {
            return "End with a letter, a number or a sign."
        }
        // One key with Command alone is what every app uses, such as Command C. macOS ignores some without Command or Control from apps like Beaky.
        guard control || command, [control, option, shift, command].filter({ $0 }).count > 1 else {
            return "Hold two or more keys, such as Control and Command. One of them has to be Control or Command."
        }
        if symbols == "⌃⌘N" { return "Beaky already uses that one to paste the next copy." }
        return nil
    }

    /// What it does without Beaky, when many people would miss that. The usual one says nothing, or everybody would read it.
    public var caution: String? {
        let does: [String: String] = [
            "⇧⌘3": "take a screenshot", "⇧⌘4": "take a screenshot", "⇧⌘5": "take a screenshot", "⌃⌘Q": "lock your Mac", "⇧⌘Q": "log you out", "⌃⌘Space": "show the emoji",
            "⌥⌘Space": "search in Finder", "⌥⌘D": "hide the Dock", "⌃⌘F": "fill the screen with a window", "⇧⌘Z": "redo", "⇧⌘S": "save as", "⇧⌘N": "make a new folder or a private window",
            "⇧⌘T": "reopen a closed tab", "⇧⌘V": "paste without formatting", "⌥⌘V": "paste formatting, or move files",
        ]
        return does[symbols].map { "Your Mac or its apps also use this one to \($0)." }
    }
}
