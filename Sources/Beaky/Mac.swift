import AppKit
import CryptoKit
import BeakyCore

/// Everything Beaky asks of macOS while it works. The real thing by default. `Flows` hands in stand-ins,
/// so whole journeys can be checked without your clipboard, your Keychain or any permission.
struct Mac {
    var board = NSPasteboard.general
    /// Private clipboards that carry the agent tray to its helper and back.
    var tray = NSPasteboard(name: .init(Tray.board)), trayBack = NSPasteboard(name: .init(Tray.backBoard))

    /// The app you are using, or nil when that is Beaky.
    var frontApp: () -> (name: String?, id: String?)? = {
        guard let app = NSWorkspace.shared.frontmostApplication, app != .current else { return nil }
        return (app.localizedName, app.bundleIdentifier)
    }
    /// Apps with a window or a Dock icon, without Beaky.
    var openApps: () -> [IgnoredApp] = {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0 != .current }
            .compactMap { app in app.localizedName.map { IgnoredApp(name: $0, bundle: app.bundleIdentifier) } }
    }
    var inputCount: () -> UInt64 = { Clipboard.inputCount() }

    /// Seconds since the last key press or click. It needs no permission.
    var idle: () -> Double = { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!) }
    var version = ProcessInfo.processInfo.operatingSystemVersion
    /// Opened straight from the download, instead of from Applications.
    var misplaced: () -> Bool = {
        let url = Bundle.main.bundleURL
        return InstallPlace.isTemporary(url.path, readOnly: (try? url.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly ?? false)
    }

    var mayPaste: () -> Bool = { Paster.allowed }
    var needsReopen: () -> Bool = { Paster.needsReopen }
    var askToPaste: () -> Void = { Paster.ask() }
    var openPasteSettings: () -> Void = { Paster.openSettings() }
    /// Presses ⌘V, then runs what it is given once the app has had time to take the paste.
    var pressPaste: ((() -> Void)?) -> Void = { Paster.pressPasteWhenKeysUp(then: $0) }

    /// True on a Mac that never had Beaky. macOS then has no question to ask about the key.
    var keyIsNew: () -> Bool = { Keychain.isNew }
    /// May wait for you to answer macOS, so call it away from the main thread.
    var key: @Sendable () -> SymmetricKey? = { Keychain.key() }
    var after: (_ seconds: Double, _ work: @escaping () -> Void) -> Void = { DispatchQueue.main.asyncAfter(deadline: .now() + $0, execute: $1) }

    var names: (String) -> [String] = { OnDevice.names(in: $0) }
    var near: (String) -> [String] = { OnDevice.near($0) }
    var words: (Data) async -> String = { await OnDevice.words(inPicture: $0) }
}

/// Where your settings are kept. A test or a drawing gets an empty store of its own, so it always starts the same
/// and can never change yours.
enum Preferences {
    /// Every switch that opens Beaky for something other than using it.
    static let testSwitches: Set<String> = ["--selftest", "--flowtest", "--reshapetest", "--traytest", "--hovertest", "--dropsource", "--droptest", "--picture"]
    static let testing = !testSwitches.isDisjoint(with: CommandLine.arguments)

    static let store: UserDefaults = {
        guard testing else { return .standard }
        clear()
        return UserDefaults(suiteName: testName)!
    }()

    private static let testName = "app.beaky.tests"
    /// Only ever empties the test store.
    static func clear() { UserDefaults.standard.removePersistentDomain(forName: testName) }
}
