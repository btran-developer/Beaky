import Foundation

/// Where the running app sits.
public enum InstallPlace {
    /// True when Beaky was opened straight from its download. macOS then runs it from a read-only place that is gone
    /// later, so it can't update itself, open at login, or keep the permission to paste.
    public static func isTemporary(_ path: String, readOnly: Bool) -> Bool {
        path.contains("/AppTranslocation/") || (readOnly && path.hasPrefix("/Volumes/"))
    }
}

/// The list in System Settings where a person lets Beaky paste. macOS 27 renamed it, and 27.3 moved it again.
public struct PasteList: Equatable, Sendable {
    public let name: String
    public let steps: [String]
    /// False when macOS no longer puts up a question of its own, so Beaky opens System Settings right away.
    public let asksItself: Bool
    /// What to say about macOS's own warning, where it has a long one.
    public let comfort: String?

    public init(major: Int, minor: Int) {
        if (major, minor) >= (27, 3) {
            name = "System & App Protection Override"
            asksItself = false
            steps = ["In System Settings, open Privacy & Security, then \(name).",
                     "Click the plus button and choose Beaky.",
                     "Click Override System Protections, then OK beside each item, then Allow."]
            comfort = "macOS lists everything any app with this permission could do. Beaky only uses it to press Command V. You can also skip this."
        } else {
            name = major >= 27 ? "Device Control and Data Access" : "Accessibility"
            asksItself = true
            steps = ["In System Settings, open Privacy & Security, then \(name).",
                     "Switch on Beaky. If it is already on, remove it with the minus button and add it again.",
                     "Come back here. If nothing changes, reopen Beaky."]
            comfort = nil
        }
    }
}

/// When Beaky may restart to finish an update. Some things live only in memory, and a restart would lose them.
public struct UpdateMoment: Equatable, Sendable {
    public var windowOpen = false, settingUp = false, paused = false
    public var secrets = false, gathering = false, trayOpen = false, answerDue = false, historyOpen = true
    /// Seconds since the last key press or click.
    public var idle: TimeInterval = 0
    public init() {}

    public static let longEnough: TimeInterval = 120

    public var isQuiet: Bool {
        // Paused is not saved, so a restart would start remembering again. Without its history, copies are only in memory.
        !(windowOpen || settingUp || paused || secrets || gathering || trayOpen || answerDue) && historyOpen && idle >= Self.longEnough
    }
}
