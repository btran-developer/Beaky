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
    /// Where the window is that you are typing in. macOS tells its place without any permission, and Beaky asks for nothing else.
    var typingIn: () -> CGRect? = {
        guard let app = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
        // Ordinary windows are on layer 0.
        return Placement.inUse(windows(on: 0).filter { $0.app == app }.map(\.frame))
    }
    @MainActor static func displays() -> [Display] {
        let bars = windows(on: Int(CGWindowLevelForKey(.mainMenuWindow))).map(\.frame)
        return NSScreen.screens.map { s in
            let notch = s.auxiliaryTopLeftArea.flatMap { left in s.auxiliaryTopRightArea.flatMap { left.maxX < $0.minX ? left.maxX...$0.minX : nil } }
            var area = s.visibleFrame
            // In another app's full screen, macOS still leaves out the menu bar that is not there.
            if !bars.contains(where: { $0.minX == s.frame.minX && $0.maxY == s.frame.maxY && $0.width == s.frame.width }) {
                area.size.height = s.frame.maxY - s.safeAreaInsets.top - area.minY
            }
            return Display(frame: s.frame, area: area, notch: notch)
        }
    }
    /// The windows on screen, from front to back, and whose they are.
    private static func windows(on layer: Int) -> [(app: pid_t, frame: CGRect)] {
        guard let top = NSScreen.screens.first?.frame.maxY,
              let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
        return all.compactMap { w in
            guard w[kCGWindowLayer as String] as? Int == layer, let app = w[kCGWindowOwnerPID as String] as? pid_t,
                  let bounds = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: bounds) else { return nil }
            // Counted from the top of the first display here, and from its bottom everywhere else.
            return (app, CGRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height))
        }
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
    /// Hears ⌘V in place of the app in front, until it is given nil.
    var takeCommandV: @MainActor ((() -> Void)?) -> Void = { Paster.takeCommandV($0) }
    /// Presses ⌘V, then runs what it is given once the app has had time to take the paste.
    var pressPaste: ((() -> Void)?) -> Void = { Paster.pressPasteWhenKeysUp(then: $0) }

    /// True on a Mac that never had Beaky. macOS then has no question to ask about the key.
    var keyIsNew: () -> Bool = { Keychain.isNew }
    /// May wait for you to answer macOS, so call it away from the main thread.
    var key: @Sendable () -> SymmetricKey? = { Keychain.key() }
    var after: (_ seconds: Double, _ work: @escaping () -> Void) -> Void = { DispatchQueue.main.asyncAfter(deadline: .now() + $0, execute: $1) }

    /// The file that tells agents about the tray. A test never sees the real home folder. In the sandbox, `NSHomeDirectory` is Beaky's own.
    var skill: (_ command: String) -> AgentSkill = { command in
        let home = Preferences.testing ? nil : getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) }
        return AgentSkill(home: home ?? NSTemporaryDirectory() + "beaky-test-home", command: command)
    }

    /// Whether the AI in macOS can rework a copy. Ask when the window opens and not while drawing: each question made the next drawing slower.
    var canReshape: () -> Bool = { Reshape.ready }
    var names: (String) -> [String] = { OnDevice.names(in: $0) }
    var near: (String) -> [String] = { OnDevice.near($0) }
    var words: (Data) async -> String = { await OnDevice.words(inPicture: $0) }
}

/// Where your settings are kept. A test or a drawing gets an empty store of its own, so it always starts the same
/// and can never change yours.
enum Preferences {
    /// Every switch that opens Beaky for something other than using it.
    static let testSwitches: Set<String> = ["--selftest", "--flowtest", "--reshapetest", "--traytest", "--hovertest", "--popuptest", "--dropsource", "--droptest", "--picture"]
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
