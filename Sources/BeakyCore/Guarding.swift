import Foundation

/// What to do about a secret that is on the Mac's own clipboard, where every app can read it.
public enum SecretCare: Equatable, Sendable {
    /// Marked private and kept off your other devices. Command V still works.
    case mark
    /// Taken off, so only Beaky can paste it.
    case takeOff

    /// A copy you called a secret yourself comes off at once, whatever the setting.
    public init(strict: Bool, calledByYou: Bool = false) { self = strict || calledByYou ? .takeOff : .mark }
}

/// How Beaky says that it took a secret off the clipboard.
public enum SecretNotice: Equatable, Sendable {
    /// Beaky comes out from under the menu bar and says it in a speech bubble.
    case bubble
    /// The small note beside the pointer, for people who hid Beaky.
    case note

    /// Long enough to look up and read it.
    public static let stays: TimeInterval = 6

    /// Nil when you asked not to be told.
    public init?(wanted: Bool, quiet: Bool) {
        guard wanted else { return nil }
        self = quiet ? .note : .bubble
    }

    public static let title = "I’m holding your secret."
    /// `keys` is the chosen shortcut in words, such as "Control Command V".
    public static func words(_ keys: String) -> String {
        "Command V won’t paste it. Press \(keys) within \(span(History().secretLife))."
    }
}

/// An app whose copies Beaky leaves alone.
public struct IgnoredApp: Codable, Equatable, Identifiable, Sendable {
    public let name: String
    /// The name macOS knows it by. Nil when the app was not open to ask.
    public let bundle: String?
    public var id: String { bundle ?? name }
    public init(name: String, bundle: String?) { (self.name, self.bundle) = (name, bundle) }

    func matches(name other: String?, bundle otherBundle: String?) -> Bool {
        if let bundle, let otherBundle { return bundle == otherBundle }
        return name == other
    }
}

public struct IgnoredApps: Equatable, Sendable {
    public private(set) var apps: [IgnoredApp]

    public init(_ apps: [IgnoredApp] = []) { self.apps = apps }

    /// From the words kept in the settings.
    public init(saved: String) { apps = (try? JSONDecoder().decode([IgnoredApp].self, from: Data(saved.utf8))) ?? [] }
    public var saved: String { (try? JSONEncoder().encode(apps)).map { String(decoding: $0, as: UTF8.self) } ?? "" }

    /// False when the app is not known, so a copy is never lost without a reason.
    public func ignores(name: String?, bundle: String? = nil) -> Bool { apps.contains { $0.matches(name: name, bundle: bundle) } }

    public mutating func add(_ app: IgnoredApp) {
        guard !ignores(name: app.name, bundle: app.bundle) else { return }
        apps.append(app)
        apps.sort { $0.name.lowercased() < $1.name.lowercased() }
    }

    public mutating func remove(_ app: IgnoredApp) { apps.removeAll { $0 == app } }
}
